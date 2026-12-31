import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
// Where the plugin takes a tapped message from, to stand in for one.
// ignore: depend_on_referenced_packages
import 'package:firebase_messaging_platform_interface/firebase_messaging_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/firebase/push_firebase.dart';
import 'package:martha/state/push.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late _Messaging messaging;
  late _Firestore db;
  late FirebasePushService push;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    messaging = _Messaging();
    db = _Firestore();
    push = FirebasePushService(prefs: await SharedPreferences.getInstance(), firestore: db, messaging: messaging);
    await push.refresh('mei');
    await pumpEventQueue();
    expect(db.tokens('mei'), {push.deviceId: 'token-1'});
  });

  test('a tapped notification says its kind, once, whether the app was closed or behind', () async {
    const swap = RemoteMessage(messageId: 'm1', data: {'link': '/rosters', 'kind': 'swap'});
    messaging.initial = swap;
    final opened = <OpenedPush>[];
    final sub = push.openedLinks.listen(opened.add);
    // Not waited for: a generator waiting on a stream ends at its next event.
    addTearDown(() => unawaited(sub.cancel()));
    await pumpEventQueue();
    // The one that opened the app, handed over again.
    FirebaseMessagingPlatform.onMessageOpenedApp.add(swap);
    FirebaseMessagingPlatform.onMessageOpenedApp.add(const RemoteMessage(messageId: 'm2', data: {'link': '/calendar'}));
    await pumpEventQueue();
    expect(opened, [(link: '/rosters', kind: 'swap'), (link: '/calendar', kind: null)]);
  });

  /// Signs mei out with no connection: taking her token off waits for one,
  /// and FCM cannot be reached to delete it. Sign-out goes on without it.
  Future<void> signOutOffline() async {
    db.offline = true;
    messaging.offline = true;
    unawaited(push.unregister('mei'));
    await pumpEventQueue();
    db.offline = false;
    messaging.offline = false;
  }

  test('signed out with no connection, the next account on this device gets a new token', () async {
    await signOutOffline();
    expect(db.tokens('mei'), {push.deviceId: 'token-1'}, reason: 'still on her account');

    await push.refresh('jun');
    await pumpEventQueue();
    // Hers stops working, so the backend drops it the next time it sends.
    expect(messaging.live, 'token-2');
    expect(db.tokens('jun'), {push.deviceId: 'token-2'});
  });

  test('her sign-out going through later leaves the next account its token', () async {
    await signOutOffline();
    await push.refresh('jun');
    db.reconnect();
    await pumpEventQueue();
    expect(db.tokens('mei'), isEmpty);
    expect(messaging.live, 'token-2');
    expect(db.tokens('jun'), {push.deviceId: 'token-2'});
  });

  test('signed out with no connection and nobody signs in: the next launch deletes her token', () async {
    await signOutOffline();
    await push.signedOut();
    expect(messaging.live, 'token-2');
    await push.signedOut();
    expect(messaging.deleted, 1, reason: 'once is enough');
  });

  test('the same account signing in again keeps its token', () async {
    await push.refresh('mei');
    expect(messaging.live, 'token-1');
  });

  test('turned on with no connection, it answers at once; the token is saved once connected', () async {
    await push.unregister('mei');
    await push.refresh('jun');
    db.offline = true;
    expect(await push.enable(), PushPermission.granted);
    db.reconnect();
    await pumpEventQueue();
    expect(db.tokens('jun'), {push.deviceId: messaging.live});
  });

  group('registering in the background', () {
    late List<Duration> pauses;

    FirebasePushService iphone({void Function(Object, StackTrace)? onError}) {
      pauses = [];
      return FirebasePushService(
        prefs: push.prefs,
        firestore: db,
        messaging: messaging,
        waitForApns: true,
        onError: onError,
        pause: (d) async => pauses.add(d),
      );
    }

    test('waits for the APNs token before asking FCM for its own', () async {
      messaging.apnsAfter = 2;
      final phone = iphone();
      await phone.unregister('mei');
      db.statuses.clear();
      await phone.refresh('jun');
      expect(messaging.apnsAsked, 3);
      expect(pauses, hasLength(2));
      expect(pauses[1], greaterThan(pauses[0]), reason: 'a longer wait each time');
      await pumpEventQueue();
      expect(db.tokens('jun'), {phone.deviceId: messaging.live});
    });

    test('gives up on APNs after five tries, without throwing for it', () async {
      messaging.apnsAfter = null;
      final phone = iphone();
      await phone.refresh('jun');
      expect(messaging.apnsAsked, 5);
      expect(pauses, hasLength(4));
    });

    test('getToken failing still leaves the listener, and a token that comes later is saved', () async {
      final errors = <Object>[];
      final phone = iphone(onError: (e, _) => errors.add(e));
      await phone.unregister('mei');
      messaging.tokenError = Exception('apns-token-not-set');
      await expectLater(phone.refresh('jun'), throwsException);
      expect(messaging.refreshes.hasListener, isTrue);

      messaging.refreshes.add('token-late');
      await pumpEventQueue();
      expect(db.tokens('jun'), {phone.deviceId: 'token-late'});
      expect(errors, isEmpty);
    });

    test('a save that fails goes to onError, not nowhere', () async {
      final errors = <Object>[];
      final phone = iphone(onError: (e, _) => errors.add(e));
      await phone.unregister('mei');
      db.refuse = true;
      await phone.refresh('jun');
      await pumpEventQueue();
      expect(errors, isNotEmpty);
    });
  });

  group('trouble', () {
    test('only after three failures, and a token saved clears it', () async {
      await push.unregister('mei');
      messaging.tokenError = Exception('apns-token-not-set');
      for (var i = 0; i < 2; i++) {
        await expectLater(push.refresh('jun'), throwsException);
      }
      expect(await push.trouble(), isNull);
      await expectLater(push.refresh('jun'), throwsException);
      expect(await push.trouble(), PushTrouble.retry);

      messaging.tokenError = null;
      await push.refresh('jun');
      expect(await push.trouble(), isNull);
    });

    test('a failure of another kind is not offered a retry', () async {
      await push.unregister('mei');
      messaging.tokenError = Exception('boom');
      for (var i = 0; i < 3; i++) {
        await expectLater(push.refresh('jun'), throwsException);
      }
      expect(await push.trouble(), PushTrouble.other);
    });

    for (final message in ['请求超时。', 'TLS 错误导致安全连接失败。', '網路連線已中斷。', '似乎已断开与互联网的连接。', '請求逾時。']) {
      test('a network failure told in Chinese ($message) is still offered a retry', () async {
        await push.unregister('mei');
        messaging.tokenError = FirebaseException(plugin: 'firebase_messaging', code: 'unknown', message: message);
        for (var i = 0; i < 3; i++) {
          await expectLater(push.refresh('jun'), throwsException);
        }
        expect(await push.trouble(), PushTrouble.retry);
      });
    }

    test('not while notifications are off on the phone', () async {
      await push.unregister('mei');
      messaging.tokenError = Exception('boom');
      for (var i = 0; i < 3; i++) {
        await expectLater(push.refresh('jun'), throwsException);
      }
      messaging.status = AuthorizationStatus.denied;
      expect(await push.trouble(), isNull);
    });
  });

  group('pushStatus', () {
    setUp(() => db.statuses.clear());

    test('written once for a token saved, and not again on the next launch', () async {
      await push.refresh('mei');
      await push.refresh('mei');
      await pumpEventQueue();
      // setUp's own refresh wrote it before the clear; nothing more now.
      await pumpEventQueue();
      expect(db.statuses, isEmpty);
    });

    test('says allowed with a token saved', () async {
      await push.unregister('mei');
      await push.refresh('jun');
      await pumpEventQueue();
      expect(db.statuses.last, {'permission': 'granted', 'platform': 'android', 'tokenSaved': true});
    });

    test('says allowed with no token, and the kind of failure', () async {
      await push.unregister('mei');
      messaging.tokenError = Exception('apns-token-not-set: secret text');
      await expectLater(push.refresh('jun'), throwsException);
      await pumpEventQueue();
      expect(db.statuses.last, {
        'permission': 'granted',
        'platform': 'android',
        'tokenSaved': false,
        'failure': 'apns-not-set',
      });
    });

    test('a token saved after a failure deletes the failure that was recorded', () async {
      await push.unregister('mei');
      messaging.tokenError = Exception('network error');
      await expectLater(push.refresh('jun'), throwsException);
      await pumpEventQueue();
      expect(db.lastRaw['failure'], 'network');
      messaging.tokenError = null;
      await push.refresh('jun');
      await pumpEventQueue();
      expect(db.lastRaw['failure'], isA<FieldValue>());
      expect(db.statuses.last['tokenSaved'], true);
    });

    test('a network failure and any other are told apart', () async {
      await push.unregister('mei');
      messaging.tokenError = Exception('network error');
      await expectLater(push.refresh('jun'), throwsException);
      await pumpEventQueue();
      expect(db.statuses.last['failure'], 'network');
      messaging.tokenError = Exception('SERVICE_NOT_AVAILABLE');
      await expectLater(push.refresh('jun'), throwsException);
      await pumpEventQueue();
      expect(db.statuses.last['failure'], 'network');
      messaging.tokenError = Exception('boom');
      await expectLater(push.refresh('jun'), throwsException);
      await pumpEventQueue();
      expect(db.statuses.last['failure'], 'other');
    });

    test('not asked and turned off are told apart, and a change is written', () async {
      await push.unregister('mei');
      messaging.status = AuthorizationStatus.notDetermined;
      await push.refresh('jun');
      await pumpEventQueue();
      expect(db.statuses.last, {'permission': 'notAsked', 'platform': 'android', 'tokenSaved': false});
      messaging.status = AuthorizationStatus.denied;
      await push.refresh('jun');
      await pumpEventQueue();
      expect(db.statuses.last['permission'], 'denied');
      messaging.status = AuthorizationStatus.provisional;
      await push.refresh('jun');
      await pumpEventQueue();
      expect(db.statuses.last['permission'], 'provisional');
      await pumpEventQueue();
      expect(db.statuses, hasLength(3));
    });

    test("turned off in the phone's settings: says which device, until it is on again", () async {
      messaging.status = AuthorizationStatus.denied;
      await push.refresh('mei');
      await push.refresh('mei');
      await pumpEventQueue();
      expect(db.tokens('mei').keys, [push.deviceId], reason: 'its token is kept');
      expect(db.statuses, [
        {'permission': 'denied', 'platform': 'android', 'tokenSaved': false, 'device': push.deviceId},
      ]);
      messaging.status = AuthorizationStatus.authorized;
      await push.refresh('mei');
      await pumpEventQueue();
      expect(db.statuses.last, {'permission': 'granted', 'platform': 'android', 'tokenSaved': true});
      // Merged into what is there: left behind, an older app's `denied` on
      // another device would read as this one's.
      expect(db.lastRaw['device'], isA<FieldValue>());
    });

    test('an app from before it said which device: says so once updated, though nothing else changed', () async {
      messaging.status = AuthorizationStatus.denied;
      SharedPreferences.setMockInitialValues({
        'push_device_id': push.deviceId,
        'push_owner': 'mei',
        'push_status_sent': 'mei|denied|android|false|',
      });
      final updated = FirebasePushService(
        prefs: await SharedPreferences.getInstance(),
        firestore: db,
        messaging: messaging,
      );
      await updated.refresh('mei');
      await pumpEventQueue();
      expect(db.statuses.single['device'], push.deviceId);
    });

    test('signed out where it was off, and another signed in: of the first, no token of this device is left', () async {
      messaging.status = AuthorizationStatus.denied;
      await push.refresh('mei');
      await push.unregister('mei');
      await push.refresh('jun');
      await pumpEventQueue();
      expect(db.tokens('mei'), isEmpty);
      expect(db.tokens('jun'), isEmpty);
      expect(db.statuses, hasLength(2), reason: 'one each');
    });

    test('turning it on writes what the person chose', () async {
      await push.unregister('mei');
      await push.refresh('jun');
      messaging.status = AuthorizationStatus.denied;
      await push.enable();
      await pumpEventQueue();
      expect(db.statuses.last['permission'], 'denied');
    });
  });

  test('signed out normally, nothing is deleted again', () async {
    await push.unregister('mei');
    expect(db.tokens('mei'), isEmpty);
    await push.signedOut();
    await push.refresh('jun');
    expect(messaging.live, 'token-2', reason: 'signing out deleted token-1');
    expect(messaging.deleted, 1);
  });
}

