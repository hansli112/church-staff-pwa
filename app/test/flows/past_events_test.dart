import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/data/backend.dart' show CloudErrorCode, CloudException;
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/models.dart';

import '../support/calendar.dart';
import '../support/harness.dart';
import '../support/seed.dart';

const calendarEditor = Member(uid: 'cal', name: '行事曆同工', groups: {Group.calendarEditors});

CalendarEvent christmas({List<String> groups = const []}) => CalendarEvent(
  id: 'xmas',
  title: '聖誕晚會',
  start: DateTime(2025, 12, 24, 19),
  end: DateTime(2025, 12, 24, 21, 30),
  location: '3樓大堂',
  description: '會後有茶點',
  groups: groups,
);

final rehearsal = CalendarEvent(
  id: 'rehearsal',
  title: '聖誕晚會彩排',
  start: DateTime(2025, 12, 23, 18),
  end: DateTime(2025, 12, 23, 20),
);

MemoryBackend church([List<CalendarEvent>? events]) {
  final b = seededChurch(as: calendarEditor, extra: const [calendarEditor]);
  b.connectCalendar('grace', calendarName: '教會行事曆');
  b.calendarEvents['grace'] = events ?? [christmas(), rehearsal];
  return b;
}

Future<void> openForm(WidgetTester tester, MemoryBackend b) async {
  await pumpApp(tester, b);
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/calendar');
  await settle(tester);
  await openNewEvent(tester);
}

Finder get name => find.byType(TextField).at(0);
Finder field(int i) => find.byType(TextField).at(i);
String textOf(WidgetTester tester, int i) => tester.widget<TextField>(field(i)).controller!.text;

Future<void> type(WidgetTester tester, int i, String text) async {
  await tester.enterText(field(i), text);
  await settle(tester);
}

Finder suggestion(String title) => find.ancestor(of: shownText(title), matching: find.byType(ListRow));

Future<void> pick(WidgetTester tester, String title) async {
  await tester.tap(suggestion(title));
  await settle(tester);
}

Future<CalendarEvent> save(WidgetTester tester, MemoryBackend b) async {
  final before = {for (final e in b.calendarEvents['grace']!) e.id};
  await tester.tap(find.text('儲存').last);
  await settle(tester);
  return b.calendarEvents['grace']!.singleWhere((e) => !before.contains(e.id));
}

