import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart' as fa;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/languages.dart';
import '../../core/where_it_opens.dart';
import '../../domain/day.dart';
import '../../domain/event_writes.dart';
import '../../domain/family.dart';
import '../../domain/holidays.dart';
import '../../domain/roster_import.dart' show normalizeImportRows, withUndecided;
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../domain/offering.dart';
import '../../domain/roster_news.dart';
import '../../domain/share_changes.dart';
import '../../domain/staff_order.dart';
import '../../domain/swap.dart';
import '../../env.dart';
import '../admin_codec.dart';
import '../backend.dart';
import '../call_wait.dart';
import '../cache/kept_logo_url.dart';
import '../connectivity.dart';
import 'codec.dart';
import 'permission_denied_report.dart';
import '../native_or_browser.dart';
import '../retry_refused.dart';

bool _refused(Object e) => e is FirebaseException && e.code == 'permission-denied';

/// Firestore instances whose listeners skip what the local cache answers
/// first ([FirebaseBackend.serverReads]).
final _serverReads = Expando<bool>();

/// Firestore listeners that survive being refused right after sign-in (see
/// [retryRefused]).
extension on DocumentReference<Json> {
  Stream<DocumentSnapshot<Json>> live() => _serverReads[firestore] == true
      ? retryRefused(() => snapshots(includeMetadataChanges: true), isRefused: _refused).where(_fromServer)
      : retryRefused(snapshots, isRefused: _refused);
}

extension on Query<Json> {
  Stream<QuerySnapshot<Json>> live() => _serverReads[firestore] == true
      ? retryRefused(() => snapshots(includeMetadataChanges: true), isRefused: _refused).where(_fromServer)
      : retryRefused(snapshots, isRefused: _refused);
}

bool _fromServer(Object snapshot) => switch (snapshot) {
  DocumentSnapshot(:final metadata) || QuerySnapshot(:final metadata) => !metadata.isFromCache,
  _ => true,
};

/// All Cloud Functions run in the same region as Firestore.
const functionsRegion = 'asia-east1';

class FirebaseBackend implements Backend {
  /// With [serverReads], every listener's first value is the server's
  /// answer, never the local cache's (which may be stale or another
  /// user's). For the contract tests; the app shows the cache at once.
  FirebaseBackend({
    fa.FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
    FirebaseStorage? storage,
    bool serverReads = false,
    this.authEmulator = false,
    DateTime Function()? clock,
  }) : clock = clock ?? DateTime.now,
       _auth = auth ?? fa.FirebaseAuth.instance,
       _db = firestore ?? FirebaseFirestore.instance,
       _functions = functions ?? FirebaseFunctions.instanceFor(region: functionsRegion),
       _storage = storage ?? _bounded(FirebaseStorage.instance) {
    if (serverReads) _serverReads[_db] = true;
  }

  final fa.FirebaseAuth _auth;
  final FirebaseFirestore _db;

  /// Whether Auth is the emulator's: the second FirebaseApp a phone signs
  /// in on to take an account over (adoptLink) must use it too.
  final bool authEmulator;
  final FirebaseFunctions _functions;
  final FirebaseStorage _storage;

  /// [storage], giving up on a dead connection in about a minute instead of
  /// Storage's own ten (uploads) or two (the rest), so a 附件, the logo or a
  /// move's file fails as offline (retry-limit-exceeded) rather than
  /// spinning, and a pending delete does not hold up an update for long.
  static FirebaseStorage _bounded(FirebaseStorage storage) => storage
    ..setMaxUploadRetryTime(const Duration(seconds: 60))
    ..setMaxOperationRetryTime(const Duration(seconds: 30));

  @override
  final TransportConnectivity connectivity = TransportConnectivity(browserHints: true);

  @override
  final DateTime Function() clock;

  @override
  late final AuthGateway auth = FirebaseAuthGateway(
    _auth,
    adopt: (data) => _calls.call('adoptLink', data),
    signInAside: (credential) => _idTokenAside(_auth.app, credential, emulator: authEmulator),
  );

  @override
  late final ProfileRepository profiles = _Profiles(_db, _auth, connectivity);

  @override
  late final MembershipRepository memberships = _Memberships(_db);

  late final _calls = _Callables(_functions, _auth, connectivity);

  @override
  late final CloudApi cloud = FirebaseCloudApi._(_calls, _storage, _auth);

  @override
  late final PlatformData platform = _Platform(_db);

  final _churches = <String, ChurchData>{};

  @override
  void warmUp(WarmUp what) => _calls.warm(switch (what) {
    WarmUp.calendarWrite => const ['calendarWrite'],
    WarmUp.calendarSettings => const ['calendarAuthUrl', 'calendarList', 'calendarSelect'],
    WarmUp.serviceEdit => const ['editService', 'editSmallGroup', 'setServicePastor'],
    // Its 同工 are on its page too.
    WarmUp.smallGroupEdit => const ['editSmallGroup', 'setGroupMember'],
    WarmUp.dutyList => const ['setDuty'],
    WarmUp.planWeeks => const ['notifyPlanned'],
    WarmUp.notificationsOff => const ['notificationsOff'],
    WarmUp.ledDuties => const ['editLedDuties'],
    WarmUp.swapAsk => const ['askCover', 'askSwap', 'coverCandidates', 'swapCandidates'],
    WarmUp.swapAnswer => const ['answerSwap'],
    WarmUp.groupStaff => const ['setGroupMember', 'addByName'],
    WarmUp.joinAnswer => const ['answerJoinRequest'],
    WarmUp.mergePending => const ['mergePending'],
    WarmUp.attendanceRemind => const ['remindAttendance'],
    WarmUp.offeringRemind => const ['remindOffering'],
    WarmUp.attendanceTogether => const ['fillAttendanceTogether'],
    WarmUp.joinChurch => const ['previewInvite', 'redeemInvite'],
    WarmUp.askToJoin => const ['requestToJoin'],
    WarmUp.createChurch => const ['createChurch'],
    WarmUp.heardFrom => const ['setHeardFrom'],
    WarmUp.photoImport => const ['recognizeRoster'],
    WarmUp.timeZone => const ['setChurchTimeZone'],
    // The church list is read as the page opens; these are a tap away.
    WarmUp.backOffice => const ['adminStats', 'adminFunding', 'adminChurchMembers'],
  });

  @override
  ChurchData church(String churchId) => _churches.putIfAbsent(
    churchId,
    () => FirestoreChurchData._(_db, _storage, _calls, clock, churchId),
  );
}

// ---------------------------------------------------------------- auth

class FirebaseAuthGateway implements AuthGateway {
  FirebaseAuthGateway(
    this._auth, {
    this._adopt,
    this._signInAside,
  });

  final fa.FirebaseAuth _auth;

  /// Has the backend link the Google or Apple account the token in `data`
  /// shows to this one, deleting the empty account it signs in to
  /// (adoptLink).
  final Future<Object?> Function(Map<String, Object?> data)? _adopt;

  /// Signs in with a credential elsewhere than [_auth], leaving this
  /// account signed in, and gives the Firebase ID token of the account it
  /// signs in to ([_idTokenAside]).
  final Future<String?> Function(fa.AuthCredential credential)? _signInAside;

  /// A sign-in method waiting to be linked once the user signs in the way
  /// their account already uses (account-exists-with-different-credential).
  fa.AuthCredential? _pending;

  final _reloaded = StreamController<AuthUser?>.broadcast();

  static const _methods = {
    'password': SignInMethod.password,
    'google.com': SignInMethod.google,
    'apple.com': SignInMethod.apple,
  };

  static AuthUser? _map(fa.User? u) {
    if (u == null) return null;
    final email = u.email ?? '';
    final signIns = [
      for (final p in u.providerData)
        if (_methods[p.providerId] case final method?) SignIn(method, p.email ?? ''),
    ];
    bool same(String a) => a.trim().toLowerCase() == email.trim().toLowerCase();
    return AuthUser(
      uid: u.uid,
      email: email,
      emailVerified: u.emailVerified,
      displayName: u.displayName,
      usesPassword:
          signIns.any((s) => s.method == SignInMethod.password) && !signIns.any((s) => s.vouches && same(s.email)),
      signIns: signIns,
    );
  }

  @override
  AuthUser? get currentUser => _map(_auth.currentUser);

  @override
  Stream<AuthUser?> authState() {
    final controller = StreamController<AuthUser?>();
    final subs = <StreamSubscription<Object?>>[];
    controller.onListen = () {
      subs
        ..add(
          _auth.userChanges().map(_map).listen(controller.add, onError: controller.addError),
        )
        ..add(_reloaded.stream.listen(controller.add));
    };
    controller.onCancel = () async {
      for (final s in subs) {
        await s.cancel();
      }
    };
    return controller.stream;
  }

  Future<void> _run(Future<fa.UserCredential> Function() signIn) async {
    try {
      final result = await signIn();
      final pending = _pending;
      if (pending != null && result.user != null) {
        _pending = null;
        try {
          await result.user!.linkWithCredential(pending);
        } on fa.FirebaseAuthException catch (e) {
          debugPrint('Linking pending credential failed: ${e.code}');
        }
      }
    } on fa.FirebaseAuthException catch (e) {
      throw _translate(e);
    }
  }

  AuthException _translate(fa.FirebaseAuthException e) {
    switch (e.code) {
      case 'account-exists-with-different-credential':
        _pending = e.credential;
        return AuthException(AuthErrorCode.needsLink, e.email);
      case 'popup-closed-by-user':
      case 'cancelled-popup-request':
      case 'web-context-canceled':
      case 'canceled':
        return const AuthException(AuthErrorCode.cancelled);
      case 'wrong-password':
      case 'user-not-found':
      case 'invalid-credential':
      case 'invalid-login-credentials':
        return const AuthException(AuthErrorCode.invalidCredential);
      case 'email-already-in-use':
        return AuthException(AuthErrorCode.emailInUse, e.email);
      case 'weak-password':
        return const AuthException(AuthErrorCode.weakPassword);
      case 'invalid-email':
        return const AuthException(AuthErrorCode.invalidEmail);
      case 'too-many-requests':
        return const AuthException(AuthErrorCode.tooManyRequests);
      case 'network-request-failed':
        return const AuthException(AuthErrorCode.network);
      default:
        debugPrint('Unhandled auth error: ${e.code}');
        return const AuthException(AuthErrorCode.unknown);
    }
  }

  @override
  Future<void> signInWithGoogle() =>
      _run(() => _google(_auth.signInWithCredential, _auth.signInWithProvider, _auth.signInWithPopup));

