import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/event_roster.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/features/calendar/month_grid.dart';

import '../support/calendar.dart';
import '../support/harness.dart';
import '../support/seed.dart';

// #84: 敬拜團's events are 敬拜團's; 陳志豪 leads it.
const worship = Ministry(id: 'worship', name: '敬拜團');

MemoryBackend church({Member as = staffHao}) {
  final b = seededChurch(
    as: as,
    extra: [
      staffHao.withIdentities(const [MinistryLead('worship')]),
    ],
  );
  b.ministries['grace'] = const MinistrySettings(ministries: [worship], ids: ['worship']);
  b.connectCalendar('grace', calendarName: '教會行事曆');
  b.calendarEvents['grace'] = [
    CalendarEvent(id: 'meeting', title: '同工會', start: DateTime(2026, 10, 10, 19), end: DateTime(2026, 10, 10, 21)),
    CalendarEvent(
      id: 'practice',
      title: '敬拜團練習',
      start: DateTime(2026, 10, 17, 19),
      end: DateTime(2026, 10, 17, 21),
      group: 'ministry:worship',
    ),
    CalendarEvent(
      id: 'youth',
      title: '青年團契',
      start: DateTime(2026, 10, 24, 19),
      end: DateTime(2026, 10, 24, 21),
      group: 'service:youth',
    ),
  ];
  return b;
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await settle(tester);
}

Future<void> go(WidgetTester tester, String path) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
  await settle(tester);
}

