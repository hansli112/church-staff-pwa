import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../state/push.dart';
import 'push_clicks.dart';

/// FCM on this device. Each device keeps its own token at
/// users/{uid}.fcm.{deviceId}, readable only by the owner and the backend
/// (firestore.rules). iOS goes through APNs; the web needs a VAPID key and
/// web/firebase-messaging-sw.js.
class FirebasePushService implements PushService {
  FirebasePushService({
    required this.prefs,
    FirebaseFirestore? firestore,
    FirebaseMessaging? messaging,
    this.onError,
    this.waitForApns,
    Future<void> Function(Duration)? pause,
  }) : _db = firestore ?? FirebaseFirestore.instance,
       _messaging = messaging ?? FirebaseMessaging.instance,
       _pause = pause ?? Future<void>.delayed;

  final SharedPreferences prefs;

  /// Where a failure nobody is waiting for goes (a save, a refresh in the
  /// background): the app's error reporting.
  final void Function(Object error, StackTrace stack)? onError;

  /// Whether to wait for the APNs token before asking for the FCM one;
  /// by default, on an iPhone.
  final bool? waitForApns;
  final Future<void> Function(Duration) _pause;
  final FirebaseFirestore _db;
  final FirebaseMessaging _messaging;
  StreamSubscription<String>? _refresh;

  static const _vapidKey = String.fromEnvironment('FCM_VAPID_KEY');

  /// A stable random ID for this install, so a refreshed token replaces the
  /// old one instead of piling up.
  String get deviceId {
    const key = 'push_device_id';
    final existing = prefs.getString(key);
    if (existing != null) return existing;
    final rng = Random.secure();
    final id = List.generate(16, (_) => rng.nextInt(16).toRadixString(16)).join();
    prefs.setString(key, id);
    return id;
  }

  /// The permission as users/{uid}.pushStatus records it.
  static String _statusName(AuthorizationStatus s) => switch (s) {
    AuthorizationStatus.authorized => 'granted',
    AuthorizationStatus.provisional => 'provisional',
    AuthorizationStatus.denied || AuthorizationStatus.deniedPermanently => 'denied',
    AuthorizationStatus.notDetermined => 'notAsked',
  };

  static PushPermission _map(AuthorizationStatus s) => switch (s) {
    AuthorizationStatus.authorized || AuthorizationStatus.provisional => PushPermission.granted,
    AuthorizationStatus.denied || AuthorizationStatus.deniedPermanently => PushPermission.denied,
    AuthorizationStatus.notDetermined => PushPermission.notAsked,
  };

  String? _uid;

  @override
  Future<PushPermission> permission() async {
    if (kIsWeb && _vapidKey.isEmpty) return PushPermission.unsupported;
    try {
      return _map((await _messaging.getNotificationSettings()).authorizationStatus);
    } catch (_) {
      return PushPermission.unsupported;
    }
  }

  @override
  Future<PushPermission> enable() async {
    if (kIsWeb && _vapidKey.isEmpty) return PushPermission.unsupported;
    final settings = await _messaging.requestPermission();
    final status = _map(settings.authorizationStatus);
    final uid = _uid;
    if (uid != null && status != PushPermission.granted) _report(uid, _statusName(settings.authorizationStatus));
    if (status == PushPermission.granted && uid != null) {
      // A failure that comes quickly (no APNs token yet) reaches the caller;
      // one still under way after [_answerWithin] goes on by itself, and the
      // next launch tries again should it fail.
      final registering = _register(uid);
      try {
        await registering.timeout(_answerWithin);
      } on TimeoutException {
        _background(registering);
      }
    }
    return status;
  }

  /// How long turning notifications on waits for this device to register
  /// before it answers anyway.
  static const _answerWithin = Duration(seconds: 10);

  /// MainActivity.kt and AppDelegate.swift.
  static const _settings = MethodChannel('martha/settings');

  @override
  bool get canOpenSettings => !kIsWeb;

  @override
  Future<void> openSettings() => _settings.invokeMethod('notifications');

  @override
  Future<void> refresh(String uid) async {
    _uid = uid;
    final permission = await this.permission();
    if (permission != PushPermission.granted) {
      if (permission != PushPermission.unsupported) await _reportNow(uid);
      return;
    }
    await _register(uid);
  }

  /// The permission as it is now, for [_report]; null where there is none.
  Future<String?> _permissionName() async {
    if (kIsWeb && _vapidKey.isEmpty) return null;
    try {
      return _statusName((await _messaging.getNotificationSettings()).authorizationStatus);
    } catch (_) {
      return null;
    }
  }

  Future<void> _reportNow(String uid, {bool tokenSaved = false, String? failure}) async {
    final permission = await _permissionName();
    if (permission != null) _report(uid, permission, tokenSaved: tokenSaved, failure: failure);
  }

