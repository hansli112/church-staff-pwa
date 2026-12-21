import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/holidays.dart';

// The 13 countries (#197b) are listed again where Dart is not: a country
// added to HolidayCountry alone would be refused by createChurch or the
// rules, or open 教會資訊 without its name's glyphs.
void main() {
  final codes = [for (final c in HolidayCountry.values) c.code];

  List<String> quoted(String s) => [for (final m in RegExp(r"'([^']*)'").allMatches(s)) m.group(1)!];

  test("createChurch's HOLIDAY_COUNTRIES are HolidayCountry's", () {
    final ts = File('../functions/src/church.ts').readAsStringSync();
    final m = RegExp(r'HOLIDAY_COUNTRIES\s*=\s*\[([^\]]*)\]').firstMatch(ts);
    expect(m, isNotNull, reason: 'HOLIDAY_COUNTRIES not found in church.ts');
    expect(quoted(m!.group(1)!), codes);
  });

  test("the rules' countries are HolidayCountry's and other", () {
    final rules = File('../firestore.rules').readAsStringSync();
    final m = RegExp(r'data\.country in \[([^\]]*)\]').firstMatch(rules);
    expect(m, isNotNull, reason: 'the country list not found in firestore.rules');
    expect(quoted(m!.group(1)!), [...codes, HolidayCountry.other]);
  });

  test("教會資訊's glyphs (fonts.dart) have every country's name", () {
    final fonts = File('lib/core/fonts.dart').readAsStringSync();
    for (final code in [...codes, 'Other']) {
      expect(fonts, contains("'country$code'"), reason: code);
    }
  });
}
