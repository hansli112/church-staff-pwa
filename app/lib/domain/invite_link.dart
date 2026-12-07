/// The invite code in [path] (`/c/ID/join/CODE`, or the older
/// `/welcome/join/CODE`, a query after it fine), upper-cased; null for
/// anything else.
String? inviteCodeInPath(String path) {
  final bare = path.split('?').first;
  final code = RegExp(r'^/(?:c/[^/]+|welcome)/join/([A-Za-z0-9]+)[/.]?$').firstMatch(bare)?.group(1);
  return code?.toUpperCase();
}

/// An invite link in what someone typed or pasted, its code upper-cased;
/// null when there is none. The link may sit in a longer message, as LINE
/// sends it, with full-width punctuation right after it, and may lack its
/// `https://` when it is this app's own site (marthasit.com, the dev one).
String? inviteCodeInText(String text) {
  final links = RegExp(
    r'(?:https?://[^\s/?#]+|marthasit\.com|marthasit-dev\.web\.app)(/[A-Za-z0-9/?=&._%-]*)?',
    caseSensitive: false,
  );
  for (final link in links.allMatches(text)) {
    final code = inviteCodeInPath(link.group(1) ?? '');
    if (code != null) return code;
  }
  return null;
}
