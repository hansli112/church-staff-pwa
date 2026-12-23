import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/limits.dart';
import 'package:martha/domain/text.dart';
import 'package:martha/l10n/app_localizations.dart';

/// The rows functions/test/text.test.ts runs too: both sides must agree.
final _rules = jsonDecode(File('../testdata/text_rules.json').readAsStringSync()) as Map<String, dynamic>;

List<Map<String, dynamic>> _rows(String name) => (_rules[name] as List).cast<Map<String, dynamic>>();

void main() {
  group('foldWidthAndCase', () {
    for (final r in _rows('foldWidthAndCase')) {
      test(r['why'] as String, () => expect(foldWidthAndCase(r['in'] as String), r['out']));
    }
  });

  group('nameKey', () {
    for (final r in _rows('nameKey')) {
      test(r['why'] as String, () => expect(nameKey(r['in'] as String), r['out']));
    }
  });

  group('namesAlike', () {
    for (final r in _rows('namesAlike')) {
      test(r['why'] as String, () {
        expect(namesAlike(r['a'] as String, r['b'] as String), r['alike']);
        expect(namesAlike(r['b'] as String, r['a'] as String), r['alike']);
      });
    }
  });

  group('oneByName', () {
    for (final r in _rows('oneByName')) {
      test(
        r['why'] as String,
        () => expect(oneByName((r['candidates'] as List).cast<String>(), r['name'] as String, (c) => c), r['one']),
      );
    }
  });

  group('searchKey', () {
    for (final r in _rows('searchKey')) {
      test(r['why'] as String, () => expect(searchKey(r['in'] as String), r['out']));
    }
  });

  group('nameKey keeps Han as typed', () {
    for (final r in _rows('nameKeyKeepsHan')) {
      test(r['why'] as String, () => expect(nameKey(r['in'] as String), r['out']));
    }
  });

  group('matchesSearch', () {
    for (final r in _rows('matchesSearch')) {
      test(r['why'] as String, () => expect(matchesSearch(r['name'] as String, r['query'] as String), r['matches']));
    }
  });

  // Only the app ranks people by it, so its rows live here.
  group('nameMatch', () {
    test('the same name, spaces, width and case aside, is exact', () {
      expect(nameMatch('王小明', '王 小明'), NameMatch.exact);
      expect(nameMatch('Hans Lee', 'hans lee'), NameMatch.exact);
    });
    test('one name inside the other is partial: a given name, a first name', () {
      expect(nameMatch('小明', '王小明'), NameMatch.partial);
      expect(nameMatch('王小明', '小明'), NameMatch.partial);
      expect(nameMatch('Hans', 'Hans Lee'), NameMatch.partial);
    });
    test('one character is too little to go by', () {
      expect(nameMatch('明', '王小明'), NameMatch.none);
      expect(nameMatch('', '王小明'), NameMatch.none);
    });
    test('different names are none', () {
      expect(nameMatch('陳志明', '林志明'), NameMatch.none);
    });
  });

  group('spacedName', () {
    String zh(String name) => spacedName(name, (n) => '日曆是$n連接的');
    test('a name in Latin letters is spaced from the Chinese around it', () {
      expect(zh('Hans Lee (Hans)'), '日曆是 Hans Lee (Hans) 連接的');
      expect(zh('Élise'), '日曆是 Élise 連接的');
    });
    test('a Chinese, Japanese or full-width name is not', () {
      expect(zh('王小明'), '日曆是王小明連接的');
      expect(zh('さくら'), '日曆是さくら連接的');
      expect(zh('王小明（青年）'), '日曆是王小明（青年）連接的');
    });
    test('a name in both is spaced on its Latin side only', () {
      expect(zh('Hans 李'), '日曆是 Hans 李連接的');
      expect(zh('王小明 Ming'), '日曆是王小明 Ming 連接的');
    });
    test('no space at either end, by punctuation, or where there is one', () {
      expect(spacedName('Hans', (n) => '$n連接'), 'Hans 連接');
      expect(spacedName('Hans', (n) => '由「$n」連接'), '由「Hans」連接');
      expect(spacedName('Hans', (n) => '캘린더는 $n 님이'), '캘린더는 Hans 님이');
      expect(spacedName('Hans', (n) => 'da $n: con'), 'da Hans: con');
    });
  });

  group('characterCount', () {
    for (final r in _rows('characterCount')) {
      test(r['why'] as String, () => expect(characterCount(r['in'] as String), r['count']));
    }
  });

  group('withinTextLimit', () {
    for (final r in _rows('withinTextLimit')) {
      test(r['why'] as String, () => expect(withinTextLimit(r['in'] as String, r['max'] as int), r['within']));
    }
  });

  test("every supported language's nobodyYet is a word for nobody yet", () {
    for (final locale in L10n.supportedLocales) {
      expect(isNobodyWord(lookupL10n(locale).nobodyYet), isTrue, reason: '$locale');
    }
  });
}
