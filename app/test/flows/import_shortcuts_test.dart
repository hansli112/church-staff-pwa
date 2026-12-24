import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/domain/models.dart';

import '../support/harness.dart';
import '../support/seed.dart';
import 'import_events_test.dart' as photo;
import 'import_test.dart' show PhotoPickerFake, openDay, previewPasted;

// 照片匯入預覽的捷徑 (#261): the events hint, one suggestion picked in place,
// and whole names on unchanged duties. 主日崇拜 has 司會, 司琴 and 招待.

Map<String, Object> _row(String date, Map<String, List<String>> duties) => {
  'date': date,
  'duties': [
    for (final MapEntry(:key, :value) in duties.entries) {'role': key, 'people': value},
  ],
};

const _events = [
  {'title': '受洗', 'date': '2026-11-29', 'allDay': true, 'confidence': 'high'},
  {'title': '野餐', 'date': '2026-11-28', 'allDay': true, 'confidence': 'high'},
];

// 同工 whose names the photo gets a character wrong.
const _xin = Member(uid: 'xin', name: '高怡心');
const _en = Member(uid: 'en', name: '賴瑞翔');
const _li = Member(uid: 'li', name: '李惠君');
const _lu = Member(uid: 'lu', name: '呂惠君');

final _misread = [
  _row('2026-10-18', {
    '司琴': ['怡欣'],
    '招待': ['瑞祥', '惠君'],
  }),
];

Finder _pick(String name) => find.widgetWithText(RowButton, '選$name');

Finder _button(String label) => find.widgetWithText(FilledButton, label);

/// Several Sundays, so the events are below the screen.
final _days = [
  for (final date in ['2026-10-18', '2026-10-25', '2026-11-01', '2026-11-08', '2026-11-15', '2026-11-22'])
    _row(date, {
      '司琴': ['李美玉'],
      '招待': ['甲$date', '乙$date'],
    }),
];

