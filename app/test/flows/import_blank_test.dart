import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';

import '../support/harness.dart';
import '../support/seed.dart';

// 照片上空白的服事項目 (#263), as the preview shows it.

/// 招待 named on the 18th, blank on the 25th and 1 November; 司琴 says 待定.
final rows = [
  {
    'date': '2026-10-18',
    'duties': [
      {
        'role': '司琴',
        'people': ['李美玉'],
      },
      {
        'role': '招待',
        'people': ['陳志豪'],
      },
    ],
  },
  for (final date in ['2026-10-25', '2026-11-01'])
    {
      'date': date,
      'duties': [
        {
          'role': '司琴',
          'people': ['待定'],
        },
        {'role': '招待', 'people': <String>[]},
      ],
    },
];

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(findShown(text).last);
  await tester.tap(findShown(text).last);
  await settle(tester);
}

/// With [saved], the app has 陳志豪 on 招待 on 25 October.
Future<MemoryBackend> previewed(WidgetTester tester, {bool saved = false}) async {
  final b = seededChurch(as: editor);
  if (saved) {
    final day = Day(2026, 10, 25);
    b.rosters['grace']![Roster.idFor('sunday', day)] = Roster(
      type: 'sunday',
      day: day,
      duties: const [
        Duty(role: '招待', people: ['陳志豪'], uids: {'陳志豪': 'hao'}),
      ],
    );
    b.notify();
  }
  await pumpApp(tester, b);
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/rosters/import/sunday');
  await settle(tester);
  await tapText(tester, '進階');
  await tester.enterText(find.byType(TextField), jsonEncode(rows));
  await tester.scrollUntilVisible(find.text('預覽'), 200, scrollable: find.byType(Scrollable).first);
  await tapText(tester, '預覽');
  return b;
}

List<String> rolesOn(MemoryBackend b, Day day) => [
  for (final d in b.rosters['grace']![Roster.idFor('sunday', day)]!.duties) d.role,
];

void main() {
  testWidgets('the blank duty is listed with its days; a ticked day is 待定, the rest are not scheduled', (
    tester,
  ) async {
    final b = await previewed(tester);
    expect(findShown('照片上空白的服事項目'), findsOneWidget);
    expect(findShown('2 天空白，那幾天不排'), findsOneWidget);
    expect(find.textContaining('要確認'), findsNothing);

    await tapText(tester, '2 天空白，那幾天不排');
    expect(findShown('招待空白的日子'), findsOneWidget);
    expect(findShown('要排招待的日子請打勾'), findsOneWidget);
    expect(findShown('不排'), findsNWidgets(2), reason: 'none ticked');
    await tapText(tester, '10月25日 週日');
    expect(findShown('不排'), findsOneWidget);
    await tapText(tester, '完成');
    expect(findShown('1 天待定，1 天不排'), findsOneWidget);

    await tapText(tester, '11月1日 週日');
    expect(findShown('不排'), findsOneWidget, reason: 'the day opened says what is written');
    await tapText(tester, '11月1日 週日');

    await tapText(tester, '匯入 3 天');
    expect(rolesOn(b, Day(2026, 10, 25)), ['司會', '司琴', '招待']);
    expect(rolesOn(b, Day(2026, 11, 1)), ['司會', '司琴']);
  });

  testWidgets("a blank duty's editor offers no removing: taking the row off would schedule it", (tester) async {
    await previewed(tester);
    await tapText(tester, '10月25日 週日');
    await tapText(tester, '招待');
    await tester.pumpAndSettle();
    expect(findShown('編輯服事項目'), findsOneWidget);
    expect(findShown('移除'), findsNothing);
  });

  testWidgets('an editor saved as it was opened writes nothing: whoever the app has stays', (tester) async {
    final b = await previewed(tester, saved: true);
    await tapText(tester, '10月25日 週日');
    await tapText(tester, '招待');
    await tester.pumpAndSettle();
    expect(findShown('陳志豪'), findsWidgets, reason: 'the editor holds who the row shows');
    await tapText(tester, '完成');
    await tapText(tester, '匯入 3 天');
    expect(peopleOn(b, 25, '招待'), ['陳志豪']);
  });

  testWidgets('a row not scheduled saved as it was opened stays not scheduled', (tester) async {
    await previewed(tester);
    await tapText(tester, '10月25日 週日');
    await tapText(tester, '招待');
    await tester.pumpAndSettle();
    await tapText(tester, '完成');
    expect(findShown('2 天空白，那幾天不排'), findsOneWidget);
  });

  testWidgets('every day ticked says so', (tester) async {
    await previewed(tester);
    await tapText(tester, '2 天空白，那幾天不排');
    await tapText(tester, '10月25日 週日');
    await tapText(tester, '11月1日 週日');
    await tapText(tester, '完成');
    expect(findShown('2 天待定'), findsOneWidget);
  });
}
