@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/languages.dart';
import 'package:martha/domain/church_time.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/holidays.dart';

void main() {
  List<Holiday> on(Day d, {HolidayCountry? country, bool feasts = false}) =>
      holidaysWithin(d, d, country: country, feasts: feasts);

  group('national holidays', () {
    test('Taiwan 2027: National Day on 10/10, its day off on 10/11', () {
      final day = on(Day(2027, 10, 10), country: HolidayCountry.tw).single as NationalHoliday;
      expect(day.name('zh-Hant'), '國慶日');
      expect(day.observed, isFalse);

      final off = on(Day(2027, 10, 11), country: HolidayCountry.tw).single as NationalHoliday;
      expect(off.name('zh-Hant'), '國慶日補假');
      expect(off.observed, isTrue);
    });

    test('consecutive days of one holiday are one span', () {
      final spring = on(Day(2026, 2, 17), country: HolidayCountry.tw).single;
      expect(spring.day, Day(2026, 2, 17));
      expect(spring.lastDay.isAfter(spring.day), isTrue);
    });

    test('US 2027 Thanksgiving is 11/25', () {
      final names = [
        for (final h in on(Day(2027, 11, 25), country: HolidayCountry.us)) (h as NationalHoliday).name('en'),
      ];
      expect(names, contains('Thanksgiving Day'));
      expect(
        on(
          Day(2027, 11, 26),
          country: HolidayCountry.us,
        ).whereType<NationalHoliday>().where((h) => h.name('en') == 'Thanksgiving Day'),
        isEmpty,
      );
    });

    test('a name missing in a language falls back to the other script, then English', () {
      final day = on(Day(2027, 10, 10), country: HolidayCountry.tw).single as NationalHoliday;
      expect(day.name('zh-Hans'), isNotEmpty);
      expect(day.name('xx'), day.name('en'));
    });

    test('every country has holidays in each year of the data', () {
      for (final c in HolidayCountry.values) {
        for (final y in [2026, 2027]) {
          expect(holidaysWithin(Day(y, 1, 1), Day(y, 12, 31), country: c), isNotEmpty, reason: '${c.code} $y');
        }
      }
    });

    test('小年夜 is not 除夕 in any language: no two holidays a day apart share a name', () {
      final eve = on(Day(2026, 2, 15), country: HolidayCountry.tw).single as NationalHoliday;
      expect(eve.name('zh-Hant'), '小年夜');
      for (final c in HolidayCountry.values) {
        final all = holidaysWithin(Day(2026, 1, 1), Day(2028, 12, 31), country: c).cast<NationalHoliday>();
        for (final a in all) {
          for (final b in all) {
            if (b.day != a.lastDay.addDays(1)) continue;
            for (final lang in AppLanguage.values.map((l) => l.tag)) {
              expect(b.name(lang), isNot(a.name(lang)), reason: '${c.code} ${a.day} ${b.day} $lang');
            }
          }
        }
      }
    });

    test('no country, no national holidays', () {
      expect(on(Day(2027, 10, 10)), isEmpty);
    });
  });

  group("a phone's IANA zone (a new church's country, when the phone has no region)", () {
    test('the zones the church time zones only come near: the right country, not their neighbour', () {
      expect(HolidayCountry.ofZoneId('Asia/Kuching'), HolidayCountry.my, reason: 'saved as Taipei');
      expect(HolidayCountry.ofZoneId('Asia/Macau'), HolidayCountry.mo, reason: 'saved as Taipei');
      expect(HolidayCountry.ofZoneId('Australia/Adelaide'), HolidayCountry.au, reason: 'none, so Taipei');
      expect(HolidayCountry.ofZoneId('Australia/Darwin'), HolidayCountry.au);
      expect(HolidayCountry.ofZoneId('America/Edmonton'), HolidayCountry.ca, reason: 'saved as Denver');
      expect(HolidayCountry.ofZoneId('America/Winnipeg'), HolidayCountry.ca, reason: 'saved as Chicago');
      expect(HolidayCountry.ofZoneId('America/Halifax'), HolidayCountry.ca);
      expect(HolidayCountry.ofZoneId('America/St_Johns'), HolidayCountry.ca);
      expect(HolidayCountry.ofZoneId('America/Indiana/Indianapolis'), HolidayCountry.us);
      expect(HolidayCountry.ofZoneId('America/Anchorage'), HolidayCountry.us);
      expect(HolidayCountry.ofZoneId('Asia/Urumqi'), HolidayCountry.cn);
    });

    test('a zone in none of the countries, or none told: none', () {
      expect(HolidayCountry.ofZoneId('Asia/Bangkok'), isNull);
      expect(HolidayCountry.ofZoneId('Asia/Ulaanbaatar'), isNull);
      expect(HolidayCountry.ofZoneId('America/Mexico_City'), isNull);
      expect(HolidayCountry.ofZoneId(null), isNull);
    });

    test("each church time zone's own zone: the country its church is taken to be in", () {
      for (final z in ChurchTimeZone.values) {
        expect(HolidayCountry.ofZoneId(z.id), HolidayCountry.ofTimeZone(z), reason: z.id);
      }
    });
  });

  group('feasts', () {
    test('2027 Day of Atonement is 10/11, Trumpets 10/2, Tabernacles 10/16 to 10/22', () {
      expect((on(Day(2027, 10, 11), feasts: true).single as FeastHoliday).feast, Feast.atonement);
      expect((on(Day(2027, 10, 2), feasts: true).single as FeastHoliday).feast, Feast.trumpets);
      final tabernacles = on(Day(2027, 10, 18), feasts: true).single;
      expect((tabernacles as FeastHoliday).feast, Feast.tabernacles);
      expect((tabernacles.day, tabernacles.lastDay), (Day(2027, 10, 16), Day(2027, 10, 22)));
    });

    test('only the seven of Leviticus 23, each once a year', () {
      final year = holidaysWithin(Day(2027, 1, 1), Day(2027, 12, 31), feasts: true);
      expect({for (final h in year) (h as FeastHoliday).feast}, Feast.values.toSet());
      expect(year, hasLength(7));
    });

    test('off unless asked', () {
      expect(on(Day(2027, 10, 11)), isEmpty);
    });

    test('a day can have both', () {
      final both = on(Day(2027, 10, 11), country: HolidayCountry.tw, feasts: true);
      expect(both.whereType<NationalHoliday>(), hasLength(1));
      expect(both.whereType<FeastHoliday>(), hasLength(1));
    });
  });

  group('country', () {
    test('from the time zone', () {
      expect(HolidayCountry.ofTimeZone(ChurchTimeZone.taipei), HolidayCountry.tw);
      expect(HolidayCountry.ofTimeZone(ChurchTimeZone.losAngeles), HolidayCountry.us);
      expect(HolidayCountry.ofTimeZone(ChurchTimeZone.toronto), HolidayCountry.ca);
      expect(HolidayCountry.ofTimeZone(ChurchTimeZone.melbourne), HolidayCountry.au);
      expect(HolidayCountry.ofTimeZone(ChurchTimeZone.hongKong), HolidayCountry.hk);
      expect(HolidayCountry.ofTimeZone(ChurchTimeZone.beijing), HolidayCountry.cn);
      expect(HolidayCountry.ofTimeZone(ChurchTimeZone.london), HolidayCountry.gb);
      expect(HolidayCountry.ofTimeZone(ChurchTimeZone.bangkok), isNull);
      expect(HolidayCountry.ofTimeZone(ChurchTimeZone.manila), isNull);
    });

    test('by code', () {
      expect(HolidayCountry.byCode('JP'), HolidayCountry.jp);
      expect(HolidayCountry.byCode('other'), isNull);
      expect(HolidayCountry.byCode(null), isNull);
    });

    test('the thirteen, in order', () {
      expect(
        [for (final c in HolidayCountry.values) c.code],
        ['TW', 'HK', 'MO', 'CN', 'SG', 'MY', 'US', 'CA', 'JP', 'KR', 'DE', 'GB', 'AU'],
      );
    });
  });
}
