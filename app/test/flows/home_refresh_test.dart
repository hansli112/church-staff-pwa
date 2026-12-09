import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/state/providers.dart';

import '../support/harness.dart';
import '../support/seed.dart';

CalendarEvent _event(String id, String title, int day) =>
    CalendarEvent(id: id, title: title, start: DateTime(2026, 10, day, 19), end: DateTime(2026, 10, day, 20));

void main() {
  testWidgets('pulling 首頁 down reads the calendar again: an event added meanwhile shows', (tester) async {
    final b = seededChurch(as: staffMei);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    b.calendarEvents['grace'] = [_event('a', '同工會', 5)];
    await pumpApp(tester, b);
    expect(find.text('同工會'), findsOneWidget);
    expect(find.text('詩班練習'), findsNothing);

    b.calendarEvents['grace'] = [_event('a', '同工會', 5), _event('b', '詩班練習', 6)];
    await tester.drag(find.text('近期活動'), const Offset(0, 400));
    await settle(tester);
    expect(find.text('詩班練習'), findsOneWidget);
  });

  testWidgets('pulling 首頁 down works with little on it too', (tester) async {
    final b = seededChurch(as: staffMei);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    await pumpApp(tester, b);
    expect(find.text('詩班練習'), findsNothing);

    b.calendarEvents['grace'] = [_event('b', '詩班練習', 6)];
    await tester.dragFrom(const Offset(200, 300), const Offset(0, 400));
    await settle(tester);
    expect(find.text('詩班練習'), findsOneWidget);
  });

  testWidgets('on the web 首頁 has 重新整理 too: it reads the calendar again', (tester) async {
    final b = seededChurch(as: staffMei);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    b.calendarEvents['grace'] = [_event('a', '同工會', 5)];
    await pumpApp(tester, b, overrides: [isWebProvider.overrideWithValue(true)]);
    expect(find.text('詩班練習'), findsNothing);

    b.calendarEvents['grace'] = [_event('a', '同工會', 5), _event('b', '詩班練習', 6)];
    await tester.tap(find.byTooltip('重新整理'));
    await settle(tester);
    expect(find.text('詩班練習'), findsOneWidget);
  });

  testWidgets('in the app there is only the pull down', (tester) async {
    final b = seededChurch(as: staffMei);
    await pumpApp(tester, b);
    expect(find.byTooltip('重新整理'), findsNothing);
  });
}
