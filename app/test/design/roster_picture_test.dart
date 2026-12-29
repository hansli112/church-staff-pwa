import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/design/tokens.dart';
import 'package:martha/core/languages.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/share_changes.dart';
import 'package:martha/domain/share_pages.dart';
import 'package:martha/features/rosters/roster_image.dart';
import 'package:martha/features/rosters/roster_image_pane.dart' show picturePixelRatio;

import '../support/harness.dart';

// The pictures of one day and of a season (#320): every name whole, on its
// own line, however many duties and people there are.

const duties14 = [
  '司會', '敬拜主領', '配唱', '司琴', '吉他', '貝斯', '鼓', '音控', //
  '投影字幕', '直播', '招待', '奉獻', '兒童主日學老師', '場地佈置',
];
const names = ['陳志玲', '游怡柏', '楊豪惠', '歐陽惠如', '李美玉', '王小明', '林同工'];

/// The Sundays of 2027's first [months] months, three on every duty.
List<Roster> sundays(List<String> duties, {int months = 3}) => [
  for (var d = Day(2027, 1, 3); d.isBefore(Day(2027, 1 + months, 1)); d = d.addDays(7))
    Roster(
      type: 'sunday',
      day: d,
      duties: [
        for (final (i, duty) in duties.indexed)
          Duty(role: duty, people: [for (var n = 0; n < 3; n++) names[(i + d.day + n) % names.length]]),
      ],
    ),
];