void main() {
  group('the events hint', () {
    final oldPicker = ImagePickerPlatform.instance;
    setUp(() => ImagePickerPlatform.instance = PhotoPickerFake());
    tearDown(() => ImagePickerPlatform.instance = oldPicker);

    testWidgets('says how many, and leads to them', (tester) async {
      final b = photo.church(events: _events)..recognized = _days;
      await pumpApp(tester, b);
      await photo.readPhoto(tester);
      expect(findShown('讀到 2 個活動'), findsOneWidget);
      expect(find.text('受洗').hitTestable(), findsNothing);
      await tester.tap(findShown('讀到 2 個活動'));
      await settle(tester);
      expect(find.text('受洗').hitTestable(), findsOneWidget);
      expect(find.text('活動　已選 2 個').hitTestable(), findsOneWidget);
    });

    testWidgets('jumps at once when motion is reduced', (tester) async {
      final b = photo.church(events: _events)..recognized = _days;
      await pumpApp(tester, b);
      await photo.readPhoto(tester);
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await tester.pump();
      await tester.tap(findShown('讀到 2 個活動'));
      await tester.pump();
      await tester.pump();
      expect(find.text('受洗').hitTestable(), findsOneWidget);
    });

    testWidgets('no events read: no row', (tester) async {
      final b = photo.church(events: const []);
      await pumpApp(tester, b);
      await photo.readPhoto(tester);
      expect(findShownContaining('讀到'), findsNothing);
      expect(find.text('要套用的變更'), findsOneWidget);
    });
  });

  group('one suggestion', () {
    Future<void> open(WidgetTester tester, {List<Object>? rows, List<Member>? extra}) async {
      await pumpApp(
        tester,
        seededChurch(extra: extra ?? [_xin, _en, _li, _lu]),
      );
      await previewPasted(tester, rows ?? _misread);
    }

    testWidgets('waits to be picked: nothing applied by itself', (tester) async {
      await open(tester);
      expect(_pick('高怡心'), findsOneWidget);
      expect(_pick('賴瑞翔'), findsOneWidget);
      expect(_button('還有 3 項要確認'), findsOneWidget);
    });

    testWidgets('picked in place, said with 復原', (tester) async {
      await open(tester);
      await tester.tap(_pick('高怡心'));
      await settle(tester);
      expect(_pick('高怡心'), findsNothing);
      expect(_button('還有 2 項要確認'), findsOneWidget);
      expect(findShown('已把「怡欣」改成「高怡心」'), findsOneWidget);
      expect(find.text('已對到'), findsOneWidget);
      await tester.tap(find.text('復原'));
      await settle(tester);
      expect(_pick('高怡心'), findsOneWidget);
      expect(_button('還有 3 項要確認'), findsOneWidget);
    });

    testWidgets('the rest of the row still asks who', (tester) async {
      await open(tester);
      await tester.tap(find.text('怡欣'));
      await settle(tester);
      expect(findShown('「怡欣」是誰'), findsOneWidget);
    });

    testWidgets('two suggestions: no button', (tester) async {
      await open(tester);
      expect(findShown('建議：李惠君、呂惠君'), findsOneWidget);
      expect(find.byType(RowButton), findsNWidgets(2));
    });

    testWidgets('a second tap while the rows move picks and opens nothing', (tester) async {
      await open(tester);
      final at = tester.getCenter(_pick('高怡心'));
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 100));
      // 瑞祥 has moved up under the finger.
      expect(tester.getCenter(_pick('賴瑞翔')), at);
      await tester.tapAt(at);
      await settle(tester);
      expect(find.byType(BottomSheet), findsNothing);
      expect(_button('還有 2 項要確認'), findsOneWidget);
      // Then as usual.
      await tester.tap(_pick('賴瑞翔'));
      await settle(tester);
      expect(_button('還有 1 項要確認'), findsOneWidget);
    });

    testWidgets('the other buttons do not grey while the rows move', (tester) async {
      await open(tester);
      await tester.tap(_pick('高怡心'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.widget<RowButton>(_pick('賴瑞翔')).onPressed, isNotNull);
      await settle(tester);
    });

    testWidgets('a small pill with a full tap target, rows apart', (tester) async {
      await open(tester);
      final button = _pick('高怡心');
      final pill = find.descendant(of: button, matching: find.byType(Material));
      expect(tester.getSize(pill).height, 36);
      expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(find.ancestor(of: button, matching: find.byType(ListRow))).height, 52);
      final style = tester.renderObject<RenderParagraph>(findShown('選高怡心')).text.style!;
      expect(style.fontSize, 15);
      expect(style.fontWeight, FontWeight.w600);
    });

    testWidgets('a duty with one near name too', (tester) async {
      await open(
        tester,
        rows: [
          _row('2026-10-18', {
            '招待組': ['李美玉'],
          }),
        ],
      );
      await tester.tap(_pick('招待'));
      await settle(tester);
      expect(find.text('還沒對到的服事項目'), findsNothing);
      expect(findShown('已把 1 天的「招待組」改成「招待」'), findsOneWidget);
      await tester.tap(find.text('復原'));
      await settle(tester);
      expect(_pick('招待'), findsOneWidget);
    });

    testWidgets('390 wide, large text, a long name: nothing overflows, both readable', (tester) async {
      const long = Member(uid: 'long', name: 'Bartholomew Alexander Montgomery');
      await open(
        tester,
        extra: [long],
        rows: [
          _row('2026-10-18', {
            '司琴': ['Bartholomew Alexander Montgomerx'],
          }),
        ],
      );
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await settle(tester);
      final button = find.byType(RowButton);
      await tester.ensureVisible(button);
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(tester.getSize(button).height, greaterThanOrEqualTo(44));
      expect(tester.getSize(button).width, lessThanOrEqualTo(390 / 2));
      final name = tester.getSize(findShown('Bartholomew Alexander Montgomerx'));
      expect(name.width, greaterThanOrEqualTo(80));
      expect(
        find.bySemanticsLabel('「Bartholomew Alexander Montgomerx」選Bartholomew Alexander Montgomery'),
        findsOneWidget,
      );
    });
  });

  testWidgets('a duty the photo leaves as it is shows whole names; a name not matched yet, as written', (tester) async {
    await pumpApp(tester, seededChurch());
    await previewPasted(tester, [
      // 10/4 as saved, its names short; 高大明 is nobody here.
      _row('2026-10-04', {
        '司琴': ['美玉'],
        '招待': ['志豪', '美玉'],
        '司會': ['高大明'],
      }),
    ]);
    await openDay(tester, '10月4日 週日');
    for (final (duty, names) in [('司琴', '李美玉'), ('招待', '陳志豪、李美玉')]) {
      final row = find.ancestor(of: find.text(duty), matching: find.byType(InkWell)).first;
      await tester.ensureVisible(row);
      await settle(tester);
      expect(
        find.descendant(of: row, matching: find.text(names)),
        findsOneWidget,
        reason: duty,
      );
    }
    expect(find.text('高大明', skipOffstage: false), findsWidgets);
  });

  testWidgets('a date read twice: the row to fix shows the photo\'s words, not the other row\'s people', (
    tester,
  ) async {
    await pumpApp(tester, seededChurch());
    await previewPasted(tester, [
      _row('2026-10-04', {
        '司琴': ['美玉'],
      }),
      _row('2026-10-04', {
        '司琴': ['怡欣'],
      }),
    ]);
    // The row to fix is open, the other closed.
    expect(find.text('怡欣', skipOffstage: false), findsWidgets);
    expect(find.text('李美玉', skipOffstage: false), findsNothing);
  });
}