/// FCM: a token until it is deleted, then a new one.
class _Messaging extends Fake implements FirebaseMessaging {
  /// The notification the app was opened with.
  RemoteMessage? initial;

  @override
  Future<RemoteMessage?> getInitialMessage() async => initial;

  var _tokenNumber = 1;
  var deleted = 0;
  var offline = false;

  /// Throws on getToken while set, as FCM does with no APNs token yet.
  Object? tokenError;

  /// How many times getAPNSToken is asked before it has one; null: never.
  int? apnsAfter = 0;
  var apnsAsked = 0;
  var status = AuthorizationStatus.authorized;
  final refreshes = StreamController<String>.broadcast();

  @override
  Future<String?> getAPNSToken() async => apnsAsked++ >= (apnsAfter ?? 1 << 30) ? 'apns' : null;

  String get live => 'token-$_tokenNumber';

  @override
  Future<NotificationSettings> getNotificationSettings() async => NotificationSettings(
    alert: AppleNotificationSetting.enabled,
    announcement: AppleNotificationSetting.disabled,
    authorizationStatus: status,
    badge: AppleNotificationSetting.enabled,
    carPlay: AppleNotificationSetting.disabled,
    lockScreen: AppleNotificationSetting.enabled,
    notificationCenter: AppleNotificationSetting.enabled,
    showPreviews: AppleShowPreviewSetting.always,
    timeSensitive: AppleNotificationSetting.disabled,
    criticalAlert: AppleNotificationSetting.disabled,
    sound: AppleNotificationSetting.enabled,
    providesAppNotificationSettings: AppleNotificationSetting.disabled,
  );