void main() {
  Future<Size> pump(
    WidgetTester tester, {
    required List<Roster> days,
    required PictureLayout layout,
    List<String> duties = duties14,
    double textScale = 1,
    bool weekdays = false,
    ShareChanges? changes,
    AppLanguage language = AppLanguage.zhHant,
    String subtitle = '2027年1月到3月',
    String title = '主日崇拜',
    String church = '恩典堂',
  }) async {
    await pumpWidgetInApp(
      tester,
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SingleChildScrollView(
          child: RosterImage(
            church: church,
            title: title,
            subtitle: subtitle,
            layout: layout,
            weekdays: weekdays,
            days: days,
            duties: duties,
            changes: changes,
          ),
        ),
      ),
      textScale: textScale,
      language: language,
    );
    expect(tester.takeException(), isNull);
    return tester.getSize(find.byType(RosterImage));
  }

  /// That [name] is on one line, whole, wherever it is.
  void expectWhole(WidgetTester tester, String name) {
    final found = tester.renderObjectList<RenderParagraph>(
      find.descendant(of: find.text(name), matching: find.byType(RichText)),
    );
    expect(found, isNotEmpty, reason: name);
    for (final p in found) {
      final line = TextPainter(text: p.text, textDirection: TextDirection.ltr)..layout();
      expect(p.size.height, line.height, reason: '$name on one line');
      expect(p.size.width, greaterThanOrEqualTo(line.width), reason: '$name not cut');
      expect(p.didExceedMaxLines, isFalse, reason: name);
      line.dispose();
    }
  }

  group('a season', () {
    testWidgets('14 duties, three on each, five Sundays in a month: no name cut', (tester) async {
      final size = await pump(tester, days: sundays(duties14), layout: PictureLayout.dayRows);
      for (final n in names) {
        expectWhole(tester, n);
      }
      for (final duty in duties14) {
        final p = tester.renderObject<RenderParagraph>(
          find.descendant(of: find.text(duty), matching: find.byType(RichText)),
        );
        expect(p.didExceedMaxLines, isFalse, reason: duty);
      }
      expect(picturePixelRatio(size), greaterThan(2.5), reason: 'still sharp zoomed in: $size');
    });

    testWidgets('its date again at the end past twelve duties, not at twelve', (tester) async {
      for (final (count, dates) in [(13, 2), (12, 1)]) {
        final duties = duties14.sublist(0, count);
        await pump(tester, days: sundays(duties), duties: duties, layout: PictureLayout.dayRows);
        expect(find.text('1/3'), findsNWidgets(dates), reason: '$count duties');
      }
    });

    testWidgets('every other day shaded, each picture from its first; a line only between months', (tester) async {
      Finder filled(Color color) => find.descendant(
        of: find.byType(RosterImage),
        matching: find.byWidgetPredicate((w) => w is ColoredBox && w.color == color),
      );
      for (final days in [sundays(duties14, months: 2), sundays(duties14).sublist(5)]) {
        // With one of the shaded days off.
        days[3] = Roster(type: 'sunday', day: days[3].day, noService: true, noServiceReason: '過年');
        await pump(tester, days: days, layout: PictureLayout.dayRows);
        final stripes = [
          for (final e in filled(AppColors.light.background).evaluate()) tester.getRect(find.byWidget(e.widget)),
        ];
        expect(stripes, hasLength(days.length ~/ 2));
        final picture = tester.getRect(find.byType(RosterImage));
        for (final (i, day) in days.indexed) {
          final date = tester.getCenter(find.text('${day.day.month}/${day.day.day}').first);
          expect(stripes.where((r) => r.contains(date)), hasLength(i.isOdd ? 1 : 0), reason: '$i');
        }
        for (final r in stripes) {
          // Past the table by 6, inside the page's margin of 16.
          expect(r.left - picture.left, 10);
          expect(picture.right - r.right, 10);
        }
        // Thin: under the duties' names alone. Heavy: each month's end.
        final heights = [for (final e in filled(AppColors.light.separator).evaluate()) e.size!.height];
        expect(heights, [0.5]);
        final months = {for (final d in days) d.day.month}.length;
        expect(filled(AppColors.light.secondaryLabel).evaluate(), hasLength(months));
      }
    });

    testWidgets('a duty or two: the words over the table are not cut either', (tester) async {
      await pump(
        tester,
        days: sundays(const ['司琴']),
        duties: const ['司琴'],
        layout: PictureLayout.dayRows,
        subtitle: '2026年11月到2027年1月（1/2）',
      );
      expectWhole(tester, '2026年11月到2027年1月（1/2）');
    });

    testWidgets('a day with no meeting is one line across, with why', (tester) async {
      final days = sundays(duties14);
      days[5] = Roster(type: 'sunday', day: days[5].day, noService: true, noServiceReason: '春節暫停');
      await pump(tester, days: days, layout: PictureLayout.dayRows);
      expectWhole(tester, '沒有聚會・春節暫停');
      expect(find.text('2/7'), findsNWidgets(2));
    });

    testWidgets('the weekday under the date, a service that meets more than once a week', (tester) async {
      await pump(tester, days: sundays(duties14), layout: PictureLayout.dayRows, weekdays: true);
      expect(find.text('週日'), findsNWidgets(13));
    });

    testWidgets('a long 主題 and tag, a long name in Latin letters: nothing overflows', (tester) async {
      final days = sundays(duties14);
      days[0] = days[0].copyWith(
        events: const [
          EventTag(name: '在基督裡成為新造的人，舊事已過，都變成新的了', color: null),
          EventTag(name: '受難節聯合崇拜暨浸禮', color: 0),
        ],
        duties: const [
          Duty(role: '司會', people: ['Christopher Alexander Anderson']),
        ],
      );
      final long = await pump(tester, days: days, layout: PictureLayout.dayRows);
      expect(find.text('Christopher Alexander Anderson'), findsOneWidget);
      expect(long.width, lessThan(2400));
      expect(
        picturePixelRatio(const Size(2400, 1800)) * picturePixelRatio(const Size(2400, 1800)) * 2400 * 1800,
        lessThanOrEqualTo(12e6 + 1),
      );
    });

    testWidgets('換人 and 拿掉 marked, the name still whole', (tester) async {
      final days = sundays(duties14);
      final was = SharedMonth.of(service: 'sunday', month: Day(2027, 1, 1), duties: duties14, days: days.sublist(0, 5));
      days[0] = days[0].copyWith(
        duties: [
          const Duty(role: '司會', people: ['新來的']),
          ...days[0].duties.skip(1),
        ],
      );
      final changes = shareChanges(
        [ShareSnapshot(month: was, at: DateTime.utc(2026, 12, 20), by: 'pastor')],
        days,
        duties14,
      );
      await pump(tester, days: days, layout: PictureLayout.dayRows, changes: changes);
      expect(find.byType(MarkedName), findsNWidgets(3));
      expectWhole(tester, '新來的');
    });

    testWidgets('as large on a phone with large text', (tester) async {
      final size = await pump(tester, days: sundays(duties14), layout: PictureLayout.dayRows);
      expect(await pump(tester, days: sundays(duties14), layout: PictureLayout.dayRows, textScale: 2), size);
    });

    testWidgets('in English and German', (tester) async {
      const english = ['Worship leader', 'Sound', 'Children’s Sunday school teacher', 'Verantwortungsübernahme'];
      for (final language in [AppLanguage.en, AppLanguage.de]) {
        await pump(
          tester,
          days: sundays(english),
          duties: english,
          layout: PictureLayout.dayRows,
          language: language,
          subtitle: 'January to March 2027',
        );
        expectWhole(tester, 'January to March 2027');
        for (final duty in english) {
          final p = tester.renderObject<RenderParagraph>(
            find.descendant(of: find.text(duty), matching: find.byType(RichText)),
          );
          expect(p.didExceedMaxLines, isFalse, reason: duty);
        }
      }
    });
  });

  group('the head', () {
    double baseline(WidgetTester tester, String text) {
      final box = tester.renderObject<RenderParagraph>(find.text(text));
      final p = TextPainter(text: box.text, textDirection: TextDirection.ltr)..layout();
      final y = tester.getTopLeft(find.text(text)).dy + p.computeDistanceToActualBaseline(TextBaseline.alphabetic);
      p.dispose();
      return y;
    }

    /// The service's name left and [dates] right, on one baseline.
    void expectOneLine(WidgetTester tester, String title, String dates, {required double margin}) {
      final picture = tester.getRect(find.byType(RosterImage));
      final name = tester.getRect(find.text(title));
      final when = tester.getRect(find.text(dates));
      expect(name.left, picture.left + margin);
      expect(when.right, picture.right - margin);
      expect(when.left - name.right, greaterThanOrEqualTo(16));
      expect(baseline(tester, dates), moreOrLessEquals(baseline(tester, title), epsilon: 0.5));
    }

    void expectBelow(WidgetTester tester, String title, String dates) {
      final name = tester.getRect(find.text(title));
      final when = tester.getRect(find.text(dates));
      expect(when.top, greaterThanOrEqualTo(name.bottom));
      expect(when.left, name.left);
    }

    testWidgets('a season: the name and the dates on one line', (tester) async {
      await pump(tester, days: sundays(duties14), layout: PictureLayout.dayRows);
      expectOneLine(tester, '主日崇拜', '2027年1月到3月', margin: 16);
    });

    testWidgets('a narrow one: the dates on the next line, the picture no wider for them', (tester) async {
      const dates = '2027年1月到3月（1/2）';
      final size = await pump(
        tester,
        days: sundays(['司會']),
        duties: ['司會'],
        layout: PictureLayout.dayRows,
        subtitle: dates,
      );
      expectBelow(tester, '主日崇拜', dates);
      expectWhole(tester, dates);
      expect(size.width, tester.getSize(find.text(dates)).width.ceilToDouble() + 32 + 1);
    });

    testWidgets('a month: on one line', (tester) async {
      await pump(tester, days: sundays(duties14, months: 1), layout: PictureLayout.dayColumns, subtitle: '2027年1月');
      expectOneLine(tester, '主日崇拜', '2027年1月', margin: 24);
    });

    testWidgets('a narrow month: the dates on the next line', (tester) async {
      await pump(
        tester,
        days: [
          sundays(['司會']).first,
        ],
        duties: ['司會'],
        layout: PictureLayout.dayColumns,
        subtitle: '2027年1月3日－1月9日',
      );
      expectBelow(tester, '主日崇拜', '2027年1月3日－1月9日');
    });

    testWidgets('one day: the day and its weekday, on one line', (tester) async {
      await pump(tester, days: [sundays(duties14).first], layout: PictureLayout.list);
      expectOneLine(tester, '主日崇拜', '1月3日 週日', margin: 24);
    });

    testWidgets('a name too long for the picture goes on to another line, the dates after it', (tester) async {
      const long = '青年崇拜暨大專社青聯合聚會與年度感恩禮拜特別場次青年崇拜暨大專社青聯合聚會';
      for (final layout in [PictureLayout.dayRows, PictureLayout.dayColumns, PictureLayout.list]) {
        await pump(
          tester,
          days: [
            sundays(['司會']).first,
          ],
          duties: ['司會'],
          layout: layout,
          title: long,
        );
        expect(tester.getSize(find.text(long)).width, lessThanOrEqualTo(420));
        final dates = layout == PictureLayout.list ? '1月3日 週日' : '2027年1月到3月';
        expectBelow(tester, long, dates);
      }
    });

    testWidgets('16 between the two is room enough for one line', (tester) async {
      const title = '主日崇拜主日崇拜';
      await pump(tester, days: [sundays(duties14).first], layout: PictureLayout.list, title: title);
      expectOneLine(tester, title, '1月3日 週日', margin: 24);
      final gap = tester.getRect(find.text('1月3日 週日')).left - tester.getRect(find.text(title)).right;
      expect(gap, lessThan(24), reason: 'else this says nothing of the least');
    });

    testWidgets('a long church’s name goes on to another line, a month’s picture no wider', (tester) async {
      const long = '台灣基督教恩典靈糧福音中心附設社區關懷協會大專社青聯合牧區';
      Future<Size> month(String church) => pump(
        tester,
        days: sundays(duties14, months: 1),
        layout: PictureLayout.dayColumns,
        church: church,
      );
      final short = await month('恩典堂');
      expect(short.width, greaterThan(420 + 48), reason: 'the table is the widest');
      expect((await month(long)).width, short.width);
      final name = tester.renderObject<RenderParagraph>(find.text(long));
      expect(name.size.width, lessThanOrEqualTo(420));
      expect(name.size.height, greaterThan(tester.getSize(find.text('2027年1月到3月')).height), reason: 'two lines');
      expect(name.didExceedMaxLines, isFalse);
    });

    testWidgets('long dates in English and German: on the next line where narrow, whole', (tester) async {
      for (final (language, title, dates) in [
        (AppLanguage.en, 'Sunday Service', 'November to January 2027'),
        (AppLanguage.de, 'Gottesdienst am Sonntag', 'Mai 2026 bis Januar 2027'),
      ]) {
        await pump(
          tester,
          days: sundays(['A', 'B']),
          duties: ['A', 'B'],
          layout: PictureLayout.dayRows,
          language: language,
          title: title,
          subtitle: dates,
        );
        expectBelow(tester, title, dates);
        expectWhole(tester, dates);
      }
    });
  });

  group('one day', () {
    final day = Roster(
      type: 'sunday',
      day: Day(2027, 1, 3),
      events: const [
        EventTag(name: '在基督裡成為新造的人', color: null),
        EventTag(name: '聖餐', color: 0),
      ],
      duties: const [
        Duty(role: '司會', people: ['陳志玲']),
        Duty(role: '司琴'),
        Duty(role: '招待', people: names),
      ],
    );

    testWidgets('a duty a line, its names after it, 待定 for nobody', (tester) async {
      final size = await pump(
        tester,
        days: [day],
        duties: const ['司會', '司琴', '招待'],
        layout: PictureLayout.list,
      );
      expect(size.width, 360);
      expect(find.text('1月3日 週日'), findsOneWidget);
      expect(find.text('主題：在基督裡成為新造的人'), findsOneWidget);
      expect(find.text('聖餐'), findsOneWidget);
      expect(find.text('待定'), findsOneWidget);
      // Broken between names only: each is a line of its own height.
      final one = tester.getSize(find.textContaining('王小明')).height;
      for (final n in names) {
        expect(tester.getSize(find.textContaining(n).last).height, one, reason: n);
      }
    });

    testWidgets('no meeting: why, and no duties', (tester) async {
      await pump(
        tester,
        days: [Roster(type: 'sunday', day: Day(2027, 1, 3), noService: true, noServiceReason: '聯合聚會')],
        duties: const [],
        layout: PictureLayout.list,
      );
      expect(find.text('沒有聚會'), findsOneWidget);
      expect(find.text('聯合聚會'), findsOneWidget);
    });
  });
}
