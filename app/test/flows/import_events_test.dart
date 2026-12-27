import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/state/session.dart';

import '../support/harness.dart';
import '../support/seed.dart';
import '../support/telemetry.dart';

// 照片匯入 also reads the 行事曆活動 on the sheet.

class _Photo extends ImagePickerPlatform {
  @override
  Future<List<XFile>> getMultiImageWithOptions({
    MultiImagePickerOptions options = const MultiImagePickerOptions(),
  }) async => [
    XFile.fromData(Uint8List.fromList([1, 2, 3]), mimeType: 'image/jpeg', name: 'roster.jpg'),
  ];
}

const _day = {
  'date': '2026-10-18',
  'duties': [
    {
      'role': '司琴',
      'people': ['李美玉'],
    },
  ],
};

/// What the sheet had: a baptism, a picnic with no date, a retreat the calendar has already.
const _events = [
  {'title': '受洗', 'date': '2026-10-25', 'allDay': true, 'confidence': 'high'},
  {'title': '野餐', 'date': null, 'allDay': true, 'confidence': 'high'},
  {'title': ' 退修會 ', 'date': '2026-10-24', 'allDay': true, 'confidence': 'high'},
  {'title': '家有囍事', 'date': '2026-10-11', 'allDay': true, 'confidence': 'low'},
];

MemoryBackend church({Member as = pastor, bool calendar = true, List<dynamic> events = _events}) {
  final b = seededChurch(as: as, extra: as.uid == 'editor' ? const [] : const []);
  b.users[as.uid] = b.users[as.uid]!.copyWith(photoAiConsent: true);
  if (calendar) {
    b.connectCalendar('grace', calendarName: '教會行事曆');
    b.calendarEvents['grace'] = [
      CalendarEvent(
        id: 'retreat',
        title: '退修會',
        start: DateTime.utc(2026, 10, 24),
        end: DateTime.utc(2026, 10, 25),
        allDay: true,
      ),
    ];
  }
  b.recognized = [_day];
  b.recognizedEvents = events;
  return b;
}

Future<void> readPhoto(WidgetTester tester) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/rosters/import/sunday');
  await settle(tester);
  await tester.tap(findShown('選擇照片').last);
  await settle(tester);
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.tap(find.text(text).last);
  await settle(tester);
}

void main() {
  final oldPicker = ImagePickerPlatform.instance;
  setUp(() => ImagePickerPlatform.instance = _Photo());
  tearDown(() => ImagePickerPlatform.instance = oldPicker);

  testWidgets('events are ticked unless dated nowhere, low confidence or already on the calendar', (tester) async {
    final b = church();
    await pumpApp(tester, b);
    await readPhoto(tester);
    await tester.scrollUntilVisible(find.text('活動　已選 1 個'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('活動　已選 1 個'), findsOneWidget);
    expect(find.text('行事曆已有'), findsOneWidget);
    expect(find.text('沒有讀到日期'), findsOneWidget);
    expect(find.text('匯入 1 天、1 個活動'), findsOneWidget);
  });

  testWidgets('applying writes the days, then the ticked events for the whole church, and says so', (tester) async {
    final b = church();
    await pumpApp(tester, b);
    await readPhoto(tester);
    // The merged full-row day, ticked by hand.
    await tester.scrollUntilVisible(find.text('家有囍事'), 300, scrollable: find.byType(Scrollable).first);
    final circle = find.descendant(
      of: find.ancestor(of: find.text('家有囍事'), matching: find.byType(ListRow)),
      matching: find.byIcon(Symbols.radio_button_unchecked_rounded),
    );
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await settle(tester);
    await tester.tap(circle);
    await settle(tester);
    expect(find.text('活動　已選 2 個', skipOffstage: false), findsOneWidget);
    await tapText(tester, '匯入 1 天、2 個活動');
    expect(findShown('已匯入 1 天、2 個活動'), findsOneWidget);
    final saved = b.calendarEvents['grace']!;
    expect({for (final e in saved) e.title}, {'退修會', '受洗', '家有囍事'});
    expect(saved.every((e) => e.group == null), isTrue, reason: 'the whole church by default');
  });

  testWidgets('each event made from the photo is counted as event_create, via photo', (tester) async {
    final b = church();
    final telemetry = RecordingTelemetry();
    await pumpApp(tester, b, overrides: [telemetryProvider.overrideWithValue(telemetry)]);
    await readPhoto(tester);
    await tapText(tester, '匯入 1 天、1 個活動');
    expect(telemetry.named('event_create'), [
      {'via': 'photo'},
    ]);
  });

  testWidgets('a lead of the service may not make the whole church\'s: theirs is the default, and made as theirs', (
    tester,
  ) async {
    final b = church(as: editor);
    await pumpApp(tester, b);
    await readPhoto(tester);
    await tapText(tester, '匯入 1 天、1 個活動');
    final made = b.calendarEvents['grace']!.where((e) => e.title == '受洗').single;
    expect(made.group, 'service:sunday');
  });

  testWidgets('an event edited and taken out: the sheet changes the name, 不匯入這個活動 drops it', (tester) async {
    final b = church();
    await pumpApp(tester, b);
    await readPhoto(tester);
    await tester.scrollUntilVisible(find.text('受洗'), 300, scrollable: find.byType(Scrollable).first);
    await tapText(tester, '受洗');
    expect(find.text('不匯入這個活動'), findsOneWidget);
    expect(find.text('複製'), findsNothing);
    await tester.enterText(find.byType(TextField).first, '浸禮');
    await tapText(tester, '儲存');
    expect(find.text('浸禮'), findsOneWidget);
    await tapText(tester, '浸禮');
    await tapText(tester, '不匯入這個活動');
    expect(find.text('浸禮'), findsNothing);
    expect(find.text('匯入 1 天'), findsOneWidget, reason: 'no event left ticked');
  });

  testWidgets('an event off a photo lists no past ones as its name is typed', (tester) async {
    final b = church();
    b.calendarEvents['grace']!.add(
      CalendarEvent(id: 'last', title: '浸禮聚會', start: DateTime.utc(2026, 9, 5, 14), end: DateTime.utc(2026, 9, 5, 16)),
    );
    await pumpApp(tester, b);
    await readPhoto(tester);
    await tester.scrollUntilVisible(find.text('受洗'), 300, scrollable: find.byType(Scrollable).first);
    await tapText(tester, '受洗');
    await tester.enterText(find.byType(TextField).first, '浸禮');
    await settle(tester);
    expect(find.text('過去的活動'), findsNothing);
    expect(b.pastEventsReads, 0);
  });

  testWidgets('no events on the photo: no events section, the button as before', (tester) async {
    await pumpApp(tester, church(events: const []));
    await readPhoto(tester);
    expect(find.textContaining('已選'), findsNothing);
    expect(find.text('匯入 1 天'), findsOneWidget);
  });

  testWidgets('no Google calendar: the events are imported all the same', (tester) async {
    final b = church(calendar: false)..recognized = const [];
    await pumpApp(tester, b);
    await readPhoto(tester);
    await tapText(tester, '匯入 2 個活動');
    expect(b.calendarEvents['grace']!.map((e) => e.title), unorderedEquals(['退修會', '受洗']));
  });

  testWidgets('only events on the photo: they are imported alone', (tester) async {
    final b = church();
    b.recognized = const [];
    await pumpApp(tester, b);
    await readPhoto(tester);
    await tapText(tester, '匯入 1 個活動');
    expect(findShown('已匯入 1 個活動'), findsOneWidget);
    expect(b.calendarEvents['grace']!.any((e) => e.title == '受洗'), isTrue);
  });
}
