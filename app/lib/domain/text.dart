/// Text comparison rules shared by church-name checks and people search,
/// and how characters are counted.
///
/// The Cloud Functions apply the same rules (functions/src/text.ts) and
/// decide; both test suites run every row of testdata/text_rules.json, so
/// keep the two in step through that table.
library;

import 'package:characters/characters.dart';

import 'han_fold_data.dart';

/// How many characters [text] has as a person counts them (grapheme
/// clusters): "🙏", "🇹🇼" and "é" written as e + accent are one each. The
/// unit of every `TextLimits` value.
int characterCount(String text) => text.characters.length;

/// A capital sigma that ends a word, where JavaScript's toLowerCase gives
/// the final form ς (Unicode's Final_Sigma condition).
final _finalSigma = RegExp(r'(?<=\p{Cased}\p{Case_Ignorable}*)Σ(?!\p{Case_Ignorable}*\p{Cased})', unicode: true);

/// Lower case exactly as the server's JavaScript does it. The Dart VM leaves
/// out two special mappings JavaScript applies: İ to i + combining dot
/// and a word-final Σ to ς.
String _lowerCase(String input) => input.replaceAll('İ', 'i̇').replaceAll(_finalSigma, 'ς').toLowerCase();

/// Full-width ASCII (U+FF01–FF5E) to half-width, the ideographic space to a
/// plain space, then lower case.
String foldWidthAndCase(String input) {
  final out = StringBuffer();
  for (final rune in input.runes) {
    if (rune >= 0xFF01 && rune <= 0xFF5E) {
      out.writeCharCode(rune - 0xFEE0);
    } else if (rune == 0x3000) {
      out.writeCharCode(0x20);
    } else {
      out.writeCharCode(rune);
    }
  }
  return _lowerCase(out.toString());
}

final _whitespace = RegExp(r'\s+');

/// The key two church names are compared by: "台北 靈糧堂" and "台北靈糧堂"
/// are the same church.
String nameKey(String name) => foldWidthAndCase(name).replaceAll(_whitespace, '');

/// Each character of [hanFoldGroups] to the first character of its group;
/// built once.
final Map<int, int> _hanFold = () {
  final map = <int, int>{};
  for (final group in hanFoldGroups.split(' ')) {
    final runes = group.runes.toList();
    if (runes.length < 2) continue;
    for (final r in runes) {
      map[r] = runes.first;
    }
  }
  return map;
}();

/// 「待定」 in each language the app has (`nobodyYet` in the .arb files): on
/// a sheet or typed, it says nobody is on the duty and is no one's name.
final _nobodyWords = {
  for (final w in const ['待定', 'TBD', '未定', '미정', 'Da definire', 'Offen', 'Por definir']) nameKey(w),
};

/// Whether [name] is a word for nobody yet.
bool isNobodyWord(String name) => _nobodyWords.contains(nameKey(name));

/// The key a search compares by: [nameKey] with Simplified, Traditional and
/// variant characters of one group (发 髮 發, 裏 裡 里, 臺 台) made one. Only
/// for searching: it never decides that two names are the same.
String searchKey(String text) {
  final out = StringBuffer();
  for (final rune in nameKey(text).runes) {
    out.writeCharCode(_hanFold[rune] ?? rune);
  }
  return out.toString();
}

/// Whether [name] contains [query], ignoring spaces, width, case and
/// Simplified or Traditional form.
bool matchesSearch(String name, String query) {
  final q = searchKey(query);
  if (q.isEmpty) return true;
  return searchKey(name).contains(q);
}

final _han = RegExp(r'^\p{Script=Han}+$', unicode: true);

/// [name] folded, as one key in its words' order and reversed: 「忠秋 黃」 is
/// 「忠秋黃」 and 「黃忠秋」.
List<String> _nameForms(String name) {
  final words = foldWidthAndCase(name).trim().split(_whitespace).where((w) => w.isNotEmpty).toList();
  if (words.length < 2) return [words.join()];
  return [words.join(), words.reversed.join()];
}

