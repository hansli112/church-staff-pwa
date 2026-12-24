import 'dart:async';
import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/features/rosters/photo_zoom.dart';
import 'package:martha/state/providers.dart';
import 'package:martha/state/shared_import.dart';

import '../support/harness.dart';
import '../support/seed.dart';
import '../support/shared_images.dart';
import 'import_events_test.dart' as photo_events;
import 'import_test.dart' show agreedChurch, back, go, openDay, PhotoPickerFake, previewPasted, tapImport, tapText;
import 'shared_import_test.dart' show shareTo;

// 照片匯入的確認流程 (#252). The tests start on Thursday 1 October 2026;
// 主日崇拜 has 司會, 司琴 and 招待.

Map<String, Object> _row(String date, Map<String, List<String>> duties) => {
  'date': date,
  'duties': [
    for (final MapEntry(:key, :value) in duties.entries) {'role': key, 'people': value},
  ],
};

List<String> _rolesOn(MemoryBackend b, int day) => [for (final d in savedDay(b, day).duties) d.role];

Finder _sheet(String text) => find.descendant(of: find.byType(BottomSheet), matching: findShown(text));

/// 安排服事 under the import page, as the app opens it, then [rows] pasted
/// and previewed.
Future<void> _previewOver(WidgetTester tester, List<Object> rows) async {
  await go(tester, '/rosters');
  unawaited(GoRouter.of(tester.element(find.byType(Scaffold).first)).push('/rosters/import/sunday'));
  await settle(tester);
  await tapText(tester, '進階');
  await tester.ensureVisible(find.byType(TextField).last);
  await tester.pump();
  await tester.enterText(find.byType(TextField), jsonEncode(rows));
  await tester.scrollUntilVisible(find.text('預覽'), 200, scrollable: find.byType(Scrollable).first);
  await tapText(tester, '預覽');
}

/// Two fingers put down [from] each side of [at], moved to [to] and lifted
/// after resting, so nothing glides.
Future<void> _pinch(WidgetTester tester, Offset at, {required double from, required double to}) async {
  final left = await tester.startGesture(at - Offset(from, 0), pointer: 7);
  final right = await tester.startGesture(at + Offset(from, 0), pointer: 8);
  // Small steps: one finger moves before the other, which shifts the middle.
  for (var i = 1; i <= 80; i++) {
    final half = from + (to - from) * i / 80;
    await left.moveTo(at - Offset(half, 0), timeStamp: Duration(milliseconds: 10 * i));
    await right.moveTo(at + Offset(half, 0), timeStamp: Duration(milliseconds: 10 * i));
    await tester.pump(const Duration(milliseconds: 10));
  }
  await left.up(timeStamp: const Duration(seconds: 2));
  await right.up(timeStamp: const Duration(seconds: 2));
  await settle(tester);
}

Future<void> _push(WidgetTester tester, String location) async {
  unawaited(GoRouter.of(tester.element(find.byType(Scaffold).first)).push(location));
  await settle(tester);
}

Finder get _preview => find.descendant(of: find.byType(AppBar), matching: find.text('預覽'));

/// The circle of a row reading [label] to screen readers, ticked or not.
bool _ticked(WidgetTester tester, String label) => tester
    .widget<Semantics>(find.byWidgetPredicate((w) => w is Semantics && w.properties.label == label).first)
    .properties
    .checked!;

