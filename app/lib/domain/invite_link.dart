/// An invite link in what someone typed or pasted (`/c/ID/join/CODE`, or
/// the older `/welcome/join/CODE`), its code upper-cased; null when there is
/// none. The link may sit in a longer message, as LINE sends it.
String? inviteCodeInText(String text) {
  for (final url in RegExp(r'https?://[^\s]+', caseSensitive: false).allMatches(text)) {
    final path = Uri.tryParse(url.group(0)!)?.path ?? '';
    final code = RegExp(r'^/(?:c/[^/]+|welcome)/join/([A-Za-z0-9]+)/?$').firstMatch(path)?.group(1);
    if (code != null) return code.toUpperCase();
  }
  return null;
}
