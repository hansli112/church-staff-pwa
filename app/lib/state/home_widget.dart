import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';

/// The phone's home-screen widget (#318), drawn by the native side from what
/// it is given here (features/home/home_widget.dart), whether or not the app
/// is open.
abstract interface class HomeWidget {
  /// What it was given last, empty for nothing. Null: this build has none.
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
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<void> show(String data) => _channel.invokeMethod<void>('show', data);
}

final homeWidgetProvider = Provider<HomeWidget>(
  (ref) => ref.watch(isWebProvider) ? const NoHomeWidget() : const PhoneHomeWidget(),
);

/// What the widget had when the app started; null with none, or not known yet.
final homeWidgetShownProvider = FutureProvider<String?>((ref) => ref.watch(homeWidgetProvider).shown());
