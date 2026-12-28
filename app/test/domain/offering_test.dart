import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/languages.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/export.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/offering.dart';
import 'package:martha/domain/stats_period.dart';

/// 奉獻統計 (#135): money kept as whole minor units (角分), one currency a church.
void main() {
  group('幣別', () {
    test('選單列九種，日圓、韓元 0 位小數，其餘 2 位', () {
      expect(OfferingCurrency.all.map((c) => c.code), ['TWD', 'CNY', 'USD', 'JPY', 'KRW', 'EUR', 'BRL', 'HKD', 'MYR']);
      expect(OfferingCurrency.all.where((c) => c.decimals == 0).map((c) => c.code), ['JPY', 'KRW']);
      expect(OfferingCurrency.all.where((c) => c.decimals == 2).length, 7);
    });

    test('預設跟教會語言，可以改', () {
      expect(OfferingCurrency.forLanguage(AppLanguage.zhHant).code, 'TWD');
      expect(OfferingCurrency.forLanguage(AppLanguage.zhHans).code, 'CNY');
      expect(OfferingCurrency.forLanguage(AppLanguage.en).code, 'USD');
      expect(OfferingCurrency.forLanguage(AppLanguage.ja).code, 'JPY');
      expect(OfferingCurrency.forLanguage(AppLanguage.ko).code, 'KRW');
      expect(OfferingCurrency.forLanguage(AppLanguage.de).code, 'EUR');
      expect(OfferingCurrency.forLanguage(AppLanguage.es).code, 'EUR');
      expect(OfferingCurrency.forLanguage(AppLanguage.it).code, 'EUR');
      expect(
        OfferingCurrency.forLanguage(AppLanguage.ptPt).code,
        'EUR',
        reason: 'the app\'s Portuguese is of Portugal',
      );
    });

    test('code 找得到，不認得的是 null', () {
      expect(OfferingCurrency.byCode('MYR')?.symbol, 'RM');
      expect(OfferingCurrency.byCode('XXX'), isNull);
    });
  });

  group('金額輸入', () {
    final twd = OfferingCurrency.byCode('TWD')!;
    final jpy = OfferingCurrency.byCode('JPY')!;

    test('兩位小數的幣別存成最小單位', () {
      expect(twd.parse('1,234.50'), 123450);
      expect(twd.parse('1234'), 123400);
      expect(twd.parse('0.5'), 50);
      expect(twd.parse(' 71,800 '), 7180000);
      expect(twd.parse('0'), 0);
    });

    test('日圓、韓元沒有小數', () {
      expect(jpy.parse('1234'), 1234);
      expect(jpy.parse('1,234'), 1234);
      expect(jpy.parse('1234.5'), isNull);
    });

    test('不是金額就是 null：負數、超過位數、空白、文字、超過上限', () {
      expect(twd.parse(''), isNull);
      expect(twd.parse('-5'), isNull);
      expect(twd.parse('1.234'), isNull);
      expect(twd.parse('abc'), isNull);
      expect(twd.parse('1.2.3'), isNull);
      expect(twd.parse('99999999999999'), isNull);
    });
  });

  group('金額顯示', () {
    final twd = OfferingCurrency.byCode('TWD')!;
    final jpy = OfferingCurrency.byCode('JPY')!;

    test('千分位，整數金額不寫 .00', () {
      expect(twd.format(7180000), '71,800');
      expect(twd.format(123450), '1,234.50');
      expect(twd.format(5), '0.05');
      expect(twd.format(0), '0');
      expect(jpy.format(1234567), '1,234,567');
    });

    test('帶符號', () {
      expect(twd.format(7180000, symbol: true), 'NT\$71,800');
      expect(OfferingCurrency.byCode('MYR')!.format(123450, symbol: true), 'RM1,234.50');
    });
  });

  group('一次奉獻', () {
    test('合計是各類型的和，沒收奉獻是 0', () {
      expect(const OfferingDay(amounts: {'tithe': 100, 'thanks': 250}).total, 350);
      expect(const OfferingDay.none().total, 0);
      expect(const OfferingDay.none().none, isTrue);
    });

    test('金額和確認的人要合規則：沒有負數、類型在清單裡、確認的人不超過字數', () {
      final types = {'tithe', 'thanks'};
      expect(validOfferingDay(const OfferingDay(amounts: {'tithe': 100}), types), isTrue);
      expect(validOfferingDay(const OfferingDay(amounts: {'tithe': -1}), types), isFalse);
      expect(validOfferingDay(const OfferingDay(amounts: {'other': 1}), types), isFalse);
      expect(validOfferingDay(const OfferingDay(amounts: {}), types), isFalse, reason: '什麼都沒填不是一次奉獻');
      expect(validOfferingDay(OfferingDay(amounts: {'tithe': 1}, confirmedBy: '王' * 41), types), isFalse);
      expect(validOfferingDay(const OfferingDay.none(), types), isTrue);
    });
  });

  group('誰看得到金額的設定', () {
    test('預設沒有財務、行政不看', () {
      const access = OfferingAccess();
      expect(access.finance, isEmpty);
      expect(access.officeSees, isFalse);
    });
  });

  group('近 6 週統計', () {
    // Weeks run Sunday to Saturday, as 人數統計's do (2026-12-25).
    final today = Day(2026, 10, 4);
    const tithe = OfferingDay(amounts: {'tithe': 100000, 'thanks': 50000});

    test('six weeks to the one today is in, each a total; a day before them counts for nothing', () {
      final stats = offeringStats([
        (Day(2026, 10, 4), tithe),
        (Day(2026, 10, 3), const OfferingDay(amounts: {'tithe': 1000})),
        (Day(2026, 8, 30), const OfferingDay(amounts: {'thanks': 2000})),
        (Day(2026, 8, 29), const OfferingDay(amounts: {'tithe': 99999})),
        (Day(2026, 9, 6), const OfferingDay.none()),
      ], today);
      expect(
        [for (final w in stats.buckets) w.start.key],
        [
          '2026-08-30',
          '2026-09-06',
          '2026-09-13',
          '2026-09-20',
          '2026-09-27',
          '2026-10-04',
        ],
      );
      expect([for (final w in stats.buckets) w.total], [2000, 0, 0, 0, 1000, 150000]);
      expect(stats.total, 153000);
    });

    test('a total a type, the biggest share first by the church order given', () {
      final stats = offeringStats([(Day(2026, 10, 4), tithe), (Day(2026, 9, 27), tithe)], today);
      expect(stats.byType, {'tithe': 200000, 'thanks': 100000});
      expect(stats.share('tithe'), closeTo(2 / 3, 1e-9));
      expect(offeringStats(const [], today).share('tithe'), 0);
    });
  });

  group('依月、依年統計', () {
    final today = Day(2026, 10, 4);
    const some = OfferingDay(amounts: {'tithe': 100});

    test('twelve months to the one today is in, from the first of each; an earlier day counts for nothing', () {
      final stats = offeringStats(
        [
          (Day(2026, 10, 4), some),
          (Day(2026, 10, 1), some),
          (Day(2026, 9, 30), some),
          (Day(2025, 11, 1), some),
          (Day(2025, 10, 31), some),
        ],
        today,
        StatsPeriod.months,
      );
      expect(stats.buckets.length, 12);
      expect(stats.buckets.first.start.key, '2025-11-01');
      expect(stats.buckets.last.start.key, '2026-10-01');
      expect([for (final b in stats.buckets) b.total], [100, 0, 0, 0, 0, 0, 0, 0, 0, 0, 100, 200]);
      expect(stats.total, 400);
    });

    test('five years to the one today is in, from January; each type counted over them', () {
      final stats = offeringStats(
        [
          (Day(2026, 1, 4), const OfferingDay(amounts: {'tithe': 100, 'thanks': 5})),
          (Day(2022, 12, 31), some),
          (Day(2021, 12, 31), some),
          (Day(2024, 6, 2), some),
        ],
        today,
        StatsPeriod.years,
      );
      expect(
        [for (final b in stats.buckets) b.start.key],
        ['2022-01-01', '2023-01-01', '2024-01-01', '2025-01-01', '2026-01-01'],
      );
      expect([for (final b in stats.buckets) b.total], [100, 0, 100, 0, 105]);
      expect(stats.byType, {'tithe': 300, 'thanks': 5});
    });

    test('weeks are still the default', () {
      expect(offeringStats(const [], today).buckets.length, 6);
      expect(statsFrom(today, StatsPeriod.weeks).key, '2026-08-30');
      expect(statsFrom(today, StatsPeriod.months).key, '2025-11-01');
      expect(statsFrom(today, StatsPeriod.years).key, '2022-01-01');
    });
  });

  group('奉獻.csv', () {
    const words = OfferingCsvWords(
      fileName: '奉獻.csv',
      date: '日期',
      group: '聚會',
      type: '類型',
      amount: '金額',
      by: '填寫人',
      none: '沒收奉獻',
    );

    test('a row a type counted: the amount as a number alone; a day with none says 沒收奉獻', () {
      expect(
        offeringCsv([
          (day: Day(2026, 9, 27), group: '主日崇拜', type: null, amount: null, by: '李美玉'),
          (day: Day(2026, 10, 4), group: '主日崇拜', type: '十一奉獻', amount: '1000', by: '李美玉'),
          (day: Day(2026, 10, 4), group: '主日崇拜', type: '感恩, 特別', amount: '250.50', by: ''),
        ], words),
        '\uFEFF日期,聚會,類型,金額,填寫人\r\n'
        '2026-09-27,主日崇拜,沒收奉獻,,李美玉\r\n'
        '2026-10-04,主日崇拜,十一奉獻,1000,李美玉\r\n'
        '2026-10-04,主日崇拜,"感恩, 特別",250.50,\r\n',
      );
    });

    test('plain: the amount with its places and no thousands apart, so Excel adds them', () {
      expect(OfferingCurrency.twd.plain(100000), '1000');
      expect(OfferingCurrency.twd.plain(2505000), '25050');
      expect(OfferingCurrency.twd.plain(25050), '250.50');
      expect(OfferingCurrency.jpy.plain(1234567), '1234567');
    });
  });

  group('類型', () {
    test('taking one away keeps it, out of the ones to fill in', () {
      const a = OfferingCategory(id: 'a', name: '甲');
      final b = const OfferingCategory(id: 'b', name: '乙', order: 1).copyWith(removed: true);
      final s = OfferingSettings(categories: [a, b], currency: OfferingCurrency.twd);
      expect(s.active, [a]);
      expect(s.categories, [a, b]);
    });
  });

  group('該填哪幾天', () {
    // 2026-10-07 is a Wednesday (3); 10-04 a Sunday (7), 10-03 a Saturday (6).
    final today = Day(2026, 10, 7);
    final since = Day(2026, 1, 1);
    OfferingFilled by(Day day, String uid) => OfferingFilled(day: day, by: uid);
    Meets weekly(Day _) => const Meets(weekdays: [3, 6, 7]);
    Meets sundays(Day _) => const Meets(weekday: 7);

    List<Day> asked(
      Meets Function(Day) meetsOn, {
      bool oversees = false,
      Day? from,
      Map<Day, OfferingFilled> filled = const {},
      List<AttendancePause> pauses = const [],
    }) => offeringAsked(
      meetsOn: meetsOn,
      pauses: pauses,
      since: from ?? since,
      today: today,
      oversees: oversees,
      me: 'me',
      filled: filled,
    );

    test('看得到金額的人和行政：往回 12 週的聚會日，別人填過的也列，不在聚會日填的也列', () {
      final days = asked(
        sundays,
        oversees: true,
        filled: {Day(2026, 9, 27): by(Day(2026, 9, 27), 'other'), Day(2026, 9, 25): by(Day(2026, 9, 25), 'other')},
      );
      expect(days.take(4), [Day(2026, 10, 4), Day(2026, 9, 27), Day(2026, 9, 25), Day(2026, 9, 20)]);
      expect(days.last, Day(2026, 7, 19));
      expect(days, hasLength(13), reason: '12 Sundays and the Friday');
    });

    test('只負責填的人：7 天內沒人填或自己填的才列，別人填的不列', () {
      final filled = {Day(2026, 10, 4): by(Day(2026, 10, 4), 'other'), Day(2026, 10, 7): by(Day(2026, 10, 7), 'me')};
      final days = asked(weekly, filled: filled);
      expect(days, [Day(2026, 10, 7), Day(2026, 10, 3)]);
      expect(
        offeringDueDays(days, today: today, filled: filled),
        [Day(2026, 10, 3)],
        reason: 'the one she filled is done, the other one is not hers',
      );
    });

    test('看得到金額又負責填的人：頁面列 12 週，首頁只問 7 天內沒填的', () {
      final days = asked(sundays, oversees: true);
      expect(days, hasLength(12));
      expect(offeringDueDays(days, today: today, filled: {}), [Day(2026, 10, 4)]);
    });

    test('這個聚會的奉獻統計關掉的期間不列，再打開也不補列；那段時間補填過的照列', () {
      final off = [AttendancePause(from: Day(2026, 9, 13), until: Day(2026, 9, 27))];
      expect(asked(sundays, oversees: true, pauses: off).take(4), [
        Day(2026, 10, 4),
        Day(2026, 9, 27),
        Day(2026, 9, 6),
        Day(2026, 8, 30),
      ]);
      expect(
        asked(sundays, oversees: true, pauses: off, filled: {Day(2026, 9, 13): by(Day(2026, 9, 13), 'other')}),
        contains(Day(2026, 9, 13)),
      );
      // Off since 10/4: that day too, and only what was before it.
      expect(asked(weekly, pauses: [AttendancePause.off(Day(2026, 10, 4))]), [Day(2026, 10, 3)]);
    });

    test('奉獻統計開始前的日子、沒有聚會的日子不列', () {
      expect(
        asked(
          (d) => d == Day(2026, 10, 4) ? const Meets(weekday: 7, movedOut: true) : weekly(d),
          from: Day(2026, 10, 7),
        ),
        [Day(2026, 10, 7)],
        reason: 'since is the first day; 10-04 moved away',
      );
    });
  });

  group('奉獻的一週', () {
    // 2026-12-20 is a Sunday, the first day of its week.
    final sunday = Day(2026, 12, 20);
    const main = Service(id: 'main', name: '主日崇拜', weekdays: [7]);
    const youth = Service(id: 'youth', name: '青年崇拜', weekdays: [6]);
    OfferingOf of(Service s, List<Day> days, [Map<Day, bool> filled = const {}]) => (
      service: s,
      days: days,
      filled: {
        for (final MapEntry(:key, :value) in filled.entries) key: OfferingFilled(day: key, none: value, by: 'x'),
      },
      oversees: true,
    );
    List<(String, int)> rows(OfferingWeek w) => [for (final r in w.rows) (r.service.id, r.day.day)];

    test('one week, Sunday to Saturday: 未填 first, the oldest first, then by day and by the church order', () {
      final records = [
        of(main, [Day(2026, 12, 20), Day(2026, 12, 13), Day(2026, 12, 6)], {Day(2026, 12, 13): false}),
        of(youth, [Day(2026, 12, 19), Day(2026, 12, 16), Day(2026, 12, 13)], {Day(2026, 12, 13): true}),
      ];
      final week = offeringWeek(records, sunday: Day(2026, 12, 13), today: sunday);
      expect(rows(week), [('youth', 16), ('youth', 19), ('main', 13), ('youth', 13)]);
      expect(week.missing, 2);
      expect([for (final r in week.rows) r.filled?.none], [null, null, false, true]);
    });

    test("today's is waiting, not yet 未填", () {
      final week = offeringWeek(
        [
          of(main, [sunday]),
        ],
        sunday: sunday,
        today: sunday,
      );
      expect((week.missing, week.waiting, week.reported), (0, true, false));
    });

    test('it opens on the latest week with something told or 未填, on this one while only today waits', () {
      ({Day first, Day last, Day opens}) weeks(List<OfferingOf> r, {Day? today, Day? since}) =>
          offeringWeeks(r, since: since ?? Day(2026, 1, 1), today: today ?? sunday);
      final done = of(main, [sunday, Day(2026, 12, 13)], {Day(2026, 12, 13): false});
      expect(weeks([done]), (first: Day(2026, 10, 4), last: sunday, opens: sunday));
      final behind = of(main, [sunday, Day(2026, 12, 13)]);
      expect(weeks([behind]).opens, Day(2026, 12, 13), reason: 'the week before is still 未填');
      expect(
        weeks([
          of(youth, [Day(2026, 12, 19)]),
        ], today: Day(2026, 12, 21)).opens,
        Day(2026, 12, 13),
        reason: 'nothing yet on a Monday',
      );
      expect(weeks([done], since: Day(2026, 12, 9)).first, Day(2026, 12, 6));
    });

    test('who oversees turns back to the earliest week filled in before 奉獻統計 came on, 12 weeks at most', () {
      Day first(List<Day> filled, {required Day since}) => offeringWeeks(
        [
          of(main, filled, {for (final d in filled) d: false}),
        ],
        since: since,
        today: sunday,
      ).first;
      expect(first([Day(2026, 11, 22)], since: sunday), Day(2026, 11, 22));
      expect(first([Day(2026, 12, 13)], since: Day(2026, 11, 29)), Day(2026, 11, 29), reason: 'since is earlier');
      expect(first([Day(2026, 8, 30)], since: sunday), Day(2026, 10, 4));
    });

    test('turned on again with nothing since, it opens on this week, not on an older one filled in', () {
      final weeks = offeringWeeks(
        [
          of(main, [Day(2026, 11, 22)], {Day(2026, 11, 22): false}),
        ],
        since: sunday,
        today: sunday,
      );
      expect((weeks.first, weeks.opens), (Day(2026, 11, 22), sunday));
    });

    test('who only fills in turns between the weeks that ask her', () {
      OfferingOf mine(List<Day> days) => (service: main, days: days, filled: const {}, oversees: false);
      final weeks = offeringWeeks(
        [
          mine([Day(2026, 12, 20)]),
        ],
        since: Day(2026, 1, 1),
        today: sunday,
      );
      expect((weeks.first, weeks.last), (sunday, sunday));
      final two = offeringWeeks(
        [
          mine([Day(2026, 12, 20), Day(2026, 12, 16)]),
        ],
        since: Day(2026, 1, 1),
        today: sunday,
      );
      expect((two.first, two.last, two.opens), (Day(2026, 12, 13), sunday, Day(2026, 12, 13)));
    });
  });

  group('打金額時', () {
    String typed(OfferingCurrency c, String text) => c.typed(text) ?? 'refused';

    test('只留數字和一個小數點，邊打邊加千分位', () {
      expect(typed(OfferingCurrency.twd, '1234567'), '1,234,567');
      expect(typed(OfferingCurrency.twd, '1,2345'), '12,345');
      expect(typed(OfferingCurrency.twd, 'a12b'), '12');
      expect(typed(OfferingCurrency.twd, '1234.5'), '1,234.5');
      expect(typed(OfferingCurrency.twd, '12.'), '12.');
      expect(typed(OfferingCurrency.twd, '.5'), '0.5');
      expect(typed(OfferingCurrency.twd, '007'), '7');
      expect(typed(OfferingCurrency.twd, '0'), '0');
      expect(typed(OfferingCurrency.twd, ''), '');
    });

    test('多一個小數點、多一位小數、超過上限：不收', () {
      expect(typed(OfferingCurrency.twd, '1.2.'), 'refused');
      expect(typed(OfferingCurrency.twd, '1.234'), 'refused');
      expect(typed(OfferingCurrency.jpy, '12.'), 'refused');
      expect(typed(OfferingCurrency.twd, '99999999999999'), 'refused');
    });
  });
}