void main() {
  testWidgets('two characters of the name list the past events like it; one picked fills the form', (tester) async {
    final b = church();
    await openForm(tester, b);
    await type(tester, 0, '聖');
    expect(find.text('過去的活動'), findsNothing);
    expect(b.pastEventsReads, 0);

    await type(tester, 0, '聖誕');
    expect(find.text('過去的活動'), findsOneWidget);
    expect(shownText('2025年12月24日 19:00 – 21:30 · 3樓大堂'), findsOneWidget);
    expect(suggestion('聖誕晚會彩排'), findsOneWidget);

    await pick(tester, '聖誕晚會');
    expect(find.text('過去的活動'), findsNothing);
    expect(tester.testTextInput.isVisible, isFalse);
    expect((textOf(tester, 0), textOf(tester, 1), textOf(tester, 2)), ('聖誕晚會', '3樓大堂', '會後有茶點'));
    final saved = await save(tester, b);
    expect((saved.start, saved.end), (DateTime.utc(2026, 10, 1, 19), DateTime.utc(2026, 10, 1, 21, 30)));
    expect(saved.groups, isEmpty);
    expect(b.pastEventsReads, 1, reason: 'once for a form');
  });

  testWidgets('what was typed stays, and another picked takes the place of what one brought', (tester) async {
    final b = church();
    await openForm(tester, b);
    await type(tester, 1, '副堂');
    await type(tester, 0, '聖誕');
    await pick(tester, '聖誕晚會');
    expect((textOf(tester, 1), textOf(tester, 2)), ('副堂', '會後有茶點'));

    await type(tester, 0, '聖誕晚');
    await pick(tester, '聖誕晚會彩排');
    expect((textOf(tester, 0), textOf(tester, 1), textOf(tester, 2)), ('聖誕晚會彩排', '副堂', ''));
    final saved = await save(tester, b);
    expect((saved.start.hour, saved.end.hour), (18, 20));
  });

  testWidgets('a time set by hand stays', (tester) async {
    final b = church();
    await openForm(tester, b);
    await tester.tap(find.byType(Switch));
    await settle(tester);
    await type(tester, 0, '聖誕');
    await pick(tester, '聖誕晚會');
    expect((await save(tester, b)).allDay, isTrue);
  });

  testWidgets('nothing is looked for while characters are being composed', (tester) async {
    final b = church();
    await openForm(tester, b);
    await tester.showKeyboard(name);
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '聖誕',
        selection: TextSelection.collapsed(offset: 2),
        composing: TextRange(start: 0, end: 2),
      ),
    );
    await settle(tester);
    expect(find.text('過去的活動'), findsNothing);
    expect(b.pastEventsReads, 0);
    // Committed as it was: the text does not change.
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(text: '聖誕', selection: TextSelection.collapsed(offset: 2)),
    );
    await settle(tester);
    expect(find.text('過去的活動'), findsOneWidget);
  });

  testWidgets('a whole word being composed, as Gboard does with English, is looked for', (tester) async {
    final b = church([
      CalendarEvent(id: 'r', title: 'Retreat', start: DateTime(2026, 7, 4, 9), end: DateTime(2026, 7, 4, 17)),
    ]);
    await openForm(tester, b);
    await tester.showKeyboard(name);
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'Retreat',
        selection: TextSelection.collapsed(offset: 7),
        composing: TextRange(start: 0, end: 7),
      ),
    );
    await settle(tester);
    expect(suggestion('Retreat'), findsOneWidget);
  });

  testWidgets('one of several days says the day it ended; a long place takes one line', (tester) async {
    final b = church([
      CalendarEvent(
        id: 'camp',
        title: '青年營會',
        start: DateTime(2026, 7, 3, 19),
        end: DateTime(2026, 7, 5, 12),
        location: '宜蘭縣員山鄉某某路一段很長很長的營地名稱三樓大禮堂',
      ),
    ]);
    await openForm(tester, b);
    await type(tester, 0, '青年');
    final row = tester.widget<ListRow>(suggestion('青年營會'));
    expect(row.subtitle, startsWith('2026年7月3日 19:00 – 7/5 12:00 · 宜蘭縣'));
    expect(row.subtitleLines, 1);
  });

  testWidgets('one of several whole days says its year too', (tester) async {
    final b = church([
      CalendarEvent(
        id: 'camp',
        title: '青年營會',
        start: DateTime(2025, 12, 30),
        end: DateTime(2026, 1, 2),
        allDay: true,
      ),
    ]);
    await openForm(tester, b);
    await type(tester, 0, '青年');
    expect(tester.widget<ListRow>(suggestion('青年營會')).subtitle, '2025年12月30日 – 1/1');
  });

  testWidgets("the line's dot is the language's", (tester) async {
    final b = church();
    await pumpApp(tester, b, deviceLocales: const [Locale('ja')]);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/calendar');
    await settle(tester);
    await tester.tap(find.byTooltip('行事を追加'));
    await settle(tester);
    await type(tester, 0, '聖誕');
    expect(tester.widget<ListRow>(suggestion('聖誕晚會')).subtitle, endsWith('21:30・3樓大堂'));
  });

  testWidgets('a group picked before the form opened stays', (tester) async {
    const worship = Ministry(id: 'worship', name: '敬拜團');
    const media = Ministry(id: 'media', name: '多媒體');
    final lead = staffHao.withIdentities(const [MinistryLead('worship'), MinistryLead('media')]);
    final b = seededChurch(as: lead, extra: [lead]);
    b.ministries['grace'] = const MinistrySettings(ministries: [worship, media], ids: ['worship', 'media']);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    b.calendarEvents['grace'] = [
      christmas(groups: ['ministry:worship']),
    ];
    await pumpApp(tester, b);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/calendar');
    await settle(tester);
    await openNewEvent(tester, group: '多媒體');
    await type(tester, 0, '聖誕');
    await pick(tester, '聖誕晚會');
    expect((await save(tester, b)).groups, ['ministry:media']);
  });

  testWidgets("added from a group's page it stays that group's", (tester) async {
    final b = seededChurch();
    b.ministries['grace'] = const MinistrySettings(
      ministries: [Ministry(id: 'media', name: '多媒體')],
      ids: ['media'],
    );
    b.connectCalendar('grace', calendarName: '教會行事曆');
    b.calendarEvents['grace'] = [christmas()];
    await pumpApp(tester, b);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me/groups/ministry/media');
    await settle(tester);
    await tester.ensureVisible(find.text('新增活動'));
    await tester.pump();
    await tester.tap(find.text('新增活動'));
    await settle(tester);
    await type(tester, 0, '聖誕');
    await pick(tester, '聖誕晚會');
    expect((await save(tester, b)).groups, ['ministry:media']);
  });

  testWidgets('an answer that comes after the form is closed is dropped', (tester) async {
    final b = church();
    final held = b.pastEventsHeld = Completer<void>();
    await openForm(tester, b);
    await type(tester, 0, '聖誕');
    await type(tester, 0, '聖誕晚');
    expect(find.text('過去的活動'), findsNothing);
    expect(b.pastEventsReads, 1);
    await tester.tap(find.text('取消'));
    await settle(tester);
    await tester.tap(find.text('放棄變更').last);
    await settle(tester);
    expect(find.byType(TextField), findsNothing);
    held.complete();
    await settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a backend without it shows nothing, and the event is saved as typed', (tester) async {
    final b = church()..pastEventsFailure = const CloudException(CloudErrorCode.notFound);
    await openForm(tester, b);
    await type(tester, 0, '聖誕');
    await type(tester, 0, '聖誕晚');
    expect(find.text('過去的活動'), findsNothing);
    expect(b.pastEventsReads, 1);
    expect((await save(tester, b)).title, '聖誕晚');
  });

  testWidgets('not when editing, nor on a copy', (tester) async {
    final b = church([
      christmas(),
      CalendarEvent(id: 'now', title: '聖誕晚會籌備', start: DateTime(2026, 10, 9, 19), end: DateTime(2026, 10, 9, 21)),
    ]);
    await pumpApp(tester, b);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/calendar');
    await settle(tester);
    await tester.tap(find.text('聖誕晚會籌備').last);
    await settle(tester);
    await type(tester, 0, '聖誕');
    expect(find.text('過去的活動'), findsNothing);

    await tester.ensureVisible(find.text('複製活動'));
    await tester.pump();
    await tester.tap(find.text('複製活動'));
    await settle(tester);
    await type(tester, 0, '聖誕晚');
    expect(find.text('過去的活動'), findsNothing);
    expect(b.pastEventsReads, 0);
  });

  testWidgets("a past event of the church's leaves a 負責人's own group", (tester) async {
    const worship = Ministry(id: 'worship', name: '敬拜團');
    final lead = staffHao.withIdentities(const [MinistryLead('worship')]);
    final b = seededChurch(as: lead, extra: [lead]);
    b.ministries['grace'] = const MinistrySettings(ministries: [worship], ids: ['worship']);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    b.calendarEvents['grace'] = [christmas()];
    await openForm(tester, b);
    await type(tester, 0, '聖誕');
    await pick(tester, '聖誕晚會');
    expect((await save(tester, b)).groups, ['ministry:worship']);
  });

  testWidgets('a long name is whole on a narrow phone', (tester) async {
    const long = '青年崇拜與社青小組聯合退修會行前說明會（第二梯次）';
    final b = church([
      CalendarEvent(
        id: 'l',
        title: long,
        start: DateTime(2026, 8, 15, 14),
        end: DateTime(2026, 8, 15, 16),
        location: '2樓教室',
      ),
    ]);
    await openForm(tester, b);
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    await type(tester, 0, '青年');
    expect(suggestion(long), findsOneWidget);
    expect(tester.takeException(), isNull);
    await pick(tester, long);
    expect(textOf(tester, 0), long);
  });
}
