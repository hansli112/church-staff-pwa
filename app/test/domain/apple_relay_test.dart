import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/apple_relay.dart';

void main() {
  group('isAppleRelayEmail', () {
    test('both of Apple’s relay domains are', () {
      expect(isAppleRelayEmail('q7x2mbd9kz@privaterelay.appleid.com'), isTrue);
      expect(isAppleRelayEmail('q7x2mbd9kz@private.icloud.com'), isTrue);
    });
    test('case does not matter', () {
      expect(isAppleRelayEmail('Q7X2@PrivateRelay.AppleID.com'), isTrue);
      expect(isAppleRelayEmail('q7x2@Private.iCloud.com'), isTrue);
    });
    test('a real email is not, Apple’s own domains included', () {
      expect(isAppleRelayEmail('mei@gmail.com'), isFalse);
      expect(isAppleRelayEmail('mei@icloud.com'), isFalse);
      expect(isAppleRelayEmail('mei@appleid.com'), isFalse);
    });
    test('the domain must be the whole domain, not a tail or a name', () {
      expect(isAppleRelayEmail('mei@notprivate.icloud.com'), isFalse);
      expect(isAppleRelayEmail('mei@private.icloud.com.example.org'), isFalse);
      expect(isAppleRelayEmail('private.icloud.com'), isFalse);
      expect(isAppleRelayEmail('privaterelay.appleid.com@gmail.com'), isFalse);
    });
    test('nothing is not', () {
      expect(isAppleRelayEmail(''), isFalse);
    });
  });

  group('shownEmail', () {
    test('is empty for a relay address and the email itself otherwise', () {
      expect(shownEmail('q7x2@privaterelay.appleid.com'), '');
      expect(shownEmail('mei@gmail.com'), 'mei@gmail.com');
      expect(shownEmail(''), '');
    });
  });
}
