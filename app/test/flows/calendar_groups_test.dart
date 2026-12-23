import 'dart:ui' show BoxHeightStyle;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/core/design/components.dart';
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
    expect(find.text('這個月沒有跟我有關的活動'), findsOneWidget);
    expect(find.text('這個月沒有活動'), findsNothing);
    expect(find.text('青年團契'), findsNothing);
    expect(find.text('清除篩選'), findsNothing);

    // With this month's 國定假日 (10/9, 10/10…) listed, still in view.
    expect(find.text('國慶日'), findsWidgets);
    expect(find.text('顯示全部活動').hitTestable(), findsOneWidget);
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
    await pickOnlyInCalendarMenu(tester, '敬拜團');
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

  /// The dots of the editor's 屬於 row.
  Finder groupDots() => find.descendant(
    of: find.ancestor(of: find.text('屬於'), matching: find.byType(ListRow)),
    matching: find.byType(ColorSwatchDot),
  );

  testWidgets("屬於 has the group's color dot, as on the calendar; the church's none", (tester) async {
    final b = church(as: pastor);
    b.ministries['grace'] = const MinistrySettings(
      ministries: [Ministry(id: 'worship', name: '敬拜團', color: 3)],
      ids: ['worship'],
    );
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await openNewEvent(tester);
    expect(find.text('屬於'), findsOneWidget);
    expect(groupDots(), findsNothing, reason: '全教會');

    await tapText(tester, '屬於');
    await tapText(tester, '敬拜團');
    await tapText(tester, '完成');
    expect(tester.widget<ColorSwatchDot>(groupDots()).index, 3);
    final name = find.descendant(of: find.byType(ListRow), matching: find.text('敬拜團')).last;
    expect(tester.getRect(groupDots()).right, lessThan(tester.getRect(name).left));
    expect(tester.getRect(groupDots()).center.dy, moreOrLessEquals(tester.getRect(name).center.dy, epsilon: 1));
  });

  testWidgets("屬於's dot: a 小組's is its 聚會's, in dark mode too, and stays with a long name", (tester) async {
    const long = '青年崇拜暨社區關懷聯合服事籌備小組與各區代表同工聯合禱告小組';
    final b = church(as: pastor);
    b.services['grace'] = ServiceSettings(
      services: [sundayService.copyWith(color: 1), youthService.copyWith(color: 3)],
      ids: const ['sunday', 'youth'],
    );
    b.smallGroups['grace'] = {'g': const SmallGroupDetails(id: 'g', name: long, service: 'youth')};
    b.calendarEvents['grace'] = [
      CalendarEvent(
        id: 'cell',
        title: '小組聚會',
        start: DateTime(2026, 10, 10, 19),
        end: DateTime(2026, 10, 10, 21),
        group: 'small:g',
      ),
    ];
    await pumpApp(tester, b, brightness: Brightness.dark, textScale: 1.3);
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    await settle(tester);
    await go(tester, '/calendar');
    await tester.ensureVisible(find.text('小組聚會').last);
    await settle(tester);
    await tapText(tester, '小組聚會');
    await tester.ensureVisible(find.text('屬於'));
    await settle(tester);
    final dot = find.descendant(of: groupDots(), matching: find.byType(Container));
    final decoration = tester.widget<Container>(dot).decoration! as BoxDecoration;
    expect(decoration.color, const Color(0xFF173D22), reason: 'dark green');
    expect(tester.getRect(groupDots()).left, greaterThanOrEqualTo(0));
    final name = findShownContaining(long).last;
    expect(tester.getRect(name).right, lessThanOrEqualTo(390));
    expect(tester.getRect(groupDots()).right, lessThan(tester.getRect(name).left));

    // The name wraps under 屬於: the dot stays by its first line.
    for (final scale in [1.0, 1.3, 2.0]) {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      await settle(tester);
      await tester.ensureVisible(find.text('屬於'));
      await settle(tester);
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: findShownContaining(long).last, matching: find.byType(RichText), matchRoot: true),
      );
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: paragraph.text.toPlainText().length),
        boxHeightStyle: BoxHeightStyle.max,
      );
      expect(boxes.last.top, greaterThan(boxes.first.top), reason: 'two lines at $scale');
      final firstLine = paragraph.localToGlobal(boxes.first.toRect().center);
      expect(
        tester.getRect(groupDots()).center.dy,
        moreOrLessEquals(firstLine.dy, epsilon: 1),
        reason: 'text scale $scale',
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('an admin sees everything at first', (tester) async {
    await pumpApp(tester, church(as: pastor));
    await go(tester, '/calendar');
    expect(await calendarFilterShown(tester), '全部');
    expect(find.text('青年團契'), findsWidgets);
  });

  testWidgets("an event of several 事工 shows each one's color under its bar on the month grid (#87)", (tester) async {
    final b = church(as: pastor);
    b.ministries['grace'] = const MinistrySettings(
      ministries: [
        Ministry(id: 'worship', name: '敬拜團', color: 0),
        Ministry(id: 'media', name: '多媒體', color: 3),
        Ministry(id: 'ushers', name: '招待', color: 4),
      ],
      ids: ['worship', 'media', 'ushers'],
    );
    b.calendarEvents['grace']!.add(
      CalendarEvent(
        id: 'joint',
        title: '聯合練習',
        start: DateTime(2026, 10, 20, 9),
        end: DateTime(2026, 10, 20, 10),
        groups: const ['ministry:worship', 'ministry:media', 'ministry:ushers'],
      ),
    );
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    final strip = find.descendant(of: find.byType(MonthGrid), matching: find.byType(ColoredBox));
    expect(
      [for (final box in tester.widgetList<ColoredBox>(strip)) box.color],
      const [Color(0xFF9B1C1C), Color(0xFF1C6B32), Color(0xFF1D4F9A)],
      reason: "敬拜團's red, 多媒體's green and 招待's blue, in order",
    );
    // A block on the bar's left edge, stacked top to bottom: the text keeps
    // its whole height and sits clear of it.
    final name = find.descendant(of: find.byType(MonthGrid), matching: find.text('聯合練習'));
    final text = tester.getRect(name);
    final bar = tester.getRect(find.ancestor(of: name, matching: find.byType(Container)).first);
    var bottom = bar.top;
    for (var i = 0; i < 3; i++) {
      final r = tester.getRect(strip.at(i));
      expect(r.width, 3, reason: 'a 3pt block');
      expect(r.left, bar.left, reason: "on the bar's left edge");
      expect(r.height, greaterThanOrEqualTo(2), reason: 'each color has height');
      expect(r.top, closeTo(bottom, 0.01), reason: 'stacked with no gap');
      bottom = r.bottom;
      expect(r.right, lessThanOrEqualTo(text.left), reason: 'clear of the text');
    }
    expect(bottom, closeTo(bar.bottom, 0.01), reason: "the block is the bar's whole height");
    expect(text.height, closeTo(bar.height, 0.5), reason: 'the bar is no taller than its one line');
  });

  testWidgets(
    "the list says whose an event is on its second line, so color is not the only cue; the church's says nothing",
    (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await pumpApp(tester, church(as: pastor));
      await go(tester, '/calendar');
      Finder subtitle(String title) => find.descendant(
        of: find.ancestor(of: find.text(title), matching: find.byType(ListRow)).first,
        matching: find.byType(Text),
      );
      String lines(String title) => [for (final t in tester.widgetList<Text>(subtitle(title))) t.data].join('|');
      expect(lines('敬拜團練習'), endsWith(' · 敬拜團'), reason: "a 事工's name, after when");
      expect(lines('青年團契'), endsWith(' · 青年崇拜'), reason: "a service's name");
      expect(lines('同工會'), isNot(contains('·')), reason: "the church's: when only");
      expect(tester.takeException(), isNull);
    },
  );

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
    expect(find.byType(Dialog), findsOneWidget, reason: 'the choices open in a dialog');
    await tapText(tester, '敬拜團');
    await tapText(tester, '喜樂小組');
    await tapText(tester, '完成');
    expect(find.byType(Dialog), findsNothing);
    await tester.enterText(find.widgetWithText(TextField, '活動名稱'), '敬拜團禱告會');
    await tester.pump();
    await tapText(tester, '儲存');
    expect(b.calendarEvents['grace']!.firstWhere((e) => e.title == '敬拜團禱告會').group, 'ministry:worship');
  });

  testWidgets('屬於 takes several groups in a dialog: ticked, unticked, searched, written back on 完成 (#87)', (
    tester,
  ) async {
    final b = church();
    b.smallGroups['grace'] = {'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday')};
    b.members['grace']!['hao'] = staffHao.withIdentities(const [MinistryLead('worship'), SmallGroupLead('joy')]);
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await openNewEvent(tester, group: '喜樂小組');
    await tapText(tester, '屬於');
    final dialog = find.byType(Dialog);
    expect(dialog, findsOneWidget);
    expect(
      find.descendant(of: dialog, matching: find.text('事工')),
      findsOneWidget,
      reason: 'sections',
    );
    expect(find.descendant(of: dialog, matching: find.text('小組')), findsOneWidget);
    expect(
      find.descendant(of: dialog, matching: find.text('全教會')),
      findsNothing,
      reason: 'not his to give',
    );
    await tapText(tester, '敬拜團');
    expect(find.text('喜樂小組、敬拜團'), findsNothing, reason: 'nothing written back before 完成');

    // Searched: only what matches stays.
    await tester.enterText(find.descendant(of: dialog, matching: find.byType(TextField)), '敬拜');
    await tester.pump();
    expect(find.descendant(of: dialog, matching: find.text('喜樂小組')), findsNothing);
    expect(find.descendant(of: dialog, matching: find.text('敬拜團')), findsOneWidget);
    await tester.enterText(find.descendant(of: dialog, matching: find.byType(TextField)), '');
    await tester.pump();

    // The last one cannot be unticked: the church's is not his to give.
    await tapText(tester, '喜樂小組');
    await tapText(tester, '敬拜團');
    await tapText(tester, '喜樂小組');
    await tapText(tester, '完成');
    expect(find.byType(Dialog), findsNothing);
    expect(find.text('敬拜團、喜樂小組'), findsOneWidget, reason: 'both, in the order ticked');
    await tester.enterText(find.widgetWithText(TextField, '活動名稱'), '聯合禱告會');
    await tester.pump();
    await tapText(tester, '儲存');
    final saved = b.calendarEvents['grace']!.firstWhere((e) => e.title == '聯合禱告會');
    expect(saved.groups, ['ministry:worship', 'small:joy']);
  });

  testWidgets('取消 in 屬於 leaves the groups as they were (#87)', (tester) async {
    final b = church();
    b.smallGroups['grace'] = {'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday')};
    b.members['grace']!['hao'] = staffHao.withIdentities(const [MinistryLead('worship'), SmallGroupLead('joy')]);
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await openNewEvent(tester, group: '喜樂小組');
    await tapText(tester, '屬於');
    await tapText(tester, '敬拜團');
    await tapText(tester, '取消');
    expect(find.byType(Dialog), findsNothing);
    expect(find.text('喜樂小組'), findsOneWidget, reason: 'as before');
    expect(find.text('喜樂小組、敬拜團'), findsNothing);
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
    await tapText(tester, '喜樂小組');
    await tapText(tester, '完成');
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
    await tapText(tester, '完成');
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
    await tapText(tester, '完成');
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

  testWidgets(
    "篩選 offers the services and 事工, the 小組 folded under their service; a 小組's events are under 全部 and its people's",
    (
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
      expect(find.text('喜樂小組'), findsNothing, reason: 'a church may have twenty: folded under 主日崇拜');
      expect(find.text('含 2 個小組'), findsOneWidget);

      await tester.tap(find.text('全部').last);
      await tester.tapAt(const Offset(5, 300));
      await settle(tester);
      expect(find.text('平安小組烤肉'), findsWidgets);
    },
  );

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

  for (final (name, saved) in [('a 小組 in a service no longer there', 'small:joy'), ('全教會', 'church')]) {
    testWidgets('$name picked on this device before opens on 跟我有關的', (tester) async {
      final b = church();
      b.smallGroups['grace'] = {'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'closed')};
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
    await pickOnlyInCalendarMenu(tester, '敬拜團');
    await settle(tester);
    expect(find.text('同工會'), findsNothing);
    b.ministries['grace'] = const MinistrySettings(ministries: [], ids: ['worship']);
    b.notify();
    await settle(tester);
    expect(await calendarFilterShown(tester), '跟我有關的');
    expect(find.text('同工會'), findsWidgets);
  });

  group('several filters ticked', () {
    testWidgets('the menu stays open for the next tick, and the events are the union', (tester) async {
      await pumpApp(tester, church());
      await go(tester, '/calendar');
      await tickInCalendarMenu(tester, '敬拜團');
      expect(find.text('只看列表'), findsOneWidget, reason: 'the menu is still open');
      await tickInCalendarMenu(tester, '青年崇拜');
      expect(await calendarFiltersShown(tester), ['跟我有關的', '青年崇拜', '敬拜團']);
      expect(find.text('同工會'), findsWidgets, reason: '跟我有關的');
      expect(find.text('敬拜團練習'), findsWidgets);
      expect(find.text('青年團契'), findsWidgets);
    });

    testWidgets('全部 stands alone: another tick drops it, it clears the others, none ticked is it', (tester) async {
      await pumpApp(tester, church());
      await go(tester, '/calendar');
      await tickInCalendarMenu(tester, '全部');
      expect(await calendarFiltersShown(tester), ['全部']);
      // 全部 shows every row ticked: a tap unticks that one, the rest stay.
      await tickInCalendarMenu(tester, '敬拜團');
      expect(await calendarFiltersShown(tester), ['主日崇拜', '青年崇拜']);
      await tickInCalendarMenu(tester, '青年崇拜');
      expect(await calendarFiltersShown(tester), ['主日崇拜']);
      await tickInCalendarMenu(tester, '敬拜團');
      expect(await calendarFiltersShown(tester), ['主日崇拜', '敬拜團']);
      await tickInCalendarMenu(tester, '青年崇拜');
      expect(await calendarFiltersShown(tester), ['全部'], reason: 'every row ticked again');
      await tickInCalendarMenu(tester, '主日崇拜');
      await tickInCalendarMenu(tester, '青年崇拜');
      await tickInCalendarMenu(tester, '敬拜團');
      expect(await calendarFiltersShown(tester), ['跟我有關的'], reason: 'where a 同工 starts, as when a group is gone');
    });

    testWidgets('a 同工 unticking the last one is on 跟我有關的, an admin on 全部', (tester) async {
      await pumpApp(tester, church());
      await go(tester, '/calendar');
      await tickInCalendarMenu(tester, '跟我有關的');
      expect(await calendarFiltersShown(tester), ['跟我有關的']);
      await pumpApp(tester, church(as: pastor));
      await go(tester, '/calendar');
      await tickInCalendarMenu(tester, '敬拜團');
      await tickInCalendarMenu(tester, '敬拜團');
      expect(await calendarFiltersShown(tester), ['全部']);
    });

    testWidgets('Enter on a row of the menu closes it and leaves what was ticked, never none', (tester) async {
      await pumpApp(tester, church());
      await go(tester, '/calendar');
      await openCalendarMenu(tester);
      // The keyboard on the item itself, as a menu opened from the keyboard
      // has it: the item's own focus, outside the row's tap.
      final item = find.byType(PopupMenuItem<Object>).at(2);
      Focus.of(tester.element(find.descendant(of: item, matching: find.byType(InkWell)).at(1))).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      expect(find.text('只看列表'), findsNothing, reason: 'closed');
      expect(await calendarFiltersShown(tester), ['跟我有關的']);
    });

    testWidgets('under the title: none at the usual, the name for one, the first name and how many for more', (
      tester,
    ) async {
      await pumpApp(tester, church());
      await go(tester, '/calendar');
      expect(find.byIcon(Symbols.filter_list_rounded), findsOneWidget, reason: 'only the button: nothing under');
      await tickInCalendarMenu(tester, '青年崇拜');
      await tester.tapAt(const Offset(5, 300));
      await settle(tester);
      expect(find.text('跟我有關的 等 2 個'), findsOneWidget);
      await pickOnlyInCalendarMenu(tester, '敬拜團');
      await settle(tester);
      expect(find.textContaining('等 '), findsNothing);
      expect(find.text('敬拜團'), findsOneWidget, reason: 'the one ticked, named under the month');
      await pickOnlyInCalendarMenu(tester, '跟我有關的');
      await settle(tester);
      expect(find.text('敬拜團'), findsNothing, reason: 'back at the usual');
    });

    testWidgets('nothing this month under several: the plain message, not the names in quotes', (tester) async {
      final b = church();
      b.calendarEvents['grace']!.removeWhere((e) => e.group == 'ministry:worship' || e.group == 'service:youth');
      await pumpApp(tester, b);
      await go(tester, '/calendar');
      await pickOnlyInCalendarMenu(tester, '敬拜團');
      await settle(tester);
      await tickInCalendarMenu(tester, '青年崇拜');
      await tester.tapAt(const Offset(5, 300));
      await settle(tester);
      expect(find.text('這個月沒有活動'), findsOneWidget);
      expect(find.textContaining('「'), findsNothing);
      expect(find.text('顯示全部活動'), findsOneWidget);
    });

    testWidgets('remembered: reopened on the same ticks', (tester) async {
      await pumpApp(tester, church());
      await go(tester, '/calendar');
      await tickInCalendarMenu(tester, '敬拜團');
      await tester.tapAt(const Offset(5, 300));
      await settle(tester);
      final saved = await phonePrefs();
      await pumpApp(tester, church(), savedPrefs: saved);
      await go(tester, '/calendar');
      expect(await calendarFiltersShown(tester), ['跟我有關的', '敬拜團']);
    });

    testWidgets('a remembered group since gone is skipped; all gone starts over', (tester) async {
      await pumpApp(
        tester,
        church(),
        savedPrefs: {
          'calendar_filters/grace': ['ministry:gone', 'ministry:worship'],
        },
      );
      await go(tester, '/calendar');
      expect(await calendarFiltersShown(tester), ['敬拜團']);
    });

    testWidgets('all remembered gone starts over', (tester) async {
      await pumpApp(
        tester,
        church(),
        savedPrefs: {
          'calendar_filters/grace': ['ministry:gone', 'small:gone'],
        },
      );
      await go(tester, '/calendar');
      expect(await calendarFiltersShown(tester), ['跟我有關的']);
    });

    testWidgets('the one picked before it was several is still read', (tester) async {
      await pumpApp(tester, church(), savedPrefs: {'calendar_filter/grace': 'ministry:worship'});
      await go(tester, '/calendar');
      expect(await calendarFiltersShown(tester), ['敬拜團']);
    });

    testWidgets('at 390 wide, a three-character name and a long 事工 name fit, the summary too', (tester) async {
      final b = church();
      const long = '敬拜與音樂事工團隊同工服事小組聯合籌備會議委員會';
      b.ministries['grace'] = const MinistrySettings(
        ministries: [
          worship,
          Ministry(id: 'long', name: long, color: 2),
        ],
        ids: ['worship', 'long'],
      );
      b.notify();
      await pumpApp(tester, b);
      tester.view.physicalSize = const Size(390 * 3, 852 * 3);
      await settle(tester);
      await go(tester, '/calendar');
      await tickInCalendarMenu(tester, long);
      await tickInCalendarMenu(tester, '敬拜團');
      expect(tester.takeException(), isNull, reason: 'no overflow in the menu');
      expect(find.text('敬拜團'), findsOneWidget);
      await tester.tapAt(const Offset(5, 300));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('跟我有關的 等 3 個'), findsOneWidget);
    });
  });

  group('小組 under their service', () {
    MemoryBackend withSmall() {
      final b = church();
      b.smallGroups['grace'] = {
        'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'youth'),
        'peace': const SmallGroupDetails(id: 'peace', name: '平安小組', service: 'youth'),
        'grace': const SmallGroupDetails(id: 'grace', name: '恩典小組', service: 'sunday'),
      };
      for (final (id, title, group) in [
        ('joy-bbq', '喜樂小組烤肉', 'small:joy'),
        ('peace-bbq', '平安小組烤肉', 'small:peace'),
        ('grace-bbq', '恩典小組烤肉', 'small:grace'),
      ]) {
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
      return b;
    }

    testWidgets('a service ticked shows its 小組 too, with the 小組 named in the list', (tester) async {
      await pumpApp(tester, withSmall());
      await go(tester, '/calendar');
      await pickOnlyInCalendarMenu(tester, '青年崇拜');
      await settle(tester);
      expect(find.text('青年團契'), findsWidgets);
      expect(find.text('喜樂小組烤肉'), findsWidgets);
      expect(find.text('平安小組烤肉'), findsWidgets);
      expect(find.text('恩典小組烤肉'), findsNothing);
      expect(find.textContaining('喜樂小組', findRichText: true), findsWidgets, reason: 'named in the list');
    });

    testWidgets('unfolded, one 小組 alone: the service is 部分選取 and its own events are out', (tester) async {
      await pumpApp(tester, withSmall());
      await go(tester, '/calendar');
      await tickInCalendarMenu(tester, '全部');
      await tickInCalendarMenu(tester, '跟我有關的');
      await tickInCalendarMenu(tester, '含 2 個小組');
      await tickInCalendarMenu(tester, '喜樂小組');
      await tickInCalendarMenu(tester, '跟我有關的');
      expect(find.byIcon(Symbols.remove_rounded), findsOneWidget, reason: '部分選取');
      await tester.tapAt(const Offset(5, 300));
      await settle(tester);
      expect(find.text('喜樂小組烤肉'), findsWidgets);
      expect(find.text('平安小組烤肉'), findsNothing);
      expect(find.text('青年團契'), findsNothing);
      expect(find.textContaining('等 '), findsNothing, reason: 'one is ticked: no 「等」 line');
      await openCalendarMenu(tester);
      await tester.tap(find.text('含 2 個小組'));
      await tester.pump();
      await tester.tap(find.text('平安小組').last);
      await tester.pump();
      expect(find.byIcon(Symbols.remove_rounded), findsOneWidget, reason: 'all of them, not the service');
      expect(await calendarFiltersShown(tester), ['平安小組', '喜樂小組']);
      await settle(tester);
      expect(find.text('喜樂小組烤肉'), findsWidgets);
      expect(find.text('平安小組烤肉'), findsWidgets);
      expect(find.text('青年團契'), findsNothing, reason: 'the service ticked is what shows its own');
    });

    testWidgets('a 小組 remembered that is gone is skipped', (tester) async {
      await pumpApp(
        tester,
        withSmall(),
        savedPrefs: {
          'calendar_filters/grace': ['small:gone', 'small:joy'],
        },
      );
      await go(tester, '/calendar');
      expect(find.text('喜樂小組烤肉'), findsWidgets);
      expect(find.text('平安小組烤肉'), findsNothing);
    });

    testWidgets('at 390 wide a long service name with 「含 12 個小組」 and a 3-character 小組 name stay whole', (
      tester,
    ) async {
      final b = church();
      const long = '週五晚上的青年成人聯合敬拜聚會';
      b.setServices('grace', const [
        Service(id: 'long', name: long, weekdays: [DateTime.friday], duties: ['司會']),
      ]);
      b.smallGroups['grace'] = {
        for (var i = 0; i < 12; i++)
          'g$i': SmallGroupDetails(id: 'g$i', name: i == 0 ? '陳小明' : '第$i小組週五晚上的恩典查經', service: 'long'),
      };
      await pumpApp(tester, b);
      tester.view.physicalSize = const Size(390 * 3, 852 * 3);
      await settle(tester);
      await go(tester, '/calendar');
      await tickInCalendarMenu(tester, '全部');
      expect(find.text('含 12 個小組'), findsOneWidget);
      await tickInCalendarMenu(tester, '含 12 個小組');
      for (final name in [long, '陳小明', '第1小組週五晚上的恩典查經']) {
        final paragraph = tester.renderObject<RenderParagraph>(find.text(name).last);
        expect(paragraph.didExceedMaxLines, isFalse, reason: name);
        expect(find.text(name), findsWidgets);
      }
      expect(tester.takeException(), isNull);
    });
  });
}
