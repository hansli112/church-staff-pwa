import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';

import '../support/calendar.dart';
import '../support/harness.dart';
import '../support/seed.dart';

Future<void> go(WidgetTester tester, String location) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
  await settle(tester);
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await settle(tester);
}

const calendarEditor = Member(uid: 'cal', name: '行事曆同工', groups: {Group.calendarEditors});

final party = CalendarEvent(
  id: 'xmas',
  title: '聖誕晚會',
  start: DateTime(2026, 10, 9, 19),
  end: DateTime(2026, 10, 9, 21),
);

/// [seededChurch] with its calendar connected and [party] on it.
MemoryBackend church({Member as = pastor, Roster? saved, DateTime Function() clock = testClock}) {
  final b = seededChurch(as: as, extra: const [calendarEditor, office], clock: clock);
  b.connectCalendar('grace', calendarName: '教會行事曆');
  b.calendarEvents['grace'] = [party];
  if (saved != null) b.rosters['grace']![saved.id] = saved;
  return b;
}

Roster partyRoster(List<Duty> duties) => Roster(
  type: '',
  day: Day(2026, 10, 9),
  duties: duties,
  forEvent: RosterEvent(eventId: 'xmas', title: '聖誕晚會', lastDay: Day(2026, 10, 9)),
);

