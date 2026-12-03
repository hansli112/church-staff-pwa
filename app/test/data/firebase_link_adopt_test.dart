// FirebaseAuthGateway linking a Google or Apple account that is already an
// empty account of its own, on a phone: Firebase's error gives only a
// native handle to the credential, so the gateway signs in with it on a
// second FirebaseApp and hands the backend that account's Firebase ID
// token (adoptLink, firebaseIdToken).
import 'package:firebase_auth/firebase_auth.dart' as fa;
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/firebase/firebase_backend.dart';

/// What Firebase's error carries on iOS and Android: a handle (token) into
/// the plugin's native map, no ID token.
const _handle = fa.AuthCredential(providerId: 'apple.com', signInMethod: 'apple.com', token: 42);

void main() {
  late _User user;
  late List<Map<String, Object?>> adopted;
  late List<fa.AuthCredential> signedInAside;

  FirebaseAuthGateway gateway({
    Future<String?> Function(fa.AuthCredential)? aside,
    Future<Object?> Function(Map<String, Object?>)? adopt,
  }) => FirebaseAuthGateway(
    _Auth(user),
    adopt:
        adopt ??
        (data) async {
          adopted.add(data);
          return null;
        },
    signInAside:
        aside ??
        (credential) async {
          signedInAside.add(credential);
          return 'firebase-id-token';
        },
  );

  setUp(() {
    user = _User(fa.FirebaseAuthException(code: 'credential-already-in-use', credential: _handle));
    adopted = [];
    signedInAside = [];
  });

  test('signs in with the handle aside and hands the backend that account\'s Firebase ID token', () async {
    await gateway().linkApple();
    expect(signedInAside, [same(_handle)]);
    expect(adopted, [
      {'provider': 'apple.com', 'firebaseIdToken': 'firebase-id-token'},
    ]);
    expect(user.reloads, 1);
  });

  test('without a handle, refused as before, signing in nowhere', () async {
    user = _User(fa.FirebaseAuthException(code: 'credential-already-in-use'));
    await expectLater(gateway().linkApple(), throwsA(_code(AuthErrorCode.credentialInUse)));
    expect(signedInAside, isEmpty);
    expect(adopted, isEmpty);
  });

  test('a handle that does not sign in is refused as before, the backend not asked', () async {
    final link = gateway(aside: (_) async => throw fa.FirebaseAuthException(code: 'invalid-credential')).linkApple();
    await expectLater(link, throwsA(_code(AuthErrorCode.credentialInUse)));
    expect(adopted, isEmpty);
  });

  test('offline signing in aside is said as offline', () async {
    final link = gateway(
      aside: (_) async => throw fa.FirebaseAuthException(code: 'network-request-failed'),
    ).linkApple();
    await expectLater(link, throwsA(_code(AuthErrorCode.network)));
  });

  test('an account that is not empty, refused by the backend, is refused as before', () async {
    final link = gateway(adopt: (_) async => throw const CloudException(CloudErrorCode.conflict)).linkApple();
    await expectLater(link, throwsA(_code(AuthErrorCode.credentialInUse)));
    expect(user.reloads, 0);
  });
}

Matcher _code(AuthErrorCode code) => isA<AuthException>().having((e) => e.code, 'code', code);

class _Auth implements fa.FirebaseAuth {
  _Auth(this.user);
  final _User user;

  @override
  fa.User? get currentUser => user;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _User implements fa.User {
  _User(this.error);

  /// What linking throws.
  final fa.FirebaseAuthException error;
  var reloads = 0;

  @override
  Future<fa.UserCredential> linkWithProvider(fa.AuthProvider provider) async => throw error;

  @override
  Future<void> reload() async => reloads++;

  @override
  String get uid => 'me';
  @override
  String? get email => 'mei@gmail.com';
  @override
  bool get emailVerified => true;
  @override
  String? get displayName => null;
  @override
  List<fa.UserInfo> get providerData => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
