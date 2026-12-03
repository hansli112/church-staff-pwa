/// The address Apple's 隱藏我的電子郵件 gives an app in place of a real one.
/// It reaches the person only while they keep forwarding on, and means
/// nothing to them, so no screen shows it. Both of Apple's domains count:
/// `privaterelay.appleid.com`, and `private.icloud.com` for newer sign-ins.
bool isAppleRelayEmail(String email) {
  final at = email.lastIndexOf('@');
  if (at < 0) return false;
  final domain = email.substring(at + 1).trim().toLowerCase();
  return domain == 'privaterelay.appleid.com' || domain == 'private.icloud.com';
}

/// [email] as a screen shows it: empty for Apple's relay address, so a row
/// with nothing to show leaves it out.
String shownEmail(String email) => isAppleRelayEmail(email) ? '' : email;
