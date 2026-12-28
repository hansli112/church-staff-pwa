import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';

/// The phone's home-screen widget (#318), drawn by the native side from what
/// it is given here (features/home/home_widget.dart), whether or not the app
/// is open.
abstract interface class HomeWidget {
  /// What it was given last, empty for nothing. Null: this build has none.
  /// Fails when that cannot be read.
  Future<String?> shown();

  /// Gives it [data] in place of that, empty for nothing, and draws it again.
  Future<void> show(String data);
}

/// The web build has none.
class NoHomeWidget implements HomeWidget {
  const NoHomeWidget();

  @override
  Future<String?> shown() async => null;

  @override
  Future<void> show(String data) async {}
}

/// Through the native side. A Shorebird patch also reaches store versions
/// from before it had one.
class PhoneHomeWidget implements HomeWidget {
  const PhoneHomeWidget();

  static const _channel = MethodChannel('martha/home_widget');

  @override
  Future<String?> shown() async {
    try {
      return await _channel.invokeMethod<String>('shown');
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<void> show(String data) => _channel.invokeMethod<void>('show', data);
}

final homeWidgetProvider = Provider<HomeWidget>(
  (ref) => ref.watch(isWebProvider) ? const NoHomeWidget() : const PhoneHomeWidget(),
);

/// The one that writes to the phone's widget: one at a time, in the order
/// told, only the last told of what is waiting. It draws nothing and waits
/// for no frame, so what it is told off the screen is written too.
class HomeWidgetWriter {
  HomeWidgetWriter(this._widget);

  final HomeWidget _widget;

  /// What the widget had when the app started, empty when that cannot be
  /// read; null with none.
  late final Future<String?> atStart = _widget.shown().then((had) => _has = had, onError: (_) => '');

  /// What it surely has. Null: not known, before [atStart], where that could
  /// not be read, and once a write was refused.
  String? _has;

  /// What it was told last.
  String? _wanted;
  bool _writing = false;

  /// What it has, or will once what it was told is written; null when not
  /// known.
  String? get holds => _writing ? _wanted ?? _has : _has;

  /// [data] on the widget in place of what it has, empty for nothing. Best
  /// effort: refused, it is tried again with the next [write], or [retry].
  void write(String data) {
    _wanted = data;
    unawaited(_settle());
  }

  /// Back on the screen: what was refused, again.
  void retry() => unawaited(_settle());

  Future<void> _settle() async {
    if (_writing) return;
    _writing = true;
    try {
      if (await atStart == null) return;
      while (_wanted != null && _wanted != _has) {
        final data = _wanted!;
        try {
          await _widget.show(data);
          _has = data;
        } catch (_) {
          _has = null;
          // Told something else meanwhile: that, at once.
          if (_wanted == data) return;
        }
      }
    } finally {
      _writing = false;
    }
  }
}

final homeWidgetWriterProvider = Provider<HomeWidgetWriter>((ref) => HomeWidgetWriter(ref.watch(homeWidgetProvider)));

/// What the widget had when the app started; null with none, or not known yet.
final homeWidgetShownProvider = FutureProvider<String?>((ref) => ref.watch(homeWidgetWriterProvider).atStart);
