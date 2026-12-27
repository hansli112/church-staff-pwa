import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/core/design/tokens.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/state/providers.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/staff_order.dart';
import 'package:martha/features/rosters/editable_roster.dart';
import 'package:martha/features/rosters/empty_slot.dart';
import 'package:martha/features/rosters/people_picker.dart';
import 'package:martha/features/rosters/roster_card.dart';
import 'package:martha/state/session.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../support/harness.dart';
import '../support/seed.dart';
import '../support/telemetry.dart';

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await settle(tester);
}

/// Swipes [name]'s row in the picker to the end: off the duty's list.
Future<void> swipeOff(WidgetTester tester, String name) async {
  await tester.drag(
    find.descendant(of: find.byType(PeoplePicker), matching: find.text(name)).first,
    const Offset(-500, 0),
  );
  await settle(tester);
}

Future<void> go(WidgetTester tester, String location) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
  await settle(tester);
}

/// Which of 選一位／選多位 the picker's switch is on.
bool pickerOnSeveral(WidgetTester tester) =>
    tester.widget<SegmentedButton<bool>>(find.byType(SegmentedButton<bool>)).selected.single;

void main() {
  group('viewing', () {
    testWidgets('home lists my upcoming services', (tester) async {
      await pumpApp(tester, seededChurch(as: staffMei));
      expect(find.text('我接下來的服事'), findsOneWidget);
      expect(findDay('10月4日'), findsOneWidget);
      expect(find.textContaining('司琴、招待'), findsOneWidget);
      expect(findDay('10月11日'), findsOneWidget);
      expect(find.text('主日崇拜'), findsWidgets, reason: 'each day is titled by its service');
    });

    testWidgets('a day ahead whose rosters fail to load says so, not an empty roster; 再試一次 reads them again', (
      tester,
    ) async {
      final b = seededChurch(as: staffMei);
      var fail = true;
      await pumpApp(
        tester,
        b,
        overrides: [
          savedRostersProvider.overrideWith(
            (ref) => fail
                ? Stream.error(const CloudException(CloudErrorCode.unavailable))
                : Stream.value([...b.rosters['grace']!.values]),
          ),
        ],
      );
      await go(tester, '/rosters/sunday/2026-10-04');
      expect(find.text('載入失敗，請檢查網路後再試一次'), findsOneWidget);
      expect(find.text('司琴'), findsNothing, reason: 'not the service\'s empty duties');
      fail = false;
      await tapText(tester, '再試一次');
      expect(findShown('李美玉'), findsWidgets);
    });

    testWidgets('who arranges: what editing reads fails, the roster says so with 再試一次, not just grey buttons', (
      tester,
    ) async {
      final b = seededChurch(as: editor);
      var fail = true;
      await pumpApp(
        tester,
        b,
        overrides: [
          staffOrderProvider.overrideWith(
            (ref, type) => fail
                ? Stream.error(const CloudException(CloudErrorCode.unavailable))
                : Stream.value(b.staffOrders['grace']?[type] ?? StaffOrder()),
          ),
        ],
      );
      await go(tester, '/rosters/sunday/2026-10-04');
      expect(find.text('載入失敗，請檢查網路後再試一次'), findsOneWidget);
      fail = false;
      await tapText(tester, '再試一次');
      expect(find.text('載入失敗，請檢查網路後再試一次'), findsNothing);
      await tapText(tester, '司琴');
      expect(find.byType(PeoplePicker), findsOneWidget, reason: 'editing works again');
    });

    testWidgets("an event's roster shows in 我的服事 by its title and opens; a cancelled one is gone", (tester) async {
      final b = seededChurch(as: staffMei);
      b.rosters['grace']![Roster.idForEvent('x1')] = Roster(
        type: '',
        day: Day(2026, 10, 9),
        duties: const [
          Duty(role: '報到', people: ['李美玉'], uids: {'李美玉': 'mei'}),
        ],
        forEvent: RosterEvent(eventId: 'x1', title: '秋季退修會', lastDay: Day(2026, 10, 10)),
      );
      b.rosters['grace']![Roster.idForEvent('x2')] = Roster(
        type: '',
        day: Day(2026, 10, 9),
        duties: const [
          Duty(role: '主持', people: ['李美玉'], uids: {'李美玉': 'mei'}),
        ],
        forEvent: RosterEvent(eventId: 'x2', title: '取消的活動', lastDay: Day(2026, 10, 9), cancelled: true),
      );
      await pumpApp(tester, b);
      expect(find.textContaining('取消的活動'), findsNothing);
      expect(findShownContaining('10月10日'), findsOneWidget, reason: 'both days');
      await tapText(tester, '秋季退修會');
      expect(find.text('秋季退修會'), findsOneWidget, reason: 'the title on top');
      expect(find.textContaining('10月10日'), findsOneWidget, reason: 'its last day');
    });

    testWidgets('home with nothing ahead says one sentence', (tester) async {
      await pumpApp(tester, seededChurch(as: johnOnSunday, extra: const [johnOnSunday]));
      expect(findShown('接下來沒有你的服事'), findsOneWidget);
    });

    testWidgets('one in no service yet is welcomed and told who puts them in one', (tester) async {
      await pumpApp(tester, seededChurch(as: john));
      expect(findShown('歡迎加入〈恩典堂〉'), findsOneWidget);
      expect(findShown('管理員把你加進聚會後，就看得到服事表了。'), findsOneWidget);
      expect(findShown('接下來沒有你的服事'), findsNothing, reason: 'not yet: there is no schedule to be on');
    });

    testWidgets('an admin in no service is not told to wait for one', (tester) async {
      await pumpApp(tester, seededChurch());
      expect(find.textContaining('歡迎加入'), findsNothing);
    });

    testWidgets('roster tab shows saved days and template drafts', (tester) async {
      await pumpApp(tester, seededChurch(as: pastor));
      await tapText(tester, '服事表');
      expect(find.text('主日崇拜'), findsOneWidget);
      expect(find.text('青年崇拜'), findsOneWidget);
      expect(findShown('林同工'), findsWidgets);
      // 10/18 is not saved: the template shows with nobody yet.
      await tester.scrollUntilVisible(findDay('10月18日'), 300);
      expect(find.text('待定'), findsWidgets);
    });

    testWidgets("a saved day follows the 服事項目's order, viewed and arranged", (tester) async {
      final b = seededChurch(as: pastor);
      b.setServices('grace', [
        sundayService.copyWith(duties: const ['招待', '司會', '司琴']),
        youthService,
      ]);
      await pumpApp(tester, b);
      await tapText(tester, '服事表');
      double top(String text) => tester.getTopLeft(find.text(text).first).dy;
      expect(top('招待'), lessThan(top('司會')), reason: '10/4 was saved 司會, 司琴, 招待');
      await tester.tap(findDay('10月4日'));
      await tester.pumpAndSettle();
      expect(find.byType(ReorderableRoster), findsOneWidget);
      expect(top('招待'), lessThan(top('司會')));
    });

    testWidgets('a member sees only their 牧區; one in none is told to ask an admin', (tester) async {
      await pumpApp(tester, seededChurch(as: staffMei));
      await tapText(tester, '服事表');
      expect(find.text('青年崇拜'), findsNothing);
      expect(findDay('10月4日'), findsWidgets);

      await pumpApp(tester, seededChurch(as: john));
      await tapText(tester, '服事表');
      expect(find.text('你還沒加入任何聚會，請找管理員設定'), findsOneWidget);
    });

    testWidgets('the roster tab goes back one saved day at a time; a past day is only looked at', (tester) async {
      final b = seededChurch(as: pastor);
      Roster past(String type, int month, int day, String who) => Roster(
        type: type,
        day: Day(2026, month, day),
        duties: [
          Duty(role: '司會', people: [who]),
        ],
      );
      for (final r in [
        past('sunday', 9, 27, '上週的司會'),
        past('youth', 9, 26, '青年的司會'),
        past('sunday', 9, 13, '更早的司會'),
      ]) {
        b.rosters['grace']![r.id] = r;
      }
      await pumpApp(tester, b);
      await tapText(tester, '服事表');
      expect(findDay('9月27日'), findsNothing, reason: 'from today on until asked');

      await tapText(tester, '之前的服事表');
      expect(findDay('9月27日'), findsOneWidget);
      expect(findShown('上週的司會'), findsOneWidget);
      expect(findDay('10月4日'), findsOneWidget, reason: 'the days ahead stay');

      await tapText(tester, '之前的服事表');
      expect(find.text('青年的司會'), findsNothing, reason: "another service's day is not this one's");
      expect(findDay('9月13日'), findsOneWidget, reason: 'the week nobody was arranged is skipped');

      await tapText(tester, '之前的服事表');
      expect(find.text('沒有之前的服事表了'), findsOneWidget);
      expect(find.text('之前的服事表'), findsNothing);

      await tester.tap(findShown('上週的司會'));
      await settle(tester);
      expect(findShown('上週的司會'), findsOneWidget);
      expect(find.byType(EditableRoster), findsNothing, reason: 'even an admin only looks at a past day');
      expect(find.text('新增服事項目'), findsNothing);
    });

    testWidgets('a past day opened on its own shows what was saved', (tester) async {
      final b = seededChurch(as: pastor);
      final r = Roster(
        type: 'sunday',
        day: Day(2026, 9, 27),
        duties: const [
          Duty(role: '司會', people: ['上週的司會']),
        ],
      );
      b.rosters['grace']![r.id] = r;
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-09-27');
      expect(findShown('上週的司會'), findsOneWidget);
      expect(find.byType(EditableRoster), findsNothing);

      await go(tester, '/rosters/sunday/2026-09-20');
      expect(find.text('待定'), findsNothing, reason: "a day nobody was arranged on is not today's template");
    });

    testWidgets('a change rebuilds only the card it touched', (tester) async {
      final b = seededChurch(as: staffMei);
      await pumpApp(tester, b);
      await tapText(tester, '服事表');
      rosterCardBuilds.clear();
      b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 11))] = savedDay(b, 11).copyWith(
        events: const [EventTag(name: '浸禮', color: 4)],
      );
      b.notify();
      await settle(tester);
      expect(rosterCardBuilds.keys, [Roster.idFor('sunday', Day(2026, 10, 11))]);
    });

    testWidgets('staff without permission get no edit controls', (tester) async {
      await pumpApp(tester, seededChurch(as: staffMei));
      await go(tester, '/rosters/sunday/2026-10-04');
      expect(find.text('新增服事項目'), findsNothing);
      expect(findShownContaining('陳志豪'), findsOneWidget);
      await tester.tap(findShownContaining('陳志豪'));
      await settle(tester);
      expect(find.text('交換'), findsNothing);
    });

    testWidgets("a service's 負責人 edits only its rosters", (tester) async {
      await pumpApp(tester, seededChurch(as: editor));
      await go(tester, '/rosters/sunday/2026-10-04');
      expect(find.text('新增服事項目'), findsOneWidget);
      await go(tester, '/rosters/youth/2026-10-03');
      expect(find.text('新增服事項目'), findsNothing);
    });
  });

  group('改到別天 (#93)', () {
    Future<void> moveTo(WidgetTester tester, String day) async {
      await tester.scrollUntilVisible(find.text('改到別天'), 300);
      await tapText(tester, '改到別天');
      await tester.tap(find.descendant(of: find.byType(CalendarDatePicker), matching: find.text(day)));
      await settle(tester);
    }

    testWidgets('a day moved asks first, takes everyone along, and 改回 brings them back', (tester) async {
      final b = seededChurch(as: pastor);
      final before = b.rosters['grace']!['2026-10-04_sunday']!;
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-04');
      expect(find.text('這天沒有聚會'), findsOneWidget, reason: 'side by side');
      await moveTo(tester, '10');
      expect(find.textContaining('位會收到通知'), findsOneWidget);
      await tapText(tester, '取消');
      expect(b.rosters['grace']!['2026-10-10_sunday'], isNull);

      await moveTo(tester, '10');
      await tapText(tester, '改到 10月10日');
      final from = b.rosters['grace']!['2026-10-04_sunday']!;
      final to = b.rosters['grace']!['2026-10-10_sunday']!;
      expect(from.noService, isTrue);
      expect(from.movedTo, Day(2026, 10, 10));
      expect(from.duties.every((d) => d.people.isEmpty), isTrue);
      expect(to.movedFrom, Day(2026, 10, 4));
      expect(to.duties, before.duties, reason: 'everyone goes with it');
      expect(find.text('改到 10月10日'), findsWidgets, reason: 'on the day, and with 復原');
      expect(find.text('恢復聚會'), findsNothing);
      expect(find.text('原因'), findsNothing);

      await tapText(tester, '改回');
      final back = b.rosters['grace']!['2026-10-04_sunday']!;
      expect(back.noService, isFalse);
      expect(back.movedTo, isNull);
      expect(back.duties, before.duties);
      expect(b.rosters['grace']!['2026-10-10_sunday'], isNull);
    });

    testWidgets('a day it meets on already is refused', (tester) async {
      final b = seededChurch(as: pastor);
      final next = b.rosters['grace']!['2026-10-11_sunday'];
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-04');
      await moveTo(tester, '11');
      expect(find.text('10月11日已經有聚會'), findsOneWidget);
      expect(b.rosters['grace']!['2026-10-04_sunday']!.noService, isFalse);
      expect(b.rosters['grace']!['2026-10-11_sunday'], next);
    });

    testWidgets('the day moved to says where from, and moves back from there too', (tester) async {
      final b = seededChurch(as: pastor);
      final before = b.rosters['grace']!['2026-10-04_sunday']!;
      b.rosters['grace']!['2026-10-04_sunday'] = before.copyWith(
        noService: true,
        movedTo: () => Day(2026, 10, 10),
        duties: [for (final d in before.duties) Duty(role: d.role, people: const [])],
      );
      b.rosters['grace']!['2026-10-10_sunday'] = before.copyWith(
        day: Day(2026, 10, 10),
        movedFrom: () => Day(2026, 10, 4),
      );
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-10');
      expect(find.text('從 10月4日 改過來'), findsOneWidget);
      expect(find.text('改到別天'), findsNothing, reason: 'moves back only');
      expect(find.text('這天沒有聚會'), findsNothing);
      await tester.scrollUntilVisible(find.text('改回'), 300);
      await tapText(tester, '改回');
      expect(b.rosters['grace']!['2026-10-04_sunday']!.duties, before.duties);
      expect(b.rosters['grace']!['2026-10-10_sunday'], isNull);
    });
  });

  group('沒有聚會', () {
    testWidgets('a day marked as having no meeting asks first, takes everyone off, and comes back empty', (
      tester,
    ) async {
      final b = seededChurch(as: pastor);
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-04');
      await tester.scrollUntilVisible(find.text('這天沒有聚會'), 300);
      await tapText(tester, '這天沒有聚會');
      expect(find.text('10月4日沒有聚會？'), findsOneWidget);
      expect(find.textContaining('位會收到通知'), findsOneWidget);
      await tapText(tester, '取消');
      expect(b.rosters['grace']!['2026-10-04_sunday']!.noService, isFalse);

      await tapText(tester, '這天沒有聚會');
      await tapText(tester, '沒有聚會');
      final day = b.rosters['grace']!['2026-10-04_sunday']!;
      expect(day.noService, isTrue);
      expect(day.duties.every((d) => d.people.isEmpty), isTrue, reason: 'everyone taken off, and so told');
      expect(find.text('10月4日沒有聚會'), findsOneWidget, reason: 'with 復原');
      expect(find.text('新增服事項目'), findsNothing);
      expect(find.text('恢復聚會'), findsOneWidget);

      await tapText(tester, '恢復聚會');
      expect(b.rosters['grace']!['2026-10-04_sunday']!.noService, isFalse);
      expect(find.text('新增服事項目'), findsOneWidget);
      expect(find.byType(EmptySlot), findsWidgets, reason: 'back with nobody on it: open places, not 待定');
    });

    testWidgets('a day with nobody on it is marked at once; the 服事表 tab and its table say 沒有聚會', (tester) async {
      final b = seededChurch(as: pastor);
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-18');
      await tester.scrollUntilVisible(find.text('這天沒有聚會'), 300);
      await tapText(tester, '這天沒有聚會');
      expect(find.textContaining('位會收到通知'), findsNothing);
      expect(b.rosters['grace']!['2026-10-18_sunday']!.noService, isTrue);
      expect(find.text('沒有聚會'), findsOneWidget);
    });

    testWidgets('staff see 沒有聚會 on the day, with nothing to change', (tester) async {
      final b = seededChurch(as: staffMei);
      b.rosters['grace']!['2026-10-04_sunday'] = Roster(type: 'sunday', day: Day(2026, 10, 4), noService: true);
      await pumpApp(tester, b);
      expect(findDay('10月4日'), findsNothing, reason: 'no longer one of my services');
      await go(tester, '/rosters/sunday/2026-10-04');
      expect(find.text('沒有聚會'), findsOneWidget);
      expect(find.text('恢復聚會'), findsNothing);
    });

    testWidgets('原因: written in its sheet, trimmed, shown under 沒有聚會; 恢復聚會 clears it', (tester) async {
      final b = seededChurch(as: pastor);
      b.rosters['grace']!['2026-10-04_sunday'] = Roster(type: 'sunday', day: Day(2026, 10, 4), noService: true);
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-04');
      final reasonRow = find.widgetWithText(ListRow, '原因');
      expect(reasonRow, findsOneWidget);
      expect(
        tester.getTopLeft(reasonRow).dy,
        lessThan(tester.getTopLeft(find.widgetWithText(ListRow, '恢復聚會')).dy),
        reason: 'first in the group, then 恢復聚會',
      );
      await tester.tap(reasonRow);
      await settle(tester);
      expect(find.text('沒有聚會的原因'), findsOneWidget);
      final field = find.byType(TextField);
      expect(tester.widget<TextField>(field).maxLength, 30);
      expect(tester.widget<TextField>(field).decoration!.hintText, '過年暫停、聯合聚會…');
      await tester.enterText(field, '  過年暫停  ');
      await tapText(tester, '完成');
      expect(b.rosters['grace']!['2026-10-04_sunday']!.noServiceReason, '過年暫停');
      expect(find.text('過年暫停'), findsNWidgets(2), reason: 'under 沒有聚會, and as the row’s value');

      // Again, emptied: none.
      await tester.tap(reasonRow);
      await settle(tester);
      await tester.enterText(find.byType(TextField), ' ');
      await tapText(tester, '完成');
      expect(b.rosters['grace']!['2026-10-04_sunday']!.noServiceReason, '');
      expect(find.text('過年暫停'), findsNothing);

      await tester.tap(reasonRow);
      await settle(tester);
      await tester.enterText(find.byType(TextField), '聯合聚會');
      await tapText(tester, '完成');
      await tapText(tester, '恢復聚會');
      final back = b.rosters['grace']!['2026-10-04_sunday']!;
      expect((back.noService, back.noServiceReason), (false, ''), reason: '恢復聚會 clears why too');
    });

    testWidgets('staff see why, with nothing to change; the 服事表 card says it after 沒有聚會', (tester) async {
      final b = seededChurch(as: staffMei);
      b.rosters['grace']!['2026-10-04_sunday'] = Roster(
        type: 'sunday',
        day: Day(2026, 10, 4),
        noService: true,
        noServiceReason: '聯合聚會',
      );
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-04');
      expect(find.text('聯合聚會'), findsOneWidget);
      expect(find.widgetWithText(ListRow, '原因'), findsNothing);
      await go(tester, '/rosters');
      expect(find.text('沒有聚會・聯合聚會'), findsOneWidget);
      expect(find.text('沒有聚會'), findsNothing);
    });

    test('nobody who cannot mark 沒有聚會 writes why, nor more than 30 characters of it', () async {
      final b = seededChurch(as: staffMei);
      final off = Roster(type: 'sunday', day: Day(2026, 10, 4), noService: true);
      b.rosters['grace']!['2026-10-04_sunday'] = off;
      final staff = b.church('grace');
      final why = off.copyWith(noServiceReason: '過年暫停');
      await expectLater(
        staff.saveRosters(
          RosterChange(before: {off.id: off}, after: {off.id: why}),
          by: staffMei,
        ),
        throwsA(isA<CloudException>()),
      );
      b.auth.signInAs('pastor@example.com', uid: pastor.uid, name: pastor.name);
      final admin = b.church('grace');
      await expectLater(
        admin.saveRosters(
          RosterChange(
            before: {off.id: off},
            after: {off.id: off.copyWith(noServiceReason: '過' * 31)},
          ),
          by: pastor,
        ),
        throwsA(isA<CloudException>()),
      );
      await admin.saveRosters(
        RosterChange(before: {off.id: off}, after: {off.id: why}),
        by: pastor,
      );
      expect(b.rosters['grace']!['2026-10-04_sunday']!.noServiceReason, '過年暫停');
    });
  });

  group('arranging', () {
    testWidgets('picker lists who is on the day first, then the rest who serve the duty', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '招待');
      expect(find.text('建議'), findsOneWidget);
      final hao = tester.getTopLeft(findShown('陳志豪').last).dy;
      final mei = tester.getTopLeft(findShown('李美玉').last).dy;
      expect(mei < hao, isTrue, reason: 'on the day: first, though staff order puts 陳志豪 first');
      expect(find.text('John Chen'), findsNothing, reason: 'does not serve 招待');

      await tapText(tester, '陳志豪');
      await tapText(tester, '完成');
      expect(peopleOn(b, 11, '招待'), ['陳志豪', '李美玉']);
      expect(find.text('已更新招待'), findsOneWidget);
    });

    testWidgets('the picker saves with 完成 only: 取消 leaves the day as it was', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '招待');
      await tapText(tester, '陳志豪');
      await tapText(tester, '取消');
      expect(find.text('放棄變更？'), findsOneWidget);
      await tapText(tester, '放棄變更');
      expect(find.text('建議'), findsNothing, reason: 'the picker has closed');
      expect(peopleOn(b, 11, '招待'), ['李美玉']);
      expect(find.text('已更新招待'), findsNothing);
    });

    testWidgets('a changed picker asks before it closes any other way; an unchanged one just closes', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '招待');
      await tapText(tester, '陳志豪');

      Future<void> keepEditing() async {
        expect(find.text('放棄變更？'), findsOneWidget);
        await tapText(tester, '繼續編輯');
        expect(find.text('建議').hitTestable(), findsOneWidget, reason: 'still open, all the way up');
        expect(peopleOn(b, 11, '招待'), ['李美玉'], reason: 'nothing saved yet');
      }

      await tester.binding.handlePopRoute();
      await settle(tester);
      await keepEditing();
      await tester.tapAt(const Offset(20, 20));
      await settle(tester);
      await keepEditing();
      await tester.fling(find.text('招待').last, const Offset(0, 600), 3000);
      await settle(tester);
      await keepEditing();

      await tapText(tester, '完成');
      expect(peopleOn(b, 11, '招待'), ['陳志豪', '李美玉']);

      await tapText(tester, '招待');
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.text('放棄變更？'), findsNothing);
      expect(find.text('建議'), findsNothing, reason: 'closed at once');
    });

    testWidgets('a duty only ever one person has: picking someone puts them there instead, at once', (tester) async {
      final b = seededChurch();
      final telemetry = RecordingTelemetry();
      await pumpApp(tester, b, overrides: [telemetryProvider.overrideWithValue(telemetry)]);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '司會');
      await tapText(tester, '林同工');
      expect(find.text('建議'), findsNothing, reason: 'the picker has closed');
      expect(peopleOn(b, 11, '司會'), ['林同工']);
      expect(find.text('已更新司會'), findsOneWidget);
      await tapText(tester, '復原');
      expect(peopleOn(b, 11, '司會'), ['王牧師']);
      expect(telemetry.named('roster_edit'), [
        {'via': 'app'},
      ], reason: 'the undo is not another edit');
    });

    testWidgets('a duty only ever one person has takes a second with 選多位, under the title: a circle before each name', (
      tester,
    ) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '司會');
      expect(find.byIcon(Symbols.radio_button_unchecked_rounded), findsNothing, reason: 'one at a time: a check');
      expect(pickerOnSeveral(tester), isFalse);
      expect(find.text('完成'), findsNothing, reason: 'one at a time: a tap is done');
      await tapText(tester, '選多位');
      expect(pickerOnSeveral(tester), isTrue);
      expect(find.text('完成'), findsOneWidget);
      expect(find.byIcon(Symbols.radio_button_unchecked_rounded), findsWidgets);
      await tapText(tester, '林同工');
      expect(find.text('建議'), findsOneWidget, reason: 'still open for more');
      await tapText(tester, '完成');
      expect(peopleOn(b, 11, '司會'), unorderedEquals(['王牧師', '林同工']));
    });

    testWidgets('back to 選一位 after ticking several keeps only the first', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '司會');
      await tapText(tester, '選多位');
      await tapText(tester, '林同工');
      await tapText(tester, '選一位');
      expect(pickerOnSeveral(tester), isFalse);
      expect(find.byIcon(Symbols.radio_button_unchecked_rounded), findsNothing);
      await tapText(tester, '林同工');
      expect(peopleOn(b, 11, '司會'), ['林同工'], reason: 'one tap picks and closes');
    });

    testWidgets('the 選一位｜選多位 switch is as wide as the search field under it', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '司會');
      final picker = find.byType(PeoplePicker);
      final switchRect = tester.getRect(find.descendant(of: picker, matching: find.byType(SegmentedButton<bool>)));
      final searchRect = tester.getRect(find.descendant(of: picker, matching: find.byType(SearchField)));
      expect(switchRect.width, searchRect.width, reason: 'full width, edges in line with the list');
      expect(switchRect.left, searchRect.left);
    });

    testWidgets('390 wide, the 選一位｜選多位 switch and three-character names stay whole', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '司會');
      await tapText(tester, '選多位');
      final picker = find.byType(PeoplePicker);
      final switchRect = tester.getRect(find.descendant(of: picker, matching: find.byType(SegmentedButton<bool>)));
      expect(switchRect.left, greaterThanOrEqualTo(0));
      expect(switchRect.right, lessThanOrEqualTo(390));
      for (final label in ['選一位', '選多位']) {
        final text = find.descendant(of: picker, matching: find.text(label));
        expect(text, findsOneWidget);
        expect(tester.renderObject<RenderParagraph>(text).didExceedMaxLines, isFalse, reason: '$label whole');
        expect(tester.getRect(text).right, lessThanOrEqualTo(390));
      }
      for (final name in ['王牧師', '林同工']) {
        final text = find.descendant(of: picker, matching: find.text(name));
        expect(text, findsOneWidget);
        expect(
          tester
              .renderObject<RenderParagraph>(find.descendant(of: text, matching: find.byType(RichText)).first)
              .didExceedMaxLines,
          isFalse,
          reason: '$name whole',
        );
        expect(tester.getRect(text).right, lessThanOrEqualTo(390), reason: '$name inside the sheet');
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('two people on a duty in the past weeks keep it to pick several', (tester) async {
      final b = seededChurch();
      b.rosters['grace']![Roster.idFor('sunday', Day(2026, 9, 20))] = Roster(
        type: 'sunday',
        day: Day(2026, 9, 20),
        duties: const [
          Duty(role: '司會', people: ['林同工', '王牧師'], uids: {'林同工': 'editor', '王牧師': 'pastor'}),
        ],
      );
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '司會');
      await tapText(tester, '林同工');
      expect(find.text('建議'), findsOneWidget, reason: 'still open for more');
      await tapText(tester, '完成');
      expect(peopleOn(b, 11, '司會'), unorderedEquals(['王牧師', '林同工']));
    });

    testWidgets('two people on a duty on a day ahead keep it to pick several', (tester) async {
      final b = seededChurch();
      b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 18))] = Roster(
        type: 'sunday',
        day: Day(2026, 10, 18),
        duties: const [
          Duty(role: '司會', people: ['林同工', '王牧師'], uids: {'林同工': 'editor', '王牧師': 'pastor'}),
        ],
      );
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '司會');
      expect(pickerOnSeveral(tester), isTrue, reason: 'opens on 選多位');
      await tapText(tester, '林同工');
      expect(find.text('建議'), findsOneWidget, reason: 'still open for more');
    });

    testWidgets("多人服事 on a duty's page decides: on, ticks; off, one tap puts someone in place", (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/me/groups/duty?service=sunday&name=司會');
      await tapText(tester, '多人服事');
      expect(b.services['grace']!.byId('sunday')!.manyDuties, ['司會', '招待'], reason: '招待 had two, as it stood');
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '司會');
      expect(pickerOnSeveral(tester), isTrue, reason: 'opens on 選多位');
      await tapText(tester, '林同工');
      expect(find.text('建議'), findsOneWidget, reason: 'still open for more');
      await tapText(tester, '完成');
      expect(peopleOn(b, 11, '司會'), unorderedEquals(['王牧師', '林同工']));

      await go(tester, '/me/groups/duty?service=sunday&name=招待');
      await tapText(tester, '多人服事');
      expect(b.services['grace']!.byId('sunday')!.manyDuties, ['司會']);
      await go(tester, '/rosters/sunday/2026-10-18');
      await tapText(tester, '招待');
      expect(pickerOnSeveral(tester), isFalse, reason: 'had two before, and yet one at a time');
    });

    testWidgets('a helper found by searching can join as a second with 選多位', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '司會');
      await tapText(tester, '選多位');
      await tester.enterText(find.byType(TextField), 'John');
      await settle(tester);
      await tapText(tester, 'John Chen');
      await tapText(tester, '完成');
      expect(peopleOn(b, 11, '司會'), unorderedEquals(['王牧師', 'John Chen']));
    });

    testWidgets('search finds other members ignoring width and case; a helper is scheduled this once (#82)', (
      tester,
    ) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '司琴');
      await tester.enterText(find.byType(TextField), 'ｊｏｈｎ');
      await settle(tester);
      expect(find.text('其他同工'), findsOneWidget);
      await tapText(tester, 'John Chen');
      expect(find.byType(AlertDialog), findsNothing, reason: 'nothing to answer: picking is enough');

      expect(peopleOn(b, 11, '司琴'), ['John Chen']);
      expect(b.members['grace']!['john']!.serves('sunday', '司琴'), isFalse, reason: 'not one of 主日崇拜’s 同工');
    });

    testWidgets('search finds a Traditional-named member by the Simplified form (#192b)', (tester) async {
      final b = seededChurch(
        extra: [
          const Member(
            uid: 'chen',
            name: '陳綉鳳',
            zones: [Zone(serviceType: 'youth')],
          ),
        ],
      );
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '司琴');
      await tester.enterText(find.byType(TextField), '陈绣凤');
      await settle(tester);
      expect(find.text('陳綉鳳'), findsOneWidget);
      await tapText(tester, '陳綉鳳');

      expect(peopleOn(b, 11, '司琴'), ['陳綉鳳']);
    });

    testWidgets('其他同工 is shut under how many it holds; tapped, all 120 scroll by and one is picked (#194)', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final b = seededChurch(
        extra: [
          const Member(
            uid: 'en',
            name: '劉志恩',
            zones: [Zone(serviceType: 'sunday')],
          ),
          for (var i = 0; i < 119; i++) Member(uid: 'x$i', name: '何同${String.fromCharCode(0x4e00 + i)}'),
        ],
      );
      await pumpApp(tester, b);
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '司琴');

      // 建議, then the service's, then the rest, each name whole at 390.
      double top(String text) => tester.getTopLeft(findShown(text).last).dy;
      expect(top('建議'), lessThan(top('李美玉')));
      expect(top('李美玉'), lessThan(top('主日崇拜的同工')));
      expect(top('主日崇拜的同工'), lessThan(top('劉志恩')));
      // 王牧師 and John Chen are no 同工 of 主日崇拜.
      final others = findShown('其他同工（121）');
      expect(top('劉志恩'), lessThan(tester.getTopLeft(others).dy));
      for (final name in ['李美玉', '陳志豪', '林同工', '劉志恩']) {
        final text = tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.descendant(of: find.byType(PeoplePicker), matching: find.text(name)),
            matching: find.byType(RichText),
          ),
        );
        expect(text.didExceedMaxLines, isFalse, reason: name);
        expect(text.size.width, greaterThanOrEqualTo(text.getMaxIntrinsicWidth(double.infinity)), reason: name);
      }
      expect(findShownContaining('何同'), findsNothing);

      final shut = tester.getSemantics(others);
      expect(shut.flagsCollection.isExpanded, Tristate.isFalse);
      expect(shut.flagsCollection.isButton, isTrue);
      expect(shut.flagsCollection.isHeader, isTrue);
      expect(shut.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      expect(shut.rect.height, greaterThanOrEqualTo(48));

      await tester.tap(others);
      await settle(tester);
      expect(tester.getSemantics(others).flagsCollection.isExpanded, Tristate.isTrue);
      expect(findShownContaining('何同'), findsWidgets);
      expect(
        findShownContaining('何同').evaluate().length,
        lessThan(60),
        reason: 'only those near the screen are built',
      );
      await tester.scrollUntilVisible(
        find.text('John Chen'),
        400,
        scrollable: find.descendant(of: find.byType(ReorderableListView), matching: find.byType(Scrollable)).first,
      );
      await tapText(tester, 'John Chen');
      expect(peopleOn(b, 11, '司琴'), ['John Chen']);
      handle.dispose();
    });

    testWidgets('a search opens 其他同工, each found in their section (#194)', (tester) async {
      await pumpApp(
        tester,
        seededChurch(
          extra: const [
            johnOnSunday,
            Member(uid: 'joan', name: 'Joan Lin'),
          ],
        ),
      );
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '招待');
      await tester.enterText(find.byType(TextField), 'Jo');
      await settle(tester);
      double top(String text) => tester.getTopLeft(findShown(text)).dy;
      expect(top('主日崇拜的同工'), lessThan(top('John Chen')));
      expect(top('John Chen'), lessThan(top('其他同工')));
      expect(top('其他同工'), lessThan(top('Joan Lin')));
    });

    testWidgets('picking one of the service’s 同工 remembers them for the duty', (tester) async {
      final b = seededChurch(extra: const [johnOnSunday]);
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '司琴');
      await tester.enterText(find.byType(TextField), 'John');
      await settle(tester);
      await tapText(tester, 'John Chen');
      expect(b.members['grace']!['john']!.serves('sunday', '司琴'), isTrue);

      // Next time he is in the upper section without searching.
      await go(tester, '/rosters/sunday/2026-10-04');
      await tapText(tester, '司琴');
      expect(find.text('John Chen'), findsOneWidget);
      expect(find.text('其他同工'), findsNothing);
    });

    testWidgets('when nobody serves the duty yet, everyone is listed to pick from', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/youth/2026-10-10');
      await tapText(tester, '司會');
      expect(find.text('所有同工'), findsOneWidget);
      expect(find.text('其他同工'), findsNothing);
      await tapText(tester, 'John Chen');
      final youth = b.rosters['grace']![Roster.idFor('youth', Day(2026, 10, 10))]!;
      expect(youth.duties.firstWhere((d) => d.role == '司會').people, ['John Chen']);
      expect(b.members['grace']!['john']!.serves('youth', '司會'), isFalse);
    });

    testWidgets('a roster editor, who cannot change members, schedules someone without remembering them', (
      tester,
    ) async {
      final b = seededChurch(as: editor);
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '司琴');
      await tester.enterText(find.byType(TextField), 'John');
      await settle(tester);
      await tapText(tester, 'John Chen');
      expect(peopleOn(b, 11, '司琴'), ['John Chen']);
      expect(b.members['grace']!['john']!.serves('sunday', '司琴'), isFalse);
    });

    testWidgets('an admin swipes someone off a duty’s list; searching still finds them', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '招待');
      await swipeOff(tester, '李美玉');
      expect(find.text('建議'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '美玉');
      await settle(tester);
      expect(
        find.descendant(of: find.byType(PeoplePicker), matching: findShown('李美玉')),
        findsOneWidget,
        reason: 'off the list, still in the church',
      );
      await tapText(tester, '完成');
      expect(b.members['grace']!['mei']!.serves('sunday', '招待'), isFalse);
      expect(b.members['grace']!['mei']!.serves('sunday', '司琴'), isTrue);
      expect(peopleOn(b, 11, '招待'), ['李美玉'], reason: 'this Sunday is as it was');

      expect(find.text('已從招待名單移除李美玉'), findsOneWidget);
      await tapText(tester, '復原');
      expect(b.members['grace']!['mei']!.serves('sunday', '招待'), isTrue);
    });

    testWidgets('on a duty of one, swiping someone off the list shows 完成, to keep it', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '司琴');
      expect(find.text('完成'), findsNothing);
      await swipeOff(tester, '李美玉');
      expect(find.text('完成'), findsOneWidget);
      await tapText(tester, '完成');
      expect(b.members['grace']!['mei']!.serves('sunday', '司琴'), isFalse);
    });

    testWidgets('picked from 其他同工 and unpicked again: not put on the list', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '招待');
      await tester.enterText(find.byType(TextField), 'John');
      await settle(tester);
      await tapText(tester, 'John Chen');
      await tapText(tester, 'John Chen');
      await tapText(tester, '完成');
      expect(peopleOn(b, 11, '招待'), ['李美玉']);
      expect(b.members['grace']!['john']!.serves('sunday', '招待'), isFalse);
    });

    testWidgets('taken off and tapped again: back on the list, still scheduled', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '招待');
      await swipeOff(tester, '李美玉');
      await tester.enterText(find.byType(TextField), '美玉');
      await settle(tester);
      await tapText(tester, '李美玉');
      await tapText(tester, '完成');
      expect(peopleOn(b, 11, '招待'), ['李美玉']);
      expect(b.members['grace']!['mei']!.serves('sunday', '招待'), isTrue);
    });

    testWidgets('someone put on the list by being picked comes last in staff order', (tester) async {
      final b = seededChurch(extra: const [johnOnSunday]);
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      // 司琴 has no staff order yet: by name, John Chen would come first.
      await tapText(tester, '司琴');
      await tester.enterText(find.byType(TextField), 'John');
      await settle(tester);
      await tapText(tester, 'John Chen');
      await go(tester, '/rosters/sunday/2026-10-04');
      await tapText(tester, '司琴');
      final mei = tester.getTopLeft(findShown('李美玉').last).dy;
      final john = tester.getTopLeft(find.text('John Chen').last).dy;
      expect(mei < john, isTrue);
    });

    testWidgets("its 負責人 edits the duty's list while arranging too (#94)", (tester) async {
      await pumpApp(tester, seededChurch(as: editor));
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '招待');
      expect(find.byKey(const ValueKey('off/李美玉')), findsOneWidget, reason: 'swipes off the list');
      expect(find.byIcon(Symbols.drag_handle_rounded), findsWidgets);
    });

    testWidgets("行政 arranges every roster and edits the duties' lists too", (tester) async {
      await pumpApp(tester, seededChurch(as: office, extra: [office]));
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '招待');
      expect(find.byIcon(Symbols.drag_handle_rounded), findsWidgets, reason: 'reorders');
      expect(find.byKey(const ValueKey('off/李美玉')), findsOneWidget, reason: 'swipes off the list');
    });

    testWidgets('no search results is one sentence; a typed name can be used', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '司琴');
      await tester.enterText(find.byType(TextField), '外請講員');
      await settle(tester);
      expect(find.text('臨時排「外請講員」'), findsOneWidget);
      await tapText(tester, '臨時排「外請講員」');
      expect(peopleOn(b, 11, '司琴'), ['外請講員']);
      expect(savedDay(b, 11).duties[1].uids, isEmpty);
    });

    testWidgets('the search is at the top, over those who did the duty, without the keyboard', (tester) async {
      final many = [for (var i = 0; i < 30; i++) Member(uid: 'x$i', name: '同工$i')];
      await pumpApp(tester, seededChurch(extra: many));
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '司琴');
      expect(tester.widget<TextField>(find.byType(TextField)).autofocus, isFalse);
      expect(
        tester.getTopLeft(find.byType(TextField)).dy,
        lessThan(tester.getTopLeft(findShown('李美玉').last).dy),
      );
    });

    testWidgets('who is picked shows only by their tick: someone found stays, ticked, once the search is cleared', (
      tester,
    ) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '招待');
      await tester.enterText(find.byType(TextField), 'John');
      await settle(tester);
      await tapText(tester, 'John Chen');
      await tester.enterText(find.byType(TextField), '');
      await settle(tester);
      expect(find.byType(InputChip), findsNothing);
      expect(find.text('John Chen'), findsOneWidget);
      expect(tester.getSemantics(find.text('John Chen')).flagsCollection.isSelected, Tristate.isTrue);
      await tapText(tester, '完成');
      expect(peopleOn(b, 11, '招待'), unorderedEquals(['李美玉', 'John Chen']));
    });

    testWidgets('who is on the day comes first, ticked; unticked, they stay where they were', (tester) async {
      final many = [
        for (var i = 0; i < 20; i++)
          Member(
            uid: 'u$i',
            name: '同工$i',
            zones: const [
              Zone(serviceType: 'sunday', duties: ['招待']),
            ],
          ),
      ];
      final b = seededChurch(extra: many);
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '招待');
      await tester.scrollUntilVisible(find.text('同工19'), 300, scrollable: find.byType(Scrollable).last);
      await tapText(tester, '同工19');
      await tapText(tester, '完成');
      await tapText(tester, '招待');
      final first = tester.getTopLeft(find.text('同工19').last).dy;
      expect(first, lessThan(tester.getTopLeft(find.text('同工0').last).dy));
      expect(tester.getSemantics(find.text('同工19').last).flagsCollection.isSelected, Tristate.isTrue);
      await tapText(tester, '同工19');
      expect(tester.getTopLeft(find.text('同工19').last).dy, first);
    });

    testWidgets('on a duty of one, tapping whoever is ticked unticks them, and the picker stays', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-04');
      await tapText(tester, '司琴');
      await tapText(tester, '李美玉');
      expect(find.text('完成'), findsOneWidget);
      await tapText(tester, '完成');
      expect(peopleOn(b, 4, '司琴'), isEmpty);
    });

    testWidgets('先空著, at the end of the picker, takes the names off and keeps the duty; 復原 puts them back', (
      tester,
    ) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-04');
      await tapText(tester, '司琴');
      await pickerMenu(tester, '先空著');
      expect(find.byType(PeoplePicker), findsNothing, reason: 'done at once');
      expect(peopleOn(b, 4, '司琴'), isEmpty);
      expect(savedDay(b, 4).duties.map((d) => d.role), contains('司琴'));
      await tapText(tester, '復原');
      expect(peopleOn(b, 4, '司琴'), ['李美玉']);
    });

    testWidgets('和別週交換, 先空著 and 這一天沒有這項服事 are in ⋯, not under the names; searching leaves it the same', (
      tester,
    ) async {
      await pumpApp(tester, seededChurch());
      await go(tester, '/rosters/sunday/2026-10-04');
      await tapText(tester, '司琴');
      const actions = ['和別週交換', '先空著', '這一天沒有這項服事'];
      for (final a in actions) {
        expect(find.text(a), findsNothing, reason: a);
      }
      Future<void> expectMenu() async {
        await openPickerMenu(tester);
        final tops = [for (final a in actions) tester.getTopLeft(find.text(a)).dy];
        expect(tops, orderedEquals([...tops]..sort()));
        final divider = tester.getTopLeft(find.byType(PopupMenuDivider)).dy;
        expect(divider, inExclusiveRange(tops[1], tops[2]));
        expect(
          tester.widget<Text>(find.text(actions[2])).style?.color,
          AppColors.of(tester.element(find.byType(PeoplePicker))).destructive,
        );
        await tester.tapAt(const Offset(5, 5));
        await settle(tester);
      }

      await expectMenu();
      await tester.enterText(find.byType(TextField), '王');
      await settle(tester);
      await expectMenu();
    });

    testWidgets('picking several, ⋯ is left of 完成; three-character names and large text fit at 390 wide', (
      tester,
    ) async {
      await pumpApp(tester, seededChurch(), textScale: 2);
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      await go(tester, '/rosters/sunday/2026-10-04');
      await tapText(tester, '招待');
      final more = find.descendant(of: find.byType(PeoplePicker), matching: find.byIcon(Symbols.more_horiz_rounded));
      expect(tester.getCenter(more).dx, lessThan(tester.getCenter(find.text('完成')).dx));
      await openPickerMenu(tester);
      expect(find.text('這一天沒有這項服事').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a duty nobody is on has no 先空著', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-04');
      await tapText(tester, '司琴');
      await pickerMenu(tester, '先空著');
      await tapText(tester, '司琴');
      await openPickerMenu(tester);
      expect(find.text('這一天沒有這項服事'), findsOneWidget);
      expect(find.text('先空著'), findsNothing);
    });

    testWidgets('a large picker can search, select different distant names, and keep them when closed', (tester) async {
      final many = [
        for (var i = 0; i < 500; i++)
          Member(
            uid: 'large$i',
            name: '同工${i.toString().padLeft(4, '0')}',
            zones: const [
              Zone(serviceType: 'sunday', duties: ['招待']),
            ],
          ),
      ];
      final b = seededChurch(extra: many);
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '招待');
      for (final name in ['同工0499', '同工0000']) {
        await tester.enterText(find.byType(TextField), name);
        await settle(tester);
        await tapText(tester, name);
      }
      await tapText(tester, '完成');
      expect(peopleOn(b, 11, '招待'), containsAll(['同工0499', '同工0000', '李美玉']));
    });

    testWidgets('with the keyboard up, the end of a long list scrolls out from under it', (tester) async {
      final many = [
        for (var i = 0; i < 40; i++)
          Member(
            uid: 'k$i',
            name: '同工$i',
            zones: const [
              Zone(serviceType: 'sunday', duties: ['招待']),
            ],
          ),
      ];
      await pumpApp(tester, seededChurch(extra: many));
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '招待');
      // The phone's keyboard, over the bottom half, for the search box.
      final half = tester.view.physicalSize.height / 2;
      tester.view.viewInsets = FakeViewPadding(bottom: half);
      addTearDown(tester.view.resetViewInsets);
      await tester.pump();
      await tester.fling(
        find.descendant(of: find.byType(PeoplePicker), matching: find.byType(ReorderableListView)),
        const Offset(0, -20000),
        5000,
      );
      await settle(tester);
      expect(
        tester.getRect(find.descendant(of: find.byType(PeoplePicker), matching: find.byType(ListRow)).last).bottom,
        lessThan(half / tester.view.devicePixelRatio),
        reason: 'not under the keyboard',
      );
    });

    testWidgets('the names on a duty open its picker, as the rest of the row does', (tester) async {
      await pumpApp(tester, seededChurch());
      await go(tester, '/rosters/sunday/2026-10-04');
      await tester.tap(findShownContaining('陳志豪'));
      await settle(tester);
      expect(find.text('建議'), findsOneWidget);
    });

    testWidgets('the picker has no 邀請同工, even with nobody on the duty: invites are on the home page and in 設定', (
      tester,
    ) async {
      await pumpApp(tester, seededChurch());
      await go(tester, '/rosters/youth/2026-10-10');
      await tapText(tester, '司會');
      expect(find.text('所有同工'), findsOneWidget);
      expect(find.text('邀請同工'), findsNothing);
    });

    testWidgets('a failed save offers 再試一次, which saves what was picked', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '司琴');
      b.failNextWrite = Exception('offline');
      await tapText(tester, '李美玉');
      expect(findShown('沒有儲存成功，請檢查網路後再試一次'), findsOneWidget);
      expect(peopleOn(b, 11, '司琴'), isEmpty);
      await tapText(tester, '再試一次');
      expect(peopleOn(b, 11, '司琴'), ['李美玉']);
      expect(find.text('已更新司琴'), findsOneWidget);
    });

    testWidgets("on an iPhone the day's title stays centred beside 儲存中", (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        final b = seededChurch();
        await pumpApp(tester, b);
        await go(tester, '/rosters/sunday/2026-10-11');
        b.writeDelay = const Duration(seconds: 3);
        await tapText(tester, '司會');
        await tapText(tester, '林同工');
        await savingShows(tester);
        expect(find.text('儲存中…'), findsOneWidget);
        final title = find.descendant(of: find.byType(AppBar), matching: find.text('主日崇拜'));
        expect(tester.getCenter(title).dx, moreOrLessEquals(tester.getCenter(find.byType(AppBar)).dx, epsilon: 1));
        await tester.pump(const Duration(seconds: 3));
        await settle(tester);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('a pick shows on the day at once, saying 儲存中 until the backend has it', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      expect(findShown('林同工'), findsNothing);
      b.writeDelay = const Duration(seconds: 3);
      await tapText(tester, '司會');
      await tapText(tester, '林同工');
      expect(peopleOn(b, 11, '司會'), isNot(contains('林同工')), reason: 'not written yet');
      expect(findShown('林同工'), findsOneWidget);
      await savingShows(tester);
      expect(find.text('儲存中…'), findsOneWidget);
      expect(find.text('已更新司會'), findsNothing);

      await tester.pump(const Duration(seconds: 3));
      await settle(tester);
      expect(peopleOn(b, 11, '司會'), contains('林同工'));
      expect(findShown('林同工'), findsOneWidget);
      expect(find.text('儲存中…'), findsNothing);
      expect(find.text('已更新司會'), findsOneWidget);
    });

    testWidgets('a pick the backend refuses goes off the day again', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      b.writeDelay = const Duration(seconds: 3);
      b.failNextWrite = Exception('offline');
      await tapText(tester, '司會');
      await tapText(tester, '林同工');
      expect(findShown('林同工'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await settle(tester);
      expect(findShown('林同工'), findsNothing);
      expect(findShown('沒有儲存成功，請檢查網路後再試一次'), findsOneWidget);
    });

    testWidgets('a service nobody is arranged in yet offers to start, to those who can', (tester) async {
      MemoryBackend newChurch(Member as) {
        final b = MemoryBackend(clock: testClock);
        final cid = b.addChurch('恩典堂', id: 'grace');
        b.setServices(cid, const [sundayService]);
        b.addMember(cid, pastor);
        b.addMember(cid, staffMei);
        b.auth.signInAs('${as.uid}@example.com', uid: as.uid, name: as.name);
        b.users[as.uid] = UserProfile(uid: as.uid, name: as.name, email: '${as.uid}@example.com');
        b.notify();
        return b;
      }

      await pumpApp(tester, newChurch(staffMei));
      await tapText(tester, '服事表');
      expect(find.text('開始安排'), findsNothing);

      await pumpApp(tester, newChurch(pastor));
      await tapText(tester, '服事表');
      expect(find.text('還沒有安排任何人'), findsOneWidget);
      // A roster already on paper: the way to read it in is right here too.
      expect(find.text('匯入服事表'), findsOneWidget);
      await tapText(tester, '開始安排');
      expect(find.textContaining('10月4日'), findsOneWidget, reason: 'the first day, to arrange');
      expect(find.text('新增服事項目'), findsOneWidget);
    });

    testWidgets('removing a duty can be undone', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-04');
      // From the duty's picker: the day loses the duty, the service keeps it.
      await tapText(tester, '司琴');
      await pickerMenu(tester, '這一天沒有這項服事');
      expect(savedDay(b, 4).duties.map((d) => d.role), ['司會', '招待']);
      await tapText(tester, '復原');
      expect(savedDay(b, 4).duties.map((d) => d.role), ['司會', '司琴', '招待']);
    });

    testWidgets('editing a draft saves it; undo returns it to the template', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-18');
      await tapText(tester, '招待');
      await tapText(tester, '李美玉');
      await tapText(tester, '完成');
      expect(peopleOn(b, 18, '招待'), ['李美玉']);
      await tapText(tester, '復原');
      expect(b.rosters['grace']!.containsKey(Roster.idFor('sunday', Day(2026, 10, 18))), isFalse);
    });

    testWidgets('a deleted account keeps its name on the roster', (tester) async {
      final b = seededChurch(as: staffMei);
      await b.cloud.deleteAccount();
      expect(peopleOn(b, 4, '司琴'), ['李美玉']);
    });
  });

  group('undo and offline', () {
    testWidgets('undo restores only its duty, keeping another editor\'s change', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-04');
      await tapText(tester, '司琴');
      await tapText(tester, '李美玉');
      await settle(tester);
      await tapText(tester, '完成');
      expect(peopleOn(b, 4, '司琴'), isEmpty);
      // Someone else changes 司會 on the same day.
      b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 4))] = Roster(
        type: 'sunday',
        day: Day(2026, 10, 4),
        events: savedDay(b, 4).events,
        duties: [
          for (final d in savedDay(b, 4).duties)
            d.role == '司會' ? const Duty(role: '司會', people: ['王牧師'], uids: {'王牧師': 'pastor'}) : d,
        ],
      );
      b.notify();
      await settle(tester);
      await tapText(tester, '復原');
      expect(peopleOn(b, 4, '司琴'), ['李美玉']);
      expect(peopleOn(b, 4, '司會'), ['王牧師']);
    });

    testWidgets('offline, a change is refused and says so; nothing waits to sync later', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-04');
      final before = peopleOn(b, 4, '司琴');
      b.setOnline(false);
      await settle(tester);
      await tapText(tester, '司琴');
      await tapText(tester, '李美玉');
      await settle(tester);
      await tapText(tester, '完成');
      expect(find.text('離線中，連線後才能儲存'), findsOneWidget);
      b.setOnline(true);
      await settle(tester);
      expect(peopleOn(b, 4, '司琴'), before, reason: 'reconnecting sends nothing that was refused');
    });
  });

  group('swap', () {
    testWidgets('swaps two people in one write, and undo is one write', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-04');
      await tapText(tester, '招待');
      await pickerMenu(tester, '和別週交換');
      await tapText(tester, '陳志豪');
      expect(find.text('和誰交換招待？'), findsOneWidget, reason: 'one of the two on it');
      // 李美玉 already serves 招待 on 10/4, so 10/11 offers nobody to swap
      // with; draft weeks offer an empty slot.
      final sheet = find.byType(BottomSheet);
      expect(find.descendant(of: sheet, matching: findShown('李美玉')), findsNothing);
      await tester.tap(find.descendant(of: sheet, matching: find.text('待定')).first);
      await settle(tester);

      expect(peopleOn(b, 4, '招待'), ['李美玉']);
      expect(findShownContaining('已把「陳志豪」移到'), findsOneWidget);
      await tapText(tester, '復原');
      expect(peopleOn(b, 4, '招待'), ['陳志豪', '李美玉']);
    });

    testWidgets('a failed write leaves both days as they were', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '司會');
      await pickerMenu(tester, '和別週交換');
      b.failNextWrite = Exception('offline');
      await tapText(tester, '林同工');
      expect(peopleOn(b, 4, '司會'), ['林同工']);
      expect(peopleOn(b, 11, '司會'), ['王牧師']);
      expect(findShown('沒有儲存成功，請檢查網路後再試一次'), findsOneWidget);
    });

    testWidgets('nobody to swap with: no 和別週交換', (tester) async {
      // 司琴 is no longer one of its duties, so no other week has it; with
      // one saved day there is nobody to swap with.
      final b = seededChurch();
      b.setServices('grace', [
        sundayService.copyWith(duties: ['司會', '招待']),
        youthService,
      ]);
      b.rosters['grace']!.remove(Roster.idFor('sunday', Day(2026, 10, 11)));
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-04');
      await tapText(tester, '司琴');
      await openPickerMenu(tester);
      expect(find.text('先空著'), findsOneWidget);
      expect(find.text('和別週交換'), findsNothing);
    });
  });

  group('special events', () {
    testWidgets('tick a common event and add one for this day only, ticked, in a colour not used yet', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '特別活動');
      await tapText(tester, '聖餐');
      expect(find.byType(TextField), findsNothing, reason: 'only once 新增特別活動 is tapped');
      await tapText(tester, '新增特別活動');
      await tester.enterText(find.byType(TextField), '特會');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect(find.byType(TextField), findsNothing, reason: 'the row is back');
      await tapText(tester, '完成');
      expect(savedDay(b, 11).events, const [EventTag(name: '聖餐', color: 0), EventTag(name: '特會', color: 1)]);
      expect(b.services['grace']!.byId('sunday')!.events.map((e) => e.name), ['聖餐'], reason: 'not a common one');
      expect(find.text('已更新特別活動'), findsOneWidget);
    });

    testWidgets('a name typed but not entered is added with 完成', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '特別活動');
      await tapText(tester, '新增特別活動');
      await tester.enterText(find.byType(TextField), '浸禮');
      await tapText(tester, '完成');
      expect(savedDay(b, 11).events.map((e) => e.name), ['浸禮']);
    });

    testWidgets('a day with none has 特別活動 under its date; no menu up top', (tester) async {
      await pumpApp(tester, seededChurch());
      await go(tester, '/rosters/sunday/2026-10-11');
      expect(find.byIcon(Symbols.more_horiz_rounded), findsNothing);
      expect(
        tester.getTopLeft(find.text('新增服事項目')).dy > tester.getTopLeft(find.text('司會').first).dy,
        isTrue,
        reason: "新增服事項目 is the list's last row",
      );
      await tapText(tester, '特別活動');
      expect(find.text('新增特別活動'), findsOneWidget, reason: 'the sheet');
    });

    testWidgets('closing the sheet without a change saves nothing', (tester) async {
      await pumpApp(tester, seededChurch());
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '特別活動');
      await tapText(tester, '完成');
      expect(find.text('復原'), findsNothing);
    });

    testWidgets('ticking an event off and on again is no change', (tester) async {
      final b = seededChurch();
      final day = savedDay(b, 4);
      const events = [EventTag(name: '聖餐', color: 0), EventTag(name: '浸禮', color: 4)];
      b.rosters['grace']![day.id] = day.copyWith(events: events);
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-04');
      expect(find.text('特別活動'), findsNothing, reason: 'the tags open it');
      await tapText(tester, '浸禮');
      await tapText(tester, '聖餐');
      await tapText(tester, '聖餐');
      await tapText(tester, '完成');
      expect(find.text('復原'), findsNothing);
      expect(savedDay(b, 4).events, events);
    });

    testWidgets('tapping the day\'s tags opens 特別活動', (tester) async {
      final b = seededChurch();
      final day = savedDay(b, 4);
      b.rosters['grace']![day.id] = day.copyWith(events: const [EventTag(name: '聖餐', color: 0)]);
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-04');
      await tapText(tester, '聖餐');
      await tapText(tester, '聖餐');
      await tapText(tester, '完成');
      expect(savedDay(b, 4).events, isEmpty);
    });

    testWidgets('「＋ 主題」 beside 「＋ 特別活動」: typed in its sheet, a 每週主題 for this day only, first', (
      tester,
    ) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      final add = find.text('主題');
      expect(add, findsOneWidget);
      expect(tester.getRect(add).top, tester.getRect(find.text('特別活動')).top, reason: 'on one line');
      expect(tester.getRect(add).right, lessThan(tester.getRect(find.text('特別活動')).left));
      await tapText(tester, '主題');
      expect(find.text('10月11日的主題'), findsOneWidget, reason: 'its own sheet');
      expect(find.text('刪除主題'), findsNothing, reason: 'none to delete yet');
      await tester.enterText(find.byType(TextField), ' 新年感恩：數算主恩 ');
      await tapText(tester, '完成');
      expect(savedDay(b, 11).events, const [EventTag(name: '新年感恩：數算主恩', color: null)]);
      expect(b.services['grace']!.byId('sunday')!.events.map((e) => e.name), ['聖餐'], reason: 'not a common one');
      expect(find.text('已更新主題'), findsOneWidget);
      expect(find.text('主題'), findsNothing, reason: 'the theme shows instead');
      expect(find.text('新年感恩：數算主恩'), findsOneWidget);
    });

    testWidgets(
      'the 每週主題 is the first line under the date, plain, outside the tags; tapped, its sheet with its words',
      (
        tester,
      ) async {
        final b = seededChurch();
        final day = savedDay(b, 4);
        b.rosters['grace']![day.id] = day.copyWith(
          events: const [
            EventTag(name: '聖餐', color: 0),
            EventTag(name: '恩典夠用', color: null),
          ],
        );
        await pumpApp(tester, b);
        await go(tester, '/rosters/sunday/2026-10-04');
        final theme = find.text('恩典夠用');
        final style = tester.widget<Text>(theme).style!;
        expect(style.fontSize, 17);
        expect(style.fontWeight, FontWeight.w400);
        final tag = tester.getRect(find.text('聖餐'));
        expect(
          tester.getRect(theme).center.dy,
          closeTo(tag.center.dy, 1),
          reason: 'the tags on its line, not one more',
        );
        expect(tester.getRect(theme).right, lessThan(tag.left));
        expect(tester.getRect(theme).top, greaterThan(tester.getRect(find.textContaining('10月4日').first).bottom - 1));
        expect(
          find.ancestor(of: theme, matching: find.byType(Tag)),
          findsNothing,
          reason: 'no chip',
        );
        expect(find.text('主題'), findsNothing, reason: 'no 「＋ 主題」 while it has one');
        await tapText(tester, '恩典夠用');
        expect(find.text('10月4日的主題'), findsOneWidget);
        expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, '恩典夠用');
        await tester.enterText(find.byType(TextField), '恩典夠用：哥林多後書 12 章');
        await tapText(tester, '完成');
        expect(savedDay(b, 4).events, const [
          EventTag(name: '恩典夠用：哥林多後書 12 章', color: null),
          EventTag(name: '聖餐', color: 0),
        ]);
      },
    );

    testWidgets('刪除主題 takes it off, the tags kept; 復原 puts it back', (tester) async {
      final b = seededChurch();
      final day = savedDay(b, 4);
      const events = [EventTag(name: '恩典夠用', color: null), EventTag(name: '聖餐', color: 0)];
      b.rosters['grace']![day.id] = day.copyWith(events: events);
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-04');
      await tapText(tester, '恩典夠用');
      await tapText(tester, '刪除主題');
      expect(savedDay(b, 4).events, const [EventTag(name: '聖餐', color: 0)]);
      expect(find.text('已刪除主題'), findsOneWidget);
      expect(find.text('主題'), findsOneWidget, reason: '「＋ 主題」 is back');
      await tapText(tester, '復原');
      expect(savedDay(b, 4).events, events);
    });

    testWidgets('emptied and 完成, the theme is deleted too', (tester) async {
      final b = seededChurch();
      final day = savedDay(b, 4);
      b.rosters['grace']![day.id] = day.copyWith(events: const [EventTag(name: '恩典夠用', color: null)]);
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-04');
      await tapText(tester, '恩典夠用');
      await tester.enterText(find.byType(TextField), '  ');
      await tapText(tester, '完成');
      expect(savedDay(b, 4).events, isEmpty);
      expect(find.text('已刪除主題'), findsOneWidget);
    });

    testWidgets('the theme sheet closed with nothing changed saves nothing', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tapText(tester, '主題');
      await tapText(tester, '完成');
      expect(find.text('復原'), findsNothing);
    });

    testWidgets('特別活動 has no 主題 in its colours, lists no theme, and keeps the day’s theme', (tester) async {
      final b = seededChurch();
      final day = savedDay(b, 4);
      b.rosters['grace']![day.id] = day.copyWith(
        events: const [
          EventTag(name: '恩典夠用', color: null),
          EventTag(name: '聖餐', color: 0),
        ],
      );
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-04');
      await tapText(tester, '聖餐');
      expect(find.text('恩典夠用'), findsOneWidget, reason: 'on the page only, not a row of the sheet');
      await tapText(tester, '新增特別活動');
      expect(find.text('主題'), findsNothing, reason: 'colours only');
      await tester.enterText(find.byType(TextField), '特會');
      await tapText(tester, '聖餐');
      await tapText(tester, '完成');
      expect(savedDay(b, 4).events, const [EventTag(name: '恩典夠用', color: null), EventTag(name: '特會', color: 1)]);
    });

    testWidgets('a 服事項目負責人 has no 「＋ 主題」, and the theme only shows', (tester) async {
      final b = seededChurch(
        extra: [
          staffMei.withIdentities(const [DutyLead('sunday', '司琴')]),
        ],
        as: staffMei,
      );
      final day = savedDay(b, 4);
      b.rosters['grace']![day.id] = day.copyWith(events: const [EventTag(name: '恩典夠用', color: null)]);
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      expect(find.text('主題'), findsNothing);
      await go(tester, '/rosters/sunday/2026-10-04');
      await tapText(tester, '恩典夠用');
      expect(find.text('10月4日的主題'), findsNothing);
    });

    testWidgets('a day with only a 每週主題 has 「＋ 特別活動」 beside it', (tester) async {
      final b = seededChurch();
      final day = savedDay(b, 4);
      b.rosters['grace']![day.id] = day.copyWith(events: const [EventTag(name: '恩典夠用', color: null)]);
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-04');
      final theme = tester.getRect(find.text('恩典夠用'));
      final add = tester.getRect(find.text('特別活動'));
      expect(theme.center.dy, closeTo(add.center.dy, 1));
      expect(theme.right, lessThan(add.left));
      await tapText(tester, '特別活動');
      expect(find.text('新增特別活動'), findsOneWidget);
    });

    testWidgets('390 wide, a long 每週主題 ends in 「…」 and the tags stay whole on its line', (tester) async {
      final b = seededChurch();
      final day = savedDay(b, 4);
      const long = '新年感恩：數算主恩，一路走來都是恩典';
      b.rosters['grace']![day.id] = day.copyWith(
        events: const [
          EventTag(name: long, color: null),
          EventTag(name: '聖餐', color: 0),
          EventTag(name: '浸禮', color: 4),
        ],
      );
      await pumpApp(tester, b);
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      await go(tester, '/rosters/sunday/2026-10-04');
      final theme = find.text(long);
      expect(tester.widget<Text>(theme).maxLines, 1);
      expect(tester.widget<Text>(theme).overflow, TextOverflow.ellipsis);
      final line = tester.getRect(theme);
      for (final name in ['聖餐', '浸禮']) {
        final tag = tester.getRect(find.text(name));
        expect(tag.center.dy, closeTo(line.center.dy, 1), reason: '$name on the theme’s line');
        expect(tag.right, lessThanOrEqualTo(390 - Space.s), reason: '$name whole');
        expect(tag.left, greaterThan(line.right));
      }
      expect(tester.takeException(), isNull);
      await tapText(tester, '浸禮');
      expect(find.text('新增特別活動'), findsOneWidget, reason: 'the tags still open 特別活動');
    });

    testWidgets('who only sees the day, and the 服事表 card, have the 每週主題 first under the date', (tester) async {
      final b = seededChurch(as: staffHao);
      final day = savedDay(b, 4);
      b.rosters['grace']![day.id] = day.copyWith(
        events: const [
          EventTag(name: '聖餐', color: 0),
          EventTag(name: '恩典夠用', color: null),
        ],
      );
      await pumpApp(tester, b);
      await go(tester, '/rosters');
      var theme = find.text('恩典夠用');
      expect(tester.widget<Text>(theme).style!.fontSize, 15);
      expect(tester.widget<Text>(theme).maxLines, 1);
      expect(tester.getRect(theme).bottom, lessThanOrEqualTo(tester.getRect(find.text('聖餐')).top));
      expect(find.ancestor(of: theme, matching: find.byType(Tag)), findsNothing);

      await go(tester, '/rosters/sunday/2026-10-04');
      theme = find.text('恩典夠用');
      expect(tester.widget<Text>(theme).style!.fontSize, 17);
      expect(tester.getRect(theme).bottom, lessThanOrEqualTo(tester.getRect(find.text('聖餐')).top));
    });

    testWidgets('staff only see the tags', (tester) async {
      final b = seededChurch(as: staffHao);
      final day = savedDay(b, 4);
      b.rosters['grace']![day.id] = day.copyWith(events: const [EventTag(name: '聖餐', color: 0)]);
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-04');
      await tapText(tester, '聖餐');
      expect(find.text('完成'), findsNothing);
    });
  });
}
