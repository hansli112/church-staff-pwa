import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/state/attendance.dart';
import 'package:martha/state/export.dart';
import 'package:martha/state/providers.dart';
import 'package:martha/state/session.dart';

import '../support/harness.dart';
import '../support/seed.dart';
import '../support/telemetry.dart';

// 人數統計 and 小組 (#85). 主日崇拜 meets on Sundays; 10/4 has a roster.

/// 21:30 at the church on [day].
DateTime Function() eveningOf(Day day) =>
    () => ChurchTimeZone.taipei.instantOf(DateTime.utc(day.year, day.month, day.day, 21, 30));

/// [b] with 人數統計 on since 10/1.
MemoryBackend withAttendance(MemoryBackend b) {
  b.churches['grace'] = b.churches['grace']!.copyWith(attendanceSince: () => Day(2026, 10, 1));
  return b;
}

/// 喜樂小組 of 主日崇拜, meeting on Fridays from 10/2, led by 陳志豪.
const joy = SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday', weekday: DateTime.friday);

MemoryBackend withJoy(MemoryBackend b, {SmallGroupDetails group = joy}) {
  b.smallGroups['grace'] = {group.id: group};
  b.members['grace']!['hao'] = staffHao.withIdentities(const [SmallGroupLead('joy')]);
  return b;
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await settle(tester);
}

/// [text] in the row titled [title].
Finder inRow(String title, String text) => find.descendant(
  of: find.ancestor(of: find.text(title), matching: find.byType(ListRow)),
  matching: find.text(text),
);

/// Scrolls the page until [finder] shows, and on past the tab bar that
/// covers the bottom: a service's page is long (#94).
Future<void> scrollToShow(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 200, scrollable: find.byType(Scrollable).last);
  await tester.drag(find.byType(Scrollable).last, const Offset(0, -200));
  await settle(tester);
}

class _Saver implements FileSaver {
  final files = <(String, Uint8List, String)>[];

  @override
  Future<bool> save(String name, Uint8List bytes, String mimeType) async {
    files.add((name, bytes, mimeType));
    return true;
  }

  @override
  Future<bool> saveAll(List<(String, Uint8List)> all, String mimeType, {required String title}) async {
    files.addAll([for (final (name, bytes) in all) (name, bytes, mimeType)]);
    return true;
  }
}

Future<void> go(WidgetTester tester, String path) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
  await settle(tester);
}

