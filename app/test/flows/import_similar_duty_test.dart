import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';

import '../support/harness.dart';
import '../support/seed.dart';
import 'import_test.dart' show previewPasted, tapImport, tapText;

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
  testWidgets('not answered for them: the button leads to it, nothing applied as read', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    final saved = Map.of(b.rosters['grace']!);
    await previewPasted(tester, [_row('2026-10-18', '招待組')]);
    expect(findShown('建議：招待'), findsOneWidget);
    await tapText(tester, '還有 1 項要確認');
    expect(b.rosters['grace'], saved);
  });

  testWidgets('spaces, width or case apart, it is the duty as set, nothing asked', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await previewPasted(tester, [_row('2026-10-18', '招　待')]);
    expect(findShown('招　待'), findsNothing);
    expect(find.text('還沒對到的服事項目'), findsNothing);
    await tapImport(tester);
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
    expect(findShownContaining('直播音控'), findsOneWidget);
    await tapText(tester, '音控');
    expect(findShown('直播音控'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