void main() {
  testWidgets("跟我有關的 at first: the church's events and my groups'; 全部 shows the rest", (tester) async {
    await pumpApp(tester, church());
    await go(tester, '/calendar');
    expect(await calendarFilterShown(tester), '跟我有關的');
    expect(find.text('同工會'), findsWidgets);
    expect(find.text('敬拜團練習'), findsWidgets);
    expect(find.text('青年團契'), findsNothing, reason: "青年崇拜's, and he is not in it");

    await pickInCalendarMenu(tester, '全部');
    await settle(tester);
    expect(find.text('青年團契'), findsWidgets);
    await openCalendarMenu(tester);
    expect(find.text('全教會'), findsNothing, reason: "跟我有關的 has the church's, and 全部 sounds the same");
  });

  testWidgets('a month with nothing under the filter says so and offers 顯示全部活動', (tester) async {
    final b = church();
    b.calendarEvents['grace']!.removeWhere((e) => e.group != 'service:youth');
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    expect(find.text('這個月沒有「跟我有關的」的活動'), findsOneWidget);
    expect(find.text('這個月沒有活動'), findsNothing);
    expect(find.text('青年團契'), findsNothing);
    expect(find.text('清除篩選'), findsNothing);

    await tapText(tester, '顯示全部活動');
    expect(find.text('青年團契'), findsWidgets);
    expect(find.text('顯示全部活動'), findsNothing);
    expect(await calendarFilterShown(tester), '全部');
  });

  testWidgets('a picked 事工 with nothing this month is named in the message', (tester) async {
    final b = church();
    b.calendarEvents['grace']!.removeWhere((e) => e.group == 'ministry:worship');
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await pickInCalendarMenu(tester, '敬拜團');
    await settle(tester);
    expect(find.text('這個月沒有「敬拜團」的活動'), findsOneWidget);
  });

  testWidgets('a month with no events at all keeps the plain message, with no button', (tester) async {
    final b = church();
    b.calendarEvents['grace']!.clear();
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    expect(find.text('這個月沒有活動'), findsOneWidget);
    expect(find.text('顯示全部活動'), findsNothing);
  });

  testWidgets('an admin sees everything at first', (tester) async {
    await pumpApp(tester, church(as: pastor));
    await go(tester, '/calendar');
    expect(await calendarFilterShown(tester), '全部');
    expect(find.text('青年團契'), findsWidgets);
  });

  testWidgets("a 負責人 makes and edits its group's events, and only reads the church's", (tester) async {
    final b = church();
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await tapText(tester, '同工會');
    expect(find.text('編輯活動'), findsNothing, reason: "the church's: read only");
    await tester.tapAt(const Offset(10, 10));
    await settle(tester);

    await tester.tap(find.byTooltip('新增活動'));
    await settle(tester);
    expect(find.text('新增到哪個群組？'), findsNothing, reason: 'only 敬拜團 to give it to: not asked');
    expect(find.text('敬拜團'), findsOneWidget, reason: '屬於 says whose');
    await tester.enterText(find.widgetWithText(TextField, '活動名稱'), '敬拜團禱告會');
    await tester.pump();
    await tapText(tester, '儲存');
    final made = b.calendarEvents['grace']!.firstWhere((e) => e.title == '敬拜團禱告會');
    expect(made.group, 'ministry:worship');

    await tapText(tester, '敬拜團練習');
    expect(find.text('編輯活動'), findsOneWidget);
    expect(find.text('屬於'), findsOneWidget, reason: 'whose it is, said with only one to give it to');
    expect(find.text('敬拜團'), findsOneWidget);
    await tapText(tester, '屬於');
    expect(find.text('敬拜團'), findsOneWidget, reason: 'nothing to pick: the row opens nothing');
  });

  testWidgets('a 負責人 of two groups is asked whose a new event is before its form, and may change it there', (
    tester,
  ) async {
    final b = church();
    b.smallGroups['grace'] = {'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday')};
    b.members['grace']!['hao'] = staffHao.withIdentities(const [MinistryLead('worship'), SmallGroupLead('joy')]);
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await tester.tap(find.byTooltip('新增活動'));
    await settle(tester);
    expect(find.text('新增到哪個群組？'), findsOneWidget);
    expect(find.text('活動名稱'), findsNothing, reason: 'the form opens once one is picked');
    expect(find.text('全教會'), findsNothing, reason: "the church's is not his to make");

    // Closed without one: no form.
    await tester.tapAt(const Offset(10, 10));
    await settle(tester);
    expect(find.text('新增到哪個群組？'), findsNothing);
    expect(find.text('活動名稱'), findsNothing);

    await tester.tap(find.byTooltip('新增活動'));
    await settle(tester);
    await tapText(tester, '喜樂小組');
    expect(find.text('新增活動'), findsOneWidget, reason: 'the form');
    expect(find.text('喜樂小組'), findsOneWidget, reason: '屬於, where it always is');

    await tapText(tester, '屬於');
    expect(find.text('敬拜團'), findsOneWidget, reason: 'the choices open in place');
    await tapText(tester, '敬拜團');
    await tester.enterText(find.widgetWithText(TextField, '活動名稱'), '敬拜團禱告會');
    await tester.pump();
    await tapText(tester, '儲存');
    expect(b.calendarEvents['grace']!.firstWhere((e) => e.title == '敬拜團禱告會').group, 'ministry:worship');
  });

  testWidgets('a 負責人 of two groups is asked only until the first event: then 屬於 starts on the last one', (
    tester,
  ) async {
    final b = church();
    b.smallGroups['grace'] = {'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday')};
    b.members['grace']!['hao'] = staffHao.withIdentities(const [MinistryLead('worship'), SmallGroupLead('joy')]);
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await openNewEvent(tester, group: '喜樂小組');
    await tester.enterText(find.widgetWithText(TextField, '活動名稱'), '小組聚餐');
    await tester.pump();
    await tapText(tester, '儲存');
    expect(b.calendarEvents['grace']!.firstWhere((e) => e.title == '小組聚餐').group, 'small:joy');

    await tester.tap(find.byTooltip('新增活動'));
    await settle(tester);
    expect(find.text('新增到哪個群組？'), findsNothing, reason: 'chosen before: the form at once');
    expect(find.text('活動名稱'), findsOneWidget);
    expect(find.text('喜樂小組'), findsOneWidget, reason: '屬於, the last one');
    await tapText(tester, '屬於');
    await tapText(tester, '敬拜團');
    await tester.enterText(find.widgetWithText(TextField, '活動名稱'), '敬拜團禱告會');
    await tester.pump();
    await tapText(tester, '儲存');
    expect(b.calendarEvents['grace']!.firstWhere((e) => e.title == '敬拜團禱告會').group, 'ministry:worship');

    await tester.tap(find.byTooltip('新增活動'));
    await settle(tester);
    expect(find.text('新增到哪個群組？'), findsNothing);
    expect(find.text('敬拜團'), findsWidgets, reason: 'the last one changed to is the next default');
  });

  testWidgets("an admin is not asked: the church's, changed in 屬於", (tester) async {
    final b = church(as: pastor);
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await tester.tap(find.byTooltip('新增活動'));
    await settle(tester);
    expect(find.text('新增到哪個群組？'), findsNothing);
    expect(find.text('活動名稱'), findsOneWidget, reason: 'the form at once');
    expect(find.text('全教會'), findsOneWidget, reason: '屬於');
    await tapText(tester, '屬於');
    await tapText(tester, '敬拜團');
    await tester.enterText(find.widgetWithText(TextField, '活動名稱'), '敬拜團禱告會');
    await tester.pump();
    await tapText(tester, '儲存');
    expect(b.calendarEvents['grace']!.firstWhere((e) => e.title == '敬拜團禱告會').group, 'ministry:worship');
  });

  testWidgets("from a 事工's page, its new event is that 事工's without asking", (tester) async {
    final b = church();
    b.smallGroups['grace'] = {'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday')};
    b.members['grace']!['hao'] = staffHao.withIdentities(const [MinistryLead('worship'), SmallGroupLead('joy')]);
    await pumpApp(tester, b);
    await go(tester, '/me/groups/ministry/worship');
    await tester.ensureVisible(find.text('新增活動').last);
    await tester.pump();
    await tapText(tester, '新增活動');
    expect(find.text('新增到哪個群組？'), findsNothing);
    expect(find.text('活動名稱'), findsOneWidget);
    expect(find.text('敬拜團'), findsWidgets, reason: '屬於');
  });

  testWidgets("a duty's 負責人, whom the backend lets make no event, is offered none", (tester) async {
    final b = church(as: staffMei);
    b.members['grace']!['mei'] = staffMei.withIdentities(const [DutyLead('sunday', '司琴')]);
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    expect(find.byTooltip('新增活動'), findsNothing);
    await tester.tap(find.descendant(of: find.byType(MonthGrid), matching: find.text('10')));
    await settle(tester);
    expect(find.text('新增活動'), findsNothing, reason: "not on a day's list either");
  });

  testWidgets('the 負責人 of a 事工 since deleted, with no group to give one to, is offered no new event', (tester) async {
    final b = church();
    b.ministries['grace'] = const MinistrySettings(ministries: [], ids: ['worship']);
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    expect(find.byTooltip('新增活動'), findsNothing);
  });

  testWidgets('picking 屬於 puts the keyboard away, and it stays away', (tester) async {
    await pumpApp(tester, church(as: pastor));
    await go(tester, '/calendar');
    await openNewEvent(tester);
    expect(tester.testTextInput.isVisible, isTrue, reason: 'the name is typed first');
    await tapText(tester, '屬於');
    expect(tester.testTextInput.isVisible, isFalse, reason: 'not over the list');
    await tapText(tester, '敬拜團');
    expect(tester.testTextInput.isVisible, isFalse, reason: 'not back over the sheet');
  });

  testWidgets("its 負責人 arranges all of the group's event roster", (tester) async {
    final b = church();
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await tapText(tester, '敬拜團練習');
    await tester.ensureVisible(find.text('安排服事').last);
    await tester.pump();
    await tapText(tester, '安排服事');
    await tapText(tester, '新增項目');
    expect(find.byType(TextField), findsOneWidget, reason: 'any duty, typed in too');
  });

  testWidgets('跟我有關的 has the events I served at, a month gone by too', (tester) async {
    final b = church();
    final retreat = CalendarEvent(
      id: 'retreat',
      title: '青年退修會',
      start: DateTime(2026, 9, 19, 9),
      end: DateTime(2026, 9, 19, 17),
      group: 'service:youth',
    );
    b.calendarEvents['grace']!.add(retreat);
    b.rosters['grace']![Roster.idForEvent('retreat')] = eventRoster(
      retreat,
      duties: const [
        Duty(role: '司琴', people: ['陳志豪'], uids: {'陳志豪': 'hao'}),
      ],
    ).copyWith(saved: true);
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await swipeMonth(tester, -1);
    await settle(tester);
    expect(find.text('青年退修會'), findsWidgets, reason: "青年崇拜's, but he played 司琴");
  });

  testWidgets("篩選 offers the services and 事工, not each 小組; a 小組's events are under 全部 and its people's", (
    tester,
  ) async {
    final b = church();
    b.smallGroups['grace'] = {
      'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday'),
      'peace': const SmallGroupDetails(id: 'peace', name: '平安小組', service: 'sunday'),
    };
    b.members['grace']!['hao'] = b.members['grace']!['hao']!.copyWith(smallGroups: const {'joy'});
    for (final (id, title, group) in [('joy-bbq', '喜樂小組烤肉', 'small:joy'), ('peace-bbq', '平安小組烤肉', 'small:peace')]) {
      b.calendarEvents['grace']!.add(
        CalendarEvent(
          id: id,
          title: title,
          start: DateTime(2026, 10, 25, 17),
          end: DateTime(2026, 10, 25, 20),
          group: group,
        ),
      );
    }
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    expect(find.text('喜樂小組烤肉'), findsWidgets, reason: 'his 小組');
    expect(find.text('平安小組烤肉'), findsNothing);
    await openCalendarMenu(tester);
    expect(find.text('敬拜團'), findsWidgets);
    expect(find.text('青年崇拜'), findsWidgets);
    expect(find.text('喜樂小組'), findsNothing, reason: 'a church may have twenty');

    await tester.tap(find.ancestor(of: find.text('全部').last, matching: find.byType(CheckedPopupMenuItem<Object>)));
    await settle(tester);
    expect(find.text('平安小組烤肉'), findsWidgets);
  });

  testWidgets('跟我有關的 has the events of the 小組 I lead, though I am not one of its 同工', (tester) async {
    final b = church();
    b.smallGroups['grace'] = {'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday')};
    b.members['grace']!['hao'] = staffHao.withIdentities(const [MinistryLead('worship'), SmallGroupLead('joy')]);
    b.calendarEvents['grace']!.add(
      CalendarEvent(
        id: 'joy-bbq',
        title: '喜樂小組烤肉',
        start: DateTime(2026, 10, 25, 17),
        end: DateTime(2026, 10, 25, 20),
        group: 'small:joy',
      ),
    );
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    expect(await calendarFilterShown(tester), '跟我有關的');
    expect(find.text('喜樂小組烤肉'), findsWidgets);
  });

  for (final (name, saved) in [('a 小組', 'small:joy'), ('全教會', 'church')]) {
    testWidgets('$name picked on this device before opens on 跟我有關的', (tester) async {
      final b = church();
      b.smallGroups['grace'] = {'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday')};
      await pumpApp(tester, b, savedPrefs: {'calendar_filter/grace': saved});
      await go(tester, '/calendar');
      expect(await calendarFilterShown(tester), '跟我有關的');
      expect(find.text('敬拜團練習'), findsWidgets);
    });
  }

  testWidgets('a group picked, then deleted, leaves 跟我有關的', (tester) async {
    final b = church();
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await pickInCalendarMenu(tester, '敬拜團');
    await settle(tester);
    expect(find.text('同工會'), findsNothing);
    b.ministries['grace'] = const MinistrySettings(ministries: [], ids: ['worship']);
    b.notify();
    await settle(tester);
    expect(await calendarFilterShown(tester), '跟我有關的');
    expect(find.text('同工會'), findsWidgets);
  });
}
