import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/offering.dart';

import '../support/harness.dart';
import '../support/seed.dart';
import 'attendance_test.dart' show eveningOf, withAttendance, withJoy;
import 'offering_test.dart' show go, inRow, tapText, withOffering;

// 補填奉獻和人數 (#314): 填寫 on an 未填 row, and 填寫其他日期.

/// Saturday 12/26, 21:30: 主日崇拜 met on 12/20 and is filled in, 青年崇拜
/// meets today. 李美玉 fills in 主日崇拜's, 陳志豪 青年崇拜's.
MemoryBackend _offering({Member as = pastor}) {
  final b = withOffering(
    seededChurch(as: as, clock: () => ChurchTimeZone.taipei.instantOf(DateTime.utc(2026, 12, 26, 21, 30))),
  );
  b.churches['grace'] = b.churches['grace']!.copyWith(offeringSince: () => Day(2026, 12, 20));
  b.offeringFillers['grace'] = {
    'service:sunday': ['mei'],
    'service:youth': ['hao'],
  };
  b.offeringDays['grace'] = {
    'service:sunday': {
      Day(2026, 12, 20): (const OfferingDay(amounts: {'tithe': 100000}), 'mei'),
    },
  };
  return b;
}

/// Monday 10/5, 青年崇拜 only (Saturdays), no roster: nothing to list.
MemoryBackend _nothingYet({Day? since}) {
  final b = withAttendance(withOffering(seededChurch(clock: eveningOf(Day(2026, 10, 5)))));
  b.setServices('grace', [youthService]);
  b.rosters['grace']!.clear();
  b.churches['grace'] = b.churches['grace']!.copyWith(
    attendanceSince: () => since ?? Day(2026, 10, 4),
    offeringSince: () => since ?? Day(2026, 10, 4),
  );
  return b;
}

/// Sunday 10/18: 喜樂小組 met on 10/16 (未填), 主日崇拜 on 10/11 (filled in)
/// and meets today, so the page opens on the week of 10/11.
MemoryBackend _attendance() {
  final b = withJoy(withAttendance(seededChurch(clock: eveningOf(Day(2026, 10, 18)))));
  b.attendance['grace'] = {
    'service:sunday': AttendanceRecord(days: {Day(2026, 10, 11): const AttendanceDay.count(120)}),
  };
  return b;
}

/// Picks [date] of the month [back] before the one shown.
Future<void> _pickDate(WidgetTester tester, {int back = 0, required int date}) async {
  for (var i = 0; i < back; i++) {
    await tester.tap(find.byTooltip('上個月'));
    await settle(tester);
  }
  await tapText(tester, '$date');
}

Future<void> _tapShown(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 100, scrollable: find.byType(Scrollable).first);
  await tester.ensureVisible(finder);
  await settle(tester);
  await tester.tap(finder);
  await settle(tester);
}

Future<void> _enter(WidgetTester tester, String label, String value) async {
  await tester.enterText(find.widgetWithText(TextField, label), value);
  await tester.pump();
  await tapText(tester, '儲存');
}

