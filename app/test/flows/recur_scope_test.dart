import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/models.dart';

import '../support/harness.dart';
import '../support/seed.dart';

// 重複活動的套用範圍 (#87b): saving or deleting a day of a recurring event
// asks 這項活動／這項活動和後續活動／所有活動, as Google 日曆 does.

CalendarEvent _day(int n, {String? group}) => CalendarEvent(
  id: 's1_$n',
  title: '禱告會',
  start: DateTime(2026, 10, n, 19),
  end: DateTime(2026, 10, n, 20),
  recurringEventId: 's1',
  originalStart: '2026-10-${n}T19:00:00',
  group: group,
);

MemoryBackend _church({Member? as, String? group}) {
  final b = seededChurch(as: as ?? pastor);
  b.ministries['grace'] = const MinistrySettings(
    ministries: [Ministry(id: 'worship', name: '敬拜團')],
    ids: ['worship'],
  );
  b.connectCalendar('grace', calendarName: '教會行事曆');
  b.calendarEvents['grace'] = [
    for (final n in [7, 14, 21]) _day(n, group: group),
    CalendarEvent(
      id: 'once',
      title: '同工會',
      start: DateTime(2026, 10, 10, 19),
      end: DateTime(2026, 10, 10, 21),
      group: group,
    ),
  ];
  return b;
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await settle(tester);
}

Future<void> _open(WidgetTester tester, MemoryBackend b, String title) async {
  // The events alone in the list, not 國定假日 too.
  await pumpApp(tester, b, savedPrefs: const {'calendar_national_holidays': false});
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/calendar');
  await settle(tester);
  await tester.tap(find.text(title).last);
  await settle(tester);
}

Future<void> _rename(WidgetTester tester, String to) async {
  await tester.enterText(find.widgetWithText(TextField, '活動名稱'), to);
  await tester.pump();
}

List<String> _titles(MemoryBackend b) => [
  for (final e in b.calendarEvents['grace']!.where((e) => e.recurringEventId == 's1')) e.title,
];

void main() {
  testWidgets('saving a day of a recurring event asks which days; 所有活動 renames the series', (tester) async {
    final b = _church();
    await _open(tester, b, '禱告會');
    await _rename(tester, '晨禱');
    await _tap(tester, '儲存');
    expect(find.text('儲存重複活動'), findsOneWidget);
    expect(find.text('這項活動'), findsOneWidget);
    expect(find.text('這項活動和後續活動'), findsOneWidget);
    expect(find.text('所有活動'), findsOneWidget);
    await _tap(tester, '所有活動');
    expect(_titles(b), ['晨禱', '晨禱', '晨禱']);
  });

  testWidgets('這項活動 changes the day alone', (tester) async {
    final b = _church();
    await _open(tester, b, '禱告會');
    await _rename(tester, '晨禱');
    await _tap(tester, '儲存');
    await _tap(tester, '這項活動');
    expect(_titles(b).where((t) => t == '晨禱'), hasLength(1));
    expect(_titles(b).where((t) => t == '禱告會'), hasLength(2));
  });

  testWidgets('closing the question saves nothing', (tester) async {
    final b = _church();
    await _open(tester, b, '禱告會');
    await _rename(tester, '晨禱');
    await _tap(tester, '儲存');
    await tester.tapAt(const Offset(10, 10));
    await settle(tester);
    expect(_titles(b), ['禱告會', '禱告會', '禱告會']);
  });

  testWidgets('複製 a day of a recurring event then 安排服事 saves the copy as new, asking nothing', (tester) async {
    final b = _church();
    await _open(tester, b, '禱告會');
    await _tap(tester, '複製活動');
    await _rename(tester, '晨禱');
    await _tap(tester, '安排服事');
    expect(find.text('儲存重複活動'), findsNothing);
    expect(b.calendarEvents['grace']!.where((e) => e.title == '晨禱' && e.recurringEventId == null), hasLength(1));
    expect(_titles(b), ['禱告會', '禱告會', '禱告會']);
    expect(find.text('晨禱'), findsWidgets);
  });

  testWidgets('a single event, and a save that changed nothing, ask nothing', (tester) async {
    final b = _church();
    await _open(tester, b, '同工會');
    await _rename(tester, '同工會（改）');
    await _tap(tester, '儲存');
    expect(find.text('儲存重複活動'), findsNothing);
    expect(b.calendarEvents['grace']!.any((e) => e.title == '同工會（改）'), isTrue);

    await tester.pumpAndSettle();
    await tester.tap(find.text('禱告會').last);
    await settle(tester);
    await _tap(tester, '儲存');
    expect(find.text('儲存重複活動'), findsNothing);
    expect(_titles(b), ['禱告會', '禱告會', '禱告會']);
  });

  testWidgets('deleting a day of a recurring event asks which days; 刪除所有活動 deletes the series', (tester) async {
    final b = _church();
    await _open(tester, b, '禱告會');
    await tester.ensureVisible(find.text('刪除活動'));
    await settle(tester);
    await _tap(tester, '刪除活動');
    expect(find.text('刪除重複活動'), findsOneWidget);
    expect(find.text('刪除這項活動'), findsOneWidget);
    expect(find.text('刪除這項活動和後續活動'), findsOneWidget);
    await _tap(tester, '刪除所有活動');
    expect(_titles(b), isEmpty);
  });

  // A series with one day showing is on its first (the backend reads it from
  // the series; the memory backend, from the days it has).
  MemoryBackend firstDay() {
    final b = _church();
    b.calendarEvents['grace']!.add(
      CalendarEvent(
        id: 'm_8',
        title: '晨會',
        start: DateTime(2026, 10, 8, 7),
        end: DateTime(2026, 10, 8, 8),
        recurringEventId: 'm',
        originalStart: '2026-10-08T07:00:00',
      ),
    );
    return b;
  }

  testWidgets('the grant gone before the series was deleted: said, still there, and not offered again', (tester) async {
    final b = _church();
    b.calendarAdded['grace'] = {'s1_7', 's1_14', 's1_21'};
    await _open(tester, b, '禱告會');
    b.breakCalendar('grace');
    await tester.ensureVisible(find.text('刪除活動'));
    await settle(tester);
    await _tap(tester, '刪除活動');
    await _tap(tester, '刪除所有活動');
    expect(findShownContaining('行事曆剛有變動'), findsOneWidget);
    expect(findShownContaining('請檢查網路'), findsNothing, reason: 'it would fail the same');
    expect(find.text('再試一次'), findsNothing);
    expect(_titles(b), hasLength(3));
  });

  testWidgets("the series' first day is not offered 這項活動和後續活動, as in Google 日曆", (tester) async {
    final b = firstDay();
    await _open(tester, b, '晨會');
    await _rename(tester, '早會');
    await _tap(tester, '儲存');
    expect(find.text('儲存重複活動'), findsOneWidget);
    expect(find.text('這項活動'), findsOneWidget);
    expect(find.text('這項活動和後續活動'), findsNothing);
    expect(find.text('所有活動'), findsOneWidget);
  });

  testWidgets("deleting the series' first day offers 這項活動 and 所有活動 only", (tester) async {
    final b = firstDay();
    await _open(tester, b, '晨會');
    await tester.ensureVisible(find.text('刪除活動'));
    await settle(tester);
    await _tap(tester, '刪除活動');
    expect(find.text('刪除重複活動'), findsOneWidget);
    expect(find.text('刪除這項活動'), findsOneWidget);
    expect(find.text('刪除這項活動和後續活動'), findsNothing);
    expect(find.text('刪除所有活動'), findsOneWidget);
  });
}