  @override
  Future<NotificationSettings> requestPermission({
    bool alert = true,
    bool announcement = false,
    bool badge = true,
    bool carPlay = false,
    bool criticalAlert = false,
    bool provisional = false,
    bool sound = true,
    bool providesAppNotificationSettings = false,
  }) => getNotificationSettings();

  @override
  Future<String?> getToken({String? vapidKey, String? serviceWorkerScriptPath}) async {
    if (tokenError != null) throw tokenError!;
    return live;
  }

  @override
  Future<void> deleteToken() async {
    if (offline) throw Exception('unavailable');
    deleted++;
    _tokenNumber++;
  }

  @override
  Stream<String> get onTokenRefresh => refreshes.stream;
}

/// users/{uid}.fcm on the server. With no connection, a write waits for
/// one, as Firestore's do, until [reconnect].
class _Firestore extends Fake implements FirebaseFirestore {
  final _fcm = <String, Map<String, String>>{};

  /// What users/{uid}.pushStatus was set to, each time, without the time.
  final statuses = <Map<String, Object?>>[];
  Map<String, dynamic> lastRaw = {};
  var offline = false;

  /// Rules refusing every write.
  var refuse = false;
  var _connection = Completer<void>();

  Map<String, String> tokens(String uid) => _fcm[uid] ?? {};

  void reconnect() {
    _connection.complete();
    _connection = Completer();
  }

  Future<void> _sent() async {
    if (offline) await _connection.future;
  }

  @override
  DocumentReference<Map<String, dynamic>> doc(String path) => _User(this, path.split('/').last);
}

// ignore: subtype_of_sealed_class
class _User extends Fake implements DocumentReference<Map<String, dynamic>> {
  _User(this.db, this.uid);

  final _Firestore db;
  final String uid;

  @override
  Future<void> set(Map<String, dynamic> data, [SetOptions? options]) async {
    await db._sent();
    if (db.refuse) throw FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied');
    final status = data['pushStatus'] as Map<String, dynamic>?;
    if (status != null) {
      db.lastRaw = status;
      db.statuses.add({...status}..removeWhere((k, v) => k == 'updatedAt' || v is FieldValue));
    }
    final fcm = data['fcm'] as Map?;
    if (fcm != null) db._fcm.putIfAbsent(uid, () => {}).addAll(fcm.cast<String, String>());
  }

  @override
  Future<void> update(Map<Object, Object?> data) async {
    await db._sent();
    for (final key in data.keys) {
      db._fcm[uid]?.remove((key as String).substring('fcm.'.length));
    }
  }
}
