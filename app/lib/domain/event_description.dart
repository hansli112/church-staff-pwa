/// An event's description as plain text. Google Calendar's web page saves
/// what is written there as HTML; the app shows and edits plain text.
library;

/// A tag Google's editor writes: text with none is plain text, whatever
/// else it holds (「1<2」, 「A&B」).
final _htmlTag = RegExp(
  r'</?(a|b|i|u|s|br|p|div|span|li|ul|ol|strong|em|font|h[1-6]|html-blob|table|tr|td)\b[^>]*>',
  caseSensitive: false,
);

final _anchor = RegExp(
  r'''<a\b[^>]*?\bhref\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))[^>]*>(.*?)</a\s*>''',
  caseSensitive: false,
  dotAll: true,
);
final _lineBreak = RegExp(r'<br\s*/?>|</(p|div|li|h[1-6]|tr)\s*>', caseSensitive: false);
final _tag = RegExp(r'<!--.*?-->|</?[a-zA-Z][^>]*>', dotAll: true);
final _entity = RegExp(r'&(#[0-9]+|#[xX][0-9a-fA-F]+|[a-zA-Z]+);');
final _web = RegExp(r'^https?://', caseSensitive: false);

const _named = {'amp': '&', 'lt': '<', 'gt': '>', 'quot': '"', 'apos': "'", 'nbsp': ' '};

/// [description] as plain text: a line break for each <br> and for the end
/// of each paragraph, list item or block; a link as the address it opens,
/// not its words, which may say another; other tags left out and entities
/// (&amp;, &#39;) read. A link to anything but a web page keeps its words.
/// Text with no HTML comes back as it is.
String plainDescription(String description) {
  if (!_htmlTag.hasMatch(description)) return description;
  var text = description.replaceAllMapped(_anchor, (m) {
    final href = _decode((m[1] ?? m[2] ?? m[3]!).trim());
    return _web.hasMatch(href) ? href : m[4]!;
  });
  text = text.replaceAll(_lineBreak, '\n').replaceAll(_tag, '');
  text = _decode(text);
  return text.replaceAll(RegExp(r'[ \t]+\n'), '\n').replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
}

/// [text] with its HTML entities read, each once: 「&amp;lt;」 is 「&lt;」.
String _decode(String text) => text.replaceAllMapped(_entity, (m) {
  final name = m[1]!;
  if (name.startsWith('#')) {
    final hex = name.length > 1 && (name[1] == 'x' || name[1] == 'X');
    final code = int.tryParse(name.substring(hex ? 2 : 1), radix: hex ? 16 : 10);
    if (code == null || code > 0x10FFFF || code == 0) return m[0]!;
    return String.fromCharCode(code);
  }
  return _named[name.toLowerCase()] ?? m[0]!;
});