  /// Google's account picker, then [withCredential] with what it gives: the
  /// system picker on a phone, when the OAuth web client ID is configured
  /// for this build. Otherwise [withProvider], the browser flow, which needs
  /// no native setup; [withPopup] on the web.
  Future<fa.UserCredential> _google(
    Future<fa.UserCredential> Function(fa.AuthCredential) withCredential,
    Future<fa.UserCredential> Function(fa.AuthProvider) withProvider,
    Future<fa.UserCredential> Function(fa.AuthProvider) withPopup,
  ) async {
    final provider = fa.GoogleAuthProvider()..setCustomParameters({'prompt': 'select_account'});
    if (kIsWeb) return withPopup(provider);
    Future<fa.UserCredential> browser() => withProvider(provider);
    if (_googleServerClientId.isEmpty) return browser();
    final google = GoogleSignIn.instance;
    try {
      if (!_googleReady) {
        // iOS also needs its own client ID; Android finds its client from
        // the package name and signing certificate.
        final ios = defaultTargetPlatform == TargetPlatform.iOS;
        await google.initialize(
          clientId: ios && _googleIosClientId.isNotEmpty ? _googleIosClientId : null,
          serverClientId: _googleServerClientId,
        );
        _googleReady = true;
      }
      return await nativeOrBrowser(
        native: () async {
          final account = await google.authenticate();
          final idToken = account.authentication.idToken;
          return withCredential(fa.GoogleAuthProvider.credential(idToken: idToken));
        },
        browser: browser,
        useBrowser: nativeGoogleUnavailable,
        // A signing certificate missing from the Firebase Android app looks
        // the same as a phone without a Google account, so every fallback
        // is reported.
        onFallback: (e, stack) => FirebaseCrashlytics.instance.recordError(
          e,
          stack,
          reason: 'native Google sign-in unavailable; signed in with the browser',
        ),
      );
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) throw const AuthException(AuthErrorCode.cancelled);
      rethrow;
    }
  }

  @override
  Future<void> linkGoogle() async {
    final user = _auth.currentUser;
    if (user == null) return;
    // Google's own picker gives its ID token here; Firebase's error does
    // not on a phone.
    String? picked;
    await _link(
      'google.com',
      () => _google(
        (credential) {
          if (credential is fa.OAuthCredential) picked = credential.idToken;
          return user.linkWithCredential(credential);
        },
        user.linkWithProvider,
        user.linkWithPopup,
      ),
      held: () => picked,
    );
  }

  @override
  Future<void> linkApple() async {
    final user = _auth.currentUser;
    if (user == null) return;
    await _link('apple.com', () => _appleSheet(user.linkWithProvider, user.linkWithPopup));
  }

  /// Links what [link] signs in with, a [provider] account, to the
  /// signed-in account.
  ///
  /// When that account is already an account of its own, the backend takes
  /// it over if it is empty, given proof the person holds it: the
  /// provider's ID token from Firebase's error on the web
  /// (firebase_auth_web's getFirebaseAuthException copies it from the JS
  /// SDK's credentialFromError), else [held] (Google's own picker). On a
  /// phone Firebase's error carries only a handle to the credential, kept
  /// natively (Apple, and Google through the browser): signed in with that
  /// on a second FirebaseApp ([_signInAside]), the other account's Firebase
  /// ID token is the proof.
  Future<void> _link(String provider, Future<fa.UserCredential> Function() link, {String? Function()? held}) async {
    try {
      await link();
    } on fa.FirebaseAuthException catch (e) {
      if (e.code == 'credential-already-in-use') {
        final credential = e.credential;
        final idToken = (credential is fa.OAuthCredential ? credential.idToken : null) ?? held?.call();
        final adopt = _adopt;
        if (adopt == null) throw const AuthException(AuthErrorCode.credentialInUse);
        try {
          if (idToken != null) {
            await adopt({'provider': provider, 'idToken': idToken});
          } else {
            final aside = _signInAside;
            // The native handle: firebase_auth's credentialsMap (iOS) or
            // authCredentials (Android), shared by every FirebaseApp.
            if (kIsWeb || aside == null || credential == null || credential.token == null) {
              throw const AuthException(AuthErrorCode.credentialInUse);
            }
            final String? firebaseIdToken;
            try {
              firebaseIdToken = await aside(credential);
            } on fa.FirebaseAuthException catch (a) {
              if (a.code == 'network-request-failed') throw _translate(a);
              throw const AuthException(AuthErrorCode.credentialInUse);
            } on FirebaseException {
              // The second app would not start, say.
              throw const AuthException(AuthErrorCode.credentialInUse);
            }
            if (firebaseIdToken == null) throw const AuthException(AuthErrorCode.credentialInUse);
            await adopt({'provider': provider, 'firebaseIdToken': firebaseIdToken});
          }
        } on CloudException catch (c) {
          // Offline, say: said as such.
          if (c.code == CloudErrorCode.unavailable) rethrow;
          throw const AuthException(AuthErrorCode.credentialInUse);
        }
      } else if (e.code == 'email-already-in-use') {
        // Another account's email.
        throw const AuthException(AuthErrorCode.credentialInUse);
      } else {
        throw _translate(e);
      }
    }
    await _reload();
  }

  @override
  Future<void> unlink(SignInMethod method) async {
    final user = _auth.currentUser;
    if (user == null) return;
    try {
      await user.unlink(_methods.entries.firstWhere((e) => e.value == method).key);
    } on fa.FirebaseAuthException catch (e) {
      throw _translate(e);
    }
    await _reload();
  }

  /// Pushes the account as it now is through [authState].
  Future<void> _reload() async {
    await _auth.currentUser?.reload();
    _reloaded.add(_map(_auth.currentUser));
  }

  /// The project's OAuth web client ID, from --dart-define.
  static const _googleServerClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

  /// The project's iOS OAuth client ID, from --dart-define.
  static const _googleIosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');
  bool _googleReady = false;

  /// iOS and macOS sign in with Apple natively; the web and Android go
  /// through Apple's page, which needs the Services ID in Firebase
  /// (docs/firebase-setup.md, Sign in with Apple).
  static bool get _applePlatform => runsOnApple;

  @override
  bool get offersApple => _applePlatform || const bool.fromEnvironment('APPLE_SIGN_IN');

  /// Asks for the email and, the first time, the name.
  static fa.AppleAuthProvider _apple() => fa.AppleAuthProvider()
    ..addScope('email')
    ..addScope('name');

  @override
  Future<void> signInWithApple() => _run(() => _appleSheet(_auth.signInWithProvider, _auth.signInWithPopup));

  /// Apple's sheet, then [withProvider] with what it gives; [withPopup] on
  /// the web.
  static Future<fa.UserCredential> _appleSheet(
    Future<fa.UserCredential> Function(fa.AuthProvider) withProvider,
    Future<fa.UserCredential> Function(fa.AuthProvider) withPopup,
  ) => kIsWeb ? withPopup(_apple()) : withProvider(_apple());

  @override
  Future<void> prepareToDelete() async {
    final user = _auth.currentUser;
    if (user == null || !user.providerData.any((p) => p.providerId == 'apple.com')) return;
    // Only Apple's platforms can revoke (firebase_auth_web refuses), and
    // App Store review is about the iOS app.
    if (!_applePlatform) return;
    try {
      final result = await user.reauthenticateWithProvider(_apple());
      final code = result.additionalUserInfo?.authorizationCode;
      if (code != null) await _auth.revokeTokenWithAuthorizationCode(code);
    } on fa.FirebaseAuthException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<void> signInWithEmail(String email, String password) => _run(
    () => _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    ),
  );

  @override
  Future<void> registerWithEmail(String name, String email, String password, AppLanguage language) => _run(() async {
    final result = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    await result.user?.updateDisplayName(name.trim());
    // Push the account with its name, so users/{uid} is created with it.
    await _reload();
    await _auth.setLanguageCode(language.emailLanguage);
    await result.user?.sendEmailVerification();
    return result;
  });

  @override
  Future<void> sendEmailVerification(AppLanguage language) async {
    try {
      await _auth.setLanguageCode(language.emailLanguage);
      await _auth.currentUser?.sendEmailVerification();
    } on fa.FirebaseAuthException catch (e) {
      throw _translate(e);
    }
  }

  @override
  Future<void> sendPasswordReset(String email, AppLanguage language) async {
    try {
      await _auth.setLanguageCode(language.emailLanguage);
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on fa.FirebaseAuthException catch (e) {
      // Do not reveal whether the email has an account.
      if (e.code != 'user-not-found') throw _translate(e);
    }
  }

  @override
  Future<void> reload() async {
    final user = _auth.currentUser;
    if (user == null) return;
    final wasVerified = user.emailVerified;
    await user.reload();
    // emailVerified changes on the token; refresh it so the Cloud
    // Functions see the verified email too. Only then: the verify page asks
    // every few seconds.
    if (_auth.currentUser?.emailVerified != wasVerified) await _auth.currentUser?.getIdToken(true);
    _reloaded.add(_map(_auth.currentUser));
  }

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<bool> isOperator() async {
    final token = await _auth.currentUser?.getIdTokenResult();
    return token?.claims?['operator'] == true;
  }
}

// ---------------------------------------------------------------- users

class _Profiles implements ProfileRepository {
  _Profiles(this._db, this._auth, this._connectivity);

  final FirebaseFirestore _db;
  final fa.FirebaseAuth _auth;
  final TransportConnectivity _connectivity;

  @override
  Stream<UserProfile?> watch(String uid) =>
      _db.doc('users/$uid').live().map((s) => s.exists ? profileFromJson(uid, s.data()!) : null);

