import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:martha/core/consent.dart';
import 'package:martha/core/region.dart';
import 'package:martha/domain/analytics_gate.dart';

/// The page's consent script, driven by the test.
class FakeConsent implements CookieConsent {
  void Function(ConsentState, bool, bool)? _changed;
  void Function(double)? _box;
  int opened = 0;
  String? language;
  double bottom = 0;

  void decide(ConsentState state, {required bool europe, bool pressed = false}) => _changed!(state, europe, pressed);
  void takes(double height) => _box!(height);

  @override
  void listen(void Function(ConsentState state, bool europe, bool pressed) changed) => _changed = changed;
  @override
  void onBox(void Function(double height) changed) => _box = changed;
  @override
  void speak(String tag) => language = tag;
  @override
  void place(double px) => bottom = px;
  @override
  void open() => opened++;
}

class RecordingAnalytics implements Analytics {
  final calls = <String>[];

  @override
  void setUserId(String? id) => calls.add('uid $id');
  @override
  void setUserProperty(String name, String? value) => calls.add('$name $value');
  @override
  void logEvent(String name, [Map<String, Object>? parameters]) => calls.add('event $name');
  @override
  void logScreenView(String name) => calls.add('screen $name');
  @override
  Future<void> logTransaction(String id) async => calls.add('transaction $id');
  @override
  void setCollectionEnabled(bool enabled) => calls.add('enabled $enabled');
  @override
  void forget() => calls.add('forget');
}

/// The region site, answering when the test says.
class RegionSite {
  int asked = 0;
  Completer<Region>? _waiting;

  Future<Region> call() {
    asked++;
    return (_waiting = Completer()).future;
  }

  Future<void> answer(Region region) async {
    answerNow(region);
    await pumpEventQueue();
  }

  /// In a widget test, whose own pump lets it arrive.
  void answerNow(Region region) {
    _waiting!.complete(region);
    _waiting = null;
  }
}