void main() {
  group('a duty the service lacks', () {
    final rows = [
      _row('2026-10-18', {
        '招待組': ['李美玉'],
      }),
      _row('2026-10-25', {
        '招待組': ['陳志豪'],
      }),
    ];

    testWidgets('asked once at the top, its pick on every day, and 復原', (tester) async {
      await pumpApp(tester, seededChurch());
      await previewPasted(tester, rows);
      expect(find.text('還沒對到的服事項目'), findsOneWidget);
      expect(find.widgetWithText(ListRow, '招待組'), findsOneWidget);
      expect(findShown('選招待'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, '還有 1 項要確認'), findsOneWidget);

      await tapText(tester, '招待組');
      expect(findShown('「招待組」是哪一項'), findsOneWidget);
      expect(_sheet('建議'), findsOneWidget);
      expect(_sheet('其他服事項目'), findsOneWidget);
      expect(_sheet('新增「招待組」到主日崇拜的服事項目'), findsOneWidget);
      expect(_sheet('只在這幾天加「招待組」'), findsOneWidget);
      await tester.tap(_sheet('招待'));
      await settle(tester);
      expect(find.text('還沒對到的服事項目'), findsNothing);
      expect(findShown('已把 2 天的「招待組」改成「招待」'), findsOneWidget);
      await tapText(tester, '復原');
      expect(find.text('還沒對到的服事項目'), findsOneWidget);
    });

    testWidgets('changed from the matched list, applied as the last answer', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await previewPasted(tester, rows);
      await tapText(tester, '招待組');
      await tester.tap(_sheet('招待'));
      await settle(tester);
      await tapText(tester, '已對到');
      await tapText(tester, '照片上寫「招待組」');
      await tester.tap(_sheet('司琴'));
      await settle(tester);
      expect(find.widgetWithText(FilledButton, '匯入 2 天'), findsOneWidget);
      await tapImport(tester);
      expect(peopleOn(b, 18, '司琴'), ['李美玉']);
      expect(peopleOn(b, 25, '司琴'), ['陳志豪']);
      expect(b.services['grace']!.byId('sunday')!.duties, ['司會', '司琴', '招待']);
    });

    testWidgets('only on these days: kept as written, settings untouched', (tester) async {
      final b = seededChurch(as: editor);
      await pumpApp(tester, b);
      await previewPasted(tester, rows);
      await tapText(tester, '招待組');
      expect(_sheet('新增「招待組」到主日崇拜的服事項目'), findsNothing, reason: 'cannot change the settings');
      await tester.tap(_sheet('只在這幾天加「招待組」'));
      await settle(tester);
      expect(find.text('還沒對到的服事項目'), findsNothing);
      await tapImport(tester);
      expect(_rolesOn(b, 18), ['司會', '司琴', '招待', '招待組']);
      expect(b.services['grace']!.byId('sunday')!.duties, ['司會', '司琴', '招待']);
    });

    testWidgets('added to the service, at once while the server is slow, and 復原', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await previewPasted(tester, rows);
      b.writeHeld = Completer();
      await tapText(tester, '招待組');
      await tester.tap(_sheet('新增「招待組」到主日崇拜的服事項目'));
      await settle(tester);
      expect(find.text('還沒對到的服事項目'), findsNothing);
      expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, '匯入 2 天')).onPressed, isNotNull);
      expect(findShown('已新增「招待組」到主日崇拜的服事項目'), findsOneWidget);
      b.writeHeld!.complete();
      await settle(tester);
      expect(b.services['grace']!.byId('sunday')!.duties, contains('招待組'));
      await tapText(tester, '復原');
      expect(b.services['grace']!.byId('sunday')!.duties, isNot(contains('招待組')));
      expect(find.text('還沒對到的服事項目'), findsOneWidget);
    });

    testWidgets('edited as JSON after the answer, then answered again: it follows', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await previewPasted(tester, rows);
      await tapText(tester, '招待組');
      await tester.tap(_sheet('招待'));
      await settle(tester);
      await tester.tap(find.byTooltip('編輯 JSON'));
      await settle(tester);
      final field = find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField));
      final text = tester.widget<TextField>(field).controller!.text;
      await tester.enterText(field, text.replaceFirst('陳志豪', '王牧師'));
      await tester.tap(_sheet('完成'));
      await settle(tester);
      await tapText(tester, '已對到');
      await tapText(tester, '照片上寫「招待組」');
      await tester.tap(_sheet('司琴'));
      await settle(tester);
      await tapImport(tester);
      expect(peopleOn(b, 18, '司琴'), ['李美玉']);
      expect(peopleOn(b, 25, '司琴'), ['王牧師']);
    });
  });

  group('what comes first', () {
    // 10/11 has 王牧師 on 司會 saved, 李美玉 on 招待.
    final rows = [
      _row('2026-10-11', {
        '司會': ['陳志豪'],
        '招待': ['李美玉'],
      }),
      _row('2026-10-18', {
        '司琴': ['吳小芬'],
      }),
    ];

    testWidgets('names, then who is replaced, then one closed line per day', (tester) async {
      await pumpApp(tester, seededChurch());
      await previewPasted(tester, rows);
      double top(String text) => tester.getTopLeft(find.text(text).first).dy;
      expect(top('還沒對到的名字'), lessThan(top('會取代原本排的人')));
      expect(top('會取代原本排的人'), lessThan(top('要套用的變更')));
      expect(findShown('司會：王牧師 → 陳志豪'), findsOneWidget);
      expect(find.widgetWithText(ListRow, '日期'), findsNothing);
    });

    testWidgets('unticked above is unticked in the day, and back', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await previewPasted(tester, [rows.first]);
      await tester.tap(find.bySemanticsLabel('套用司會的變更'));
      await settle(tester);
      expect(_ticked(tester, '套用司會的變更'), isFalse);
      await tester.tap(find.text('10月11日 週日').last);
      await settle(tester);
      final both = find.byWidgetPredicate((w) => w is Semantics && w.properties.label == '套用司會的變更');
      expect([for (final s in tester.widgetList<Semantics>(both)) s.properties.checked], [false, false]);
      await tester.ensureVisible(both.last);
      await tester.tap(both.last);
      await settle(tester);
      expect([for (final s in tester.widgetList<Semantics>(both)) s.properties.checked], [true, true]);
    });

    testWidgets('a new day\'s one duty unticked: the day\'s circle is too', (tester) async {
      await pumpApp(tester, seededChurch());
      await previewPasted(tester, [rows.last]);
      await openDay(tester, '10月18日 週日');
      await tester.ensureVisible(find.bySemanticsLabel('套用司琴的變更'));
      await tester.tap(find.bySemanticsLabel('套用司琴的變更'));
      await settle(tester);
      expect(_ticked(tester, '10月18日 週日'), isFalse);
      await tester.tap(find.bySemanticsLabel('10月18日 週日'));
      await settle(tester);
      expect(_ticked(tester, '套用司琴的變更'), isTrue);
    });
  });

  group('asking who', () {
    testWidgets('臨時排 is above 所有同工, saying it adds nobody', (tester) async {
      await pumpApp(tester, seededChurch());
      await previewPasted(tester, [
        _row('2026-10-18', {
          '司琴': ['線上連線'],
        }),
      ]);
      await tapText(tester, '線上連線');
      final once = tester.getTopLeft(_sheet('臨時排「線上連線」')).dy;
      expect(once, lessThan(tester.getTopLeft(_sheet('所有同工')).dy));
      expect(_sheet('只寫名字，不會新增同工'), findsOneWidget);
    });

    testWidgets('找不到的都新增成同工 counts only those with nobody close, each to be left out', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await previewPasted(tester, [
        _row('2026-10-18', {
          '司琴': ['陳志鈞'],
          '招待': ['吳小芬', '線上連線'],
        }),
      ]);
      expect(find.widgetWithText(ListRow, '陳志鈞'), findsOneWidget);
      await tapText(tester, '找不到的都新增成同工');
      expect(findShown('新增 2 位同工'), findsOneWidget);
      expect(_sheet('陳志鈞'), findsNothing);
      await tester.tap(_sheet('線上連線'));
      await settle(tester);
      expect(findShown('新增 1 位同工'), findsOneWidget);
      await tapText(tester, '新增');
      expect([for (final p in b.pendingMembers['grace']!.values) p.name], ['吳小芬']);
      await tapText(tester, '已對到');
      expect(find.widgetWithText(ListRow, '新增同工'), findsOneWidget);
    });
  });

  group('left before importing', () {
    final rows = [
      _row('2026-10-18', {
        '司琴': ['吳小芬'],
      }),
      _row('2026-10-25', {
        '司琴': ['李美玉'],
      }),
    ];

    testWidgets('not asked; the page under says so, 繼續 goes on', (tester) async {
      await pumpApp(tester, seededChurch());
      await _previewOver(tester, rows);
      await back(tester);
      expect(find.byType(Dialog), findsNothing);
      expect(_preview, findsNothing);
      expect(findShown('照片匯入還沒完成'), findsOneWidget);
      await tapText(tester, '繼續');
      expect(_preview, findsOneWidget);
      expect(find.widgetWithText(ListRow, '吳小芬'), findsOneWidget);
    });

    testWidgets('opened again: the row to go on with it, and what is left of it', (tester) async {
      await pumpApp(tester, seededChurch());
      await _previewOver(tester, rows);
      await back(tester);
      await _push(tester, '/rosters/import/sunday');
      expect(_preview, findsNothing);
      expect(findShown('10月18日–10月25日 · 還有 1 項要確認'), findsOneWidget);
      await tapText(tester, '繼續上次的匯入');
      expect(_preview, findsOneWidget);
    });

    testWidgets('imported: nothing is left to go on with', (tester) async {
      await pumpApp(tester, seededChurch());
      await _previewOver(tester, [rows.last]);
      await tapImport(tester);
      expect(findShown('照片匯入還沒完成'), findsNothing);
      await _push(tester, '/rosters/import/sunday');
      expect(findShown('繼續上次的匯入'), findsNothing);
      expect(_preview, findsNothing);
    });

    testWidgets('another church opened: nothing of it is there, nor back in this one', (tester) async {
      final b = seededChurch();
      b.addChurch('另一間教會', id: 'other');
      b.setServices('other', const [sundayService]);
      b.addMember('other', pastor);
      await pumpApp(tester, b);
      await _previewOver(tester, rows);
      await back(tester);
      final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
      for (final church in ['other', 'grace']) {
        container.read(selectedChurchProvider.notifier).select(church);
        await settle(tester);
        await go(tester, '/rosters');
        await _push(tester, '/rosters/import/sunday');
        expect(findShown('繼續上次的匯入'), findsNothing, reason: church);
        expect(_preview, findsNothing, reason: church);
        await back(tester);
      }
    });

    testWidgets('another church opened on the page: said on it', (tester) async {
      final b = seededChurch();
      b.addChurch('另一間教會', id: 'other');
      b.setServices('other', const [sundayService]);
      b.addMember('other', pastor);
      await pumpApp(tester, b);
      await _previewOver(tester, rows);
      final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
      container.read(selectedChurchProvider.notifier).select('other');
      await settle(tester);
      expect(_preview, findsNothing);
      expect(findShown('教會或帳號已切換，請重新匯入'), findsOneWidget);
    });

    testWidgets('shared images: back keeps the draft, the photo with it', (tester) async {
      final b = seededChurch(as: editor)..recognized = [rows.first];
      b.users[editor.uid] = b.users[editor.uid]!.copyWith(photoAiConsent: true);
      final phone = FakeSharedImages(sharedBatch());
      await pumpApp(tester, b, overrides: [sharedImagesProvider.overrideWithValue(phone)]);
      await tapText(tester, '辨識');
      expect(_preview, findsOneWidget);
      await back(tester);
      expect(findShown('照片匯入還沒完成'), findsOneWidget);
      await tapText(tester, '繼續');
      expect(_preview, findsOneWidget);
      await tapText(tester, '照片');
      expect(find.byType(PhotoZoom), findsOneWidget);
    });
  });

  group('the photo', () {
    Future<void> read(WidgetTester tester, {Future<void>? until}) async {
      final old = ImagePickerPlatform.instance;
      ImagePickerPlatform.instance = PhotoPickerFake(bytes: pngBytes);
      addTearDown(() => ImagePickerPlatform.instance = old);
      final b = agreedChurch()
        ..recognizing = until
        ..recognized = [
          _row('2026-10-18', {
            '司琴': ['李美玉'],
          }),
        ];
      await pumpApp(tester, b);
      await go(tester, '/rosters/import/sunday');
      await tapText(tester, '選照片');
    }

    testWidgets('照片 shows it whole, to be zoomed, and back returns to the preview', (tester) async {
      await read(tester);
      await tapText(tester, '照片');
      final viewer = find.byType(PhotoZoom);
      expect(viewer, findsOneWidget);
      expect(tester.widget<Image>(find.descendant(of: viewer, matching: find.byType(Image))).fit, BoxFit.contain);
      await back(tester);
      expect(_preview, findsOneWidget);
    });

    testWidgets('two fingers zoom about the point between them, one drags it, never off the screen', (tester) async {
      await read(tester);
      await tapText(tester, '照片');
      final whole = tester.getRect(find.byType(Image));
      final at = whole.center - const Offset(60, 40);

      await _pinch(tester, at, from: 40, to: 120);
      final zoomed = tester.getRect(find.byType(Image));
      final scale = zoomed.width / whole.width;
      expect(scale, greaterThan(1.5));
      // What was between the fingers still is.
      expect((at - zoomed.topLeft) / scale, offsetMoreOrLessEquals(at - whole.topLeft, epsilon: 1));

      await tester.dragFrom(whole.center, const Offset(50, 30));
      await settle(tester);
      expect(tester.getRect(find.byType(Image)).left, greaterThan(zoomed.left));

      await tester.dragFrom(whole.center, const Offset(5000, 5000));
      await settle(tester);
      expect(tester.getRect(find.byType(Image)).topLeft, offsetMoreOrLessEquals(whole.topLeft, epsilon: 0.01));
      await tester.dragFrom(whole.center, const Offset(-9000, -9000));
      await settle(tester);
      expect(tester.getRect(find.byType(Image)).bottomRight, offsetMoreOrLessEquals(whole.bottomRight, epsilon: 0.01));
    });

    testWidgets('zoomed no further than 8 times, nor smaller than it is', (tester) async {
      await read(tester);
      await tapText(tester, '照片');
      final whole = tester.getRect(find.byType(Image));
      for (var i = 0; i < 3; i++) {
        await _pinch(tester, whole.center, from: 20, to: 180);
      }
      expect(tester.getRect(find.byType(Image)).width, moreOrLessEquals(whole.width * 8));
      for (var i = 0; i < 4; i++) {
        await _pinch(tester, whole.center, from: 180, to: 20);
      }
      expect(tester.getRect(find.byType(Image)), rectMoreOrLessEquals(whole, epsilon: 0.01));
    });

    testWidgets('a mouse wheel zooms about the pointer', (tester) async {
      await read(tester);
      await tapText(tester, '照片');
      final whole = tester.getRect(find.byType(Image));
      final at = whole.center - const Offset(60, 40);
      final mouse = TestPointer(1, PointerDeviceKind.mouse)..hover(at);

      await tester.sendEventToBinding(mouse.scroll(const Offset(0, -200)));
      await tester.pump();
      final zoomed = tester.getRect(find.byType(Image));
      final scale = zoomed.width / whole.width;
      // 200 of the wheel is e times.
      expect(scale, moreOrLessEquals(2.718, epsilon: 0.001));
      expect((at - zoomed.topLeft) / scale, offsetMoreOrLessEquals(at - whole.topLeft, epsilon: 0.01));
    });

    testWidgets('a trackpad scroll moves it and does not zoom', (tester) async {
      await read(tester);
      await tapText(tester, '照片');
      await _pinch(tester, tester.getCenter(find.byType(Image)), from: 40, to: 120);
      final zoomed = tester.getRect(find.byType(Image));
      final pad = TestPointer(1, PointerDeviceKind.trackpad)..hover(const Offset(200, 400));

      await tester.sendEventToBinding(pad.scroll(const Offset(30, 50)));
      await tester.pump();
      final moved = tester.getRect(find.byType(Image));
      expect(moved.size, zoomed.size);
      expect(moved.topLeft, offsetMoreOrLessEquals(zoomed.topLeft - const Offset(30, 50), epsilon: 0.01));
    });

    testWidgets('flung while zoomed it glides on, and stops at the edge', (tester) async {
      await read(tester);
      await tapText(tester, '照片');
      final whole = tester.getRect(find.byType(Image));
      await _pinch(tester, whole.center, from: 20, to: 180);

      await tester.flingFrom(whole.center, const Offset(60, 0), 600);
      final released = tester.getRect(find.byType(Image)).left;
      await tester.pumpAndSettle();
      final rested = tester.getRect(find.byType(Image));
      expect(rested.left, greaterThan(released + 20));
      expect(rested.left, lessThan(whole.left));

      // A fling has a top speed: two of them reach the edge.
      for (var i = 0; i < 2; i++) {
        await tester.flingFrom(whole.center, const Offset(300, 0), 20000);
        await tester.pumpAndSettle();
      }
      expect(tester.getRect(find.byType(Image)).left, moreOrLessEquals(whole.left, epsilon: 0.01));
    });

    testWidgets('none for pasted JSON', (tester) async {
      await pumpApp(tester, seededChurch());
      await previewPasted(tester, [
        _row('2026-10-18', {
          '司琴': ['李美玉'],
        }),
      ]);
      expect(findShown('照片'), findsNothing);
    });

    testWidgets('while it is read it is not cropped', (tester) async {
      final reading = Completer<void>();
      await read(tester, until: reading.future);
      expect(tester.widget<Image>(find.byType(Image)).fit, isNot(BoxFit.cover));
      reading.complete();
      await settle(tester);
    });
  });

  testWidgets('390 wide, five Sundays and three-character names: none cut', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    tester.view.physicalSize = const Size(390 * 3, 852 * 3);
    await previewPasted(tester, [
      for (final day in ['01', '08', '15', '22', '29'])
        _row('2026-11-$day', {
          '司琴': ['陳志豪', '李美玉', '吳小芬'],
          '招待組': ['張大衛', '周大衛'],
        }),
    ]);
    void whole() {
      for (final p in tester.renderObjectList<RenderParagraph>(find.byType(RichText))) {
        expect(p.didExceedMaxLines, isFalse, reason: p.text.toPlainText());
      }
      expect(tester.takeException(), isNull);
    }

    expect(find.widgetWithText(ListRow, '吳小芬'), findsOneWidget);
    whole();
    await tester.scrollUntilVisible(find.text('11月1日 週日'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('11月1日 週日'));
    await settle(tester);
    await tester.scrollUntilVisible(find.text('陳志豪、李美玉、吳小芬'), 100, scrollable: find.byType(Scrollable).first);
    expect(tester.getRect(find.text('陳志豪、李美玉、吳小芬')).right, lessThanOrEqualTo(390 - 16));
    whole();
  });

  group('不匯入 a duty', () {
    // 聖餐 is written nowhere but under 備註; 10/25 has nothing else.
    final rows = [
      _row('2026-10-18', {
        '司琴': ['李美玉'],
        '備註': ['聖餐'],
      }),
      _row('2026-10-25', {
        '備註': ['陳志豪'],
      }),
    ];
    const header = '不匯入的服事項目';

    Future<void> skip(WidgetTester tester, [String role = '備註']) async {
      await tapText(tester, role);
      await tester.tap(_sheet('不匯入「$role」'));
      await settle(tester);
    }

    testWidgets('once for every day: not asked, not written, its names not either', (tester) async {
      final b = seededChurch(as: editor);
      await pumpApp(tester, b);
      await previewPasted(tester, rows);
      expect(find.widgetWithText(FilledButton, '還有 2 項要確認'), findsOneWidget);
      await skip(tester);
      expect(findShown('2 天的「備註」都不匯入'), findsOneWidget);
      expect(find.text('還沒對到的服事項目'), findsNothing);
      expect(find.text('聖餐'), findsNothing);
      expect(find.text(header), findsOneWidget);
      // 10/25 comes to nothing: no circle.
      expect(find.text('安排沒有變更'), findsOneWidget);
      expect(find.bySemanticsLabel('10月25日 週日'), findsNothing);
      await tapImport(tester);
      expect(findShown('已匯入 1 天'), findsOneWidget);
      expect(_rolesOn(b, 18), isNot(contains('備註')));
      expect(b.rosters['grace']!.keys, isNot(contains(contains('2026-10-25'))));
    });

    testWidgets('復原 asks about it again', (tester) async {
      await pumpApp(tester, seededChurch());
      await previewPasted(tester, rows);
      await skip(tester);
      await tapText(tester, '復原');
      expect(find.text('還沒對到的服事項目'), findsOneWidget);
      expect(find.text(header), findsNothing);
      expect(find.text('聖餐'), findsOneWidget);
    });

    testWidgets('picked again from its list, as one of the service\'s', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await previewPasted(tester, [rows.last]);
      await skip(tester);
      expect(find.widgetWithText(FilledButton, '匯入 0 天'), findsOneWidget);
      await tapText(tester, '備註');
      await tester.tap(_sheet('招待'));
      await settle(tester);
      expect(find.text(header), findsNothing);
      await tapImport(tester);
      expect(peopleOn(b, 25, '招待'), ['陳志豪']);
    });

    testWidgets('still so in the draft gone on with', (tester) async {
      await pumpApp(tester, seededChurch());
      await _previewOver(tester, rows);
      await skip(tester);
      await back(tester);
      await tapText(tester, '繼續');
      expect(find.text(header), findsOneWidget);
      expect(find.text('聖餐'), findsNothing);
      expect(find.widgetWithText(FilledButton, '匯入 1 天'), findsOneWidget);
    });

    testWidgets('a whole day ticked again ticks what of it is not imported too', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await previewPasted(tester, [
        _row('2026-10-18', {
          '備註': ['陳志豪'],
          '司琴': ['李美玉'],
        }),
        _row('2026-10-25', {
          '備註': ['陳志豪'],
        }),
      ]);
      final day = find.bySemanticsLabel('10月18日 週日');
      Future<void> tickDay() async {
        await tester.ensureVisible(day);
        await tester.tap(day);
        await settle(tester);
      }

      await tickDay();
      await skip(tester);
      await tickDay();
      await tapText(tester, '備註');
      await tester.tap(_sheet('招待'));
      await settle(tester);
      await tapImport(tester);
      expect(peopleOn(b, 18, '招待'), ['陳志豪']);
    });

    testWidgets('put on a day again by hand: one of it, to be asked about', (tester) async {
      await pumpApp(tester, seededChurch());
      await previewPasted(tester, [rows.first]);
      await skip(tester);
      await openDay(tester, '10月18日 週日');
      await tapText(tester, '新增服事項目');
      await tester.enterText(find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField)), '備註');
      await tester.tap(_sheet('完成'));
      await settle(tester);
      expect(find.textContaining('處要修'), findsNothing);
      expect(find.text('還沒對到的服事項目'), findsOneWidget);
    });

    testWidgets('390 wide, a long name: none of it cut', (tester) async {
      const long = '直播字幕與簡報播放支援同工（第二堂加開時段）';
      await pumpApp(tester, seededChurch());
      tester.view.physicalSize = const Size(390 * 3, 852 * 3);
      await previewPasted(tester, [
        for (final day in ['01', '08', '15', '22', '29'])
          _row('2026-11-$day', {
            long: ['李美玉'],
          }),
      ]);
      // The sheet's title is one line, as every sheet's: the rows under it
      // have the name whole.
      void whole() {
        for (final p in tester.renderObjectList<RenderParagraph>(find.byType(RichText))) {
          if (p.text.toPlainText() == '「$long」是哪一項') continue;
          expect(p.didExceedMaxLines, isFalse, reason: p.text.toPlainText());
        }
        expect(tester.takeException(), isNull);
      }

      await tapText(tester, long);
      await tester.ensureVisible(_sheet('不匯入「$long」'));
      await tester.pump();
      whole();
      await tester.tap(_sheet('不匯入「$long」'));
      await settle(tester);
      expect(findShown('5 天的「$long」都不匯入'), findsOneWidget);
      expect(findShown(long), findsOneWidget);
      whole();
    });
  });

  group('left while it is writing', () {
    final rows = [
      _row('2026-10-18', {
        '司琴': ['李美玉'],
      }),
    ];
    final resume = findShown('繼續上次的匯入');

    Future<MemoryBackend> leftWriting(WidgetTester tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await _previewOver(tester, rows);
      b.writeHeld = Completer();
      await tapImport(tester);
      await back(tester);
      expect(findShown('照片匯入還沒完成'), findsNothing);
      await _push(tester, '/rosters/import/sunday');
      expect(resume, findsNothing);
      expect(_preview, findsNothing);
      await back(tester);
      return b;
    }

    testWidgets('written: said with its 復原, and nothing to go on with', (tester) async {
      final b = await leftWriting(tester);
      b.writeHeld!.complete();
      await settle(tester);
      expect(findShown('已匯入 1 天'), findsOneWidget);
      expect(peopleOn(b, 18, '司琴'), ['李美玉']);
      await tapText(tester, '復原');
      expect(b.rosters['grace']!.keys, isNot(contains(contains('2026-10-18'))));
      await _push(tester, '/rosters/import/sunday');
      expect(resume, findsNothing);
      expect(_preview, findsNothing);
    });

    testWidgets('refused: said, and the draft is there to go on with', (tester) async {
      final b = await leftWriting(tester);
      b.failNextWrite = Exception('refused');
      b.writeHeld!.complete();
      await settle(tester);
      expect(findShown('沒有儲存成功，請檢查網路後再試一次'), findsOneWidget);
      await _push(tester, '/rosters/import/sunday');
      expect(resume, findsOneWidget);
    });

    /// The write lands with images shared meanwhile up over the page.
    Future<FakeSharedImages> sharedMeanwhile(WidgetTester tester) async {
      final b = seededChurch(as: editor)..recognized = [rows.first];
      b.users[editor.uid] = b.users[editor.uid]!.copyWith(photoAiConsent: true);
      final phone = FakeSharedImages();
      await pumpApp(tester, b, overrides: [sharedImagesProvider.overrideWithValue(phone)]);
      await _previewOver(tester, rows);
      b.writeHeld = Completer();
      await tapImport(tester);
      await shareTo(tester, phone, sharedBatch());
      b.writeHeld!.complete();
      await settle(tester);
      expect(findShown('已匯入 1 天'), findsOneWidget);
      expect(phone.batch, isNotNull, reason: 'not read yet');
      return phone;
    }

    testWidgets('images shared meanwhile: their page stays, to be recognized', (tester) async {
      await sharedMeanwhile(tester);
      await tapText(tester, '辨識');
      expect(_preview, findsOneWidget);
    });

    testWidgets('images shared meanwhile: the page under them is back at its start', (tester) async {
      await sharedMeanwhile(tester);
      await back(tester);
      expect(find.text('選照片'), findsOneWidget);
      expect(_preview, findsNothing, reason: 'the written one is not left up');
      expect(resume, findsNothing);
    });

    testWidgets('refused while still on the page: 匯入 can be pressed again at once', (tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await _previewOver(tester, rows);
      b.failNextWrite = Exception('refused');
      await tapImport(tester);
      expect(findShown('沒有儲存成功，請檢查網路後再試一次'), findsOneWidget);
      await tester.tap(find.textContaining(RegExp(r'^匯入 \d+ 天$')), warnIfMissed: false);
      await settle(tester);
      expect(peopleOn(b, 18, '司琴'), ['李美玉']);
    });

    testWidgets('with events: each made once, said, nothing to go on with', (tester) async {
      final oldPicker = ImagePickerPlatform.instance;
      ImagePickerPlatform.instance = PhotoPickerFake();
      addTearDown(() => ImagePickerPlatform.instance = oldPicker);
      final b = photo_events.church();
      await pumpApp(tester, b);
      await go(tester, '/rosters');
      await _push(tester, '/rosters/import/sunday');
      await tapText(tester, '選照片');
      b.writeHeld = Completer();
      await tapText(tester, '匯入 1 天、1 個活動');
      await back(tester);
      expect(findShown('照片匯入還沒完成'), findsNothing);
      b.writeHeld!.complete();
      await settle(tester);
      expect(findShown('已匯入 1 天、1 個活動'), findsOneWidget);
      expect(b.calendarEvents['grace']!.where((e) => e.title == '受洗'), hasLength(1));
      await _push(tester, '/rosters/import/sunday');
      expect(resume, findsNothing);
    });
  });
}
