import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';

import '../support/harness.dart';
import '../support/seed.dart';
import 'import_test.dart' show previewPasted, tapText;

// 照片匯入的相近服事項目 (#127). The tests start on Thursday 1 October 2026;
// 主日崇拜 has 司會, 司琴 and 招待.

Map<String, Object> _row(String date, String role, [List<String> people = const ['李美玉']]) => {
  'date': date,
  'duties': [
    {'role': role, 'people': people},
  ],
};

List<String> _rolesOn(MemoryBackend b, int day) => [for (final d in savedDay(b, day).duties) d.role];

void main() {
  testWidgets('one tap renames it on every day; 復原 brings it back', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await previewPasted(tester, [_row('2026-10-18', '招待組'), _row('2026-10-25', '招待組')]);
    expect(findShown('「招待組」都改成「招待」'), findsNWidgets(2));
    expect(findShown('新增「招待組」到主日崇拜的服事項目'), findsNWidgets(2));

    await tapText(tester, '「招待組」都改成「招待」');
    expect(findShown('招待組'), findsNothing);
    expect(findShown('已把 2 天的「招待組」改成「招待」'), findsOneWidget);
    await tapText(tester, '復原');
    expect(findShown('「招待組」都改成「招待」'), findsNWidgets(2));

    await tapText(tester, '「招待組」都改成「招待」');
    await tapText(tester, '套用到服事表');
    expect(_rolesOn(b, 18), ['司會', '司琴', '招待']);
    expect(peopleOn(b, 25, '招待'), ['李美玉']);
    expect(b.services['grace']!.byId('sunday')!.duties, ['司會', '司琴', '招待']);
  });

  testWidgets('not chosen for them: applied as read without a tap', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await previewPasted(tester, [_row('2026-10-18', '招待組')]);
    await tapText(tester, '套用到服事表');
    expect(_rolesOn(b, 18), ['司會', '司琴', '招待', '招待組']);
  });

  testWidgets('one who cannot change the settings has the grey line and the suggestion', (tester) async {
    final b = seededChurch(as: editor);
    await pumpApp(tester, b);
    await previewPasted(tester, [_row('2026-10-18', '招待組')]);
    expect(findShown('未設定的服事項目：招待組'), findsOneWidget);
    expect(findShown('「招待組」都改成「招待」'), findsOneWidget);
    expect(findShown('新增「招待組」到主日崇拜的服事項目'), findsNothing);
  });

  testWidgets('spaces, width or case apart, it is the duty as set, nothing asked', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await previewPasted(tester, [_row('2026-10-18', '招　待')]);
    expect(findShown('招　待'), findsNothing);
    expect(findShownContaining('都改成'), findsNothing);
    await tapText(tester, '套用到服事表');
    expect(peopleOn(b, 18, '招待'), ['李美玉']);
    expect(Roster.idFor('sunday', Day(2026, 10, 18)), isIn(b.rosters['grace']!.keys));
    expect(_rolesOn(b, 18), ['司會', '司琴', '招待']);
  });

  testWidgets('large text and three suggestions: nothing overflows', (tester) async {
    final b = seededChurch()
      ..setServices('grace', [
        sundayService.copyWith(duties: ['音控主手', '音控助手', '直播音控']),
        youthService,
      ]);
    await pumpApp(tester, b);
    await previewPasted(tester, [_row('2026-10-18', '音控')]);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    await settle(tester);
    await tester.scrollUntilVisible(findShown('「音控」都改成「直播音控」'), 100, scrollable: find.byType(Scrollable).first);
    expect(findShown('「音控」都改成「直播音控」'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