void main() {
  testWidgets('行政 arranges an event from the calendar', (tester) async {
    final b = church(as: office);
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await tapText(tester, '聖誕晚會');
    await tapText(tester, '安排服事');
    expect(find.text('沿用其他活動'), findsOneWidget, reason: 'an empty roster starts from another event too');
    expect(b.rosters['grace']!.containsKey('ev_xmas'), isFalse, reason: 'nothing saved until a change');

    await tapText(tester, '新增項目');
    // Every service's duties are offered.
    expect(find.text('司琴'), findsOneWidget);
    await tapText(tester, '司琴');
    expect(b.rosters['grace']!['ev_xmas']!.duties.map((d) => d.role), ['司琴']);

    // 李美玉 plays 司琴 on Sundays: she is first, though the event is in no 牧區.
    await tapText(tester, '司琴');
    await tapText(tester, '李美玉');
    await tester.tapAt(const Offset(10, 10));
    await settle(tester);
    final duty = b.rosters['grace']!['ev_xmas']!.duties.single;
    expect(duty.people, ['李美玉']);
    expect(duty.uids, {'李美玉': 'mei'});
  });

  testWidgets('everyone sees how many serve on the event, and opens it read-only', (tester) async {
    await pumpApp(
      tester,
      church(
        as: staffHao,
        saved: partyRoster(const [
          Duty(role: '主持', people: ['李美玉'], uids: {'李美玉': 'mei'}),
          Duty(role: '招待', people: ['李美玉', '陳志豪'], uids: {'李美玉': 'mei', '陳志豪': 'hao'}),
        ]),
      ),
    );
    await go(tester, '/calendar');
    await tapText(tester, '聖誕晚會');
    expect(find.text('2 人'), findsOneWidget);
    expect(find.text('安排服事'), findsNothing, reason: 'only to look');
    expect(find.byIcon(Symbols.people_rounded), findsOneWidget);
    await tapText(tester, '服事表');
    expect(find.text('主持'), findsOneWidget);
    expect(find.byTooltip('編輯'), findsNothing);
  });

  testWidgets('one who may arrange it finds 安排服事 on an event with a roster, with how many serve', (tester) async {
    await pumpApp(
      tester,
      church(
        as: office,
        saved: partyRoster(const [
          Duty(role: '主持', people: ['李美玉'], uids: {'李美玉': 'mei'}),
          Duty(role: '招待', people: ['李美玉', '陳志豪'], uids: {'李美玉': 'mei', '陳志豪': 'hao'}),
        ]),
      ),
    );
    await go(tester, '/calendar');
    await tapText(tester, '聖誕晚會');
    expect(find.text('2 人'), findsOneWidget);
    expect(find.byIcon(Symbols.people_rounded), findsNothing, reason: 'named and drawn as before it had one');
    await tapText(tester, '安排服事');
    expect(find.text('主持'), findsOneWidget);
  });

  testWidgets('staff are not offered to arrange an event without a roster', (tester) async {
    await pumpApp(tester, church(as: staffHao));
    await go(tester, '/calendar');
    await tapText(tester, '聖誕晚會');
    expect(find.text('安排服事'), findsNothing);
    expect(find.byIcon(Symbols.people_rounded), findsNothing, reason: 'no 服事表 row');
  });

  testWidgets('going to the roster from the editor keeps what was changed there', (tester) async {
    final b = church(
      as: calendarEditor,
      saved: partyRoster(const [Duty(role: '主持')]),
    );
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await tapText(tester, '聖誕晚會');
    await tester.enterText(find.byType(TextField).first, '聖誕感恩晚會');
    await tester.pump();
    await tapText(tester, '服事表');
    expect(b.calendarEvents['grace']!.single.title, '聖誕感恩晚會');
    expect(b.rosters['grace']!['ev_xmas']!.forEvent!.title, '聖誕感恩晚會');
    expect(find.text('主持'), findsOneWidget);
  });

  testWidgets('a calendar editor finds the roster in the editor too', (tester) async {
    await pumpApp(
      tester,
      church(
        as: calendarEditor,
        saved: partyRoster(const [Duty(role: '主持')]),
      ),
    );
    await go(tester, '/calendar');
    await tapText(tester, '聖誕晚會');
    expect(find.text('編輯活動'), findsOneWidget);
    await tapText(tester, '服事表');
    expect(find.text('主持'), findsOneWidget);
  });

  testWidgets('沿用 copies another event’s duties, not its people, with undo', (tester) async {
    final b = church();
    b.rosters['grace']!['ev_old'] = Roster(
      type: '',
      day: Day(2025, 12, 24),
      duties: const [
        Duty(role: '主持', people: ['王牧師'], uids: {'王牧師': 'pastor'}),
        Duty(role: '報到'),
      ],
      forEvent: RosterEvent(eventId: 'old', title: '去年聖誕晚會', lastDay: Day(2025, 12, 24)),
    );
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await tapText(tester, '聖誕晚會');
    // The pastor edits the calendar: the row is in the editor.
    await tapText(tester, '安排服事');
    await tapText(tester, '沿用其他活動');
    await tapText(tester, '去年聖誕晚會');
    final r = b.rosters['grace']!['ev_xmas']!;
    expect(r.duties, const [Duty(role: '主持'), Duty(role: '報到')]);
    await tapText(tester, '復原');
    expect(b.rosters['grace']!.containsKey('ev_xmas'), isFalse, reason: 'it was a draft nobody else touched');
  });

  testWidgets('a two-day event stays in 我的服事 on its second day', (tester) async {
    final retreat = Roster(
      type: '',
      day: Day(2026, 10, 9),
      duties: const [
        Duty(role: '報到', people: ['李美玉'], uids: {'李美玉': 'mei'}),
      ],
      forEvent: RosterEvent(eventId: 'camp', title: '秋季退修會', lastDay: Day(2026, 10, 10)),
    );
    await pumpApp(
      tester,
      church(as: staffMei, saved: retreat, clock: () => ChurchTimeZone.taipei.instantOf(DateTime.utc(2026, 10, 10, 9))),
    );
    expect(find.textContaining('秋季退修會'), findsOneWidget);
  });

  testWidgets('a day of a recurring event starts with the last day’s duties, and records its calendar', (tester) async {
    final b = church(as: office);
    final pray = CalendarEvent(
      id: 'pray_20261008',
      title: '禱告會',
      start: DateTime(2026, 10, 8, 19, 30),
      end: DateTime(2026, 10, 8, 21),
      recurringEventId: 'pray',
    );
    b.calendarEvents['grace'] = [pray];
    b.rosters['grace']!['ev_pray_20260910'] = Roster(
      type: '',
      day: Day(2026, 9, 10),
      duties: const [
        Duty(role: '領禱', people: ['王牧師']),
      ],
      forEvent: RosterEvent(
        eventId: 'pray_20260910',
        title: '禱告會',
        lastDay: Day(2026, 9, 10),
        recurringEventId: 'pray',
      ),
    );
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await tapText(tester, '禱告會');
    await tapText(tester, '安排服事');
    expect(find.text('領禱'), findsOneWidget);
    expect(find.text('王牧師'), findsNothing, reason: 'the duties, not the people');

    await tapText(tester, '領禱');
    await tapText(tester, '林同工');
    await tester.tapAt(const Offset(10, 10));
    await settle(tester);
    final saved = b.rosters['grace']!['ev_pray_20261008']!;
    expect(saved.forEvent!.calendarId, 'cal-grace');
    expect(saved.forEvent!.recurringEventId, 'pray');
  });

  testWidgets('安排服事 is the editor\'s last field, under the times', (tester) async {
    await pumpApp(tester, church());
    await go(tester, '/calendar');
    await tapText(tester, '聖誕晚會');
    expect(find.text('編輯活動'), findsOneWidget);
    expect(tester.getTopLeft(find.text('安排服事')).dy, greaterThan(tester.getTopLeft(find.text('開始')).dy));
  });

  testWidgets('加入同工 picks several at once and keeps them as one duty, 同工', (tester) async {
    final b = church(as: office);
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await tapText(tester, '聖誕晚會');
    await tapText(tester, '安排服事');
    expect(find.text('加入同工'), findsOneWidget);
    await tapText(tester, '加入同工');
    expect(find.text('同工'), findsOneWidget, reason: 'the picker is for 同工');
    await tapText(tester, '李美玉');
    await tapText(tester, '陳志豪');
    expect(b.rosters['grace']!.containsKey('ev_xmas'), isFalse, reason: 'nothing saved until 完成');
    await tapText(tester, '完成');
    final duty = b.rosters['grace']!['ev_xmas']!.duties.single;
    expect(duty.role, '同工');
    expect(duty.people, ['李美玉', '陳志豪']);
    expect(duty.uids, {'李美玉': 'mei', '陳志豪': 'hao'}, reason: 'seen and told like any duty\'s people');
    expect(find.text('加入同工'), findsNothing, reason: 'it has a roster now');
  });

  testWidgets('with only 同工 on it, the event says 同工 and how many', (tester) async {
    final b = church(
      as: office,
      saved: partyRoster(const [
        Duty(role: '同工', people: ['李美玉', '陳志豪'], uids: {'李美玉': 'mei', '陳志豪': 'hao'}),
      ]),
    );
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await tapText(tester, '聖誕晚會');
    expect(find.text('同工'), findsOneWidget);
    expect(find.text('2 人'), findsOneWidget);
    expect(find.text('安排服事'), findsNothing);
  });

  testWidgets('with a duty besides 同工, the event says 安排服事 again', (tester) async {
    await pumpApp(
      tester,
      church(
        as: office,
        saved: partyRoster(const [
          Duty(role: '同工', people: ['李美玉'], uids: {'李美玉': 'mei'}),
          Duty(role: '主持'),
        ]),
      ),
    );
    await go(tester, '/calendar');
    await tapText(tester, '聖誕晚會');
    expect(find.text('安排服事'), findsOneWidget);
    expect(find.text('1 人'), findsOneWidget);
    expect(find.text('同工'), findsNothing);
  });

  testWidgets('a line breaks between names, never inside one', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 852 * 3);
    const names = ['陳志玲', '林豪佳', '沈豪文', '呂惠君', '高怡心', '潘惠豪', '謝志涵'];
    await pumpApp(
      tester,
      church(
        as: office,
        saved: partyRoster([
          Duty(role: '同工', people: names, uids: {for (final n in names) n: 'u$n'}),
        ]),
      ),
    );
    await go(tester, '/rosters/event/xmas');
    final line = find.byWidgetPredicate(
      (w) => w is RichText && w.text.toPlainText().replaceAll('\u2060', '').startsWith(names.first),
    );
    final paragraph = tester.renderObject<RenderParagraph>(line);
    final plain = paragraph.text.toPlainText();
    final tops = <int>{};
    for (final name in names) {
      final start = plain.indexOf(name.characters.join('\u2060'));
      expect(start, greaterThanOrEqualTo(0), reason: name);
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: start + name.length * 2 - 1),
      );
      final rows = {for (final b in boxes) b.top.round()};
      expect(rows, hasLength(1), reason: '$name on one line');
      tops.addAll(rows);
    }
    expect(tops.length, greaterThan(1), reason: 'seven names take more than a line, so the test breaks some');
  });

  testWidgets('安排服事 on a new event with no name yet goes back to the name, marked, and says so', (tester) async {
    final b = church();
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await openNewEvent(tester);
    final name = find.byType(TextField).first;
    // Typing somewhere else first: the name is no longer the field in use.
    await tester.tap(find.byType(TextField).at(1));
    await tester.pump();
    InputBorder? border() => tester.widget<TextField>(name).decoration!.focusedBorder;
    final errorBorder = Theme.of(tester.element(name)).inputDecorationTheme.errorBorder;
    expect(border(), isNot(errorBorder));

    await tapText(tester, '安排服事');
    expect(find.text('新增活動'), findsOneWidget, reason: 'nothing to save without a name');
    expect(b.calendarEvents['grace']!.length, 1);
    final field = tester.widget<EditableText>(find.descendant(of: name, matching: find.byType(EditableText)));
    expect(field.focusNode.hasFocus, isTrue, reason: 'back in the name, keyboard up');
    expect(border(), errorBorder);
    expect(tester.takeAnnouncements().map((a) => a.message), contains('請先輸入名稱'));
    expect(find.text('請先輸入名稱'), findsNothing, reason: 'nothing written on the page');

    await tester.enterText(name, '同');
    await tester.pump();
    expect(border(), isNot(errorBorder), reason: 'the first character typed clears it');
  });

  testWidgets('a new event is arranged from 新增活動 too: once named, it is saved and its roster opens', (tester) async {
    final b = church();
    await pumpApp(tester, b);
    await go(tester, '/calendar');
    await openNewEvent(tester);
    await tester.enterText(find.byType(TextField).first, '同工會');
    await tester.pump();
    await tapText(tester, '安排服事');
    final saved = b.calendarEvents['grace']!.singleWhere((e) => e.title == '同工會');
    expect(find.text('新增項目'), findsOneWidget);
    await tapText(tester, '新增項目');
    await tapText(tester, '司琴');
    expect(b.rosters['grace']![Roster.idForEvent(saved.id!)]!.forEvent!.title, '同工會');
  });

  testWidgets('in an event\'s details 安排服事 comes before a long description', (tester) async {
    final b = church(as: office);
    b.calendarEvents['grace'] = [party.copyWith(description: '流程\n' * 40)];
    await pumpApp(tester, b);
    await go(tester, '/home');
    await tapText(tester, '聖誕晚會');
    expect(tester.getTopLeft(find.text('安排服事')).dy, lessThan(tester.getTopLeft(find.textContaining('流程')).dy));
  });
}