void main() {
  group('奉獻統計', () {
    testWidgets("an 未填 row, today's too, has 填寫, opening 填寫奉獻", (tester) async {
      await pumpApp(tester, _offering());
      await go(tester, '/me/offering');
      expect(inRow('主日崇拜', 'NT\$1,000'), findsOneWidget);
      expect(inRow('主日崇拜', '填寫'), findsNothing);
      expect(inRow('青年崇拜', '今天 · 12月26日 週六'), findsOneWidget);
      expect(find.textContaining('個未填'), findsNothing, reason: "today's is not counted");
      expect(find.text('未填'), findsNothing);
      await tester.tap(inRow('青年崇拜', '填寫'));
      await settle(tester);
      expect(find.text('青年崇拜 · 今天 · 12月26日 週六'), findsOneWidget);
    });

    testWidgets('填寫其他日期: the 聚會, the day, the sheet; then the week of that day', (tester) async {
      final b = _offering();
      await pumpApp(tester, b);
      await go(tester, '/me/offering');
      await _tapShown(tester, find.text('填寫其他日期'));
      await tapText(tester, '主日崇拜');
      await _pickDate(tester, back: 1, date: 1);
      expect(find.text('主日崇拜 · 11月1日 週日'), findsOneWidget);
      await _enter(tester, '十一奉獻', '500');
      expect(b.offeringDays['grace']!['service:sunday']![Day(2026, 11, 1)]!.$1.amounts, {'tithe': 50000});
      expect(find.text('11月1日 – 11月7日'), findsOneWidget);
      expect(inRow('主日崇拜', 'NT\$500'), findsOneWidget);
    });

    testWidgets('with one 聚會, straight to the day; past the 12 weeks, the page stays and says which day', (
      tester,
    ) async {
      final b = _offering();
      b.setServices('grace', [sundayService]);
      await pumpApp(tester, b);
      await go(tester, '/me/offering');
      await _tapShown(tester, find.text('填寫其他日期'));
      await _pickDate(tester, back: 4, date: 30);
      expect(find.text('主日崇拜 · 8月30日 週日'), findsOneWidget);
      await _enter(tester, '十一奉獻', '500');
      expect(b.offeringDays['grace']!['service:sunday']![Day(2026, 8, 30)]!.$1.amounts, {'tithe': 50000});
      expect(find.text('12月20日 – 12月26日'), findsOneWidget);
      expect(find.text('已儲存 · 8月30日 週日'), findsOneWidget);
    });

    testWidgets('填寫其他日期 not saved: back to the week it was picked from', (tester) async {
      final b = _offering();
      await pumpApp(tester, b);
      await go(tester, '/me/offering');
      await _tapShown(tester, find.text('填寫其他日期'));
      await tapText(tester, '主日崇拜');
      await _pickDate(tester, back: 1, date: 1);
      b.writeHeld = Completer();
      await _enter(tester, '十一奉獻', '500');
      expect(find.text('11月1日 – 11月7日'), findsOneWidget);
      b.writeHeld!.completeError(const CloudException(CloudErrorCode.unavailable));
      await settle(tester);
      expect(find.text('12月20日 – 12月26日'), findsOneWidget);
    });

    testWidgets('whoever reports has left the church: 設定負責回報 in place of 提醒', (tester) async {
      final b = _offering();
      b.offeringFillers['grace'] = {
        'service:sunday': ['gone'],
      };
      b.offeringDays['grace'] = {};
      await pumpApp(tester, b);
      await go(tester, '/me/offering');
      expect(find.text('提醒'), findsNothing);
      expect(find.text('設定負責回報'), findsOneWidget);
    });

    testWidgets('who only fills in has 填寫, and no 填寫其他日期', (tester) async {
      await pumpApp(tester, _offering(as: staffHao));
      await go(tester, '/me/offering');
      expect(inRow('青年崇拜', '填寫'), findsOneWidget);
      expect(find.text('填寫其他日期'), findsNothing);
    });

    testWidgets('just turned on with nothing to list yet: says when, with 填寫其他日期', (tester) async {
      await pumpApp(tester, _nothingYet());
      await go(tester, '/me/offering');
      expect(find.text('聚會當天才會列在這裡'), findsOneWidget);
      expect(find.text('填寫其他日期'), findsOneWidget);
      expect(find.text('還沒有要填的聚會'), findsNothing);
      await tapText(tester, '填寫其他日期');
      expect(find.byType(DayCalendar), findsOneWidget);
    });

    testWidgets('an empty week of a church on for longer does not say that', (
      tester,
    ) async {
      await pumpApp(tester, _nothingYet(since: Day(2026, 9, 20)));
      await go(tester, '/me/offering');
      expect(find.text('聚會當天才會列在這裡'), findsNothing);
      expect(find.text('還沒有要填的聚會'), findsOneWidget);
      expect(find.text('填寫其他日期'), findsOneWidget);
    });

    testWidgets('nobody to report any of the 未填: 設定負責回報 in place of 提醒', (
      tester,
    ) async {
      final b = _offering();
      b.offeringFillers['grace'] = {};
      b.offeringDays['grace'] = {};
      await pumpApp(tester, b);
      await go(tester, '/me/offering');
      expect(find.text('還有 1 個未填'), findsOneWidget);
      expect(find.text('提醒'), findsNothing);
      await tapText(tester, '設定負責回報');
      expect(find.text('主日崇拜的奉獻'), findsOneWidget);
    });
  });

  group('人數統計', () {
    testWidgets('an 未填 row has 填寫, opening 填寫人數', (tester) async {
      await pumpApp(tester, _attendance());
      await go(tester, '/me/attendance');
      expect(inRow('喜樂小組', '10月16日 週五'), findsOneWidget);
      expect(find.text('未填'), findsNothing);
      await tester.tap(inRow('喜樂小組', '填寫'));
      await settle(tester);
      expect(find.text('喜樂小組 · 10月16日 週五'), findsOneWidget);
    });

    testWidgets('填寫其他日期 lists the groups, a service with its 小組; then the week of that day', (tester) async {
      final b = _attendance();
      await pumpApp(tester, b);
      await go(tester, '/me/attendance');
      await _tapShown(tester, find.text('填寫其他日期'));
      final titles = [
        for (final e in find.byType(ListRow).evaluate())
          if ((e.widget as ListRow) case final row when row.chevron == true && row.subtitle == null) row.title,
      ];
      expect(titles.sublist(titles.length - 3), ['主日崇拜', '喜樂小組', '青年崇拜']);
      await tapText(tester, '喜樂小組');
      await _pickDate(tester, back: 1, date: 4);
      await _enter(tester, '人數', '8');
      expect(b.attendance['grace']!['small:joy']!.days[Day(2026, 9, 4)], const AttendanceDay.count(8));
      expect(find.text('8月30日 – 9月5日'), findsOneWidget);
      expect(inRow('喜樂小組', '8 人'), findsOneWidget);
    });

    testWidgets('填寫其他日期 not saved: back to the week it was picked from', (tester) async {
      final b = _attendance();
      await pumpApp(tester, b);
      await go(tester, '/me/attendance');
      await _tapShown(tester, find.text('填寫其他日期'));
      await tapText(tester, '喜樂小組');
      await _pickDate(tester, back: 1, date: 4);
      b.writeHeld = Completer();
      await _enter(tester, '人數', '8');
      expect(find.text('8月30日 – 9月5日'), findsOneWidget);
      b.writeHeld!.completeError(const CloudException(CloudErrorCode.unavailable));
      await settle(tester);
      expect(find.text('10月11日 – 10月17日'), findsOneWidget);
    });

    testWidgets('a day further back than the pages read comes with what it has, and the page stays', (tester) async {
      final b = _attendance();
      (b.attendance['grace'] ??= {})['small:joy'] = AttendanceRecord(
        days: {Day(2026, 7, 3): const AttendanceDay.count(30)},
      );
      await pumpApp(tester, b);
      await go(tester, '/me/attendance');
      await _tapShown(tester, find.text('填寫其他日期'));
      await tapText(tester, '喜樂小組');
      await _pickDate(tester, back: 3, date: 3);
      expect(tester.widget<TextField>(find.widgetWithText(TextField, '人數')).controller!.text, '30');
      await _enter(tester, '人數', '31');
      expect(b.attendance['grace']!['small:joy']!.days[Day(2026, 7, 3)], const AttendanceDay.count(31));
      expect(find.text('10月11日 – 10月17日'), findsOneWidget);
      expect(find.text('已儲存 · 7月3日 週五'), findsOneWidget);
    });

    testWidgets('nobody to report any of the 未填: 設定負責回報 in place of 提醒', (
      tester,
    ) async {
      final b = _attendance();
      b.members['grace']!['hao'] = staffHao;
      await pumpApp(tester, b);
      await go(tester, '/me/attendance');
      expect(find.text('還有 1 個未填'), findsOneWidget);
      expect(find.text('提醒'), findsNothing);
      await tapText(tester, '設定負責回報');
      expect(find.text('喜樂小組的聚會人數'), findsOneWidget);
    });

    testWidgets('just turned on with nothing to list yet: says when, with 填寫其他日期', (tester) async {
      await pumpApp(tester, _nothingYet());
      await go(tester, '/me/attendance');
      expect(find.text('聚會當天才會列在這裡'), findsOneWidget);
      expect(find.text('填寫其他日期'), findsOneWidget);
    });
  });

  testWidgets('首頁: 人數統計 and 奉獻統計 have 填寫, opening their pages', (tester) async {
    final b = _attendance();
    withOffering(b);
    await pumpApp(tester, b);
    await go(tester, '/home');
    expect(inRow('人數統計', '還有 1 個未填'), findsOneWidget);
    expect(inRow('奉獻統計', '填寫'), findsOneWidget);
    await tester.tap(inRow('人數統計', '填寫'));
    await settle(tester);
    expect(find.text('10月11日 – 10月17日'), findsOneWidget);
  });

  testWidgets('390 wide, German, long names: the names whole beside Eintragen', (tester) async {
    const long = '青年與社青聯合感恩見證聚會與禱告分享之夜';
    final b = _attendance();
    b.smallGroups['grace'] = {
      'joy': const SmallGroupDetails(id: 'joy', name: long, service: 'sunday', weekday: DateTime.friday),
    };
    withOffering(b);
    b.setServices('grace', [sundayService.copyWith(name: long), youthService]);
    await pumpApp(tester, b, deviceLocales: const [Locale('de', 'DE')]);
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    for (final path in ['/me/attendance', '/me/offering', '/home']) {
      await go(tester, path);
      expect(tester.takeException(), isNull, reason: path);
      for (final button in find.widgetWithText(RowButton, 'Eintragen').evaluate()) {
        final rect = tester.getRect(find.byWidget(button.widget));
        expect(rect.right, lessThanOrEqualTo(390), reason: path);
      }
      expect(find.text('Eintragen'), findsWidgets, reason: path);
    }
  });

  for (final (locale, fill) in const [(Locale('zh', 'TW'), '填寫'), (Locale('de', 'DE'), 'Eintragen')]) {
    testWidgets('390 wide, text twice the size, $locale: $fill under the name, not beside it', (tester) async {
      const long = '青年與社青聯合感恩見證聚會與禱告分享之夜';
      final b = _attendance();
      b.smallGroups['grace'] = {
        'joy': const SmallGroupDetails(id: 'joy', name: long, service: 'sunday', weekday: DateTime.friday),
      };
      withOffering(b);
      b.setServices('grace', [sundayService.copyWith(name: long), youthService]);
      await pumpApp(tester, b, deviceLocales: [locale], textScale: 2);
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      for (final path in ['/me/attendance', '/me/offering', '/home']) {
        await go(tester, path);
        expect(tester.takeException(), isNull, reason: path);
        final buttons = find.widgetWithText(RowButton, fill).evaluate().toList();
        expect(buttons, isNotEmpty, reason: path);
        for (final button in buttons) {
          final found = find.byWidget(button.widget);
          final row = find.ancestor(of: found, matching: find.byType(ListRow));
          // The title, the first of a row's texts; balanced, so not one Text.
          final title = find.descendant(of: row, matching: find.byType(BalancedText)).first;
          expect(tester.getRect(found).top, greaterThanOrEqualTo(tester.getRect(title).bottom), reason: path);
          expect(tester.getRect(found).right, lessThanOrEqualTo(390), reason: path);
        }
      }
    });
  }
}