/// Whether two people's names may be the same person's, for asking 「是你嗎？」
/// (never for merging on its own): the same name however written
/// ([nameKey]); the same words the other way round (「忠秋 黃」 and 「黃忠秋」,
/// "Lee Hans" and "Hans Lee"); or a Chinese given name of two characters or
/// more against the full name, a one- or two-character surname before it
/// (「琬婷」 and 「蘇琬婷」). As functions/src/text.ts, by
/// testdata/text_rules.json.
bool namesAlike(String a, String b) {
  final x = _nameForms(a);
  final y = _nameForms(b);
  if (x.first.isEmpty || y.first.isEmpty) return false;
  if (x.any(y.contains)) return true;
  bool givenOf(List<String> short, List<String> long) {
    if (short.length != 1 || !_han.hasMatch(short.first) || characterCount(short.first) < 2) return false;
    final n = characterCount(short.first);
    return long.any((f) => _han.hasMatch(f) && [1, 2].contains(characterCount(f) - n) && f.endsWith(short.first));
  }

  return givenOf(x, y) || givenOf(y, x);
}

/// The one of [candidates] that is [name]'s by name: the only one with the
/// same name however written, or, with none, the only one [namesAlike]; none
/// when two are (the admin merges).
T? oneByName<T>(Iterable<T> candidates, String name, String Function(T) nameOf) {
  final key = nameKey(name);
  if (key.isEmpty) return null;
  final same = [
    for (final c in candidates)
      if (nameKey(nameOf(c)) == key) c,
  ];
  final pick = same.isNotEmpty
      ? same
      : [
          for (final c in candidates)
            if (namesAlike(nameOf(c), name)) c,
        ];
  return pick.length == 1 ? pick.first : null;
}

/// How closely two people's names agree, for whoever is picking someone by
/// name: the same name (as [nameKey] has it), one inside the other (「小明」
/// and 「王小明」, "Hans" and "Hans Lee"), or neither. One character is too
/// little to go by. Only the app ranks by it; the server never decides by it.
enum NameMatch { exact, partial, none }

NameMatch nameMatch(String a, String b) {
  final x = nameKey(a);
  final y = nameKey(b);
  if (x.isEmpty || y.isEmpty) return NameMatch.none;
  if (x == y) return NameMatch.exact;
  final (short, long) = x.length <= y.length ? (x, y) : (y, x);
  return characterCount(short) >= 2 && long.contains(short) ? NameMatch.partial : NameMatch.none;
}

/// What [spacedName] puts a space between: Chinese or Japanese letters, and
/// half-width ones (Latin letters, digits and punctuation).
final _cjkEnd = RegExp(r'[\p{Script=Han}\p{Script=Hiragana}\p{Script=Katakana}]$', unicode: true);
final _cjkStart = RegExp(r'^[\p{Script=Han}\p{Script=Hiragana}\p{Script=Katakana}]', unicode: true);
const _halfWidth = r'[!-~\u00C0-\u024F\u1E00-\u1EFF]';
final _halfWidthStart = RegExp('^$_halfWidth');
final _halfWidthEnd = RegExp('$_halfWidth\$');

/// [sentence] with [name] in it, and a space where a name in Latin letters
/// meets Chinese or Japanese, as the app's own text has them: 「日曆是 Hans Lee
/// 連接的」, but 「日曆是王小明連接的」. For a name not in 「」.
String spacedName(String name, String Function(String name) sentence) {
  const mark = '\uE000';
  final parts = sentence(mark).split(mark);
  final out = StringBuffer(parts.first);
  for (var i = 1; i < parts.length; i++) {
    if (_cjkEnd.hasMatch(parts[i - 1]) && _halfWidthStart.hasMatch(name)) out.write(' ');
    out.write(name);
    if (_halfWidthEnd.hasMatch(name) && _cjkStart.hasMatch(parts[i])) out.write(' ');
    out.write(parts[i]);
  }
  return out.toString();
}