  @override
  Future<void> save(UserProfile profile) => _onlineTransaction(
    _db,
    _auth,
    _connectivity,
    (tx) async {
      final ref = _db.doc('users/${profile.uid}');
      final current = await tx.get(ref);
      tx.set(ref, {
        'name': profile.name,
        'email': profile.email,
        'locale': profile.locale ?? FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
        if (!current.exists) 'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    },
  );

  @override
  Future<void> setAppLocale(String uid, String tag) => _guard(() => _db.doc('users/$uid').update({'appLocale': tag}));

  @override
  Future<void> markSeen(String uid, String day) => _guard(() => _db.doc('users/$uid').update({'seenOn': day}));

  @override
  Future<void> agreeToPhotoAi(String uid) async {
    if (_auth.currentUser?.uid != uid) throw const CloudException(CloudErrorCode.permissionDenied);
    // In the cache at once, which is all the photo needs: the server's
    // answer, offline, waits for a connection. Should it be refused, the
    // next photo asks again. The device's time: a server timestamp reads
    // as null until the server has it, which would ask again meanwhile.
    _db.doc('users/$uid').update({'photoAiConsentAt': Timestamp.now()}).ignore();
  }

  @override
  Stream<List<NotificationItem>> notifications(String uid) => _db
      .collection('users/$uid/notifications')
      .orderBy('at', descending: true)
      // 30 days of them (functions/src/notificationList.ts), far fewer in practice.
      .limit(500)
      .live()
      .map((q) => [for (final d in q.docs) notificationFromJson(d.id, d.data())])
      .translated();

  // To the millisecond, as unreadNotifications compares: the web's
  // DateTime has no finer, and the newest seen must not stay unread.
  @override
  Future<void> markNotificationsSeen(String uid, String churchId, DateTime upTo, {bool onlyForward = false}) {
    final ref = _db.doc('users/$uid');
    final change = {
      FieldPath(['notificationsSeenAt', churchId]): Timestamp.fromMillisecondsSinceEpoch(upTo.millisecondsSinceEpoch),
    };
    if (!onlyForward) return _guard(() => ref.update(change));
    return _onlineTransaction(_db, _auth, _connectivity, (tx) async {
      final seen = (await tx.get(ref)).data()?['notificationsSeenAt'];
      final now = readTime(seen is Map ? seen[churchId] : null);
      if (now == null || now.millisecondsSinceEpoch < upTo.millisecondsSinceEpoch) tx.update(ref, change);
    });
  }

  @override
  Future<void> deleteNotifications(String uid, List<String> ids) async {
    // A batch holds 500 writes at most.
    for (var i = 0; i < ids.length; i += 500) {
      final batch = _db.batch();
      for (final id in ids.skip(i).take(500)) {
        batch.delete(_db.doc('users/$uid/notifications/$id'));
      }
      await _guard(batch.commit);
    }
  }

  @override
  Future<void> ensure(UserProfile profile) async {
    Future<bool> cachedOwnProfile() async {
      if (_auth.currentUser?.uid != profile.uid) return false;
      try {
        final cached = await _db.doc('users/${profile.uid}').get(const GetOptions(source: Source.cache));
        return _auth.currentUser?.uid == profile.uid && cached.exists && cached.data()?['name'] is String;
      } on FirebaseException {
        return false;
      }
    }

    if (!_connectivity.online && await cachedOwnProfile()) return;
    try {
      await _onlineTransaction(_db, _auth, _connectivity, (tx) async {
        final ref = _db.doc('users/${profile.uid}');
        final snap = await tx.get(ref);
        if (!snap.exists) {
          tx.set(ref, {
            'name': profile.name,
            'email': profile.email,
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
          return;
        }
        // The push setup can create the doc first with only pushStatus (#175):
        // fill in what is missing, never what is there.
        final data = snap.data() ?? const <String, Object?>{};
        final missing = <String, Object?>{
          if (data['name'] is! String) 'name': profile.name,
          if (!data.containsKey('email')) 'email': profile.email,
          if (data['createdAt'] == null) 'createdAt': FieldValue.serverTimestamp(),
        };
        if (missing.isEmpty) return;
        tx.set(ref, {...missing, 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
      }, reportDenied: true);
    } on CloudException catch (error) {
      // An existing own profile is readable offline, never rewritten. An
      // unknown profile still fails instead of pretending creation succeeded.
      if (error.code != CloudErrorCode.unavailable || !await cachedOwnProfile()) rethrow;
    }
  }
}

class _Platform implements PlatformData {
  _Platform(this._db);

  final FirebaseFirestore _db;

  @override
  Stream<Funding?> funding() =>
      _db.doc('platform/funding').live().map((s) => s.exists ? fundingFromJson(s.data()!) : null);

  @override
  Stream<MinimumBuilds> minimumBuilds() =>
      _db.doc('platform/app').live().map((s) => minimumBuildsFromJson(s.data() ?? const {}));
}

MinimumBuilds minimumBuildsFromJson(Map<String, Object?> d) {
  final min = d['minBuild'];
  int build(String store) => min is Map ? (min[store] as num?)?.toInt() ?? 0 : 0;
  return MinimumBuilds(
    android: build('android'),
    ios: build('ios'),
    web: build('web'),
    askHeardFrom: d['askHeardFrom'] == true,
    showNotificationsOff: d['showNotificationsOff'] == true,
  );
}

class _Memberships implements MembershipRepository {
  _Memberships(this._db);

  final FirebaseFirestore _db;

  @override
  Stream<List<Membership>> watchMine(String uid) => _db
      .collectionGroup('members')
      .where('uid', isEqualTo: uid)
      .live()
      .map(
        (snap) => [
          for (final doc in snap.docs)
            if (doc.reference.parent.parent case final church?)
              Membership(
                churchId: church.id,
                member: memberFromJson(doc.id, doc.data()),
              ),
        ],
      );
}

// ---------------------------------------------------------------- church

/// Firestore and Storage for the church's data, Cloud Functions for what
/// the backend does for it. Every error leaves as a [CloudException]
/// ([_guard], [_Translated.translated]).
class FirestoreChurchData implements ChurchData {
  FirestoreChurchData._(this._db, this._storage, this._calls, this._clock, this.churchId);

  final FirebaseFirestore _db;
  final FirebaseStorage _storage;
  final _Callables _calls;
  final DateTime Function() _clock;

  late final _calendar = _FirestoreCalendar(this);

  @override
  CalendarData get calendar => _calendar;

  @override
  CalendarWrites get calendarWrites => _calendar;

  @override
  late final ChurchLinkData churchLink = _FirestoreChurchLink(this);

  @override
  late final WebhookData webhook = _FirestoreWebhook(this);

  @override
  late final PhoneCalendarData phoneCalendar = _FirestorePhoneCalendar(this);

  @override
  late final PhotoData photos = _FirestorePhotos(this);

  @override
  late final AttendanceData attendance = _FirestoreAttendance(this);

  @override
  late final OfferingData offering = _FirestoreOffering(this);

  @override
  late final RosterNoteData rosterNotes = _FirestoreRosterNotes(this);

  @override
  late final ShareSnapshotData shareSnapshots = _FirestoreShareSnapshots(this);

  @override
  late final ReadOnceData readOnce = _FirestoreReadOnce(this);

  @override
  late final UnavailableData unavailable = _FirestoreUnavailable(this);

  @override
  late final SwapData swaps = _FirestoreSwaps(this);

  @override
  late final ClaimData claims = _FirestoreClaims(this);

  @override
  late final FamilyData family = _FirestoreFamily(this);

  late final _joining = _FirestoreJoining(this);

  @override
  JoiningData get joining => _joining;

  @override
  JoiningWrites get joiningWrites => _joining;

  @override
  final String churchId;

  DocumentReference<Json> get _church => _db.doc('churches/$churchId');
  CollectionReference<Json> _col(String name) => _church.collection(name);

  /// The settings docs this device changed: read on their own from then
  /// on, as settings/shared follows them only a moment later.
  final _changedHere = <String>{};
  final _changing = StreamController<String>.broadcast(sync: true);

  /// Before changing settings [docs], or asking the backend to.
  void _changesSettings(List<String> docs) {
    for (final doc in docs) {
      if (_changedHere.add(doc)) _changing.add(doc);
    }
  }

  /// Settings doc [doc]'s data, null when there is none. Read from
  /// settings/shared, the backend's copy of the settings the app reads on
  /// opening (functions/src/sharedSettings.ts): one listen instead of five,
  /// and each is read again when the app comes back after half an hour.
  /// Read on its own while the copy has no key for it, and once this device
  /// has changed it.
  Stream<Json?> _setting(String doc) {
    Stream<Json?> alone() => _col('settings').doc(doc).live().map((s) => s.data());
    if (_changedHere.contains(doc)) return alone();
    return Stream.multi((out) {
      StreamSubscription<Object?>? copy;
      StreamSubscription<Json?>? own;
      void readAlone() => own ??= alone().listen(out.add, onError: out.addError);
      final changing = _changing.stream.where((d) => d == doc).listen((_) {
        unawaited(copy?.cancel());
        copy = null;
        readAlone();
      });
      copy = _col('settings').doc('shared').live().listen((s) {
        final data = s.data();
        if (data == null || !data.containsKey(doc)) return readAlone();
        unawaited(own?.cancel());
        own = null;
        final value = data[doc];
        out.add(value is Map ? Map<String, dynamic>.from(value) : null);
      }, onError: out.addError);
      out.onCancel = () {
        unawaited(changing.cancel());
        unawaited(copy?.cancel());
        unawaited(own?.cancel());
      };
    });
  }

  Future<T> _transaction<T>(Future<T> Function(Transaction tx) update) =>
      _onlineTransaction(_db, _calls._auth, _calls._connectivity, update);

  /// A server read is mandatory even for a simple mutation. Transactions
  /// commit online and never enter Firestore's persistent mutation queue.
  Future<void> _write(DocumentReference<Json> ref, void Function(Transaction tx) change) => _transaction((tx) async {
    await tx.get(ref);
    change(tx);
  });

  /// Calls function [name] for this church.
  Future<Map<String, Object?>> _call(String name, [Map<String, Object?> data = const {}]) async =>
      _asMap(await _calls.call(name, {'churchId': churchId, ...data}));

  @override
  Future<R> run<R>(ChurchCall<R> call) async {
    // The backend changes it, in a 負責人's name: read it itself, not the copy.
    if (call is SetMinistryColor) _changesSettings(const ['ministries']);
    return call.answer(await _call(call.callable, call.data));
  }

  String? _logoVersion;
  String? _logoUrl;

  /// The logo version that could not be looked up: no room is kept for it.
  String? _logoMissing;
  Future<String>? _logoLookup;

  @override
  Stream<Church?> church() {
    late final StreamController<Church?> out;
    StreamSubscription<Church?>? sub;
    Church? latest;
    Future<String>? pending;
    var readEpoch = 0;
    var open = true;

    out = StreamController<Church?>(
      onListen: () {
        sub = _church
            .live()
            .map((snap) {
              final data = snap.data();
              latest = data == null ? null : churchFromJson(snap.id, data);
              final church = latest;
              final version = data?['logoVersion'];
              if (church == null || !church.isActive || version is! String || version.isEmpty) {
                _logoVersion = null;
                _logoUrl = null;
                _logoLookup = null;
                pending = null;
                return church;
              }
              if (version != _logoVersion) {
                _logoVersion = version;
                _logoUrl = null;
                _logoLookup = null;
              }
              if (_logoUrl == null) {
                final lookup = _logoLookup ??= _logoUrlOf(version);
                if (pending != lookup) {
                  pending = lookup;
                  final epoch = readEpoch;
                  unawaited(
                    lookup.then(
                      (url) {
                        if (epoch != readEpoch || !open || out.isClosed || pending != lookup || _logoLookup != lookup) {
                          return;
                        }
                        _logoUrl = url;
                        if (latest case final church?) out.add(church.copyWith(logoUrl: url));
                      },
                      onError: (Object error, StackTrace stack) {
                        if (epoch != readEpoch || !open || out.isClosed || pending != lookup || _logoLookup != lookup) {
                          return;
                        }
                        // The logo is optional; metadata is already available,
                        // and no room is kept for a logo that cannot be had.
                        if (error is! FirebaseException) return out.addError(error, stack);
                        _logoMissing = version;
                        if (latest case final church?) out.add(church.copyWith(hasLogo: false));
                      },
                    ),
                  );
                }
              }
              if (_logoUrl == null && _logoMissing == version) return church.copyWith(hasLogo: false);
              return church.copyWith(logoUrl: _logoUrl);
            })
            .listen(
              out.add,
              onError: (Object error, StackTrace stack) {
                readEpoch++;
                latest = null;
                pending = null;
                out.addError(error, stack);
              },
              onDone: out.close,
            );
      },
      onPause: () => sub?.pause(),
      onResume: () => sub?.resume(),
      onCancel: () {
        open = false;
        // Match live()'s nonwaiting cancellation, including on source completion.
        unawaited(sub?.cancel());
      },
    );
    return out.stream.translated();
  }

  String get _logoPath => 'churches/$churchId/logo.png';

  /// The logo's download URL for [version], kept on this device.
  Future<String> _logoUrlOf(String version) => keptLogoUrl(
    SharedPreferences.getInstance(),
    churchId: churchId,
    version: version,
    lookUp: () => _storage.ref(_logoPath).getDownloadURL(),
  );

  @override
  Stream<Member?> member(String uid) =>
      _col('members').doc(uid).live().map((s) => s.exists ? memberFromJson(uid, s.data()!) : null).translated();

  @override
  Stream<List<Member>> members() =>
      _col('members').live().map((snap) => [for (final d in snap.docs) memberFromJson(d.id, d.data())]).translated();

  @override
  Stream<List<PendingMember>> pendingMembers() => _col(
    'pendingMembers',
  ).live().map((snap) => [for (final d in snap.docs) pendingMemberFromJson(d.id, d.data())]).translated();

  @override
  Future<void> deletePendingMember(String id) {
    final ref = _col('pendingMembers').doc(id);
    return _write(ref, (tx) => tx.delete(ref));
  }

  @override
  Future<void> setPendingIdentities(String id, List<Identity> identities, {List<String>? pastorOff}) {
    final ref = _col('pendingMembers').doc(id);
    return _write(
      ref,
      (tx) => tx.update(ref, {
        'identities': [for (final i in identities) i.toJson()],
        'pastorOff': ?pastorOff,
      }),
    );
  }

  @override
  Stream<ServiceSettings> services() => _setting('services').map(serviceSettingsFromJson).translated();

  @override
  Stream<MinistrySettings> ministries() => _setting('ministries').map(ministrySettingsFromJson).translated();

  @override
  Future<void> compareAndSetMinistries({required List<Ministry> before, required List<Ministry> after}) {
    _changesSettings(const ['ministries']);
    final ref = _col('settings').doc('ministries');
    // Merge ids inside the transaction: the rules reject shrinking ids.
    return _transaction((tx) async {
      final current = ministrySettingsFromJson((await tx.get(ref)).data());
      if (!listEquals(current.ministries, before)) {
        if (listEquals(current.ministries, after)) return;
        throw const CloudException(CloudErrorCode.conflict);
      }
      tx.set(ref, {
        ...ministrySettingsToJson(current.withMinistries(after)),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Stream<List<SmallGroupDetails>> smallGroups() => _col(
    'smallGroups',
  ).live().map((snap) => [for (final d in snap.docs) smallGroupFromJson(d.id, d.data())]).translated();

  @override
  Future<String> saveSmallGroup(
    SmallGroupDetails group, {
    SmallGroupDetails? before,
    List<String>? leads,
    List<String>? leadsBefore,
  }) async {
    final d = await _call('editSmallGroup', {
      'op': 'save',
      'group': smallGroupToJson(group),
      if (before != null) 'before': smallGroupToJson(before),
      'leads': ?leads,
      'leadsBefore': ?leadsBefore,
    });
    return d['id'] as String;
  }

  @override
  Stream<List<Roster>> rosters({required Day from}) {
    final merged = _MergedRosters();
    return _latestOfBoth(
      _decodedRosters(_col('rosters').where('dateKey', isGreaterThanOrEqualTo: from.key).orderBy('dateKey')),
      // Events begun before [from] and still on: only events' rosters have
      // an endDateKey, so its single-field index is enough.
      _decodedRosters(_col('rosters').where('endDateKey', isGreaterThanOrEqualTo: from.key)),
      merged.combine,
      onCancel: merged.clear,
    ).translated();
  }

  @override
  Future<List<Roster>> pastRosters({required Day from, required Day before}) => _guard(() async {
    final snap = await _col(
      'rosters',
    ).where('dateKey', isGreaterThanOrEqualTo: from.key).where('dateKey', isLessThan: before.key).get();
    return [for (final d in snap.docs) ?rosterFromJson(d.data())];
  });

  // Needs the composite index on type and dateKey (firestore.indexes.json).
  @override
  Future<Roster?> rosterBefore({required String serviceType, required Day before}) => _guard(() async {
    // Past one that does not decode, rather than stop there.
    var until = before.key;
    while (true) {
      final snap = await _col('rosters')
          .where('type', isEqualTo: serviceType)
          .where('dateKey', isLessThan: until)
          .orderBy('dateKey', descending: true)
          .limit(3)
          .get();
      for (final d in snap.docs) {
        if (rosterFromJson(d.data()) case final r?) return r;
      }
      if (snap.docs.length < 3) return null;
      until = snap.docs.last.data()['dateKey'] as String;
    }
  });

  @override
  Future<List<Roster>> eventRosters() => _guard(() async {
    final snap = await _col('rosters').where('kind', isEqualTo: 'event').get();
    final all = [for (final d in snap.docs) ?rosterFromJson(d.data())];
    return [
      for (final r in all)
        if (!(r.forEvent?.cancelled ?? true)) r,
    ]..sort((a, b) => b.day.compareTo(a.day));
  });

  @override
  Stream<StaffOrder> staffOrder(String serviceType) => _col(
    'staff_orders',
  ).doc(serviceType).live().map((s) => StaffOrder.fromJson(s.data() ?? const {})).translated();

  Json _rosterDoc(Roster r) => {
    ...rosterToJson(r),
    'updatedAt': FieldValue.serverTimestamp(),
  };

  @override
  Future<void> saveRosters(RosterChange change, {required Member? by}) =>
      change.onlyLedDutiesBy(by) ? _saveLedDuties(change) : _saveRosters(change);

  /// [change] as whole days, in one transaction the rules check.
  Future<void> _saveRosters(RosterChange change) async {
    final RosterChange(:before, :after, :via, :staffOrder) = change;
    final next = {
      for (final entry in after.entries)
        entry.key: entry.value == null ? null : {..._rosterDoc(entry.value!), 'via': via.name},
    };
    await _transaction((tx) async {
      if (before.isEmpty) await tx.get(_church);
      // Every day read at once: one at a time, a change to a whole
      // service waited a round trip per day.
      final ids = before.keys.toList();
      final reads = await Future.wait([
        for (final id in ids) tx.get(_col('rosters').doc(id)),
        if (staffOrder case final o?) tx.get(_col('staff_orders').doc(o.serviceType)),
      ]);
      final saved = [
        for (final (i, id) in ids.indexed)
          (id: id, roster: reads[i].data() == null ? null : rosterFromJson(reads[i].data()!)),
      ];
      final savedOrder = staffOrder == null ? null : StaffOrder.fromJson(reads.last.data() ?? const {});
      if (!saved.every((s) => change.expects(s.id, s.roster)) || savedOrder != staffOrder?.before) {
        // Saved already: this change sent before, its answer lost.
        if (saved.every((s) => change.landed(s.id, s.roster)) && savedOrder == staffOrder?.after) return;
        throw const CloudException(CloudErrorCode.conflict);
      }
      for (final entry in next.entries) {
        final ref = _col('rosters').doc(entry.key);
        if (entry.value == null) {
          if (before[entry.key] != null) tx.delete(ref);
        } else {
          tx.set(ref, entry.value!);
        }
      }
      if (staffOrder case final order?) tx.set(_col('staff_orders').doc(order.serviceType), order.after.toJson());
    });
  }

  /// [change] by a 負責人 of only some duties of its days, through
  /// functions/src/ledDuties.ts.
  Future<void> _saveLedDuties(RosterChange change) async {
    await _call('editLedDuties', {
      'before': {for (final e in change.before.entries) e.key: e.value == null ? null : rosterToJson(e.value!)},
      'after': {for (final e in change.after.entries) e.key: e.value == null ? null : rosterToJson(e.value!)},
      'via': change.via.name,
    });
  }

  @override
  Stream<List<PlannedWait>> plannedWaiting(String serviceType) => _db
      .collection('plannedPushes')
      .where('cid', isEqualTo: churchId)
      .where('serviceId', isEqualTo: serviceType)
      .where('sendAt', isNull: true)
      .live()
      .map(
        (snap) => [
          for (final d in snap.docs) ?plannedWaitFromJson(d.data()),
        ],
      )
      .translated();

  @override
  Future<void> compareAndSetServiceList({required List<Service> before, required List<Service> after}) {
    _changesSettings(const ['services']);
    final ref = _col('settings').doc('services');
    // Merge ids inside the transaction: the rules reject shrinking ids.
    return _transaction((tx) async {
      final current = serviceSettingsFromJson((await tx.get(ref)).data());
      if (!listEquals(current.services, before)) {
        if (listEquals(current.services, after)) return;
        throw const CloudException(CloudErrorCode.conflict);
      }
      final next = current.withServices(after);
      tx.set(ref, {
        'services': [for (final s in next.services) serviceToJson(s)],
        'ids': next.ids,
        'severalDays': severalDays(next.services),
        'repeats': repeats(next.services),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<void> compareAndSetService({
    required Service before,
    required Service after,
    ({String from, String to})? dutyRename,
  }) async {
    if (before.id != after.id) throw ArgumentError('service id cannot change');
    // A 職務 renamed is renamed in the 事工 too.
    _changesSettings(const ['services', 'ministries']);
    await _call('editService', {
      'before': serviceToJson(before),
      'after': serviceToJson(after),
      if (dutyRename case final rename?) 'dutyRename': {'from': rename.from, 'to': rename.to},
    });
  }

  @override
  Future<void> compareAndSetMember({required Member before, required Member after}) {
    if (before.uid != after.uid) throw ArgumentError('member uid cannot change');
    final ref = _col('members').doc(after.uid);
    return _transaction((tx) async {
      final data = (await tx.get(ref)).data();
      if (data == null) throw const CloudException(CloudErrorCode.notFound);
      final current = memberFromJson(after.uid, data);
      if (!current.sameAdminFields(before)) {
        if (current.sameAdminFields(after)) return;
        throw const CloudException(CloudErrorCode.conflict);
      }
      tx.update(ref, {
        ...memberToJson(after),
        // Only where it changes (a 牧者 anew): written beside a 牧者 of given
        // services made the one kind, the backend takes it for the same one
        // (functions/src/triggers.ts onlyReshaped).
        if (!listEquals(after.pastorOff, current.pastorOff)) 'pastorOff': after.pastorOff,
        ...tempDutyLeadsAfterSave(data, after),
      });
    });
  }

  @override
  Future<void> removeMember(String uid) {
    final ref = _col('members').doc(uid);
    return _write(ref, (tx) => tx.delete(ref));
  }

  @override
  Future<void> save(ChurchSetting setting) {
    switch (setting) {
      case final NotificationPrefs prefs:
        final ref = _col('members').doc(prefs.uid);
        return _write(ref, (tx) => tx.update(ref, notificationPrefsUpdate(prefs)));
      case final ChurchFields fields:
        return _write(_church, (tx) => tx.update(_church, churchFieldsUpdate(fields)));
      case WebhookSetting(:final hook):
        return _call('webhookSave', webhookSaveToJson(hook));
    }
  }

  @override
  Future<void> uploadLogo(List<int> bytes) async {
    await _transaction((tx) async {
      await tx.get(_church);
    });
    await _online(
      _calls._connectivity,
      () => _storage
          .ref(_logoPath)
          .putData(
            Uint8List.fromList(bytes),
            SettableMetadata(contentType: 'image/png', cacheControl: 'public, max-age=86400'),
          ),
      write: true,
    );
  }
}

/// [UnavailableData] of a [FirestoreChurchData].
class _FirestoreUnavailable implements UnavailableData {
  _FirestoreUnavailable(this._c);

  final FirestoreChurchData _c;

  @override
  Stream<UnavailableDays> of(String uid) =>
      _c._col('unavailable').doc(uid).live().map((s) => unavailableDaysFromJson(s.data())).translated();

  @override
  Stream<Map<String, UnavailableDays>> everyones() => _c
      ._col('unavailable')
      .live()
      .map((snap) => {for (final d in snap.docs) d.id: unavailableDaysFromJson(d.data())})
      .translated();

  @override
  Stream<UnavailableAsked?> askedOfMe() {
    final uid = _c._calls._auth.currentUser?.uid;
    if (uid == null) return Stream.value(null);
    return _c._col('unavailable').doc(uid).live().map((s) => unavailableAskedFromJson(s.data())).translated();
  }

  @override
  Stream<Map<String, SentMonths>> sentMonths() => _c
      ._col('unavailable')
      .live()
      .map(
        (snap) => {
          for (final d in snap.docs)
            if (sentMonthsFromJson(d.data()) case final sent when !sent.isEmpty) d.id: sent,
        },
      )
      .translated();
}

/// [SwapData] of a [FirestoreChurchData].
class _FirestoreSwaps implements SwapData {
  _FirestoreSwaps(this._c);

  final FirestoreChurchData _c;

  @override
  Stream<List<SwapRequest>> mineOpen() => _c
      ._col('swapRequests')
      .where('from', isEqualTo: _c._calls._auth.currentUser?.uid)
      .where('status', isEqualTo: 'open')
      .live()
      .map((snap) => [for (final d in snap.docs) ?swapRequestFromJson(d.id, d.data())])
      .translated();

  @override
  Stream<List<SwapRequest>> toMe() {
    final uid = _c._calls._auth.currentUser?.uid;
    List<SwapRequest> decode(QuerySnapshot<Json> snap) => [
      for (final d in snap.docs) ?swapRequestFromJson(d.id, d.data()),
    ];
    final open = _c._col('swapRequests').where('status', isEqualTo: 'open');
    return _latestOfBoth(
      open.where('asked', arrayContains: uid).live().map(decode),
      open.where('to', isEqualTo: uid).live().map(decode),
      // 找一位同工代 has its one person in both `asked` and `to`.
      (cover, swap) =>
          [...cover, ...swap.where((r) => r.kind == SwapKind.swap)]..sort((a, b) => a.day.compareTo(b.day)),
    ).translated();
  }

  @override
  Stream<List<OpenCover>> openCovers() => _c
      ._col('openCovers')
      .where('uid', isEqualTo: _c._calls._auth.currentUser?.uid)
      .live()
      .map((snap) => [for (final d in snap.docs) ?openCoverFromJson(d.data())])
      .translated();

  @override
  Stream<SwapRequest?> request(String id) => _c
      ._col('swapRequests')
      .doc(id)
      .live()
      .map((s) => s.exists ? swapRequestFromJson(id, s.data()!) : null)
      .translated();
}

/// [ClaimData] of a [FirestoreChurchData].
class _FirestoreClaims implements ClaimData {
  _FirestoreClaims(this._c);

  final FirestoreChurchData _c;

  @override
  Stream<List<ClaimAsk>> asks() => _c
      ._col('claimAsks')
      .live()
      .map((snap) => [for (final d in snap.docs) claimAskFromJson(d.id, d.data())])
      .translated();

  @override
  Stream<ClaimAsk?> askOf(String uid) =>
      _c._col('claimAsks').doc(uid).live().map((s) => s.exists ? claimAskFromJson(uid, s.data()!) : null).translated();

  @override
  Future<List<ClaimCandidate>> candidates() async {
    final d = _asMap(await _c._call('claimCandidates'));
    return [
      for (final c in d['candidates'] as List<dynamic>? ?? const [])
        if (c is Map)
          ClaimCandidate(
            pendingId: c['pendingId'] as String,
            name: c['name'] as String? ?? '',
            smallGroups: [for (final g in c['smallGroups'] as List<dynamic>? ?? const []) ?(g is String ? g : null)],
            serves: claimServesFromJson(c['serves']),
          ),
    ];
  }
}

/// [FamilyData] of a [FirestoreChurchData].
class _FirestoreFamily implements FamilyData {
  _FirestoreFamily(this._c);

  final FirestoreChurchData _c;

  /// The households with [person] (me, when null) in [field].
  Stream<List<Household>> _where(String field, {String? person}) {
    final who = person ?? _c._calls._auth.currentUser?.uid;
    if (who == null) return Stream.value(const []);
    return _c
        ._col('households')
        .where(field, arrayContains: who)
        .live()
        .map((snap) => [for (final d in snap.docs) householdFromJson(d.id, d.data())])
        .translated();
  }

  @override
  Stream<List<Household>> mine() => _where('people');

  @override
  Stream<List<Household>> asking() => _where('invited');

  @override
  Future<List<FamilyCandidate>> addable() async =>
      familyCandidatesFromJson((await _c._call('familyCandidates'))['people']);

  @override
  Stream<List<Household>> householdsOf(String id) => _where('people', person: id);
}

/// [JoiningData] and [JoiningWrites] of a [FirestoreChurchData].
class _FirestoreJoining implements JoiningData, JoiningWrites {
  _FirestoreJoining(this._c);

  final FirestoreChurchData _c;

  @override
  Stream<List<JoinRequest>> requests() => _c
      ._col('joinRequests')
      .live()
      .map((snap) => [for (final d in snap.docs) joinRequestFromJson(d.id, d.data())])
      .translated();

  @override
  Stream<List<Invite>> invites() => _c._db
      .collection('invites')
      .where('cid', isEqualTo: _c.churchId)
      .orderBy('expiresAt', descending: true)
      .live()
      .map(
        (snap) => [for (final d in snap.docs) inviteFromJson(d.id, d.data())],
      )
      .translated();

  @override
  Future<Invite> createInvite({required Duration validFor, List<String> zoneTypes = const []}) async {
    // Generate identity/time once, outside the retryable transaction callback.
    final code = randomInviteCode();
    final expiresAt = _c._clock().add(validFor);
    final uid = _c._calls._auth.currentUser?.uid;
    final churchName = await _c._transaction((tx) async {
      final church = await tx.get(_c._church);
      final name = church.data()?['name'] as String? ?? '';
      tx.set(_c._db.collection('invites').doc(code), {
        'cid': _c.churchId,
        'churchName': name,
        'expiresAt': Timestamp.fromDate(expiresAt),
        'revoked': false,
        'createdBy': uid,
        'createdAt': FieldValue.serverTimestamp(),
        if (zoneTypes.isNotEmpty) 'zoneTypes': zoneTypes,
      });
      return name;
    });
    return Invite(
      code: code,
      churchId: _c.churchId,
      churchName: churchName,
      expiresAt: expiresAt,
      zoneTypes: zoneTypes,
    );
  }

  @override
  Future<Invite> renewInvite(String code, {required Duration validFor}) async {
    final ref = _c._db.collection('invites').doc(code);
    final expiresAt = Timestamp.fromDate(_c._clock().add(validFor));
    return _c._transaction((tx) async {
      final doc = await tx.get(ref);
      tx.update(ref, {'expiresAt': expiresAt});
      return inviteFromJson(code, {...?doc.data(), 'expiresAt': expiresAt});
    });
  }

  @override
  Future<void> revokeInvite(String code) {
    final ref = _c._db.collection('invites').doc(code);
    return _c._write(ref, (tx) => tx.update(ref, {'revoked': true}));
  }
}

/// [CalendarData] and [CalendarWrites] of a [FirestoreChurchData].
class _FirestoreCalendar implements CalendarData, CalendarWrites {
  _FirestoreCalendar(this._c);

  final FirestoreChurchData _c;

  @override
  Stream<CalendarSettings> settings() => _c._setting('calendar').map(calendarSettingsFromJson).translated();

  // The phone app's browser sheet ends on a page saying to go back; the web
  // app's tab comes back to the web app.
  @override
  Future<Uri> authUrl({bool takeOver = false, String? removing}) async {
    // Google sends the connection to the backend, which writes it.
    _c._changesSettings(const ['calendar']);
    return Uri.parse(
      (await _c._call('calendarAuthUrl', {
            if (!kIsWeb) 'from': 'app',
            if (takeOver) 'takeOver': true,
            'removing': ?removing,
          }))['url']
          as String,
    );
  }

  @override
  Future<List<CalendarChoice>> choices() async {
    final d = await _c._call('calendarList');
    return [
      for (final c in d['calendars'] as List<dynamic>? ?? const [])
        if (c is Map)
          (
            id: c['id'] as String,
            name: c['name'] as String? ?? '',
            timeZone: c['timeZone'] as String?,
            primary: c['primary'] == true,
          ),
    ];
  }

  @override
  Future<void> select(String calendarId, String calendarName) {
    _c._changesSettings(const ['calendar']);
    return _c._call('calendarSelect', {'calendarId': calendarId, 'calendarName': calendarName});
  }

  @override
  Future<void> disconnect() {
    _c._changesSettings(const ['calendar']);
    return _c._call('calendarDisconnect');
  }

  // `appEvents`: this app knows a church has events without a Google calendar;
  // one that does not say so is told none is connected.
  @override
  Future<List<CalendarEvent>> events(String month) async {
    final d = await _c._call('calendarEvents', {'month': month, 'appEvents': true});
    return [
      for (final e in d['events'] as List<dynamic>? ?? const []) ?calendarEventFromJson(e),
    ];
  }

  @override
  Future<List<CalendarEvent>> pastEvents() async {
    final d = await _c._call('calendarPast');
    return [
      for (final e in d['events'] as List<dynamic>? ?? const []) ?calendarEventFromJson(e),
    ];
  }

  @override
  Future<CalendarEvent> save(
    CalendarEvent event, {
    CalendarEvent? previous,
    String? restoreRosterOf,
    String? requestId,
    RecurScope scope = RecurScope.thisDay,
  }) async {
    // No color goes with it (2026-12-06): an event shows its 事工's, and
    // the backend leaves the one Google has as it is.
    final json = calendarEventToJson(event);
    final d = await _c._call('calendarWrite', {
      'op': 'upsert',
      'appEvents': true,
      'event': json,
      'restoreRosterOf': ?restoreRosterOf,
      'requestId': ?requestId,
      // Left out for the day alone, which is all a backend before scopes does.
      if (scope != RecurScope.thisDay) 'scope': scope.wire,
      // The months the event was in, for the function to drop from its
      // cache. previousStart is what functions before `previous` read.
      if (previous != null) ...{
        'previous': {'start': calendarEventToJson(previous)['start'], 'end': calendarEventToJson(previous)['end']},
        'previousStart': calendarEventToJson(previous)['start'],
      },
    });
    return calendarEventFromJson(d['event']) ?? event;
  }

  @override
  Future<void> delete(CalendarEvent event, {RecurScope scope = RecurScope.thisDay}) => _c._call('calendarWrite', {
    'op': 'delete',
    'appEvents': true,
    'eventId': event.id,
    'event': calendarEventToJson(event),
    if (scope != RecurScope.thisDay) 'scope': scope.wire,
  });
}

/// [ChurchLinkData] of a [FirestoreChurchData].
class _FirestoreChurchLink implements ChurchLinkData {
  _FirestoreChurchLink(this._c);

  final FirestoreChurchData _c;

  @override
  Stream<ChurchLink?> watch() => _c._setting('link').map(churchLinkFromJson).translated();

  @override
  Future<LinkSourceResult> save(ChurchLink? link) async {
    _c._changesSettings(const ['link', 'linkContent']);
    final ref = _c._col('settings').doc('link');
    if (link == null) {
      await _c._write(ref, (tx) => tx.delete(ref));
      return const LinkSourceResult();
    }
    final saved = await _c._transaction((tx) async {
      final saved = churchLinkFromJson((await tx.get(ref)).data());
      // The source/fetch time is owned by setLinkSource on the same doc.
      tx.set(ref, {...churchLinkToJson(link), 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
      return saved;
    });
    if (!link.changesSourceOf(saved)) return const LinkSourceResult();
    final d = await _c._call('setLinkSource', {'source': link.source, 'fetchMinute': link.fetchMinute});
    final content = d['content'];
    return LinkSourceResult(
      content: content is Map && link.source != null
          ? linkContentFromJson({...Map<String, dynamic>.from(content), 'source': link.source})
          : null,
      error: d['ok'] == true ? null : linkFetchErrorFromName(d['error']),
      status: (d['status'] as num?)?.toInt(),
    );
  }

  @override
  Future<LinkSourceResult> refresh() async {
    _c._changesSettings(const ['link', 'linkContent']);
    final d = await _c._call('setLinkSource', {'refresh': true});
    final content = d['content'];
    return LinkSourceResult(
      content: content is Map ? linkContentFromJson(Map<String, dynamic>.from(content)) : null,
      error: d['ok'] == true ? null : linkFetchErrorFromName(d['error']),
      status: (d['status'] as num?)?.toInt(),
    );
  }

  @override
  Stream<LinkContent?> content() => _c._setting('linkContent').map(linkContentFromJson).translated();
}

/// [PhoneCalendarData] of a [FirestoreChurchData].
class _FirestorePhoneCalendar implements PhoneCalendarData {
  _FirestorePhoneCalendar(this._c);

  final FirestoreChurchData _c;

  @override
  Future<String> url() async => (await _c._call('calendarFeedUrl'))['url'] as String;

  @override
  Future<String> reset() async => (await _c._call('calendarFeedReset'))['url'] as String;
}

/// [WebhookData] of a [FirestoreChurchData].
class _FirestoreWebhook implements WebhookData {
  _FirestoreWebhook(this._c);

  final FirestoreChurchData _c;

  @override
  Stream<WebhookSettings?> watch() =>
      _c._col('settings').doc('webhook').live().map((s) => webhookFromJson(s.data())).translated();

  @override
  Future<String> secret() async => (await _c._call('webhookSecret'))['secret'] as String;

  @override
  Future<String> rotateSecret() async => (await _c._call('webhookRotateSecret'))['secret'] as String;

  @override
  Future<WebhookDelivery> test() async =>
      webhookDeliveryFromJson(await _c._call('webhookTest')) ?? const WebhookDelivery(ok: false);

  @override
  Future<WebhookDelivery> sendWeekly() async =>
      webhookDeliveryFromJson(await _c._call('sendWeeklyNow')) ?? const WebhookDelivery(ok: false);
}

/// [RosterNoteData] of a [FirestoreChurchData]: the note through
/// saveRosterNote, its files in Storage.
class _FirestoreRosterNotes implements RosterNoteData {
  _FirestoreRosterNotes(this._c);

  final FirestoreChurchData _c;

  Reference _file(String rosterId, String id) => _c._storage.ref('churches/${_c.churchId}/rosterNotes/$rosterId/$id');

  @override
  Stream<Map<String, RosterNote>> watch() => _c
      ._col('rosterNotes')
      .live()
      .map((snap) => {for (final d in snap.docs) d.id: rosterNoteFromJson(d.data())})
      .translated();

  @override
  Future<NoteFile> upload(
    String rosterId, {
    required String name,
    required String type,
    required Uint8List bytes,
    void Function(double done)? onProgress,
  }) => _online(_c._calls._connectivity, () async {
    final id = _c._db.collection('_').doc().id;
    final ref = _file(rosterId, id);
    final task = ref.putData(
      bytes,
      SettableMetadata(
        contentType: type,
        // Only kinds a browser shows safely open in it; the rest download.
        contentDisposition:
            "${opensInline(type) ? 'inline' : 'attachment'}; filename*=UTF-8''${Uri.encodeComponent(name)}",
        customMetadata: {'uploader': _c._calls._auth.currentUser?.uid ?? ''},
      ),
    );
    final progress = task.snapshotEvents.listen((e) {
      if (e.totalBytes > 0) onProgress?.call(e.bytesTransferred / e.totalBytes);
    }, onError: (_) {});
    try {
      await task;
    } finally {
      await progress.cancel();
    }
    return NoteFile(id: id, name: name, type: type, size: bytes.length, url: await ref.getDownloadURL());
  }, write: true);

  @override
  Future<void> discard(String rosterId, NoteFile file) =>
      _online(_c._calls._connectivity, () => _file(rosterId, file.id).delete(), write: true);

  @override
  Future<void> save(String rosterId, RosterNote note) => _c._call('saveRosterNote', {
    'rosterId': rosterId,
    'text': note.text,
    'files': [
      for (final f in note.files) {'id': f.id, 'name': f.name, 'url': f.url},
    ],
  });
}

/// [PhotoData] of a [FirestoreChurchData].
class _FirestorePhotos implements PhotoData {
  _FirestorePhotos(this._c);

  final FirestoreChurchData _c;

  @override
  Future<PhotoQuota> quota() async {
    final d = await _c._call('photoQuota');
    return PhotoQuota(
      remaining: (d['remaining'] as num).toInt(),
      limit: (d['limit'] as num).toInt(),
      platformOpen: d['platformOpen'] == true,
    );
  }

  @override
  Future<PhotoRecognition> recognize(String serviceType, List<PhotoInput> images) async {
    final d = await _c._call('recognizeRoster', {
      'serviceType': serviceType,
      'images': [
        for (final i in images)
          // A file can be 20 MB: encoded off the UI thread.
          {'mimeType': i.mimeType, 'data': await compute(base64Encode, i.bytes)},
      ],
    });
    return PhotoRecognition(
      // [withUndecided]: the backend keeps 待定 cells beside the rows.
      rows: normalizeImportRows(
        withUndecided(d['rows'] as List<dynamic>? ?? const [], d['undecided'] as List<dynamic>?),
      ),
      // Not there from a backend that does not read events yet.
      calendarEvents: d['calendarEvents'] as List<dynamic>? ?? const [],
    );
  }

  @override
  Future<String> prompt(String serviceType) async =>
      // [undecided]: this app reads ["待定"] as nobody yet, not a blank cell.
      (await _c._call('photoPrompt', {'serviceType': serviceType, 'undecided': true}))['prompt'] as String;
}

/// [OfferingData] of a [FirestoreChurchData].
class _FirestoreOffering implements OfferingData {
  _FirestoreOffering(this._c);

  final FirestoreChurchData _c;

  DocumentReference<Json> _state(String key) => _c._col('offerings').doc(key);

  Query<Json> _days(String key, String sub, Day? from) {
    final days = _state(key).collection(sub);
    return from == null ? days : days.where(FieldPath.documentId, isGreaterThanOrEqualTo: from.key);
  }

  @override
  Stream<OfferingSettings?> settings() =>
      _c._col('settings').doc('offering').live().map((s) => offeringSettingsFromJson(s.data())).distinct().translated();

  @override
  Future<void> saveSettings(OfferingSettings settings) {
    final ref = _c._col('settings').doc('offering');
    return _c._write(ref, (tx) => tx.set(ref, offeringSettingsToJson(settings)));
  }

  @override
  Future<void> setTypeRemoved(String id, {required bool removed}) {
    final ref = _c._col('settings').doc('offering');
    return _c._transaction((tx) async {
      final now = offeringSettingsFromJson((await tx.get(ref)).data());
      if (now == null) throw const CloudException(CloudErrorCode.conflict);
      final next = now.withRemoved(id, removed: removed);
      if (next.overfull) throw const CloudException(CloudErrorCode.conflict);
      tx.set(ref, offeringSettingsToJson(next));
    });
  }

  @override
  Stream<List<String>> fillers(String key) =>
      _state(key).live().map((s) => offeringFillersFromJson(s.data())).distinct(listEquals).translated();

  @override
  Future<void> saveFillers(String key, List<String> fillers) {
    final ref = _state(key);
    return _c._write(
      ref,
      (tx) => tx.set(ref, {'fillers': fillers, 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true)),
    );
  }

  @override
  Stream<List<AttendancePause>> pauses(String key) =>
      _state(key).live().map((s) => attendancePausesFromJson(s.data())).distinct(listEquals).translated();

  @override
  Future<void> savePauses(String key, List<AttendancePause> pauses) {
    final ref = _state(key);
    return _c._write(
      ref,
      (tx) => tx.set(ref, {
        ...attendancePausesToJson(pauses),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true)),
    );
  }

  @override
  Stream<Map<Day, OfferingFilled>> filled(String key, {Day? from}) => _days(key, 'filled', from)
      .live()
      .map((snap) {
        final out = <Day, OfferingFilled>{};
        for (final d in snap.docs) {
          final day = Day.tryParse(d.id);
          if (day != null) {
            out[day] = OfferingFilled(day: day, none: d.data()['none'] == true, by: d.data()['by'] as String? ?? '');
          }
        }
        return out;
      })
      .distinct(mapEquals)
      .translated();

  @override
  Stream<Map<Day, OfferingDay>> days(String key, {Day? from}) => _days(key, 'days', from)
      .live()
      .map(
        (snap) => {
          for (final d in snap.docs) ?Day.tryParse(d.id): offeringDayFromJson(d.data()),
        },
      )
      .distinct(mapEquals)
      .translated();

  @override
  Future<OfferingDay?> day(String key, Day day) => _guard(() async {
    final data = (await _state(key).collection('days').doc(day.key).get()).data();
    return data == null ? null : offeringDayFromJson(data);
  });

  @override
  Future<Map<Day, OfferingDay>> week(String key) async {
    final answer = await _c._call('readOffering', {'key': key});
    return {
      for (final d in (answer['days'] as List?) ?? const [])
        if (d is Map && Day.tryParse(d['day'] as String?) != null)
          Day.tryParse(d['day'] as String?)!: offeringDayFromJson(Map<String, Object?>.from(d)),
    };
  }

  @override
  Future<void> save(String key, Day day, OfferingDay? value) => _c._call('fillOffering', {
    'key': key,
    'day': day.key,
    if (value == null) 'clear': true else ...offeringDayToCall(value),
  });

  @override
  Future<Reminded> remind(String key, Day day) async {
    final d = await _c._call('remindOffering', {'key': key, 'day': day.key});
    return (people: (d['people'] as num?)?.toInt() ?? 0, late: d['late'] == true);
  }
}

/// [AttendanceData] of a [FirestoreChurchData].
class _FirestoreAttendance implements AttendanceData {
  _FirestoreAttendance(this._c);

  final FirestoreChurchData _c;

  @override
  Stream<AttendanceRecord> watch(String key, {Day? from}) => _latestOfBoth(
    _c
        ._col('attendance')
        .doc(key)
        .live()
        .map(
          (s) => AttendanceRecord(
            pauses: attendancePausesFromJson(s.data()),
            time: key.startsWith('service:')
                ? serviceTimeFromJson(s.data())
                : key.startsWith('ministry:')
                ? meetingTimeFromJson(s.data())
                : null,
            fillers: attendanceFillersFromJson(s.data()),
            fillerDuties: attendanceFillerDutiesFromJson(s.data()),
            leadsOff: attendanceLeadsOffFromJson(s.data()),
            moves: attendanceMovesFromJson(s.data()),
          ),
        ),
    _attendanceDays(key, from).live().map(
      (snap) => {
        for (final d in snap.docs)
          if ((Day.tryParse(d.id), attendanceDayFromJson(d.data())) case (final day?, final value?)) day: value,
      },
    ),
    (group, days) => group.copyWith(days: days),
  ).translated();

  @override
  Stream<List<String>> watchFillerDuties(String key) => key.startsWith('service:')
      ? _c
            ._col('attendance')
            .doc(key)
            .live()
            .map((s) => attendanceFillerDutiesFromJson(s.data()))
            .distinct(listEquals)
            .translated()
      : Stream.value(const <String>[]);

  /// Group [key]'s days, from [from] on: named by day (yyyy-MM-dd), so in
  /// order by name.
  Query<Json> _attendanceDays(String key, Day? from) {
    final days = _c._col('attendance').doc(key).collection('days');
    return from == null ? days : days.where(FieldPath.documentId, isGreaterThanOrEqualTo: from.key);
  }

  @override
  Stream<Set<String>> mine() => _c
      ._col('attendance')
      .where('fillers', arrayContains: _c._calls._auth.currentUser?.uid ?? '')
      .live()
      .map((snap) => {for (final d in snap.docs) d.id})
      .translated();

  @override
  Future<void> saveFillers(
    String key,
    List<String> fillers, {
    List<String> duties = const [],
    List<String>? leadsOff,
  }) {
    final ref = _c._col('attendance').doc(key);
    // Only a service names 服事項目; the rules allow no other group's.
    return _c._write(
      ref,
      (tx) => tx.set(ref, {
        'fillers': fillers,
        if (key.startsWith('service:')) 'fillerDuties': duties,
        // Left as it is when not given: an older call does not clear it.
        'leadsOff': ?leadsOff,
      }, SetOptions(merge: true)),
    );
  }

  @override
  Future<void> saveMeetingTime(String key, MeetingTime time) {
    if (!key.startsWith('ministry:')) throw ArgumentError.value(key, 'key', 'only a 事工 keeps its 聚會時間 here');
    final ref = _c._col('attendance').doc(key);
    return _c._write(
      ref,
      (tx) => tx.set(ref, {
        for (final f in const ['weekday', 'every', 'startsOn', 'monthWeeks']) f: FieldValue.delete(),
        ...meetingTimeToJson(time),
      }, SetOptions(merge: true)),
    );
  }

  @override
  Stream<List<Gathering>> gatherings() => _c
      ._col('gatherings')
      .live()
      .map(
        (snap) =>
            [for (final d in snap.docs) gatheringFromJson(d.id, d.data())]..sort((a, b) => byOrder(a.place, b.place)),
      )
      .translated();

  @override
  Future<String> saveGathering(Gathering gathering) async {
    final ref = gathering.id.isEmpty ? _c._col('gatherings').doc() : _c._col('gatherings').doc(gathering.id);
    await _c._transaction((tx) async {
      // Where it is, as it is now: dragged meanwhile, it stays so. Gone (deleted, then 復原):
      // where it was, as [gathering] has it.
      final order = (await tx.get(ref)).data()?['order'] ?? gathering.order;
      tx.set(ref, {
        ...gatheringToJson(gathering.copyWith(name: gathering.name.trim())),
        'order': ?(order is num ? order.toInt() : null),
      });
    });
    return ref.id;
  }

  @override
  Future<void> orderGatherings(List<String> ids) async {
    // The rules allow no further place.
    if (ids.length > Limits.ordered) throw const CloudException(CloudErrorCode.permissionDenied);
    // Every one of them, as they are now: one added or gone meanwhile is a conflict.
    final now = {for (final d in (await _c._col('gatherings').get()).docs) d.id};
    if (ids.length != now.length || !setEquals(ids.toSet(), now)) throw const CloudException(CloudErrorCode.conflict);
    await _c._transaction((tx) async {
      final refs = [for (final id in ids) _c._col('gatherings').doc(id)];
      for (final ref in refs) {
        if (!(await tx.get(ref)).exists) throw const CloudException(CloudErrorCode.conflict);
      }
      for (final (i, ref) in refs.indexed) {
        tx.update(ref, {'order': i});
      }
    });
  }

  @override
  Future<void> deleteGathering(String id) {
    final ref = _c._col('gatherings').doc(id);
    return _c._write(ref, (tx) => tx.delete(ref));
  }

  @override
  Future<void> save(String key, Day day, AttendanceDay? value) {
    final ref = _c._col('attendance').doc(key).collection('days').doc(day.key);
    final uid = _c._calls._auth.currentUser?.uid ?? '';
    return _c
        ._write(ref, (tx) => value == null ? tx.delete(ref) : tx.set(ref, attendanceDayToJson(value, uid)))
        .onError<CloudException>((e, _) async {
          // Not one the rules know to fill it in: on a duty the service names
          // that day, the backend looks at the roster (a rule cannot, within
          // its limits).
          if (e.code != CloudErrorCode.permissionDenied || !key.startsWith('service:')) throw e;
          await _c._call('fillAttendanceByDuty', {
            'key': key,
            'day': day.key,
            if (value == null) 'clear': true else ...attendanceDayToCall(value),
          });
        });
  }

  @override
  Future<void> saveTogether(String key, Day day, AttendanceDay value) => _c._call('fillAttendanceTogether', {
    'key': key,
    'day': day.key,
    ...attendanceDayToCall(value),
    'together': value.together,
  });

  @override
  Future<void> savePauses(String key, List<AttendancePause> pauses) {
    final ref = _c._col('attendance').doc(key);
    return _c._write(ref, (tx) => tx.set(ref, attendancePausesToJson(pauses), SetOptions(merge: true)));
  }

  @override
  Future<void> saveMoves(String key, Map<Day, Day> moves, {required Map<Day, Day> before}) {
    final ref = _c._col('attendance').doc(key);
    // The whole map: merged, it would keep the moves taken out.
    return _c._transaction((tx) async {
      final saved = attendanceMovesFromJson((await tx.get(ref)).data());
      // Saved already: this change sent before, its answer lost.
      if (mapEquals(saved, moves)) return;
      if (!mapEquals(saved, before)) throw const CloudException(CloudErrorCode.conflict);
      tx.set(ref, attendanceMovesToJson(moves), SetOptions(mergeFields: ['moves']));
    });
  }

  @override
  Future<int> remind(String key, Day day) async {
    final d = await _c._call('remindAttendance', {'key': key, 'day': day.key});
    return (d['people'] as num?)?.toInt() ?? 0;
  }
}

/// [ReadOnceData] of a [FirestoreChurchData].
class _FirestoreShareSnapshots implements ShareSnapshotData {
  _FirestoreShareSnapshots(this._c);

  final FirestoreChurchData _c;

  DocumentReference<Json> _doc(String id) => _c._col('shareSnapshots').doc(id);

  @override
  Future<ShareSnapshot?> last(String service, Day month) =>
      _guard(() async => _of((await _doc(SharedMonth.idFor(service, month)).get()).data()));

  static ShareSnapshot? _of(Json? data) {
    final shared = data == null ? null : SharedMonth.fromJson(data);
    final at = data?['sharedAt'];
    if (shared == null || at is! Timestamp) return null;
    return ShareSnapshot(month: shared, at: at.toDate(), by: '${data!['by'] ?? ''}');
  }

  @override
  Future<void> keep(SharedMonth month, {required bool whole}) {
    final ref = _doc(month.id);
    final uid = _c._calls._auth.currentUser?.uid ?? '';
    return _c._transaction((tx) async {
      final kept = month.keptOver(_of((await tx.get(ref)).data()), whole: whole);
      tx.set(ref, {...kept.toJson(), 'sharedAt': FieldValue.serverTimestamp(), 'by': uid});
    });
  }
}

class _FirestoreReadOnce implements ReadOnceData {
  _FirestoreReadOnce(this._c);

  final FirestoreChurchData _c;

  // One-off reads go to the server when online: a listener's first
  // snapshot may come from the offline cache and miss documents.
  static const _server = GetOptions(source: Source.server);

  @override
  Future<Member?> member(String uid) => _guard(() async {
    final d = await _c._col('members').doc(uid).get(_server);
    return d.exists ? memberFromJson(uid, d.data()!) : null;
  });

  @override
  Future<Church?> church() => _guard(() async {
    final d = await _c._church.get(_server);
    return d.exists ? churchFromJson(d.id, d.data()!) : null;
  });

  @override
  Future<OfferingSettings?> offeringSettings() => _guard(() async {
    final d = await _c._col('settings').doc('offering').get(_server);
    return offeringSettingsFromJson(d.data());
  });

  @override
  Future<List<Member>> members() => _guard(() async {
    final snap = await _c._col('members').get();
    return [for (final d in snap.docs) memberFromJson(d.id, d.data())];
  });

  @override
  Future<List<PendingMember>> pendingMembers() => _guard(() async {
    final snap = await _c._col('pendingMembers').get();
    return [for (final d in snap.docs) pendingMemberFromJson(d.id, d.data())];
  });

  @override
  Future<List<Roster>> rosters() => _guard(() async {
    final snap = await _c._col('rosters').get();
    return [for (final d in snap.docs) ?rosterFromJson(d.data())];
  });

  @override
  Future<Map<String, StaffOrder>> staffOrders() => _guard(() async {
    final snap = await _c._col('staff_orders').get();
    return {for (final d in snap.docs) d.id: StaffOrder.fromJson(d.data())};
  });
}

const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

typedef _DecodedRosterSnapshot = ({Map<String, Roster?> rosters, ({Object error, StackTrace stack})? failure});

/// Keeps only decoded rosters, per query subscription, not a second JSON copy.
/// Queries still read every matching document; only unchanged conversion work
/// is avoided. The complete snapshot supplies membership and source order.
Stream<_DecodedRosterSnapshot> _decodedRosters(Query<Json> query) {
  var previous = <String, Roster?>{};
  final serverReads = _serverReads[query.firestore] == true;
  late final StreamController<_DecodedRosterSnapshot> out;
  StreamSubscription<_DecodedRosterSnapshot>? sub;
  out = StreamController<_DecodedRosterSnapshot>(
    onListen: () {
      sub = retryRefused(
        () {
          // A retried listener starts its own docChanges baseline.
          previous = {};
          return query
              .snapshots(includeMetadataChanges: serverReads)
              .map<_DecodedRosterSnapshot?>((snapshot) {
                try {
                  final docs = snapshot.docs;
                  final changes = snapshot.docChanges;
                  // A full replacement already has to convert everything. Do
                  // not deep-compare all duties merely to reuse its objects.
                  final replaceAll = docs.length > 1 && changes.length >= docs.length;
                  final changed = replaceAll ? const <String>{} : {for (final change in changes) change.doc.id};
                  final next = <String, Roster?>{};
                  for (final doc in docs) {
                    if (replaceAll) {
                      next[doc.id] = rosterFromJson(doc.data());
                      continue;
                    }
                    final before = previous[doc.id];
                    final value = previous.containsKey(doc.id) && !changed.contains(doc.id)
                        ? before
                        : rosterFromJson(doc.data());
                    // Check identity first for untouched documents, and cheap
                    // event tags before deep duty equality on bulk tag edits.
                    final same =
                        identical(value, before) ||
                        (value != null && before != null && listEquals(value.events, before.events) && value == before);
                    next[doc.id] = same ? before : value;
                  }
                  previous = next;
                  // Reconcile cache snapshots too: the server acknowledgement
                  // may contain no changes relative to the suppressed cache.
                  return serverReads && snapshot.metadata.isFromCache ? null : (rosters: next, failure: null);
                } catch (error, stack) {
                  // SDK changes advanced even when this snapshot failed to
                  // decode. The next snapshot must rebuild its whole baseline.
                  previous = {};
                  // Server-only reads never exposed cache decoding failures.
                  if (serverReads && snapshot.metadata.isFromCache) return null;
                  // Keep the failed source, not its last successful data: an
                  // update of the other query cannot make this decode succeed.
                  return (rosters: const <String, Roster?>{}, failure: (error: error, stack: stack));
                }
              })
              .where((value) => value != null)
              .cast<_DecodedRosterSnapshot>();
        },
        isRefused: _refused,
      ).listen(out.add, onError: out.addError, onDone: out.close);
    },
    onPause: () => sub?.pause(),
    onResume: () => sub?.resume(),
    onCancel: () async {
      previous = {};
      final stopping = sub;
      sub = null;
      await stopping?.cancel();
    },
  );
  return out.stream;
}

/// Reuses an unchanged sorted result without changing the two queries' merge
/// order: a valid day-query entry wins; a null one leaves the event fallback.
class _MergedRosters {
  Map<String, Roster> _previous = {};
  List<Roster> _sorted = [];

  List<Roster> combine(_DecodedRosterSnapshot days, _DecodedRosterSnapshot events) {
    // Events were decoded first in the original raw-snapshot merge.
    final failure = events.failure ?? days.failure;
    if (failure != null) Error.throwWithStackTrace(failure.error, failure.stack);
    final next = {
      for (final source in [events.rosters, days.rosters])
        for (final entry in source.entries) entry.key: ?entry.value,
    };
    var unchanged = next.length == _previous.length;
    final oldKeys = _previous.keys.iterator;
    if (unchanged) {
      for (final entry in next.entries) {
        if (!oldKeys.moveNext() || oldKeys.current != entry.key || !identical(_previous[entry.key], entry.value)) {
          unchanged = false;
          break;
        }
      }
    }
    if (unchanged) return _sorted;
    _previous = next;
    return _sorted = next.values.toList()..sort((a, b) => a.day.compareTo(b.day));
  }

  void clear() {
    _previous = {};
    _sorted = [];
  }
}

/// The latest of [a] and [b] together, once each has given one.
Stream<R> _latestOfBoth<A, B, R>(
  Stream<A> a,
  Stream<B> b,
  R Function(A a, B b) combine, {
  void Function()? onCancel,
}) {
  late final StreamController<R> out;
  StreamSubscription<A>? subA;
  StreamSubscription<B>? subB;
  (A,)? lastA;
  (B,)? lastB;
  void emit() {
    if (lastA case (final x,)) {
      if (lastB case (final y,)) {
        try {
          out.add(combine(x, y));
        } catch (error, stack) {
          out.addError(error, stack);
        }
      }
    }
  }

  out = StreamController<R>(
    onListen: () {
      var open = 2;
      void done() {
        if (--open == 0) out.close();
      }

      subA = a.listen(
        (v) {
          lastA = (v,);
          emit();
        },
        onError: out.addError,
        onDone: done,
      );
      subB = b.listen(
        (v) {
          lastB = (v,);
          emit();
        },
        onError: out.addError,
        onDone: done,
      );
    },
    onPause: () {
      subA?.pause();
      subB?.pause();
    },
    onResume: () {
      subA?.resume();
      subB?.resume();
    },
    onCancel: () async {
      lastA = null;
      lastB = null;
      onCancel?.call();
      final stoppingA = subA;
      final stoppingB = subB;
      subA = null;
      subB = null;
      await Future.wait<void>([?stoppingA?.cancel(), ?stoppingB?.cancel()]);
    },
  );
  return out.stream;
}

/// 10 characters from a 32-letter alphabet without look-alikes (0/O, 1/I):
/// 50 bits, enough that guessing a live invite is not practical.
String randomInviteCode() {
  final rng = Random.secure();
  return List.generate(
    10,
    (_) => _alphabet[rng.nextInt(_alphabet.length)],
  ).join();
}

// ---------------------------------------------------------------- functions

/// Errors from Firestore, Storage and Cloud Functions as [CloudException]s:
/// a direct write the rules refuse gives the code a function refusing it
/// would give.
CloudException _cloudError(FirebaseException e) => switch (e) {
  FirebaseFunctionsException() => _Callables.translate(e),
  // Storage says unauthorized where Firestore says permission-denied.
  FirebaseException(code: 'unauthorized') => const CloudException(CloudErrorCode.permissionDenied),
  _ => CloudException(_codeFor(e.code)),
};

/// What a Firebase error code means, when no reason of ours came with it.
CloudErrorCode _codeFor(String code) => switch (code) {
  'permission-denied' || 'unauthenticated' => CloudErrorCode.permissionDenied,
  // Storage gives up retrying with retry-limit-exceeded: no connection.
  'unavailable' || 'deadline-exceeded' || 'retry-limit-exceeded' => CloudErrorCode.unavailable,
  'resource-exhausted' => CloudErrorCode.quotaExceeded,
  'aborted' || 'already-exists' => CloudErrorCode.conflict,
  _ => CloudErrorCode.unknown,
};

String get _platformName => kIsWeb ? 'web' : defaultTargetPlatform.name;

/// Says once, to Crashlytics, that a save ended as permissionDenied. [source]
/// is `uid-check` for our own check, else the SDK's code.
void _reportDenied(fa.FirebaseAuth auth, String? uid, String source) {
  try {
    final user = auth.currentUser;
    final providers = [for (final p in user?.providerData ?? const <fa.UserInfo>[]) p.providerId];
    PermissionDeniedReporter.report(
      source == 'uid-check'
          ? PermissionDeniedReport.uidCheck(
              signedIn: user != null,
              uidChanged: uid != null && user?.uid != uid,
              providers: providers,
              platform: _platformName,
            )
          : PermissionDeniedReport.sdk(
              code: source,
              signedIn: user != null,
              providers: providers,
              platform: _platformName,
            ),
    );
  } catch (_) {}
}

/// Transactions are online-only (unlike set/update/delete and write batches).
/// Callbacks stage Firestore writes only: no random IDs, clock reads, network
/// calls, notifications or application mutations that could repeat on retry.
Future<T> _onlineTransaction<T>(
  FirebaseFirestore db,
  fa.FirebaseAuth auth,
  TransportConnectivity connectivity,
  Future<T> Function(Transaction tx) update, {
  bool reportDenied = false,
}) {
  final uid = auth.currentUser?.uid;
  return _online(connectivity, () async {
    // On the web, what the callback throws comes back wrapped in a JS
    // error and loses its type. Keep the last attempt's failure (a retry
    // starts clean) and rethrow it as it was.
    Object? failure;
    StackTrace? failureStack;
    var uidRefused = false;
    try {
      return await db.runTransaction((tx) async {
        failure = null;
        uidRefused = false;
        try {
          if (uid == null || auth.currentUser?.uid != uid) {
            uidRefused = true;
            throw const CloudException(CloudErrorCode.permissionDenied);
          }
          final result = await update(tx);
          if (auth.currentUser?.uid != uid) {
            uidRefused = true;
            throw const CloudException(CloudErrorCode.permissionDenied);
          }
          return result;
        } catch (e, stack) {
          failure = e;
          failureStack = stack;
          rethrow;
        }
      });
    } catch (_) {
      final original = failure;
      if (original == null) rethrow;
      if (reportDenied) {
        // Once per call, whatever the retries did.
        if (uidRefused) {
          _reportDenied(auth, uid, 'uid-check');
        } else if (original is FirebaseException &&
            (original.code == 'permission-denied' || original.code == 'unauthenticated')) {
          _reportDenied(auth, uid, original.code);
        }
      }
      Error.throwWithStackTrace(original is FirebaseException ? _cloudError(original) : original, failureStack!);
    }
  }, write: true);
}

/// A function's own refusal, unavailable included (Gemini down, say): not
/// the app being offline.
class _Answered implements Exception {
  const _Answered(this.error);

  final CloudException error;
}

Future<T> _online<T>(TransportConnectivity connectivity, Future<T> Function() op, {bool write = false}) async {
  final release = write ? connectivity.beginWrite() : null;
  try {
    connectivity.requireBrowserOnline();
    final result = await _guard(op);
    connectivity.observe(true);
    return result;
  } on _Answered catch (answered, stack) {
    connectivity.observe(true);
    Error.throwWithStackTrace(answered.error, stack);
  } on CloudException catch (error) {
    if (error.code == CloudErrorCode.unavailable) {
      connectivity.observe(false);
      throw offlineReadOnly;
    }
    connectivity.observe(true);
    rethrow;
  } finally {
    release?.call();
  }
}

/// Runs a Firestore or Storage operation, its errors as [CloudException]s.
Future<T> _guard<T>(Future<T> Function() op) async {
  try {
    return await op();
  } on FirebaseException catch (e, stack) {
    Error.throwWithStackTrace(_cloudError(e), stack);
  }
}

extension _Translated<T> on Stream<T> {
  /// This stream, its Firestore errors as [CloudException]s.
  Stream<T> translated() => handleError(
    (Object e, StackTrace stack) => Error.throwWithStackTrace(_cloudError(e as FirebaseException), stack),
    test: (e) => e is FirebaseException,
  );
}

Map<String, Object?> _asMap(Object? data) => data is Map ? Map<String, Object?>.from(data) : const {};

/// Calls Cloud Functions, their errors as [CloudException]s.
class _Callables {
  _Callables(this._functions, this._auth, this._connectivity);

  final FirebaseFunctions _functions;
  final fa.FirebaseAuth _auth;
  final TransportConnectivity _connectivity;

  Future<Object?> call(String name, [Map<String, Object?>? data]) async {
    const reads = {
      'previewInvite',
      'coverCandidates',
      'swapCandidates',
      'notificationsOff',
      'pendingClaims',
      'churchPreview',
      'movePreview',
      'calendarList',
      'calendarEvents',
      'calendarPast',
      'photoQuota',
      'photoPrompt',
      'adminSearchChurches',
      'adminChurches',
      'adminChurchMembers',
      'adminStats',
      'adminFunding',
    };
    final release = reads.contains(name) ? null : _connectivity.beginWrite();
    try {
      try {
        return await _callOnce(name, data);
      } on CloudException catch (e) {
        if (e.code != CloudErrorCode.unverifiedEmail || !await _verifiedNow()) rethrow;
        return await _callOnce(name, data);
      }
    } finally {
      release?.call();
    }
  }

  /// Functions that may take longer than the 60 seconds a call waits by
  /// default: as long as each may run (functions/src/index.ts), and a bit.
  /// recognizeRoster adds the time its files take to upload.
  /// Recognizing a photo takes 20 to 60 seconds; waiting less said 離線中
  /// while the photo was still being read, and counted.
  static const _waits = {
    'recognizeRoster': Duration(seconds: 190),
    'movePreview': Duration(seconds: 310),
    'moveCommit': Duration(seconds: 310),
  };

  Future<Object?> _callOnce(String name, Map<String, Object?>? data) => _online(_connectivity, () async {
    try {
      var wait = _waits[name];
      // Up to 20 MB of file, about 27 MB as sent: minutes on a slow line.
      if (data case {'images': final List<Object?> images} when wait != null) {
        wait = waitWithUpload(wait, images.fold(0, (total, i) => total + ((i as Map)['data'] as String).length));
      }
      final callable = wait == null
          ? _functions.httpsCallable(name)
          : _functions.httpsCallable(name, options: HttpsCallableOptions(timeout: wait));
      final result = await callable.call<Object?>(data);
      return result.data;
    } on FirebaseFunctionsException catch (e) {
      final error = translate(e);
      // The function answered: whatever it says, the app is online.
      if (e.details case {'reason': String _}) throw _Answered(error);
      throw error;
    }
  });

  /// When each function was last warmed up. An instance stays up for about
  /// 15 minutes after its last call.
  final _warmed = <String, DateTime>{};

  /// Sends each of [names] a call it answers at once (functions/src/index.ts),
  /// which starts an instance if none is up. Not more than every 5 minutes,
  /// and never failing.
  void warm(List<String> names) {
    final now = DateTime.now();
    for (final name in names) {
      final last = _warmed[name];
      if (last != null && now.difference(last) < const Duration(minutes: 5)) continue;
      _warmed[name] = now;
      unawaited(
        _functions
            .httpsCallable(name)
            .call<Object?>({'warmup': true})
            .then(
              (_) {},
              // Offline, say: the next page may try again.
              onError: (Object _) {
                _warmed.remove(name);
              },
            ),
      );
    }
  }

  /// Reloads the account and, when its email is verified, refreshes the ID
  /// token so the next call carries it.
  Future<bool> _verifiedNow() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    try {
      await user.reload();
    } on fa.FirebaseAuthException {
      return false; // Offline: the unverified answer stands.
    }
    if (_auth.currentUser?.emailVerified != true) return false;
    await _auth.currentUser?.getIdToken(true);
    return true;
  }

  /// The reason the function gave, else what its error code means.
  static CloudException translate(FirebaseFunctionsException e) {
    final details = e.details;
    final reason = details is Map ? details['reason'] : null;
    final detail = details is Map ? details['detail'] : null;
    for (final code in CloudErrorCode.values) {
      if (code.name == reason) {
        return CloudException(
          code,
          reason: CloudReason.values.where((r) => r.name == detail).firstOrNull,
          churches: detail is List ? [for (final c in detail) '$c'] : const [],
        );
      }
    }
    return CloudException(_codeFor(e.code));
  }

  /// Sends an error report once, never failing.
  Future<void> report(Map<String, Object?> data) async {
    try {
      await _functions.httpsCallable('logClientError').call<Object?>(data);
    } catch (_) {
      // Error reporting must never cause another error.
    }
  }
}

class FirebaseCloudApi implements CloudApi {
  FirebaseCloudApi._(this._calls, this._storage, this._auth);

  final _Callables _calls;
  final FirebaseStorage _storage;
  final fa.FirebaseAuth _auth;

  Future<Object?> _call(String name, [Map<String, Object?>? data]) => _calls.call(name, data);

  @override
  Future<String> createChurch(
    String name, {
    ChurchTimeZone timeZone = ChurchTimeZone.fallback,
    AppLanguage? language,
    HolidayCountry? country,
  }) async =>
      _asMap(
            await _call('createChurch', {
              'name': name,
              'timeZone': timeZone.id,
              'language': ?language?.tag,
              'country': ?country?.code,
            }),
          )['churchId']
          as String;

  @override
  Future<void> setHeardFrom(String churchId, HeardFrom answer) async {
    await _call('setHeardFrom', {'churchId': churchId, 'answer': answer.code});
  }

  @override
  Future<Invite> previewInvite(String code) async {
    final data = _asMap(await _call('previewInvite', {'code': code}));
    return Invite(
      code: code,
      churchId: data['churchId'] as String,
      churchName: data['churchName'] as String,
      expiresAt: DateTime.fromMillisecondsSinceEpoch(
        (data['expiresAt'] as num).toInt(),
      ),
    );
  }

  @override
  Future<String> invitedChurchName(String code) async =>
      _asMap(await _call('previewInvite', {'code': code}))['churchName'] as String? ?? '';

  @override
  Future<String> redeemInvite(String code) async =>
      _asMap(await _call('redeemInvite', {'code': code}))['churchId'] as String;

  @override
  Future<void> deleteAccount() => _call('deleteAccount');

  @override
  Future<String> uploadMoveFile(List<int> bytes) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw const CloudException(CloudErrorCode.permissionDenied);
    final path = 'moves/$uid/${DateTime.now().millisecondsSinceEpoch}.json';
    await _online(
      _calls._connectivity,
      () => _storage
          .ref(path)
          .putData(
            Uint8List.fromList(bytes),
            SettableMetadata(contentType: 'application/json'),
          ),
      write: true,
    );
    return path;
  }

  @override
  Future<MovePreview> movePreview(String path) async {
    final d = _asMap(await _call('movePreview', {'path': path}));
    return MovePreview(
      members: (d['members'] as num?)?.toInt() ?? 0,
      rosters: (d['rosters'] as num?)?.toInt() ?? 0,
      skippedRosters: (d['skippedRosters'] as num?)?.toInt() ?? 0,
      services: [
        for (final s in d['services'] as List<dynamic>? ?? const [])
          if (s is Map) s['name'] as String? ?? '',
      ],
      people: [
        for (final p in d['people'] as List<dynamic>? ?? const [])
          if (p is Map)
            MovePerson(id: p['id'] as String, name: p['name'] as String? ?? '', email: p['email'] as String? ?? ''),
      ],
    );
  }

  @override
  Future<String> moveCommit(
    String path, {
    required String churchName,
    String? me,
    ChurchTimeZone timeZone = ChurchTimeZone.fallback,
    AppLanguage? language,
  }) async =>
      _asMap(
            await _call('moveCommit', {
              'path': path,
              'churchName': churchName,
              'me': me,
              'timeZone': timeZone.id,
              'language': ?language?.tag,
            }),
          )['churchId']
          as String;

  @override
  Future<List<PendingClaim>> pendingClaims() async {
    final d = _asMap(await _call('pendingClaims'));
    return [
      for (final c in d['claims'] as List<dynamic>? ?? const [])
        if (c is Map)
          PendingClaim(
            churchId: c['churchId'] as String,
            churchName: c['churchName'] as String? ?? '',
            pendingId: c['pendingId'] as String,
            name: c['name'] as String? ?? '',
            byName: c['byName'] == true,
            serves: claimServesFromJson(c['serves']),
          ),
    ];
  }

  @override
  Future<String> claimPending(String churchId, String pendingId) async =>
      _asMap(await _call('claimPending', {'churchId': churchId, 'pendingId': pendingId}))['churchId'] as String;

  @override
  Future<ChurchPreview> churchPreview(String churchId) async {
    final d = _asMap(await _call('churchPreview', {'churchId': churchId}));
    final logo = d['logoPath'];
    return ChurchPreview(
      id: churchId,
      name: d['name'] as String? ?? '',
      // Served by the church page on the hosting origin.
      logoUrl: logo is String ? '${Env.current.webOrigin}$logo' : null,
      takesJoinRequests: d['takesJoinRequests'] == true,
      joinRequest: JoinRequestState.values.where((s) => s.name == d['joinRequest']).firstOrNull,
      member: d['member'] == true,
    );
  }

  @override
  Future<bool> requestToJoin(String churchId, {String note = ''}) async =>
      _asMap(await _call('requestToJoin', {'churchId': churchId, if (note.isNotEmpty) 'note': note}))['member'] == true;

  @override
  Future<void> withdrawJoinRequest(String churchId) => _call('withdrawJoinRequest', {'churchId': churchId});

  @override
  Future<List<ChurchSummary>> adminSearchChurches(String query) async =>
      churchSummariesFromJson(_asMap(await _call('adminSearchChurches', {'query': query})));

  @override
  Future<ChurchPage> adminChurches({String? after}) async =>
      churchPageFromJson(_asMap(await _call('adminChurches', {'after': ?after})));

  @override
  Future<void> adminRenameChurch(String churchId, String name) =>
      _call('adminRenameChurch', {'churchId': churchId, 'name': name});

  @override
  Future<List<Member>> adminChurchMembers(String churchId) async =>
      churchMembersFromJson(_asMap(await _call('adminChurchMembers', {'churchId': churchId})));

  @override
  Future<void> adminTransferAdmin(String churchId, String uid, {List<Identity> identities = const [AdminIdentity()]}) =>
      _call('adminTransferAdmin', {
        'churchId': churchId,
        'uid': uid,
        'identities': [for (final i in identities) i.toJson()],
      });

  @override
  Future<List<Identity>> adminRevokeAdmin(String churchId, String uid) async {
    final d = _asMap(await _call('adminRevokeAdmin', {'churchId': churchId, 'uid': uid}));
    return [for (final j in d['removed'] as List<Object?>? ?? const []) ?Identity.fromJson(j)];
  }

  @override
  Future<void> adminSetStatus(String churchId, ChurchStatus status) =>
      _call('adminSetStatus', {'churchId': churchId, 'status': status.name});

  @override
  Future<List<DailyStats>> adminStats({int days = 30}) async =>
      dailyStatsFromJson(_asMap(await _call('adminStats', {'days': days})));

  @override
  Future<FundingOverview> adminFunding() async => fundingOverviewFromJson(_asMap(await _call('adminFunding')));

  @override
  Future<void> adminSetFundingCosts(List<CostItem> items) => _call('adminSetFundingCosts', {
    'items': [for (final i in items) costItemToJson(i)],
  });

  @override
  Future<OnlinePayment> adminRefundOnlineSupport(String orderNo, {required bool refunded}) async {
    final d = _asMap(await _call('adminRefundOnlineSupport', {'orderNo': orderNo, 'refunded': refunded}));
    return (
      amount: (d['amountTwd'] as num).round(),
      month: d['month'] as String,
      alreadyRefunded: d['already'] == true,
    );
  }

  @override
  Future<void> logError({
    required String message,
    required String stack,
    String? churchId,
    String? screen,
    String? during,
    String? library,
    bool fatal = false,
    String? agent,
    String? trail,
    String? memory,
    String? version,
  }) => _calls.report({
    'message': message,
    'stack': stack,
    'churchId': ?churchId,
    'screen': ?screen,
    'during': ?during,
    'library': ?library,
    'fatal': fatal,
    if (agent != null && agent.isNotEmpty) 'agent': agent,
    'trail': ?trail,
    'memory': ?memory,
    'version': ?version,
  });
}

/// Name of the FirebaseApp [_idTokenAside] signs in on.
const _asideApp = 'adopt';

/// Signs in with [credential] on a FirebaseApp of its own, configured as
/// [main], and gives the Firebase ID token of the account it signs in to;
/// the account signed in on [main] stays signed in. That app is signed out
/// and deleted after, whatever happens.
///
/// For a credential Firebase's error on a phone gives only a handle to:
/// firebase_auth keeps it in a map shared by every FirebaseApp
/// (FLTFirebaseAuthPlugin.credentialsMap on iOS,
/// FlutterFirebaseAuthPlugin.authCredentials on Android).
Future<String?> _idTokenAside(FirebaseApp main, fa.AuthCredential credential, {required bool emulator}) async {
  // One left behind by an attempt cut short is used as it is.
  final app =
      Firebase.apps.where((a) => a.name == _asideApp).firstOrNull ??
      await Firebase.initializeApp(name: _asideApp, options: main.options);
  final auth = fa.FirebaseAuth.instanceFor(app: app);
  try {
    if (emulator) await auth.useAuthEmulator(emulatorHost, EmulatorPorts.auth);
    if (auth.currentUser != null) await auth.signOut();
    final result = await auth.signInWithCredential(credential);
    return await result.user?.getIdToken();
  } finally {
    try {
      await auth.signOut();
    } catch (_) {}
    try {
      await app.delete();
    } catch (_) {}
  }
}