void main() {
  testWidgets("a service's 負責人 fills in Sunday's 人數 from 首頁, and its page keeps it", (tester) async {
    final b = withAttendance(seededChurch(as: editor, clock: eveningOf(Day(2026, 10, 4))));
    final telemetry = RecordingTelemetry();
    await pumpApp(tester, b, overrides: [telemetryProvider.overrideWithValue(telemetry)]);
    await go(tester, '/home');
    expect(find.text('填寫人數'), findsOneWidget);
    // The card, above 我接下來的服事, which has 主日崇拜 too.
    await tester.tap(find.text('主日崇拜').first);
    await settle(tester);
    await tester.enterText(find.widgetWithText(TextField, '人數'), '120');
    await tester.pump();
    await tapText(tester, '儲存');
    expect(b.attendance['grace']!['service:sunday']!.days[Day(2026, 10, 4)], const AttendanceDay.count(120));
    expect(telemetry.named('attendance_report'), [null]);
    expect(find.text('填寫人數'), findsNothing, reason: 'filled in');

    await go(tester, '/me/groups/service/sunday');
    await scrollToShow(tester, inRow('聚會人數', '120 人'));
    expect(inRow('聚會人數', '120 人'), findsOneWidget, reason: 'its page says the latest in one row (#95)');
    await tester.tap(inRow('聚會人數', '120 人'));
    await settle(tester);
    expect(find.text('主日崇拜的聚會人數'), findsOneWidget);
    expect(find.text('120 人'), findsOneWidget);
    expect(find.text('填寫其他日期'), findsOneWidget);
  });

  testWidgets('a service on several weekdays asks for 人數 on each with a roster', (tester) async {
    final b = withAttendance(seededChurch(as: editor, clock: eveningOf(Day(2026, 10, 11))));
    b.setServices('grace', [
      sundayService.copyWith(weekdays: [DateTime.wednesday, DateTime.sunday]),
      youthService,
    ]);
    b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 7))] = Roster(type: 'sunday', day: Day(2026, 10, 7));
    await pumpApp(tester, b);
    await go(tester, '/home');
    expect(find.textContaining('10月11日'), findsWidgets, reason: "Sunday's");
    expect(find.textContaining('10月7日'), findsWidgets, reason: "Wednesday's, which has a roster too");
  });

  testWidgets(
    'from 2026-11-26 a service asks for 人數 every time it meets, roster or not, but not on a 沒有聚會; its page has no 聚會時間',
    (tester) async {
      final b = withAttendance(seededChurch(as: editor, clock: eveningOf(Day(2026, 12, 6))));
      b.setServices('grace', [
        sundayService.copyWith(weekdays: [DateTime.wednesday, DateTime.sunday]),
        youthService,
      ]);
      b.rosters['grace']![Roster.idFor('sunday', Day(2026, 11, 29))] = Roster(
        type: 'sunday',
        day: Day(2026, 11, 29),
        noService: true,
      );
      await pumpApp(tester, b);
      await go(tester, '/me/groups/service/sunday/attendance');
      expect(find.text('聚會時間'), findsNothing, reason: 'when it meets is set on the service');
      expect(find.textContaining('12月2日'), findsOneWidget, reason: 'a Wednesday with no roster');
      expect(find.textContaining('11月29日'), findsNothing, reason: '沒有聚會');
      expect(find.textContaining('11月25日'), findsNothing, reason: 'before then, by its rosters');
    },
  );

  testWidgets('首頁連結 (每日靈糧) stays at the top of 首頁, above 填寫人數', (tester) async {
    final b = withAttendance(seededChurch(as: editor, clock: eveningOf(Day(2026, 10, 4))))
      ..churchLinks['grace'] = const ChurchLink(title: '每日靈糧', url: 'https://grace.example/daily');
    await pumpApp(tester, b);
    await go(tester, '/home');
    expect(tester.getTopLeft(find.text('每日靈糧')).dy, lessThan(tester.getTopLeft(find.text('填寫人數')).dy));
  });

  testWidgets('with 人數統計 off a 小組 is only a name: no meeting time, 人數 or 填寫人數', (tester) async {
    final b = withJoy(seededChurch(as: editor, clock: eveningOf(Day(2026, 10, 4))));
    await pumpApp(tester, b);
    await go(tester, '/home');
    expect(find.text('填寫人數'), findsNothing);
    await go(tester, '/me/groups/small/joy');
    expect(find.text('喜樂小組'), findsWidgets);
    expect(find.text('聚會時間'), findsNothing);
    expect(find.text('聚會人數'), findsNothing);
  });

  testWidgets('an admin turns 人數統計 on on its page from 設定, from today, and its list shows there', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/me');
    await tester.scrollUntilVisible(find.text('人數統計'), 200, scrollable: find.byType(Scrollable).last);
    expect(find.text('未開啟'), findsNWidgets(2), reason: '人數統計 and 奉獻統計, both off');
    await tapText(tester, '人數統計');
    expect(find.text('還沒有要填的聚會'), findsNothing, reason: 'nothing to list while off');
    await tester.tap(find.byType(Switch));
    await settle(tester);
    expect(b.churches['grace']!.attendanceSince, Day(2026, 9, 27), reason: "the Sunday of today's week (#316)");
    expect(find.text('聚會當天才會列在這裡'), findsOneWidget, reason: "once on, this week's list: 主日 10/4 is next week's");
  });

  testWidgets("turned on on a Monday, that week's Sunday meeting is listed, 未填 (#316)", (tester) async {
    final b = seededChurch(clock: eveningOf(Day(2026, 10, 5)));
    await pumpApp(tester, b);
    await go(tester, '/me/attendance');
    await tester.tap(find.byType(Switch));
    await settle(tester);
    expect(b.churches['grace']!.attendanceSince, Day(2026, 10, 4));
    expect(find.text('10月4日 週日'), findsOneWidget);
  });

  testWidgets('turned off and on again, ‹ still turns back to what was filled in, and asks nothing from before', (
    tester,
  ) async {
    final b = withJoy(withAttendance(seededChurch(clock: eveningOf(Day(2026, 10, 18)))));
    (b.attendance['grace'] ??= {})['small:joy'] = AttendanceRecord(
      days: {Day(2026, 9, 4): const AttendanceDay.count(9)},
    );
    await pumpApp(tester, b);
    await go(tester, '/me/attendance');
    final sw = find.descendant(of: find.widgetWithText(SwitchRow, '人數統計'), matching: find.byType(Switch));
    for (var i = 0; i < 2; i++) {
      await tester.scrollUntilVisible(sw, 100, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(sw);
      await settle(tester);
      await tester.tap(sw);
      await settle(tester);
    }
    expect(b.churches['grace']!.attendanceSince, Day(2026, 10, 18));
    await go(tester, '/me');
    await go(tester, '/me/attendance');

    Future<void> back() async {
      await tester.tap(find.byTooltip('上一週'), warnIfMissed: false);
      await settle(tester);
    }

    // 8/30 to 9/5, the earliest filled in, is as far back as it goes.
    for (var i = 0; i < 8; i++) {
      await back();
    }
    expect(find.text('8月30日 – 9月5日'), findsOneWidget);
    expect(inRow('喜樂小組', '9 人'), findsOneWidget);
    expect(find.widgetWithText(ListRow, '主日崇拜'), findsNothing, reason: 'nothing asked from before');
    expect(find.textContaining('個未填'), findsNothing);
    expect(find.text('提醒'), findsNothing);
  });

  testWidgets('a new 小組 says its 聚會時間 is not set, on its page and on 人數統計', (
    tester,
  ) async {
    final b = withJoy(
      withAttendance(seededChurch(clock: eveningOf(Day(2026, 10, 4)))),
      group: const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday'),
    );
    await pumpApp(tester, b);
    await go(tester, '/me/attendance');
    expect(inRow('喜樂小組', '還沒設聚會時間'), findsOneWidget, reason: 'a new 小組 is found here too');
    expect(inRow('喜樂小組', '提醒'), findsNothing);
    await tapText(tester, '喜樂小組');
    expect(find.text('喜樂小組的聚會人數'), findsOneWidget, reason: 'nothing to fill in: its 人數 page');
    expect(inRow('聚會時間', '未設定'), findsOneWidget, reason: 'set from here');
  });

  testWidgets('a 小組 that has not met since 人數統計 came on says which day, there by when it meets', (tester) async {
    // Monday: it meets on Friday, this week.
    final b = withJoy(seededChurch(clock: eveningOf(Day(2026, 10, 5))));
    b.churches['grace'] = b.churches['grace']!.copyWith(attendanceSince: () => Day(2026, 10, 5));
    await pumpApp(tester, b);
    await go(tester, '/me/attendance');
    expect(
      find.descendant(
        of: find.ancestor(of: find.text('喜樂小組'), matching: find.byType(ListRow)),
        matching: find.text('10月9日 週五'),
      ),
      findsOneWidget,
      reason: 'the day, as the meetings already met say theirs',
    );
    await go(tester, '/me/groups/small/joy');
    final next = find.text('每週五');
    expect(inRow('聚會時間', '每週五'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('聚會人數'), 200, scrollable: find.byType(Scrollable).last);
    expect(next, findsOneWidget, reason: 'said once, by 聚會時間');
  });

  testWidgets('填寫其他日期: a day it met off its 聚會時間, picked, then filled in', (
    tester,
  ) async {
    final b = withJoy(withAttendance(seededChurch(as: staffHao, clock: eveningOf(Day(2026, 10, 4)))));
    await pumpApp(tester, b);
    await go(tester, '/me/groups/small/joy/attendance');
    await tapText(tester, '填寫其他日期');
    await tester.tap(find.descendant(of: find.byType(CalendarDatePicker), matching: find.text('3')));
    await settle(tester);
    await tester.enterText(find.widgetWithText(TextField, '人數'), '12');
    await tester.pump();
    await tapText(tester, '儲存');
    expect(b.attendance['grace']!['small:joy']!.days[Day(2026, 10, 3)]?.count, 12);
  });

  testWidgets('改到別天 (#93): one meeting of a 小組 moved, the rest as they are; 改回 and 復原', (tester) async {
    final b = withJoy(withAttendance(seededChurch(as: staffHao, clock: eveningOf(Day(2026, 10, 4)))));
    await pumpApp(tester, b);
    await go(tester, '/me/groups/small/joy/attendance');
    await scrollToShow(tester, find.text('改到別天'));
    await tapText(tester, '改到別天');
    expect(find.text('哪一次聚會？'), findsOneWidget);
    await tester.tap(find.textContaining('10月9日'));
    await settle(tester);
    await tester.tap(find.descendant(of: find.byType(CalendarDatePicker), matching: find.text('16')));
    await settle(tester);
    expect(find.text('10月16日已經有聚會'), findsOneWidget, reason: 'it meets then anyway');
    expect(b.attendance['grace']!['small:joy']?.moves ?? const {}, isEmpty);

    await tapText(tester, '改到別天');
    await tester.tap(find.textContaining('10月9日'));
    await settle(tester);
    await tester.tap(find.descendant(of: find.byType(CalendarDatePicker), matching: find.text('10')));
    await settle(tester);
    expect(b.attendance['grace']!['small:joy']!.moves, {Day(2026, 10, 9): Day(2026, 10, 10)});
    expect(find.text('10月9日 改到 10月10日'), findsOneWidget);

    await tapText(tester, '10月9日 改到 10月10日');
    expect(b.attendance['grace']!['small:joy']!.moves, isEmpty);
    await tapText(tester, '復原');
    expect(b.attendance['grace']!['small:joy']!.moves, {Day(2026, 10, 9): Day(2026, 10, 10)});
  });

  group('改到別天 not saved', () {
    const lost = CloudException(CloudErrorCode.unavailable);

    Future<MemoryBackend> opened(WidgetTester tester) async {
      final b = withJoy(withAttendance(seededChurch(as: staffHao, clock: eveningOf(Day(2026, 10, 4)))));
      await pumpApp(tester, b);
      await go(tester, '/me/groups/small/joy/attendance');
      await scrollToShow(tester, find.text('改到別天'));
      return b;
    }

    Future<void> move(WidgetTester tester, {required String from, required String to}) async {
      await tapText(tester, '改到別天');
      await tester.tap(find.textContaining(from).last);
      await settle(tester);
      await tester.tap(find.descendant(of: find.byType(CalendarDatePicker), matching: find.text(to)));
      await settle(tester);
    }

    testWidgets('for the network offers 再試一次, which saves it', (tester) async {
      final b = await opened(tester);
      b.failNextWrite = lost;
      await move(tester, from: '10月9日', to: '10');
      expect(find.text('連不上網路，請檢查後再試一次'), findsOneWidget);
      await tapText(tester, '再試一次');
      expect(b.attendance['grace']!['small:joy']!.moves, {Day(2026, 10, 9): Day(2026, 10, 10)});
    });

    for (final bothLost in [false, true]) {
      testWidgets(
        'nor the one it was made over${bothLost ? ', both for the network' : ''}: no 再試一次, which never could save it',
        (tester) async {
          final b = await opened(tester);
          final first = b.writeHeld = Completer();
          await move(tester, from: '10月9日', to: '10');
          await move(tester, from: '10月16日', to: '17');
          final second = b.writeHeld = Completer();
          b.failNextWrite = lost;
          first.complete();
          await settle(tester);
          if (bothLost) b.failNextWrite = lost;
          b.writeHeld = null;
          second.complete();
          await settle(tester);
          expect(find.text('連不上網路，請檢查後再試一次'), findsOneWidget);
          expect(find.text('再試一次'), findsNothing);
          expect(b.attendance['grace']!['small:joy']?.moves ?? const {}, isEmpty);
        },
      );
    }
  });

  testWidgets("a service's 負責人 opens a 小組 and names its 小組長", (tester) async {
    final b = seededChurch(as: editor);
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday');
    await tapText(tester, '小組');
    await tapText(tester, '新增小組');
    await tester.enterText(find.byType(TextField), '喜樂小組');
    b.smallGroupSaveHeld = Completer();
    await tapText(tester, '儲存');
    expect(find.text('喜樂小組'), findsOneWidget, reason: 'listed at once, though the server has not answered');
    expect(find.byType(CircularProgressIndicator), findsWidgets, reason: 'saving');
    b.smallGroupSaveHeld!.complete();
    await settle(tester);
    final made = b.smallGroups['grace']!.values.single;
    expect((made.name, made.service), ('喜樂小組', 'sunday'));
    expect(find.text('喜樂小組'), findsWidgets, reason: 'its page opened');

    await tapText(tester, '指派小組長');
    await tapText(tester, '陳志豪');
    expect(b.members['grace']!['hao']!.leadSmallGroups, [made.id]);
    expect(b.members['grace']!['hao']!.identities, [SmallGroupLead(made.id)]);
  });

  testWidgets('刪除小組 goes back at once, the 小組 off the list while the backend deletes it, and back if it cannot', (
    tester,
  ) async {
    final b = withJoy(seededChurch(as: editor));
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday/small-groups');
    Future<void> delete() async {
      await tapText(tester, '喜樂小組');
      await tester.scrollUntilVisible(find.text('刪除小組'), 300);
      await tapText(tester, '刪除小組');
      await tester.tap(find.text('刪除小組').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    b.smallGroupSaveHeld = Completer();
    await delete();
    expect(find.text('喜樂小組'), findsNothing, reason: 'off the list at once, though the server has not answered');
    b.smallGroupSaveHeld!.completeError(const CloudException(CloudErrorCode.unavailable));
    await settle(tester);
    expect(find.text('喜樂小組'), findsOneWidget, reason: 'back, as the server has it');

    b.smallGroupSaveHeld = null;
    await delete();
    await settle(tester);
    expect(b.smallGroups['grace']!.containsKey('joy'), isFalse);
    expect(find.text('已刪除「喜樂小組」'), findsOneWidget);
  });

  testWidgets("a service's 負責人 names a 小組's 小組長 beside the one it has, and takes one out", (tester) async {
    final b = withJoy(seededChurch(as: editor));
    await pumpApp(tester, b);
    await go(tester, '/me/groups/small/joy');
    expect(find.text('陳志豪'), findsNWidgets(2), reason: 'as 小組長 and in its 同工 line (2026-12-08)');
    await tapText(tester, '再加一位小組長');
    await tapText(tester, '李美玉');
    expect(b.members['grace']!['hao']!.leadSmallGroups, ['joy'], reason: 'both lead it');
    expect(b.members['grace']!['mei']!.leadSmallGroups, ['joy']);

    await tester.tap(
      find.descendant(
        of: find.ancestor(of: find.text('陳志豪'), matching: find.byType(ListRow)),
        matching: find.text('移出'),
      ),
    );
    await settle(tester);
    expect(b.members['grace']!['hao']!.leadSmallGroups, isEmpty);
    expect(b.members['grace']!['mei']!.leadSmallGroups, ['joy']);
  });

  testWidgets("a service's 牧者 sees its 人數 but is not reminded: no 填寫人數 on 首頁, no 人數統計提醒", (tester) async {
    final b = withAttendance(seededChurch(as: editor, clock: eveningOf(Day(2026, 10, 4))));
    b.members['grace']![editor.uid] = editor.withIdentities(const [
      PastorIdentity(['sunday']),
    ]);
    await pumpApp(tester, b);
    await go(tester, '/home');
    expect(find.text('填寫人數'), findsNothing);
    await go(tester, '/me/notifications');
    expect(find.text('人數統計提醒'), findsNothing);
    await go(tester, '/me/groups/service/sunday/attendance');
    expect(find.text('未填'), findsOneWidget);
  });

  testWidgets('its 小組長 marks 這次沒聚會; a week nobody filled in stays 未填, not 0', (
    tester,
  ) async {
    final b = withJoy(withAttendance(seededChurch(as: staffHao, clock: eveningOf(Day(2026, 10, 9)))));
    await pumpApp(tester, b);
    await go(tester, '/home');
    await tester.tap(find.text('喜樂小組').first);
    await settle(tester);
    await tapText(tester, '這次沒聚會');
    expect(b.attendance['grace']!['small:joy']!.days[Day(2026, 10, 9)], const AttendanceDay.none());
    expect(find.text('喜樂小組'), findsOneWidget, reason: '10/2 still asks for its 人數');

    await go(tester, '/me/groups/small/joy/attendance');
    expect(find.text('沒聚會'), findsOneWidget, reason: '10/9');
    expect(find.text('未填'), findsOneWidget, reason: '10/2');
    expect(titleColor(tester, '沒聚會'), isNot(titleColor(tester, '未填')), reason: 'greyed: it did not meet');
    // 補填.
    await tapText(tester, '未填');
    await tester.enterText(find.widgetWithText(TextField, '人數'), '8');
    await tester.pump();
    await tapText(tester, '儲存');
    expect(b.attendance['grace']!['small:joy']!.days[Day(2026, 10, 2)], const AttendanceDay.count(8));
  });

  testWidgets('its 小組長 sets when it meets: every other Friday', (tester) async {
    final b = withJoy(
      withAttendance(seededChurch(as: staffHao)),
      group: const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday'),
    );
    await pumpApp(tester, b);
    await go(tester, '/me/groups/small/joy');
    expect(find.text('未設定'), findsOneWidget);
    await tapText(tester, '聚會時間');
    await tapText(tester, '隔週');
    await tapText(tester, '週五');
    await tapText(tester, '儲存');
    final g = b.smallGroups['grace']!['joy']!;
    expect((g.weekday, g.every, g.startsOn), (DateTime.friday, 2, Day(2026, 10, 2)));
    expect(find.text('隔週五'), findsOneWidget);
  });

  testWidgets('its 小組長 turns its 人數統計 off for a break, and on: the weeks between stay asked for nothing', (
    tester,
  ) async {
    final b = withJoy(withAttendance(seededChurch(as: staffHao, clock: eveningOf(Day(2026, 10, 16)))));
    b.attendance['grace'] = {
      'small:joy': AttendanceRecord(
        pauses: [
          // Long over, before any page looks: dropped, so the list never fills.
          AttendancePause(from: Day(2026, 1, 2), until: Day(2026, 2, 6)),
          AttendancePause.off(Day(2026, 10, 9)),
        ],
      ),
    };
    await pumpApp(tester, b);
    await go(tester, '/home');
    expect(find.text('填寫人數'), findsNothing, reason: 'off: 10/9 and today ask for nothing');
    await go(tester, '/me/groups/small/joy/attendance');
    expect(inRow('10月2日 週五', '未填'), findsOneWidget, reason: 'before it went off');
    expect(find.textContaining('10月9日'), findsNothing);
    await tester.tap(find.byType(Switch));
    await settle(tester);
    expect(b.attendance['grace']!['small:joy']!.pauses, [
      AttendancePause(from: Day(2026, 10, 9), until: Day(2026, 10, 16)),
    ]);
    expect(find.textContaining('10月9日'), findsNothing, reason: 'the week it was off');
    expect(find.text('未填'), findsNWidgets(2), reason: 'today, and 10/2');

    await tester.tap(find.byType(Switch));
    await settle(tester);
    expect(b.attendance['grace']!['small:joy']!.pauses.last, AttendancePause.off(Day(2026, 10, 16)));
  });

  testWidgets('picking a year turns the month to it; only a day picks', (
    tester,
  ) async {
    final b = withJoy(withAttendance(seededChurch(as: staffHao, clock: eveningOf(Day(2026, 10, 9)))));
    await pumpApp(tester, b);
    await go(tester, '/me/groups/small/joy/attendance');
    await tapText(tester, '填寫其他日期');
    await tapText(tester, '2026年10月');
    await tapText(tester, '2025年');
    expect(find.byType(CalendarDatePicker), findsOneWidget, reason: 'still open');
    await tester.tap(find.descendant(of: find.byType(CalendarDatePicker), matching: find.text('20')));
    await settle(tester);
    await tester.enterText(find.widgetWithText(TextField, '人數'), '7');
    await tester.pump();
    await tapText(tester, '儲存');
    expect(b.attendance['grace']!['small:joy']!.days[Day(2025, 10, 20)], const AttendanceDay.count(7));
  });

  testWidgets('a meeting filled in stays listed when the 小組 moves to another day', (tester) async {
    final b = withJoy(
      withAttendance(seededChurch(as: staffHao, clock: eveningOf(Day(2026, 10, 9)))),
      group: joy.copyWith(startsOn: () => Day(2026, 10, 2)),
    );
    b.attendance['grace'] = {
      'small:joy': AttendanceRecord(days: {Day(2026, 10, 2): const AttendanceDay.count(8)}),
    };
    await pumpApp(tester, b);
    await go(tester, '/me/groups/small/joy');
    await tapText(tester, '聚會時間');
    await tapText(tester, '週三');
    await tapText(tester, '儲存');
    expect(b.smallGroups['grace']!['joy']!.weekday, DateTime.wednesday);
    await tester.scrollUntilVisible(find.text('8 人'), 200, scrollable: find.byType(Scrollable).last);
    expect(find.text('8 人'), findsOneWidget);
  });

  testWidgets("行政 fills in a service's 人數 from its page", (tester) async {
    final b = withAttendance(seededChurch(as: office, extra: [office], clock: eveningOf(Day(2026, 10, 4))));
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday/attendance');
    await tapText(tester, '未填');
    await tester.enterText(find.widgetWithText(TextField, '人數'), '120');
    await tester.pump();
    await tapText(tester, '儲存');
    expect(b.attendance['grace']!['service:sunday']!.days[Day(2026, 10, 4)], const AttendanceDay.count(120));
  });

  group('新朋友、決志、這天沒排招待 (2026-12-06)', () {
    /// 10/4 at 21:30, 主日崇拜's 人數 not yet filled in: opens its sheet from 首頁.
    Future<MemoryBackend> openSheet(WidgetTester tester, {double textScale = 1}) async {
      final b = withAttendance(seededChurch(as: editor, clock: eveningOf(Day(2026, 10, 4))));
      await pumpApp(tester, b, textScale: textScale);
      await go(tester, '/home');
      await tester.tap(find.text('主日崇拜').first);
      await settle(tester);
      return b;
    }

    Future<void> enter(WidgetTester tester, String label, String text) async {
      await tester.enterText(find.widgetWithText(TextField, label), text);
      await tester.pump();
    }

    testWidgets('the sheet takes 新朋友 and 決志 under 人數, each optional, and keeps them', (tester) async {
      final b = await openSheet(tester);
      await enter(tester, '人數', '86');
      await enter(tester, '新朋友', '3');
      await enter(tester, '決志', '1');
      await tapText(tester, '儲存');
      expect(
        b.attendance['grace']!['service:sunday']!.days[Day(2026, 10, 4)],
        const AttendanceDay.count(86, newcomers: 3, decisions: 1),
      );
    });

    testWidgets('left empty they are not stored: only 人數 is asked', (
      tester,
    ) async {
      final b = await openSheet(tester);
      await enter(tester, '人數', '86');
      await tapText(tester, '儲存');
      expect(b.attendance['grace']!['service:sunday']!.days[Day(2026, 10, 4)], const AttendanceDay.count(86));
    });

    testWidgets('more than 人數 says how to fix it and cannot be saved', (
      tester,
    ) async {
      await openSheet(tester);
      await enter(tester, '人數', '86');
      await enter(tester, '新朋友', '87');
      expect(find.text('不能多於人數'), findsOneWidget);
      expect(tester.widget<SecondaryButton>(find.widgetWithText(SecondaryButton, '儲存')).onPressed, isNull);
      await enter(tester, '決志', '90');
      expect(find.text('不能多於人數'), findsNWidgets(2));
      await enter(tester, '新朋友', '86');
      await enter(tester, '決志', '0');
      expect(find.text('不能多於人數'), findsNothing);
      expect(tester.widget<SecondaryButton>(find.widgetWithText(SecondaryButton, '儲存')).onPressed, isNotNull);
    });

    testWidgets('both fields keep their labels at the largest type, in the narrowest phone', (tester) async {
      await openSheet(tester, textScale: 2);
      expect(find.widgetWithText(TextField, '新朋友'), findsOneWidget);
      expect(find.widgetWithText(TextField, '決志'), findsOneWidget);
      await enter(tester, '人數', '86');
      await enter(tester, '新朋友', '100');
      expect(find.text('不能多於人數'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('the error is shown whole on a 390 wide phone at type ×$scale', (tester) async {
        await openSheet(tester, textScale: scale);
        tester.view.physicalSize = const Size(390 * 3, 852 * 3);
        await tester.pump();
        await enter(tester, '人數', '86');
        await enter(tester, '新朋友', '100');
        await enter(tester, '決志', '100');
        for (final e in tester.widgetList<Text>(find.text('不能多於人數'))) {
          expect(tester.renderObject<RenderParagraph>(find.byWidget(e)).didExceedMaxLines, isFalse);
        }
        expect(find.text('不能多於人數'), findsNWidgets(2));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('a row says 新朋友 and 決志 after the date, only those above 0', (
      tester,
    ) async {
      final b = withAttendance(seededChurch(as: office, extra: [office], clock: eveningOf(Day(2026, 10, 11))));
      b.attendance['grace'] = {
        'service:sunday': AttendanceRecord(
          days: {
            Day(2026, 10, 4): const AttendanceDay.count(86, newcomers: 3, decisions: 1),
            Day(2026, 10, 11): const AttendanceDay.count(70, newcomers: 0, decisions: 2),
          },
        ),
      };
      await pumpApp(tester, b);
      await go(tester, '/me/groups/service/sunday/attendance');
      expect(findShownContaining('新朋友 3 · 決志 1'), findsOneWidget);
      expect(findShown('決志 2'), findsOneWidget, reason: '新朋友 0 is left out');
      expect(findShownContaining('新朋友 0'), findsNothing);
    });

    testWidgets('the 人數總覽 row says them after the date; none filled in, nothing', (tester) async {
      final b = withAttendance(seededChurch(as: office, extra: [office], clock: eveningOf(Day(2026, 10, 11))));
      b.attendance['grace'] = {
        'service:sunday': AttendanceRecord(
          days: {Day(2026, 10, 4): const AttendanceDay.count(86, newcomers: 3, decisions: 1)},
        ),
      };
      await pumpApp(tester, b);
      await go(tester, '/me/attendance');
      await tester.tap(find.byTooltip('上一週'));
      await settle(tester);
      expect(findShownContaining('新朋友 3 · 決志 1'), findsOneWidget);
      expect(findShownContaining('新朋友'), findsOneWidget, reason: 'only the one with a number');
    });

    /// 主日崇拜 asks 招待 and 司事; 10/4 has 陳志豪 on 招待, 10/11 nobody.
    MemoryBackend dutyChurch({List<String> fillers = const []}) {
      final b = withAttendance(seededChurch(as: office, extra: [office], clock: eveningOf(Day(2026, 10, 11))));
      b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 11))] = Roster(
        type: 'sunday',
        day: Day(2026, 10, 11),
        duties: const [
          Duty(role: '招待', people: []),
          Duty(role: '司琴', people: ['李美玉']),
        ],
      );
      b.attendance['grace'] = {
        'service:sunday': AttendanceRecord(fillerDuties: const ['招待', '司事'], fillers: fillers),
      };
      return b;
    }

    testWidgets('未填 reads 這天沒排招待、司事 where none of the duties it asks has anyone', (tester) async {
      await pumpApp(tester, dutyChurch());
      await go(tester, '/me/groups/service/sunday/attendance');
      expect(findShown('這天沒排招待、司事'), findsOneWidget, reason: '10/11');
      expect(find.text('未填'), findsOneWidget, reason: '10/4 has a 招待 on it');
      await go(tester, '/me/attendance');
      await tester.tap(find.byTooltip('下一週'));
      await settle(tester);
      expect(findShownContaining('這天沒排招待、司事'), findsOneWidget);
    });
  });

  group('人數總覽 (#93)', () {
    /// 平安小組 of 主日崇拜, on Fridays too, led by 李美玉.
    const peace = SmallGroupDetails(id: 'peace', name: '平安小組', service: 'sunday', weekday: DateTime.friday);

    /// Sunday 10/11 at 21:30: 主日崇拜 met 10/4 (120 人) and today (未填); 喜樂小組
    /// met Friday 10/9 (未填); 平安小組 is on a break; 青年崇拜 never has a roster.
    MemoryBackend church({Member as = office}) {
      final b = withJoy(withAttendance(seededChurch(as: as, extra: [office], clock: eveningOf(Day(2026, 10, 11)))));
      b.smallGroups['grace']!['peace'] = peace;
      b.attendance['grace'] = {
        'service:sunday': AttendanceRecord(days: {Day(2026, 10, 4): const AttendanceDay.count(120)}),
        'small:peace': AttendanceRecord(
          pauses: [AttendancePause(from: Day(2026, 10, 1), until: Day(2026, 11, 1))],
        ),
      };
      return b;
    }

    testWidgets('行政 opens on the latest week anyone filled in, Sunday to Saturday, and turns through them', (
      tester,
    ) async {
      final b = church();
      b.attendance['grace']!['service:youth'] = const AttendanceRecord(time: MeetingTime());
      await pumpApp(tester, b);
      await go(tester, '/me');
      await tester.scrollUntilVisible(find.text('人數統計'), 200, scrollable: find.byType(Scrollable).last);
      await tapText(tester, '人數統計');
      expect(find.byType(Switch), findsNothing, reason: "turning it on or off is an admin's");
      expect(find.text('10月4日 – 10月10日'), findsOneWidget, reason: "nothing is filled in this week yet: today's");
      expect(findShown('還有 2 個未填'), findsOneWidget, reason: 'no totals: people come to more than one');
      expect(find.textContaining('120 人 ·'), findsNothing);
      expect(inRow('主日崇拜', '120 人'), findsOneWidget);
      expect(inRow('喜樂小組', '填寫'), findsOneWidget, reason: '10/9');
      expect(inRow('青年崇拜', '填寫'), findsOneWidget, reason: '每週都填人數, no roster; Saturday 10/10');
      expect(inRow('平安小組', '沒有聚會'), findsOneWidget, reason: 'on a break: its Friday 10/9, greyed');
      expect(titleColor(tester, '沒有聚會'), isNot(titleColor(tester, '120 人')), reason: 'greyed');
      await tester.tap(find.text('平安小組'));
      await settle(tester);
      expect(find.text('填寫人數'), findsNothing, reason: 'nothing to fill in');
      double at(Finder f) => tester.getTopLeft(f).dy;
      final ys = [at(inRow('喜樂小組', '填寫')), at(inRow('主日崇拜', '120 人')), at(inRow('青年崇拜', '填寫'))];
      expect(ys, orderedEquals([...ys]..sort()), reason: "未填 first in a service's card; then the next service");
      IconButton arrow(IconData icon) => tester.widget<IconButton>(find.widgetWithIcon(IconButton, icon));

      await tester.tap(find.byTooltip('上一週'));
      await settle(tester);
      expect(find.text('9月27日 – 10月3日'), findsOneWidget);
      expect(inRow('喜樂小組', '填寫'), findsOneWidget, reason: '10/2');
      expect(arrow(Symbols.chevron_left_rounded).onPressed, isNull, reason: '人數統計 came on that week');

      await tester.tap(find.byTooltip('下一週'));
      await settle(tester);
      await tester.tap(find.byTooltip('下一週'));
      await settle(tester);
      expect(find.text('10月11日 – 10月17日'), findsOneWidget);
      expect(inRow('主日崇拜', '填寫'), findsOneWidget, reason: 'today, still to fill in');
      expect(find.text('提醒'), findsNothing, reason: "today's reminder is still to come");
      expect(find.textContaining('個未填'), findsNothing, reason: "today's not counted, as on 首頁");
      expect(at(inRow('主日崇拜', '填寫')), lessThan(at(find.text('喜樂小組'))), reason: 'the same order every week');
      expect(arrow(Symbols.chevron_right_rounded).onPressed, isNull, reason: 'this week is the last');
    });

    testWidgets("a service's 小組 by their 聚會時間, whatever their order", (
      tester,
    ) async {
      final b = church();
      b.smallGroups['grace']!['peace'] = peace.copyWith(weekday: () => DateTime.wednesday, order: () => 2);
      b.smallGroups['grace']!['joy'] = joy.copyWith(order: () => 1);
      b.smallGroups['grace']!['hope'] = const SmallGroupDetails(id: 'hope', name: '盼望小組', service: 'sunday', order: 0);
      b.attendance['grace']!.remove('small:peace');
      await pumpApp(tester, b);
      await go(tester, '/me/attendance');
      await tester.tap(find.byTooltip('下一週'));
      await settle(tester);
      double at(Finder f) => tester.getTopLeft(f).dy;
      final ys = [at(find.text('平安小組')), at(find.text('喜樂小組')), at(inRow('盼望小組', '還沒設聚會時間'))];
      expect(ys, orderedEquals([...ys]..sort()), reason: 'Wednesday, Friday, then one with no 聚會時間');
    });

    testWidgets('a week all filled in says so, a 聯合小組 says with whom, and 沒聚會 is greyed', (tester) async {
      final b = church();
      b.attendance['grace'] = {
        'service:sunday': AttendanceRecord(days: {Day(2026, 10, 4): const AttendanceDay.count(120)}),
        'service:youth': AttendanceRecord(
          time: const MeetingTime(),
          days: {Day(2026, 10, 10): const AttendanceDay.none()},
        ),
        'small:joy': AttendanceRecord(
          days: {
            Day(2026, 10, 9): const AttendanceDay.count(30, together: ['small:peace']),
          },
        ),
        'small:peace': AttendanceRecord(days: {Day(2026, 10, 9): const AttendanceDay.joined('small:joy')}),
      };
      await pumpApp(tester, b);
      await go(tester, '/me/attendance');
      expect(find.text('10月11日 – 10月17日'), findsOneWidget, reason: "all filled in: today's week");
      await tester.tap(find.byTooltip('上一週'));
      await settle(tester);
      expect(findShown('都填好了'), findsOneWidget);
      expect(inRow('平安小組', '和喜樂小組一起'), findsOneWidget);
      expect(inRow('青年崇拜', '沒聚會'), findsOneWidget);
      expect(titleColor(tester, '沒聚會'), isNot(titleColor(tester, '120 人')), reason: 'greyed');
    });

    testWidgets('one 提醒 beside 還有 N 個未填 asks for them all, once a day', (
      tester,
    ) async {
      final b = church();
      b.attendance['grace']!['service:youth'] = const AttendanceRecord(time: MeetingTime(), fillers: ['mei']);
      // Nobody fills it in yet.
      b.gatherings['grace'] = {
        'meal': Gathering(
          id: 'meal',
          name: '長者共餐',
          time: MeetingTime(weekday: DateTime.wednesday, startsOn: Day(2026, 10, 7)),
        ),
      };
      await pumpApp(tester, b);
      await go(tester, '/me/attendance');
      expect(find.text('提醒'), findsOneWidget, reason: 'not one a row');
      double right(Finder f) => tester.getTopRight(f).dx;
      final button = find.ancestor(of: inRow('喜樂小組', '填寫'), matching: find.byType(RowButton));
      expect(right(button), right(inRow('主日崇拜', '120 人')), reason: '填寫 lines up with the counts');
      await tapText(tester, '提醒');
      expect(findShown('已提醒\n長者共餐沒有人能收到提醒'), findsOneWidget);
      expect(b.attendanceReminders['grace']!['small:joy']!.told, ['hao']);
      expect(b.attendanceReminders['grace']!['service:youth']!.told, ['mei']);
      await tester.pump(const Duration(seconds: 5));
      await tapText(tester, '提醒');
      expect(find.text('今天已經提醒過了'), findsOneWidget);
    });

    testWidgets("a whole church's 牧者 sees every group's from 我負責的, a 其他聚會's only to read (2026-12-01)", (tester) async {
      const lin = Member(uid: 'lin', name: '林牧師', identities: [PastorIdentity(null)], groups: {Group.pastors});
      final b = church(as: lin);
      b.members['grace']!['lin'] = lin;
      b.attendance['grace']!['service:youth'] = const AttendanceRecord(time: MeetingTime());
      b.gatherings['grace'] = {
        'meal': Gathering(
          id: 'meal',
          name: '長者共餐',
          time: MeetingTime(weekday: DateTime.wednesday, startsOn: Day(2026, 10, 7)),
        ),
      };
      await pumpApp(tester, b);
      await go(tester, '/me');
      expect(find.text('管理教會'), findsNothing);
      await tester.scrollUntilVisible(find.text('人數統計'), 200, scrollable: find.byType(Scrollable).last);
      await tapText(tester, '人數統計');
      expect(find.byType(Switch), findsNothing);
      expect(find.text('新增其他聚會'), findsNothing, reason: 'admins and 行政 set those');
      expect(inRow('青年崇拜', '填寫'), findsOneWidget, reason: 'every service');
      expect(inRow('喜樂小組', '填寫'), findsOneWidget, reason: 'and their 小組');
      expect(inRow('長者共餐', '未填'), findsOneWidget, reason: 'a 其他聚會 too, to see');
      await tapText(tester, '長者共餐');
      expect(find.text('填寫人數'), findsNothing, reason: "行政's to fill in");
      await tapText(tester, '提醒');
      expect(b.attendanceReminders['grace']!['small:joy']!.told, ['hao']);
      expect(b.attendanceReminders['grace']!['gathering:meal'], isNull, reason: 'not theirs to ask for');
    });

    testWidgets('提醒 shows it is asking, and cannot be asked twice meanwhile', (
      tester,
    ) async {
      final b = church();
      await pumpApp(tester, b);
      await go(tester, '/me/attendance');
      b.writeHeld = Completer();
      await tapText(tester, '提醒');
      // One where 提醒 was, one beside 儲存中….
      await savingShows(tester);
      expect(find.byType(CircularProgressIndicator), findsNWidgets(2));
      expect(find.text('儲存中…'), findsOneWidget);
      expect(find.text('提醒'), findsNothing, reason: 'not to be tapped again while it asks');
      b.writeHeld!.complete();
      b.writeHeld = null;
      await settle(tester);
      expect(find.text('今天已經提醒過了'), findsNothing);
      expect(findShownContaining('已提醒'), findsOneWidget);
      expect(find.text('提醒'), findsOneWidget);
    });

    testWidgets('匯出 shares 聚會人數.csv: every meeting listed, from 人數統計 came on, past the weeks it turns', (tester) async {
      final b = church();
      b.attendance['grace']!['small:joy'] = AttendanceRecord(
        days: {
          // Filled in before it came on again, and as 聯合小組.
          Day(2026, 9, 25): const AttendanceDay.count(8, note: '有新朋友, 2 位'),
          Day(2026, 10, 9): const AttendanceDay.joined('small:peace'),
        },
      );
      final saver = _Saver();
      await pumpApp(tester, b, overrides: [fileSaverProvider.overrideWithValue(saver)]);
      await go(tester, '/me/attendance');
      await tapText(tester, '匯出');
      final (name, bytes, mime) = saver.files.single;
      expect(name, '聚會人數.csv');
      expect(mime, 'text/csv');
      expect(bytes.take(3), [0xEF, 0xBB, 0xBF], reason: 'a BOM, so Excel reads Chinese');
      expect(
        utf8.decode(bytes),
        '日期,聚會,人數,備註\r\n'
        '2026-09-25,喜樂小組,8,"有新朋友, 2 位"\r\n'
        '2026-10-02,喜樂小組,未填,\r\n'
        '2026-10-04,主日崇拜,120,\r\n'
        '2026-10-09,喜樂小組,和平安小組一起,\r\n'
        '2026-10-11,主日崇拜,未填,\r\n',
      );
    });

    testWidgets('匯出 lists 未填 only as far back as the weeks it turns; before, what was filled in', (tester) async {
      final b = church();
      b.churches['grace'] = b.churches['grace']!.copyWith(attendanceSince: () => Day(2026, 5, 1));
      b.attendance['grace']!['small:joy'] = AttendanceRecord(days: {Day(2026, 5, 8): const AttendanceDay.count(7)});
      final saver = _Saver();
      await pumpApp(tester, b, overrides: [fileSaverProvider.overrideWithValue(saver)]);
      await go(tester, '/me/attendance');
      await tapText(tester, '匯出');
      final rows = utf8.decode(saver.files.single.$2).split('\r\n');
      expect(rows[1], '2026-05-08,喜樂小組,7,');
      expect(rows[2], '2026-07-24,平安小組,未填,', reason: '12 weeks before 10/11 on, 注音 order within a week');
      expect(rows[3], '2026-07-24,喜樂小組,未填,');
    });

    testWidgets("a service's 負責人 exports its own and its 小組' only", (
      tester,
    ) async {
      final b = church(as: editor);
      b.attendance['grace']!['service:youth'] = AttendanceRecord(
        time: const MeetingTime(),
        days: {Day(2026, 10, 3): const AttendanceDay.count(30)},
      );
      final saver = _Saver();
      await pumpApp(tester, b, overrides: [fileSaverProvider.overrideWithValue(saver)]);
      await go(tester, '/me/attendance');
      await tapText(tester, '匯出');
      final csv = utf8.decode(saver.files.single.$2);
      expect(csv, contains('主日崇拜'));
      expect(csv, contains('喜樂小組'));
      expect(csv, isNot(contains('青年崇拜')));
    });

    testWidgets("a row opens that meeting's 填寫人數", (tester) async {
      final b = church();
      await pumpApp(tester, b);
      await go(tester, '/me/attendance');
      await tapText(tester, '喜樂小組');
      await tester.enterText(find.widgetWithText(TextField, '人數'), '9');
      await tester.pump();
      await tapText(tester, '儲存');
      expect(b.attendance['grace']!['small:joy']!.days[Day(2026, 10, 9)], const AttendanceDay.count(9));
      expect(findShown('都填好了'), findsOneWidget, reason: 'the week stays, though it would open on the next now');

      await tapText(tester, '喜樂小組');
      expect(find.text('喜樂小組的聚會人數'), findsNothing, reason: 'the row itself opens no 人數 page');
    });

    /// The ⓘ of the row titled [title]: 回報設定, to its 人數 page.
    Finder info(String title) => find.byTooltip('$title回報設定');

    testWidgets('who manages a group has an ⓘ on its row, to its 人數 page; the row still fills in', (tester) async {
      final b = church();
      await pumpApp(tester, b);
      await go(tester, '/me/attendance');
      expect(find.byIcon(Symbols.info_rounded), findsWidgets);
      expect(inRow('喜樂小組', '填寫'), findsOneWidget);
      final size = tester.getSize(info('喜樂小組'));
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));

      await tester.tap(info('喜樂小組'));
      await settle(tester);
      expect(find.text('喜樂小組的聚會人數'), findsOneWidget);
      expect(find.text('填寫人數'), findsNothing);

      GoRouter.of(tester.element(find.byType(Scaffold).first)).pop();
      await settle(tester);
      await tapText(tester, '喜樂小組');
      expect(find.text('填寫人數'), findsOneWidget, reason: 'the rest of the row fills in');
      expect(find.text('喜樂小組的聚會人數'), findsNothing);
    });

    testWidgets('who does not manage a group has no ⓘ on its row, which stays as it was', (tester) async {
      const lin = Member(uid: 'lin', name: '林牧師', identities: [PastorIdentity(null)], groups: {Group.pastors});
      final b = church(as: lin);
      b.members['grace']!['lin'] = lin;
      b.gatherings['grace'] = {
        'meal': Gathering(
          id: 'meal',
          name: '長者共餐',
          time: MeetingTime(weekday: DateTime.wednesday, startsOn: Day(2026, 10, 7)),
        ),
      };
      await pumpApp(tester, b);
      await go(tester, '/me/attendance');
      expect(inRow('長者共餐', '未填'), findsOneWidget);
      expect(info('長者共餐'), findsNothing, reason: "a 其他聚會's is for admins and 行政 to set");
      expect(info('喜樂小組'), findsOneWidget, reason: "a 牧者 manages its service's 小組");
    });

    testWidgets('提醒 with nobody to ask for a group offers 設定, to its 人數 page', (
      tester,
    ) async {
      final b = church();
      b.gatherings['grace'] = {
        'meal': Gathering(
          id: 'meal',
          name: '長者共餐',
          time: MeetingTime(weekday: DateTime.wednesday, startsOn: Day(2026, 10, 7)),
        ),
      };
      await pumpApp(tester, b);
      await go(tester, '/me/attendance');
      await tapText(tester, '提醒');
      expect(findShown('已提醒\n長者共餐沒有人能收到提醒'), findsOneWidget);
      await tester.tap(find.widgetWithText(SnackBarAction, '設定'));
      await settle(tester);
      expect(find.text('長者共餐的聚會人數'), findsOneWidget);
    });

    testWidgets('nobody to ask for the only 未填: 設定負責回報 in place of 提醒, to its 人數 page', (tester) async {
      final b = church();
      b.attendance['grace']!['small:joy'] = AttendanceRecord(days: {Day(2026, 10, 9): const AttendanceDay.count(9)});
      b.gatherings['grace'] = {
        'meal': Gathering(
          id: 'meal',
          name: '長者共餐',
          time: MeetingTime(weekday: DateTime.wednesday, startsOn: Day(2026, 10, 7)),
        ),
      };
      await pumpApp(tester, b);
      await go(tester, '/me/attendance');
      expect(find.text('提醒'), findsNothing);
      await tapText(tester, '設定負責回報');
      expect(find.text('長者共餐的聚會人數'), findsOneWidget);
    });

    testWidgets('nobody to ask for several 未填: 設定負責回報 asks which', (
      tester,
    ) async {
      final b = church();
      b.members['grace']!['hao'] = staffHao;
      b.gatherings['grace'] = {
        'meal': Gathering(
          id: 'meal',
          name: '長者共餐',
          time: MeetingTime(weekday: DateTime.wednesday, startsOn: Day(2026, 10, 7)),
        ),
      };
      await pumpApp(tester, b);
      await go(tester, '/me/attendance');
      expect(find.text('提醒'), findsNothing);
      await tapText(tester, '設定負責回報');
      await tapText(tester, '長者共餐');
      expect(find.text('長者共餐的聚會人數'), findsOneWidget);
    });

    testWidgets("a service's 負責人 finds its 人數 and its 小組' under 我負責的, and reminds them (#95)", (tester) async {
      final b = church(as: editor);
      b.attendance['grace']!['service:youth'] = const AttendanceRecord(time: MeetingTime());
      await pumpApp(tester, b);
      await go(tester, '/me');
      await tester.scrollUntilVisible(find.text('人數統計'), 200, scrollable: find.byType(Scrollable).last);
      await tapText(tester, '人數統計');
      expect(find.byType(Switch), findsNothing);
      expect(find.text('新增其他聚會'), findsNothing, reason: 'admins and 行政 set those');
      expect(find.text('編輯'), findsNothing);
      expect(find.text('主日崇拜'), findsWidgets);
      expect(find.text('青年崇拜'), findsNothing, reason: 'not theirs');
      await tapText(tester, '提醒');
      expect(b.attendanceReminders['grace']!['small:joy']!.told, ['hao']);
    });

    testWidgets('聯合小組: its 小組長 fills in once, for 平安小組 too, and the page says so', (tester) async {
      final b = church(as: staffHao);
      b.attendance['grace']!.remove('small:peace');
      await pumpApp(tester, b);
      await go(tester, '/me/groups/small/joy/attendance');
      await tester.tap(find.text('未填').first);
      await settle(tester);
      await tester.enterText(find.widgetWithText(TextField, '人數'), '30');
      await tester.pump();
      expect(find.text('和其他小組一起'), findsOneWidget);
      double y(Finder f) => tester.getTopLeft(f).dy;
      final count = find.widgetWithText(TextField, '人數');
      expect(y(find.text('這次沒聚會')), lessThan(y(count)), reason: 'up by the date, above the keyboard');
      expect(y(find.text('平安小組')), lessThan(y(find.widgetWithText(TextField, '備註'))), reason: 'the note last');
      expect(b.warmedUp, contains(WarmUp.attendanceTogether), reason: 'filled in together through the backend');
      await tapText(tester, '平安小組');
      await tapText(tester, '儲存');
      final days = b.attendance['grace']!;
      expect(days['small:joy']!.days[Day(2026, 10, 9)], const AttendanceDay.count(30, together: ['small:peace']));
      expect(days['small:peace']!.days[Day(2026, 10, 9)], const AttendanceDay.joined('small:joy'));
      expect(find.text('和平安小組一起'), findsOneWidget);

      await go(tester, '/home');
      expect(find.textContaining('10月9日'), findsNothing);
    });

    testWidgets('its 小組長 writes a note of several lines, its 代禱事項: kept as typed, trimmed only at its ends', (
      tester,
    ) async {
      final b = church(as: staffHao);
      await pumpApp(tester, b);
      await go(tester, '/me/groups/small/joy/attendance');
      await tester.tap(find.text('未填').first);
      await settle(tester);
      await tester.enterText(find.widgetWithText(TextField, '人數'), '9');
      await tester.enterText(find.widgetWithText(TextField, '備註'), '  為小明的工作禱告\n為美玉的媽媽禱告\n');
      await tester.pump();
      await tapText(tester, '儲存');
      expect(
        b.attendance['grace']!['small:joy']!.days[Day(2026, 10, 9)],
        const AttendanceDay.count(9, note: '為小明的工作禱告\n為美玉的媽媽禱告'),
      );
    });

    testWidgets("a group's 人數 page shows its notes to who only reads it: whom it met with, then 2 lines of note", (
      tester,
    ) async {
      final b = church(as: editor);
      b.members['grace']![editor.uid] = editor.withIdentities(const [
        PastorIdentity(['sunday']),
      ]);
      b.attendance['grace']!['small:joy'] = AttendanceRecord(
        days: {
          Day(2026, 10, 2): const AttendanceDay.count(8, note: '為小明禱告'),
          Day(2026, 10, 9): const AttendanceDay.count(30, note: '為美玉禱告\n為新朋友禱告\n一起烤肉', together: ['small:peace']),
        },
      );
      await pumpApp(tester, b);
      await go(tester, '/me/groups/small/joy/attendance');
      expect(find.text('為小明禱告'), findsOneWidget);
      final note = find.text('為美玉禱告\n為新朋友禱告\n一起烤肉');
      expect(note, findsOneWidget, reason: 'a line of its own, not after 和平安小組一起 with 「 · 」');
      expect(tester.widget<Text>(note).maxLines, 2);
      expect(tester.widget<Text>(note).overflow, TextOverflow.ellipsis);
      double y(Finder f) => tester.getTopLeft(f).dy;
      expect(y(findShown('和平安小組一起')), lessThan(y(note)), reason: 'whom it met with first');
    });

    testWidgets('人數總覽 shows a note under the day, its lines kept, at most 2 of them', (tester) async {
      final b = church();
      b.attendance['grace']!['small:joy'] = AttendanceRecord(
        days: {Day(2026, 10, 9): const AttendanceDay.count(30, note: '為小明的工作禱告\n為美玉的媽媽禱告\n為新朋友禱告')},
      );
      await pumpApp(tester, b);
      await go(tester, '/me/attendance');
      await tester.tap(find.byTooltip('上一週'));
      await settle(tester);
      final note = find.text('為小明的工作禱告\n為美玉的媽媽禱告\n為新朋友禱告');
      expect(note, findsOneWidget, reason: 'a line of its own, not after the day with 「 · 」');
      expect(tester.widget<Text>(note).maxLines, 2);
      expect(tester.widget<Text>(note).overflow, TextOverflow.ellipsis);
      expect(inRow('喜樂小組', '10月9日 週五'), findsOneWidget);

      await tester.tap(note);
      await settle(tester);
      expect(find.widgetWithText(TextField, '為小明的工作禱告\n為美玉的媽媽禱告\n為新朋友禱告'), findsOneWidget, reason: 'whole in 填寫人數');
    });

    testWidgets("a link in a note opens out of the app; the rest of its row opens that meeting's 填寫人數", (tester) async {
      final b = church();
      b.attendance['grace']!['small:joy'] = AttendanceRecord(
        days: {Day(2026, 10, 9): const AttendanceDay.count(30, note: '照片：https://photos.app.goo.gl/abc')},
      );
      final launched = captureLaunches();
      await pumpApp(tester, b);
      await go(tester, '/me/attendance');
      await tester.tap(find.byTooltip('上一週'));
      await settle(tester);
      await tester.tapOnText(find.textRange.ofSubstring('photos.app.goo.gl/abc'));
      await settle(tester);
      expect(launched.opened, ['https://photos.app.goo.gl/abc']);
      expect(find.widgetWithText(TextField, '人數'), findsNothing, reason: 'the link, not the row');

      await tester.tapOnText(find.textRange.ofSubstring('照片'));
      await settle(tester);
      expect(find.widgetWithText(TextField, '人數'), findsOneWidget);
      expect(launched.opened, hasLength(1));
    });

    testWidgets('聯合小組 never over a 小組 already filled in', (tester) async {
      final b = church(as: staffHao);
      b.attendance['grace']!['small:peace'] = AttendanceRecord(days: {Day(2026, 10, 9): const AttendanceDay.count(12)});
      await pumpApp(tester, b);
      await go(tester, '/me/groups/small/joy/attendance');
      await tester.tap(find.text('未填').first);
      await settle(tester);
      await tester.enterText(find.widgetWithText(TextField, '人數'), '30');
      await tester.pump();
      await tapText(tester, '平安小組');
      await tapText(tester, '儲存');
      expect(find.text('選的小組那天已經填了人數'), findsOneWidget);
      expect(b.attendance['grace']!['small:peace']!.days[Day(2026, 10, 9)], const AttendanceDay.count(12));
    });

    testWidgets('聯合小組 offers no 小組 whose meeting moved off that day (改到別天, #93)', (tester) async {
      final b = church(as: staffHao);
      // He leads 平安小組 too, so reads its record (rules: only who fills it).
      b.members['grace']!['hao'] = staffHao.withIdentities(const [SmallGroupLead('joy'), SmallGroupLead('peace')]);
      b.attendance['grace']!['small:peace'] = AttendanceRecord(moves: {Day(2026, 10, 9): Day(2026, 10, 10)});
      await pumpApp(tester, b);
      await go(tester, '/me/groups/small/joy/attendance');
      await tester.tap(find.text('未填').first);
      await settle(tester);
      expect(find.text('和其他小組一起'), findsNothing);
      expect(find.text('平安小組'), findsNothing);
    });

    testWidgets("a reminder's link opens that meeting's 填寫人數", (tester) async {
      final b = church(as: staffHao);
      await pumpApp(tester, b);
      await go(tester, '/home?fill=small:joy&day=2026-10-09');
      await tester.enterText(find.widgetWithText(TextField, '人數'), '11');
      await tester.pump();
      await tapText(tester, '儲存');
      expect(b.attendance['grace']!['small:joy']!.days[Day(2026, 10, 9)], const AttendanceDay.count(11));
    });
  });

  group('負責回報、聚會時間、其他聚會', () {
    testWidgets("a service's 負責人 asks its 招待 to fill in its 人數 too", (
      tester,
    ) async {
      final b = withAttendance(seededChurch(as: editor, clock: eveningOf(Day(2026, 10, 4))));
      await pumpApp(tester, b);
      await go(tester, '/me/groups/service/sunday/attendance');
      expect(inRow('負責回報', '林同工'), findsOneWidget, reason: 'its 負責人');
      await tapText(tester, '負責回報');
      await tapText(tester, '李美玉');
      await tapText(tester, '完成');
      expect(b.attendance['grace']!['service:sunday']!.fillers, ['mei']);
      expect(inRow('負責回報', '林同工、李美玉'), findsOneWidget);
    });

    testWidgets('負責回報 does not open, nor say 未設定, until the 同工 are read', (
      tester,
    ) async {
      await pumpApp(
        tester,
        withAttendance(seededChurch(clock: eveningOf(Day(2026, 12, 20)))),
        overrides: [membersProvider.overrideWith((ref) => const Stream.empty())],
      );
      await go(tester, '/me/groups/service/sunday/attendance');
      final row = tester.widget<ListRow>(find.widgetWithText(ListRow, '負責回報'));
      expect((row.onTap, row.chevron, row.value), (null, false, null));
    });

    testWidgets('負責回報 opens when the 同工 cannot be read, and saved keeps who it had', (tester) async {
      final b = withAttendance(seededChurch(clock: eveningOf(Day(2026, 12, 20))));
      b.attendance['grace'] = {
        'service:sunday': const AttendanceRecord(fillers: ['mei'], leadsOff: ['editor']),
      };
      await pumpApp(
        tester,
        b,
        overrides: [membersProvider.overrideWith((ref) => Stream.error(StateError('no')))],
      );
      await go(tester, '/me/groups/service/sunday/attendance');
      final row = tester.widget<ListRow>(find.widgetWithText(ListRow, '負責回報'));
      expect((row.onTap != null, row.chevron, row.value), (true, true, null), reason: 'not said to be nobody');
      await tapText(tester, '負責回報');
      final duty = b.services['grace']!.byId('sunday')!.duties.first;
      await tapText(tester, duty);
      await tapText(tester, '完成');
      final saved = b.attendance['grace']!['service:sunday']!;
      expect(
        [saved.fillers, saved.leadsOff, saved.fillerDuties],
        [
          ['mei'],
          ['editor'],
          [duty],
        ],
      );
    });

    testWidgets('a 負責人 is ticked in 負責回報 and can take themself off: no 填寫人數 on 首頁, until ticked again', (tester) async {
      final b = withAttendance(seededChurch(as: editor, clock: eveningOf(Day(2026, 10, 4))));
      await pumpApp(tester, b);
      await go(tester, '/home');
      expect(find.text('填寫人數'), findsOneWidget);

      await go(tester, '/me/groups/service/sunday/attendance');
      await tapText(tester, '負責回報');
      expect(tester.widget<ListRow>(find.widgetWithText(ListRow, '林同工').last).selected, isTrue, reason: 'ticked');
      await tapText(tester, '林同工');
      expect(tester.widget<ListRow>(find.widgetWithText(ListRow, '林同工').last).selected, isFalse);
      await tapText(tester, '完成');
      expect(b.attendance['grace']!['service:sunday']!.leadsOff, ['editor']);
      expect(inRow('負責回報', '未設定'), findsOneWidget, reason: 'nobody else asked');

      await go(tester, '/home');
      expect(find.text('填寫人數'), findsNothing, reason: 'taken off: not asked');
      await go(tester, '/me/groups/service/sunday/attendance');
      expect(find.text('填寫其他日期'), findsOneWidget, reason: 'still fills it in');

      await tapText(tester, '負責回報');
      await tapText(tester, '林同工');
      await tapText(tester, '完成');
      expect(b.attendance['grace']!['service:sunday']!.leadsOff, isEmpty);
      expect(inRow('負責回報', '林同工'), findsOneWidget);
      await go(tester, '/home');
      expect(find.text('填寫人數'), findsOneWidget, reason: 'ticked again: asked again');
    });

    testWidgets("a 事工's 負責人 taken off shows only who else is asked", (
      tester,
    ) async {
      final b = withAttendance(seededChurch(as: staffHao, clock: eveningOf(Day(2026, 10, 10))));
      b.ministries['grace'] = const MinistrySettings(
        ministries: [Ministry(id: 'media', name: '多媒體')],
        ids: ['media'],
      );
      b.members['grace']!['hao'] = staffHao.withIdentities(const [MinistryLead('media')]);
      b.attendance['grace'] = {
        'ministry:media': AttendanceRecord(
          time: MeetingTime(weekday: DateTime.saturday, startsOn: Day(2026, 10, 10)),
          fillers: const ['mei'],
          leadsOff: const ['hao'],
        ),
      };
      await pumpApp(tester, b);
      await go(tester, '/home');
      expect(find.text('填寫人數'), findsNothing, reason: 'taken off');
      await go(tester, '/me/groups/ministry/media/attendance');
      expect(inRow('負責回報', '李美玉'), findsOneWidget);
      expect(inRow('負責回報', '陳志豪、李美玉'), findsNothing);
    });

    testWidgets('one without an account can be asked too, and shows as asked (#112)', (tester) async {
      final b = withAttendance(seededChurch(as: editor, clock: eveningOf(Day(2026, 10, 4))));
      b.addPending('grace', const PendingMember(id: 'old-huang', name: '黃鎮台'));
      await pumpApp(tester, b);
      await go(tester, '/me/groups/service/sunday/attendance');
      await tapText(tester, '負責回報');
      await tapText(tester, '黃鎮台');
      await tapText(tester, '完成');
      expect(b.attendance['grace']!['service:sunday']!.fillers, ['old-huang']);
      expect(inRow('負責回報', '林同工、黃鎮台'), findsOneWidget);
    });

    testWidgets('負責回報 lists who is asked first, then the service\'s 同工; anyone else by searching', (tester) async {
      final others = [for (var i = 1; i <= 6; i++) Member(uid: 'p$i', name: '路人$i')];
      final b = withAttendance(seededChurch(as: editor, extra: others, clock: eveningOf(Day(2026, 10, 4))));
      b.attendance['grace'] = {
        'service:sunday': const AttendanceRecord(fillers: ['hao']),
      };
      await pumpApp(tester, b);
      await go(tester, '/me/groups/service/sunday/attendance');
      await tapText(tester, '負責回報');
      double at(String text) => tester.getTopLeft(find.text(text).last).dy;
      expect(at('林同工'), lessThan(at('陳志豪')), reason: 'its 負責人, fixed in');
      expect(at('陳志豪'), lessThan(at('主日崇拜的同工')), reason: 'asked already: first');
      expect(at('主日崇拜的同工'), lessThan(at('李美玉')));
      expect(find.text('路人1'), findsNothing, reason: 'not one of its 同工');
      expect(find.text('王牧師'), findsNothing);

      await tester.enterText(find.byType(TextField), '路人1');
      await settle(tester);
      await tapText(tester, '路人1');
      await tester.enterText(find.byType(TextField), '');
      await settle(tester);
      expect(at('路人1'), lessThan(at('主日崇拜的同工')), reason: 'ticked from a search: with who is asked');
      await tapText(tester, '李美玉');
      expect(at('李美玉'), greaterThan(at('主日崇拜的同工')), reason: 'ticked where it is, not moved');
      await tapText(tester, '完成');
      expect(b.attendance['grace']!['service:sunday']!.fillers, ['hao', 'p1', 'mei']);
    });

    testWidgets("小組 are dragged in order on their service's page", (
      tester,
    ) async {
      final b = withJoy(withAttendance(seededChurch(clock: eveningOf(Day(2026, 10, 11)))));
      b.smallGroups['grace']!['peace'] = const SmallGroupDetails(id: 'peace', name: '平安小組', service: 'sunday');
      await pumpApp(tester, b);
      await go(tester, '/me/groups/service/sunday/small-groups');
      double at(String text) => tester.getTopLeft(find.text(text).first).dy;
      expect(at('平安小組'), lessThan(at('喜樂小組')), reason: 'by name (注音), never placed');
      await scrollToShow(tester, find.text('按住拖曳排序'));
      expect(find.text('按住拖曳排序'), findsOneWidget, reason: 'two or more, and mine to put in order');
      await dragRow(tester, '喜樂小組', -1);
      expect(b.smallGroups['grace']!['joy']!.order, 0);
      expect(b.smallGroups['grace']!['peace']!.order, 1);
      expect(at('喜樂小組'), lessThan(at('平安小組')));
    });

    testWidgets("其他聚會 are dragged in order on the page their section's 編輯 opens, and listed so", (tester) async {
      final b = withAttendance(seededChurch(clock: eveningOf(Day(2026, 10, 11))));
      b.gatherings['grace'] = {
        'kids': const Gathering(id: 'kids', name: '兒童學習天地'),
        'meal': const Gathering(id: 'meal', name: '長者共餐'),
      };
      await pumpApp(tester, b);
      await go(tester, '/me/attendance');
      expect(find.text('兒童學習天地'), findsNothing, reason: 'neither meets this week');
      await tester.scrollUntilVisible(find.text('新增其他聚會'), 200, scrollable: find.byType(Scrollable).last);
      expect(find.text('其他聚會'), findsOneWidget, reason: 'their section still, to add one: no row below it');
      await tapText(tester, '編輯');
      expect(find.text('兒童學習天地'), findsOneWidget, reason: 'all of them');
      double at(String text) => tester.getTopLeft(find.text(text).last).dy;
      expect(at('長者共餐'), lessThan(at('兒童學習天地')), reason: 'by name (注音), never placed');
      expect(find.text('按住拖曳排序'), findsOneWidget);
      await dragRow(tester, '兒童學習天地', -1);
      expect([b.gatherings['grace']!['kids']!.order, b.gatherings['grace']!['meal']!.order], [0, 1]);
      expect(at('兒童學習天地'), lessThan(at('長者共餐')));
    });

    testWidgets('who cannot open 小組 sees them in order, with nothing to drag', (
      tester,
    ) async {
      final b = withJoy(withAttendance(seededChurch(as: office, extra: [office], clock: eveningOf(Day(2026, 10, 11)))));
      b.smallGroups['grace']!['peace'] = const SmallGroupDetails(
        id: 'peace',
        name: '平安小組',
        service: 'sunday',
        order: 0,
      );
      b.smallGroups['grace']!['joy'] = joy.copyWith(order: () => 1);
      await pumpApp(tester, b);
      await go(tester, '/me/groups/service/sunday/small-groups');
      expect(tester.getTopLeft(find.text('平安小組')).dy, lessThan(tester.getTopLeft(find.text('喜樂小組')).dy));
      expect(find.byIcon(Symbols.drag_handle_rounded), findsNothing);
      expect(find.text('按住拖曳排序'), findsNothing, reason: 'nothing to drag');
    });

    testWidgets('one 小組 alone has no 按住拖曳排序', (tester) async {
      final b = withJoy(withAttendance(seededChurch(clock: eveningOf(Day(2026, 10, 11)))));
      await pumpApp(tester, b);
      await go(tester, '/me/groups/service/sunday/small-groups');
      expect(find.text('喜樂小組'), findsOneWidget);
      expect(find.text('按住拖曳排序'), findsNothing);
    });

    testWidgets('who is asked fills them in from 首頁, and sets nothing else', (
      tester,
    ) async {
      final b = withAttendance(seededChurch(as: staffMei, clock: eveningOf(Day(2026, 10, 4))));
      b.attendance['grace'] = {
        'service:sunday': const AttendanceRecord(fillers: ['mei']),
      };
      await pumpApp(tester, b);
      await go(tester, '/home');
      expect(find.text('填寫人數'), findsOneWidget);
      await tester.tap(find.text('主日崇拜').first);
      await settle(tester);
      await tester.enterText(find.widgetWithText(TextField, '人數'), '86');
      await tester.pump();
      await tapText(tester, '儲存');
      expect(b.attendance['grace']!['service:sunday']!.days[Day(2026, 10, 4)], const AttendanceDay.count(86));
      await go(tester, '/me/groups/service/sunday/attendance');
      expect(find.text('86 人'), findsOneWidget);
      ListRow row(String title) =>
          tester.widget<ListRow>(find.ancestor(of: find.text(title), matching: find.byType(ListRow)));
      expect(row('負責回報').onTap, isNull, reason: 'seen, not set');
      expect(find.text('聚會時間'), findsNothing);
      expect(find.byType(Switch), findsNothing);
    });

    testWidgets("a service's 服事項目 can be ticked beside the people", (
      tester,
    ) async {
      final b = withAttendance(seededChurch(as: editor, clock: eveningOf(Day(2026, 10, 4))));
      await pumpApp(tester, b);
      await go(tester, '/me/groups/service/sunday/attendance');
      await tapText(tester, '負責回報');
      await tapText(tester, '招待');
      await tapText(tester, '完成');
      expect(b.attendance['grace']!['service:sunday']!.fillerDuties, ['招待']);
      expect(inRow('負責回報', '林同工、招待'), findsOneWidget);
    });

    testWidgets('a 其他聚會 has no 服事項目 to tick', (tester) async {
      final b = withAttendance(seededChurch(as: office, extra: [office], clock: eveningOf(Day(2026, 10, 4))));
      b.gatherings['grace'] = {'meal': const Gathering(id: 'meal', name: '長者共餐')};
      await pumpApp(tester, b);
      await go(tester, '/me/attendance/gathering/meal');
      await tapText(tester, '負責回報');
      expect(find.text('李美玉'), findsOneWidget, reason: 'the sheet is open');
      expect(find.text('服事項目'), findsNothing);
    });

    testWidgets('who is on a 服事項目 it names fills in that day from 首頁, and no other day', (tester) async {
      final b = withAttendance(seededChurch(as: staffHao, clock: eveningOf(Day(2026, 10, 11))));
      b.attendance['grace'] = {
        'service:sunday': const AttendanceRecord(fillerDuties: ['招待']),
      };
      await pumpApp(tester, b);
      await go(tester, '/home');
      expect(find.text('填寫人數'), findsOneWidget);
      expect(find.textContaining('10月4日'), findsWidgets, reason: 'on 招待 that day');
      expect(find.textContaining('10月11日'), findsNothing, reason: 'not on any duty that day');
      await tester.tap(find.textContaining('10月4日').first);
      await settle(tester);
      await tester.enterText(find.widgetWithText(TextField, '人數'), '77');
      await tester.pump();
      await tapText(tester, '儲存');
      expect(b.attendance['grace']!['service:sunday']!.days[Day(2026, 10, 4)], const AttendanceDay.count(77));
    });

    testWidgets('首頁 lists each meeting of the last two weeks still without its 人數, until filled in', (tester) async {
      final b = withAttendance(seededChurch(as: editor, clock: eveningOf(Day(2026, 10, 11))));
      b.attendance['grace'] = {'service:sunday': const AttendanceRecord(time: MeetingTime())};
      await pumpApp(tester, b);
      await go(tester, '/home');
      expect(find.textContaining('10月11日'), findsWidgets);
      expect(find.textContaining('10月4日'), findsWidgets, reason: 'last week, still not filled in');
      await tester.tap(find.textContaining('10月4日').first);
      await settle(tester);
      await tester.enterText(find.widgetWithText(TextField, '人數'), '100');
      await tester.pump();
      await tapText(tester, '儲存');
      expect(find.textContaining('10月4日'), findsNothing);
      expect(find.text('填寫人數'), findsOneWidget, reason: "today's is still to fill in");
    });

    testWidgets("with the week before all filled in, 首頁 says today's is still to fill in, and opens its week", (
      tester,
    ) async {
      final b = withAttendance(seededChurch(as: office, extra: [office], clock: eveningOf(Day(2026, 10, 11))));
      b.attendance['grace'] = {
        'service:sunday': AttendanceRecord(days: {Day(2026, 10, 4): const AttendanceDay.count(120)}),
      };
      await pumpApp(tester, b);
      await go(tester, '/home');
      expect(inRow('人數統計', '今天的還沒填'), findsOneWidget);
      await tapText(tester, '人數統計');
      expect(find.text('10月11日 – 10月17日'), findsOneWidget);
    });

    testWidgets('admins and 行政 see on 首頁 how many are still 未填, and open 人數統計 from it', (tester) async {
      final b = withJoy(withAttendance(seededChurch(as: office, extra: [office], clock: eveningOf(Day(2026, 10, 11)))));
      b.attendance['grace'] = {
        'service:sunday': AttendanceRecord(days: {Day(2026, 10, 4): const AttendanceDay.count(120)}),
      };
      await pumpApp(tester, b);
      await go(tester, '/home');
      expect(inRow('人數統計', '還有 1 個未填'), findsOneWidget, reason: '喜樂小組 on 10/9: the week the page opens on');
      await tapText(tester, '人數統計');
      expect(find.text('10月4日 – 10月10日'), findsOneWidget, reason: 'the latest week anyone filled in');
      expect(findShown('還有 1 個未填'), findsOneWidget, reason: 'as 首頁 said');
    });

    testWidgets('首頁 reads the 人數 of the weeks it looks at, not every week since 人數統計 came on', (tester) async {
      final b = withJoy(withAttendance(seededChurch(as: office, extra: [office], clock: eveningOf(Day(2026, 10, 11)))));
      b.churches['grace'] = b.churches['grace']!.copyWith(attendanceSince: () => Day(2025, 10, 1));
      // Every Sunday for a year, 10/4 the last.
      final sundays = [for (var d = Day(2025, 10, 5); !d.isAfter(Day(2026, 10, 4)); d = d.addDays(7)) d];
      b.attendance['grace'] = {
        'service:sunday': AttendanceRecord(days: {for (final d in sundays) d: const AttendanceDay.count(120)}),
      };
      await pumpApp(tester, b);
      await go(tester, '/home');
      expect(inRow('人數統計', '還有 1 個未填'), findsOneWidget, reason: '喜樂小組 on 10/9, as with only 10/4 filled in');
      final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
      final read = container.read(attendanceProvider('service:sunday')).value!.days.keys;
      expect(sundays, hasLength(53));
      expect(read, hasLength(12), reason: 'from ${attendanceFrom(Day(2026, 10, 11))}: 12 weeks back from this week');
      expect(read.first, Day(2026, 7, 19));
      expect(container.exists(attendanceHistoryProvider('service:sunday')), isFalse);
    });

    testWidgets('首頁 waits for every group\'s 人數 an admin or 行政 oversees, then shows 人數統計 with my days', (tester) async {
      final b = withJoy(withAttendance(seededChurch(as: office, extra: [office], clock: eveningOf(Day(2026, 10, 11)))));
      b.attendance['grace'] = {
        'service:sunday': AttendanceRecord(days: {Day(2026, 10, 4): const AttendanceDay.count(120)}),
      };
      final joys = StreamController<AttendanceRecord>();
      addTearDown(joys.close);
      await pumpApp(
        tester,
        b,
        overrides: [
          attendanceProvider.overrideWith(
            (ref, key) => key == 'small:joy' ? joys.stream : openChurch(ref).attendance.watch(key),
          ),
        ],
      );
      await go(tester, '/home');
      final anything = find.byWidgetPredicate((w) => w is ListRow || w is EmptyState);
      expect(anything, findsNothing, reason: "waiting for 喜樂小組's 人數");
      joys.add(const AttendanceRecord());
      // The first frame with anything on the page has 人數統計 too.
      for (var i = 0; i < 20 && anything.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(inRow('人數統計', '還有 1 個未填'), findsOneWidget, reason: 'with the rest of the page, not after');
    });

    testWidgets('a 小組長 sets its 聚會時間 from its 人數 page: 每月第 1、3 個週五', (
      tester,
    ) async {
      final b = withJoy(
        withAttendance(seededChurch(as: staffHao, clock: eveningOf(Day(2026, 10, 11)))),
        group: const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday'),
      );
      await pumpApp(tester, b);
      await go(tester, '/me/groups/small/joy/attendance');
      expect(inRow('聚會時間', '未設定'), findsOneWidget);
      await tapText(tester, '聚會時間');
      await tapText(tester, '每月');
      await tapText(tester, '週五');
      await tester.ensureVisible(find.text('第 3 個週五'));
      await tapText(tester, '第 1 個週五');
      await tapText(tester, '第 3 個週五');
      await tapText(tester, '儲存');
      final joy = b.smallGroups['grace']!['joy']!;
      expect((joy.weekday, joy.startsOn), (DateTime.friday, Day(2026, 10, 16)));
      expect(joy.monthWeeks, [1, 3]);
      expect(inRow('聚會時間', '每月第 1、3 個週五'), findsOneWidget);
    });

    testWidgets('an admin adds a 其他聚會, sets when it meets and who fills it in', (tester) async {
      final b = withAttendance(seededChurch(clock: eveningOf(Day(2026, 10, 11))));
      await pumpApp(tester, b);
      await go(tester, '/me/attendance');
      await tester.scrollUntilVisible(find.text('新增其他聚會'), 200, scrollable: find.byType(Scrollable).last);
      await tapText(tester, '新增其他聚會');
      await tester.enterText(find.byType(TextField), '長者共餐');
      await tapText(tester, '新增');
      expect(find.text('長者共餐的聚會人數'), findsOneWidget);
      await tapText(tester, '聚會時間');
      await tapText(tester, '週三');
      await tapText(tester, '儲存');
      await tapText(tester, '負責回報');
      await tapText(tester, '李美玉');
      await tapText(tester, '完成');
      final g = b.gatherings['grace']!.values.single;
      expect((g.name, g.time.weekday), ('長者共餐', DateTime.wednesday));
      expect(b.attendance['grace']!['gathering:${g.id}']!.fillers, ['mei']);
      expect(inRow('負責回報', '李美玉'), findsOneWidget);
    });

    testWidgets('a 其他聚會 has its own section on 人數統計; 行政 reminds who fills it in', (tester) async {
      final b = withAttendance(seededChurch(as: office, extra: [office], clock: eveningOf(Day(2026, 10, 11))));
      b.gatherings['grace'] = {
        'meal': Gathering(
          id: 'meal',
          name: '長者共餐',
          time: MeetingTime(weekday: DateTime.wednesday, startsOn: Day(2026, 10, 7)),
        ),
      };
      b.attendance['grace'] = {
        'service:sunday': AttendanceRecord(days: {Day(2026, 10, 4): const AttendanceDay.count(120)}),
        'gathering:meal': const AttendanceRecord(fillers: ['mei']),
      };
      await pumpApp(tester, b);
      await go(tester, '/me/attendance');
      await scrollToShow(tester, inRow('長者共餐', '填寫'));
      expect(inRow('長者共餐', '填寫'), findsOneWidget, reason: 'its own section, after the services');
      expect(find.text('長者共餐'), findsOneWidget, reason: 'once: its settings are a page away');
      expect(find.text('其他聚會'), findsOneWidget, reason: 'the section, with nothing below');
      expect(find.text('新增其他聚會'), findsOneWidget, reason: '行政 adds them too');
      await tester.scrollUntilVisible(find.text('提醒'), -200, scrollable: find.byType(Scrollable).last);
      await tapText(tester, '提醒');
      expect(b.attendanceReminders['grace']!['gathering:meal']!.told, ['mei']);
    });

    testWidgets("a 事工's 負責人 turns 人數統計 on from its page, picking its 聚會時間, and sets who fills it in (#74)", (
      tester,
    ) async {
      final b = withAttendance(seededChurch(as: staffHao, clock: eveningOf(Day(2026, 10, 7))));
      b.ministries['grace'] = const MinistrySettings(
        ministries: [Ministry(id: 'media', name: '多媒體')],
        ids: ['media'],
      );
      b.members['grace']!['hao'] = staffHao.withIdentities(const [MinistryLead('media')]);
      await pumpApp(tester, b);
      await go(tester, '/me/groups/ministry/media');
      expect(inRow('人數統計', '未開啟'), findsOneWidget, reason: 'off by default (2026-12-08)');
      expect(find.text('誰回報人數'), findsNothing);
      await tapText(tester, '人數統計');
      expect(find.text('多媒體的聚會人數'), findsOneWidget);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      expect(find.text('聚會時間'), findsNothing, reason: 'nothing else until it is on');
      expect(find.text('負責回報'), findsNothing);

      // Cancelled, it stays off.
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(find.text('週六'), findsOneWidget, reason: 'asks for its 聚會時間 at once');
      await tapText(tester, '取消');
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      expect(b.attendance['grace']?['ministry:media']?.time, isNull);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      await tapText(tester, '週六');
      await tapText(tester, '儲存');
      expect(b.attendance['grace']!['ministry:media']!.time?.weekday, DateTime.saturday);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
      expect(inRow('聚會時間', '每週六'), findsOneWidget);
      await tapText(tester, '負責回報');
      await tapText(tester, '李美玉');
      await tapText(tester, '完成');
      expect(b.attendance['grace']!['ministry:media']!.fillers, ['mei']);

      await go(tester, '/me/groups/ministry/media');
      expect(inRow('誰回報人數', '陳志豪、李美玉'), findsOneWidget);
    });

    testWidgets('a 事工 that only named who fills it in, or was paused, is off; on again with its 聚會時間 kept', (
      tester,
    ) async {
      final b = withAttendance(seededChurch(as: staffHao, clock: eveningOf(Day(2026, 10, 7))));
      b.ministries['grace'] = const MinistrySettings(
        ministries: [
          Ministry(id: 'media', name: '多媒體'),
          Ministry(id: 'kids', name: '兒童主日學'),
        ],
        ids: ['media', 'kids'],
      );
      b.members['grace']!['hao'] = staffHao.withIdentities(const [MinistryLead('media'), MinistryLead('kids')]);
      b.attendance['grace'] = {
        'ministry:media': const AttendanceRecord(fillers: ['mei']),
        'ministry:kids': AttendanceRecord(
          time: const MeetingTime(weekday: DateTime.sunday),
          pauses: [AttendancePause.off(Day(2026, 10, 1))],
        ),
      };
      await pumpApp(tester, b);
      await go(tester, '/me/groups/ministry/media');
      expect(inRow('人數統計', '未開啟'), findsOneWidget);
      await go(tester, '/me/groups/ministry/kids');
      expect(inRow('人數統計', '未開啟'), findsOneWidget);
      await tapText(tester, '人數統計');
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue, reason: 'its 聚會時間 is set: no question');
      expect(inRow('聚會時間', '每週日'), findsOneWidget);
      expect(b.attendance['grace']!['ministry:kids']!.time?.weekday, DateTime.sunday, reason: 'kept');
    });

    testWidgets('a whole church 牧者 sees an off 事工 as 未開啟, with nothing to open', (tester) async {
      const lin = Member(uid: 'lin', name: '林牧師', identities: [PastorIdentity(null)], groups: {Group.pastors});
      final b = withAttendance(seededChurch(as: lin, clock: eveningOf(Day(2026, 10, 7))));
      b.members['grace']!['lin'] = lin;
      b.ministries['grace'] = const MinistrySettings(
        ministries: [Ministry(id: 'media', name: '多媒體')],
        ids: ['media'],
      );
      await pumpApp(tester, b);
      await go(tester, '/me/groups/ministry/media');
      expect(inRow('人數統計', '未開啟'), findsOneWidget);
      await tapText(tester, '人數統計');
      expect(find.text('多媒體的聚會人數'), findsNothing, reason: 'a page of only the switch they cannot use');
    });

    testWidgets("人數統計 off: a 事工's page has no 誰回報人數", (tester) async {
      final b = seededChurch();
      b.ministries['grace'] = const MinistrySettings(
        ministries: [Ministry(id: 'media', name: '多媒體')],
        ids: ['media'],
      );
      await pumpApp(tester, b);
      await go(tester, '/me/groups/ministry/media');
      expect(find.text('多媒體'), findsWidgets);
      expect(find.text('誰回報人數'), findsNothing);
    });

    testWidgets('a 事工 with a 聚會時間 asks its 負責人 on 首頁 (#74)', (tester) async {
      final b = withAttendance(seededChurch(as: staffHao, clock: eveningOf(Day(2026, 10, 10))));
      b.ministries['grace'] = const MinistrySettings(
        ministries: [
          Ministry(id: 'media', name: '多媒體'),
          Ministry(id: 'kids', name: '兒童主日學'),
        ],
        ids: ['media', 'kids'],
      );
      b.members['grace']!['hao'] = staffHao.withIdentities(const [MinistryLead('media'), MinistryLead('kids')]);
      b.attendance['grace'] = {
        'service:sunday': AttendanceRecord(days: {Day(2026, 10, 4): const AttendanceDay.count(120)}),
        'ministry:media': AttendanceRecord(
          time: MeetingTime(weekday: DateTime.saturday, startsOn: Day(2026, 10, 10)),
        ),
      };
      await pumpApp(tester, b);
      await go(tester, '/home');
      expect(find.text('多媒體'), findsOneWidget, reason: 'from 10/10 on; 兒童主日學 has no 聚會時間');
      expect(find.text('填寫人數'), findsOneWidget);
      await tapText(tester, '多媒體');
      await tester.enterText(find.widgetWithText(TextField, '人數'), '8');
      await tester.pump();
      await tapText(tester, '儲存');
      expect(b.attendance['grace']!['ministry:media']!.days[Day(2026, 10, 10)], const AttendanceDay.count(8));
    });

    testWidgets('whom a 事工 asked, not its 負責人, fills its 人數 in from 首頁 (#74)', (
      tester,
    ) async {
      final b = withAttendance(seededChurch(as: staffHao, clock: eveningOf(Day(2026, 10, 10))));
      b.ministries['grace'] = const MinistrySettings(
        ministries: [Ministry(id: 'media', name: '多媒體')],
        ids: ['media'],
      );
      b.attendance['grace'] = {
        'ministry:media': AttendanceRecord(
          time: MeetingTime(weekday: DateTime.saturday, startsOn: Day(2026, 10, 10)),
          fillers: const ['hao'],
        ),
      };
      await pumpApp(tester, b);
      await go(tester, '/home');
      expect(find.text('多媒體'), findsOneWidget, reason: 'asked, as its 負責回報');
      await tapText(tester, '多媒體');
      await tester.enterText(find.widgetWithText(TextField, '人數'), '6');
      await tester.pump();
      await tapText(tester, '儲存');
      expect(b.attendance['grace']!['ministry:media']!.days[Day(2026, 10, 10)], const AttendanceDay.count(6));
    });

    testWidgets('人數總覽 lists the 其他聚會 before the 事工: 聚會, 其他聚會, 事工 (2026-12-13)', (tester) async {
      final b = withAttendance(seededChurch(as: office, extra: [office], clock: eveningOf(Day(2026, 10, 10))));
      b.ministries['grace'] = const MinistrySettings(
        ministries: [Ministry(id: 'media', name: '多媒體')],
        ids: ['media'],
      );
      b.gatherings['grace'] = {
        'meal': Gathering(
          id: 'meal',
          name: '長者共餐',
          time: MeetingTime(weekday: DateTime.saturday, startsOn: Day(2026, 10, 3)),
        ),
      };
      b.attendance['grace'] = {
        'service:sunday': AttendanceRecord(days: {Day(2026, 10, 4): const AttendanceDay.count(120)}),
        'ministry:media': AttendanceRecord(
          time: MeetingTime(weekday: DateTime.saturday, startsOn: Day(2026, 10, 3)),
          days: {Day(2026, 10, 10): const AttendanceDay.count(8)},
        ),
        'gathering:meal': AttendanceRecord(days: {Day(2026, 10, 10): const AttendanceDay.count(30)}),
      };
      await pumpApp(tester, b);
      await go(tester, '/me/attendance');
      await scrollToShow(tester, inRow('多媒體', '8 人'));
      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(top('其他聚會'), lessThan(top('事工')));
      expect(top('長者共餐'), lessThan(top('多媒體')));
    });

    testWidgets('人數總覽 lists a 事工 with a 聚會時間 under 事工 (#74)', (tester) async {
      final b = withAttendance(seededChurch(as: office, extra: [office], clock: eveningOf(Day(2026, 10, 10))));
      b.ministries['grace'] = const MinistrySettings(
        ministries: [
          Ministry(id: 'media', name: '多媒體'),
          Ministry(id: 'kids', name: '兒童主日學'),
        ],
        ids: ['media', 'kids'],
      );
      b.attendance['grace'] = {
        'service:sunday': AttendanceRecord(days: {Day(2026, 10, 4): const AttendanceDay.count(120)}),
        'ministry:media': AttendanceRecord(
          time: MeetingTime(weekday: DateTime.saturday, startsOn: Day(2026, 10, 3)),
          days: {Day(2026, 10, 10): const AttendanceDay.count(8)},
        ),
      };
      await pumpApp(tester, b);
      await go(tester, '/me/attendance');
      await scrollToShow(tester, inRow('多媒體', '8 人'));
      expect(inRow('多媒體', '8 人'), findsOneWidget);
      expect(find.text('事工'), findsOneWidget, reason: 'its own section');
      expect(find.text('兒童主日學'), findsNothing, reason: 'no 聚會時間: not one that reports');
    });
  });

  testWidgets('人數統計 turned on is on at once, and off again if it cannot be', (
    tester,
  ) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/me');
    await tester.scrollUntilVisible(find.text('人數統計'), 200, scrollable: find.byType(Scrollable).last);
    await tapText(tester, '人數統計');
    b.writeHeld = Completer();
    await tester.tap(find.byType(Switch));
    await settle(tester);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue, reason: 'on at once');
    await savingShows(tester);
    expect(find.text('儲存中…'), findsOneWidget);

    b.writeHeld!.completeError(const CloudException(CloudErrorCode.unavailable));
    await settle(tester);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    expect(b.churches['grace']!.attendanceSince, isNull);
  });

  testWidgets('刪除這個聚會 goes back at once, off the list while the backend deletes it', (tester) async {
    final b = withAttendance(seededChurch());
    b.gatherings['grace'] = {'meal': const Gathering(id: 'meal', name: '長者共餐')};
    await pumpApp(tester, b);
    await go(tester, '/me/attendance/gathering/meal');
    b.writeHeld = Completer();
    await tester.scrollUntilVisible(find.text('刪除這個聚會'), 200, scrollable: find.byType(Scrollable).last);
    await tapText(tester, '刪除這個聚會');
    expect(find.text('刪除這個聚會'), findsNothing, reason: 'back at once');
    expect(find.text('長者共餐'), findsNothing, reason: 'off the list, though the server has not answered');

    b.writeHeld!.complete();
    await settle(tester);
    expect(b.gatherings['grace'], isEmpty);
    expect(find.text('已刪除「長者共餐」'), findsOneWidget);
  });

  testWidgets('復原 brings back one kept off its weekday from before, its 聚會時間 as it was', (tester) async {
    final b = withAttendance(seededChurch());
    // 2026-12-08 is a Tuesday, kept from before the day had to be on it.
    final time = MeetingTime(weekday: DateTime.monday, every: 2, startsOn: Day(2026, 12, 8));
    b.gatherings['grace'] = {'meal': Gathering(id: 'meal', name: '長者共餐', time: time)};
    await pumpApp(tester, b);
    await go(tester, '/me/attendance/gathering/meal');
    await tester.scrollUntilVisible(find.text('刪除這個聚會'), 200, scrollable: find.byType(Scrollable).last);
    await tapText(tester, '刪除這個聚會');
    await settle(tester);
    expect(b.gatherings['grace'], isEmpty);

    await tapText(tester, '復原');
    await settle(tester);
    expect(b.gatherings['grace']!['meal']?.name, '長者共餐');
    expect(b.gatherings['grace']!['meal']?.time, time, reason: 'its day not moved onto its weekday');
  });

  testWidgets('刪除這個聚會 then 復原 puts it back where it was among the others', (
    tester,
  ) async {
    final b = withAttendance(seededChurch());
    b.gatherings['grace'] = {
      'a': const Gathering(id: 'a', name: '兒童學習天地', order: 0),
      'b': const Gathering(id: 'b', name: '長者共餐', order: 1),
      'c': const Gathering(id: 'c', name: '青年聚會', order: 2),
    };
    await pumpApp(tester, b);
    await go(tester, '/me/attendance/gathering/b');
    await tester.scrollUntilVisible(find.text('刪除這個聚會'), 200, scrollable: find.byType(Scrollable).last);
    await tapText(tester, '刪除這個聚會');
    await settle(tester);
    expect(b.gatherings['grace']!.keys, ['a', 'c']);

    await tapText(tester, '復原');
    await settle(tester);
    expect({for (final g in b.gatherings['grace']!.values) g.id: g.order}, {'a': 0, 'b': 1, 'c': 2});
  });
}

/// The title's color in the row that shows [value].
Color? titleColor(WidgetTester tester, String value) {
  final row = find.ancestor(of: find.text(value), matching: find.byType(ListRow));
  return tester.widget<Text>(find.descendant(of: row, matching: find.byType(Text)).first).style?.color;
}
