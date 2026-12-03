import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/backend.dart';

AuthUser user(String email, List<SignIn> signIns) =>
    AuthUser(uid: 'u', email: email, emailVerified: true, signIns: signIns);

void main() {
  group('「目前用 … 登入」 names', () {
    test('an email account by its email', () {
      expect(
        user('mei@yahoo.com', const [SignIn(SignInMethod.password, 'mei@yahoo.com')]).signedInWith,
        'mei@yahoo.com',
      );
    });

    test('a Google or Apple account by the provider, not its email', () {
      expect(user('mei@gmail.com', const [SignIn(SignInMethod.google, 'mei@gmail.com')]).signedInWith, 'Google');
      const relay = 'x7f9d2@privaterelay.appleid.com';
      expect(user(relay, const [SignIn(SignInMethod.apple, relay)]).signedInWith, 'Apple');
    });

    test('the way it first signed in with, when it has more', () {
      final linked = user('mei@yahoo.com', const [
        SignIn(SignInMethod.apple, 'x@privaterelay.appleid.com'),
        SignIn(SignInMethod.password, 'mei@yahoo.com'),
      ]);
      expect(linked.signedInWith, 'Apple');
    });

    test('nothing to name for an account with neither', () {
      expect(user('', const []).signedInWith, '');
    });
  });
}