  /// Writes users/{uid}.pushStatus (who has notifications on, and who chose
  /// them off, are told apart by it), only when it differs from what this
  /// device wrote last: no write on every launch. [failure] is a kind of
  /// failure, never a message.
  ///
  /// Turned off in the phone's settings, `tokenSaved` says whether this
  /// device's token is still in users/{uid}.fcm: the backend then knows whose
  /// it is (functions/src/notificationsOff.ts).
  void _report(String uid, String permission, {bool tokenSaved = false, String? failure}) {
    if (permission == 'denied') tokenSaved = prefs.getString(_ownerKey) == uid;
    final platform = kIsWeb ? 'web' : defaultTargetPlatform.name;
    final signature = '$uid|$permission|$platform|$tokenSaved|${failure ?? ''}';
    const key = _statusKey;
    if (prefs.getString(key) == signature) return;
    prefs.setString(key, signature);
    _background(
      _db.doc('users/$uid').set({
        'pushStatus': {
          'permission': permission,
          'platform': platform,
          'tokenSaved': tokenSaved,
          // Merged into what is there: no failure must say so, or the last one stays.
          'failure': failure ?? FieldValue.delete(),
          'updatedAt': FieldValue.serverTimestamp(),
        },
      }, SetOptions(merge: true)),
      onFail: () => prefs.remove(key),
    );
  }

  /// What [_report] wrote last.
  static const _statusKey = 'push_status_sent';

  /// Registering failed this many times (launches and returns to the app
  /// count alike) before the settings page says so.
  static const troubleAfter = 3;
  static const _failuresKey = 'push_register_failures';
  static const _failureKindKey = 'push_register_failure';

  void _countFailure(String? failure) {
    if (failure == null) {
      prefs.remove(_failuresKey);
      prefs.remove(_failureKindKey);
      return;
    }
    prefs.setInt(_failuresKey, (prefs.getInt(_failuresKey) ?? 0) + 1);
    prefs.setString(_failureKindKey, failure);
  }

  @override
  Future<PushTrouble?> trouble() async {
    if ((prefs.getInt(_failuresKey) ?? 0) < troubleAfter) return null;
    if (await permission() != PushPermission.granted) return null;
    return prefs.getString(_failureKindKey) == 'other' ? PushTrouble.other : PushTrouble.retry;
  }

  /// A kind of failure to register, for [_report].
  static String _failureKind(Object e) {
    final text = '${e is FirebaseException ? e.code : ''} $e'.toLowerCase();
    if (text.contains('apns-token-not-set')) return 'apns-not-set';
    if (_networkWords.any(text.contains)) return 'network';
    return 'other';
  }

  /// The plugin hands Dart only the NSError's localized text (its domain and
  /// code are dropped on the way), so on a phone set to Chinese the words
  /// are Chinese. Simplified and Traditional both.
  static const _networkWords = [
    'network',
    'unavailable',
    'service_not_available',
    'timeout',
    'timed out',
    'tls',
    'ssl',
    'internet',
    'offline',
    'connection',
    '超时',
    '超時',
    '逾时',
    '逾時',
    '网络',
    '網路',
    '连接',
    '連線',
    '連接',
    '互联网',
    '網際網路',
    '安全连接',
    '安全連線',
  ];

  /// A write nobody waits for: a failure goes to [onError], not nowhere.
  void _background(Future<void> work, {void Function()? onFail}) {
    work.catchError((Object e, StackTrace stack) {
      onFail?.call();
      onError?.call(e, stack);
    });
  }

  Future<void>? _registering;
  String? _registeringFor;

  /// One at a time: coming back from the permission prompt resumes the app,
  /// which registers too, and two would leave a token listener behind. One
  /// for another account waits for the one under way, which then stops
  /// ([_registerNow]).
  Future<void> _register(String uid) {
    if (_registering case final under? when _registeringFor == uid) return under;
    final before = _registering;
    _registeringFor = uid;
    final next = _registerAfter(before, uid);
    _registering = next;
    next.whenComplete(() {
      if (identical(_registering, next)) _registering = _registeringFor = null;
    }).ignore();
    return next;
  }

  Future<void> _registerAfter(Future<void>? before, String uid) async {
    await before?.catchError((Object _) {});
    await _registerNow(uid);
  }

  /// Whose account this device's token was last saved on, until signing
  /// out takes it off.
  static const _ownerKey = 'push_owner';

  /// Counts sign-ins here, so a sign-out still waiting for a connection
  /// leaves alone the token of whoever signed in since.
  var _signIns = 0;

