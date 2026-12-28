import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/telemetry.dart';

/// The SDK as Android's plugin runs it: each call on a thread of its own,
/// done when it is done.
class _Sdk extends Fake implements FirebaseAnalytics {
  final begun = <String>[];
  final _running = <Completer<void>>[];

  Future<void> _call(String name) {
    begun.add(name);
    final done = Completer<void>();
    _running.add(done);
    return done.future;
  }

  Future<void> finishOne() async {
    _running.removeAt(0).complete();
    await pumpEventQueue();
  }

  @override
  Future<void> setAnalyticsCollectionEnabled(bool enabled) => _call('enabled $enabled');
  @override
  Future<void> resetAnalyticsData() => _call('reset');
  @override
  Future<void> setUserId({String? id, AnalyticsCallOptions? callOptions}) => _call('uid $id');
}

void main() {
  test('one call at a time: nothing overtakes turning collection off or on', () async {
    final sdk = _Sdk();
    final analytics = FirebaseSdkAnalytics(sdk, inOrder: true)
      ..setCollectionEnabled(true)
      ..setUserId('u1');
    await pumpEventQueue();
    expect(sdk.begun, ['enabled true']);
    await sdk.finishOne();
    expect(sdk.begun, ['enabled true', 'uid u1']);
    await sdk.finishOne();
    // Off before what is kept goes, and still off after it.
    analytics
      ..setCollectionEnabled(false)
      ..forget();
    for (var i = 0; i < 3; i++) {
      await pumpEventQueue();
      await sdk.finishOne();
    }
    expect(sdk.begun.skip(2), ['enabled false', 'reset', 'enabled false']);
  });

  test('a call that fails does not hold up the next, and its error is not lost', () async {
    final errors = <Object>[];
    final sdk = _Failing();
    runZonedGuarded(() {
      FirebaseSdkAnalytics(sdk, inOrder: true)
        ..setCollectionEnabled(false)
        ..setUserId('u1');
    }, (error, _) => errors.add(error));
    await pumpEventQueue();
    expect(sdk.uid, 'u1');
    expect(errors, ['no']);
  });
}

class _Failing extends Fake implements FirebaseAnalytics {
  String? uid;
  @override
  Future<void> setAnalyticsCollectionEnabled(bool enabled) => Future.error('no');
  @override
  Future<void> setUserId({String? id, AnalyticsCallOptions? callOptions}) async => uid = id;
}