  Future<void> _registerNow(String uid) async {
    _signIns++;
    // No listener of another account's left to save the new token to it:
    // a token deleted below comes back through onTokenRefresh.
    await _refresh?.cancel();
    _refresh = null;
    // Signed out with no connection, the token stayed on that account. A
    // new one makes the old one stop working, and the backend drops it.
    final owner = prefs.getString(_ownerKey);
    if (owner != null && owner != uid) await _deleteToken();
    String? token;
    Object? failed;
    StackTrace? failedAt;
    try {
      await _apnsToken();
      token = await _messaging.getToken(vapidKey: kIsWeb ? _vapidKey : null);
    } catch (e, stack) {
      failed = e;
      failedAt = stack;
    }
    // Signed out, or into another account, while the token came: it is not
    // this account's to save any more (its rules refuse it).
    if (_uid != uid) return;
    if (token != null) {
      await prefs.setString(_ownerKey, uid);
      // Kept in Firestore's cache at once and sent once connected: not
      // waited for, or a phone with no connection never answers.
      _background(_save(uid, token));
    }
    if (_uid != uid) return;
    // Also after a failure: the token that comes later is saved then.
    _refresh = _messaging.onTokenRefresh.listen((t) {
      prefs.setString(_ownerKey, uid);
      _background(_save(uid, t));
      _countFailure(null);
      _reportNow(uid, tokenSaved: true).ignore();
    });
    final failure = failed == null ? null : _failureKind(failed);
    if (failure != null || token != null) _countFailure(failure);
    await _reportNow(uid, tokenSaved: token != null, failure: failure);
    if (failed != null) Error.throwWithStackTrace(failed, failedAt!);
  }

  /// On an iPhone FCM has no token to give before APNs has one, and APNs
  /// may come a moment after launch: waits for it a few times, then goes
  /// on (the FCM call then fails and is recorded).
  Future<void> _apnsToken() async {
    if (kIsWeb || !(waitForApns ?? defaultTargetPlatform == TargetPlatform.iOS)) return;
    var wait = const Duration(milliseconds: 500);
    for (var attempt = 0; attempt < 5; attempt++) {
      if (await _messaging.getAPNSToken() != null) return;
      if (attempt == 4) return;
      await _pause(wait);
      wait *= 2;
    }
  }

  Future<void> _deleteToken() async {
    await _messaging.deleteToken();
    await prefs.remove(_ownerKey);
  }

  Future<void> _save(String uid, String token) => _db.doc('users/$uid').set({
    'fcm': {deviceId: token},
    'updatedAt': FieldValue.serverTimestamp(),
  }, SetOptions(merge: true));

  @override
  Stream<OpenedPush> get openedLinks async* {
    // The plugin may hand the message that launched the app over again.
    final seen = <String>{};
    OpenedPush? opened(RemoteMessage? m) {
      final link = m?.data['link'];
      final kind = m?.data['kind'];
      final id = m?.messageId;
      if (link is! String || (id != null && !seen.add(id))) return null;
      return (link: link, kind: kind is String ? kind : null);
    }

    final initial = await _messaging.getInitialMessage();
    final first = opened(initial);
    if (first != null) yield first;
    if (kIsWeb) {
      yield* webNotificationClicks();
      return;
    }
    await for (final m in FirebaseMessaging.onMessageOpenedApp) {
      final tap = opened(m);
      if (tap != null) yield tap;
    }
  }

  @override
  Stream<PushNotice> get foreground => FirebaseMessaging.onMessage.map((m) {
    final link = m.data['link'];
    final kind = m.data['kind'];
    return PushNotice(
      title: m.notification?.title ?? '',
      body: m.notification?.body ?? '',
      link: link is String ? link : null,
      kind: kind is String ? kind : null,
    );
  });

  @override
  Future<void> setBadge(int count) async {
    if (kIsWeb) return setWebAppBadge(count);
    try {
      await _settings.invokeMethod('badge', count);
    } catch (_) {
      // An older build without it: the next push sets the number.
    }
  }

  @override
  Future<void> unregister(String uid) async {
    await _refresh?.cancel();
    _refresh = null;
    _uid = null;
    final signIns = _signIns;
    try {
      // The status may be this device's, off with its token kept: it would
      // be read as another device's once this token is gone.
      final wroteOff = prefs.getString(_statusKey)?.startsWith('$uid|denied|') ?? false;
      await _db.doc('users/$uid').update({
        'fcm.$deviceId': FieldValue.delete(),
        if (wroteOff) 'pushStatus.tokenSaved': false,
      });
      if (signIns == _signIns) await _deleteToken();
    } catch (_) {
      // Signing out must not fail because of push.
    }
  }

  @override
  Future<void> signedOut() async {
    if (prefs.getString(_ownerKey) == null) return;
    try {
      await _deleteToken();
    } catch (_) {
      // Still no connection: the next launch tries again.
    }
  }
}
