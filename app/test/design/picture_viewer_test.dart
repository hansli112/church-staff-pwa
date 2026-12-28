import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/features/rosters/photo_zoom.dart';
import 'package:martha/features/rosters/picture_viewer.dart';

import '../support/harness.dart';

// 分享服事表's pictures full screen (#320), as a phone's photos: tapped
// twice or pinched to zoom, swiped to the other, pulled down to close.

/// A PNG of one point: only its place and size are looked at.
final Uint8List _dot = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

void main() {
  group('zoomTo a picture not of the screen’s shape', () {
    const screen = Size(400, 800);
    const picture = Size(400, 400);
    Zoom at(double scale, Offset under) =>
        zoomTo(scale, scene: const Offset(200, 400), under: under, viewport: screen, content: picture);

    test('in the middle until it is larger than the screen', () {
      expect(at(1, const Offset(0, 0)).offset, Offset.zero);
      // 800 tall at twice: its edges on the screen's.
      expect(at(2, const Offset(200, 0)).offset.dy, -400);
      expect(at(1.5, const Offset(200, 700)).offset.dy, -200);
    });

    test('larger, its own edges stop at the screen’s, not the room round it', () {
      expect(at(4, const Offset(200, 9000)).offset.dy, -800, reason: '200 over it, four times');
      expect(at(4, const Offset(200, -9000)).offset.dy, 800 - 600 * 4);
    });
  });

  test('tapped twice: names of 12 points at least, twice as large at least', () {
    const phone = Size(390, 660);
    expect(doubleTapScale(picture: const Size(360, 500), content: phone), 2);
    expect(doubleTapScale(picture: const Size(1091, 1091), content: phone), 2);
    expect(doubleTapScale(picture: const Size(1500, 1091), content: phone), closeTo(2.71, 0.01));
  });

  Future<void> open(WidgetTester tester, {int count = 2, int at = 0, bool? arrows}) async {
    await pumpWidgetInApp(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(
            PageRouteBuilder<void>(
              opaque: false,
              pageBuilder: (_, _, _) => PictureViewer(
                at: at,
                arrows: arrows,
                pictures: [
                  for (var i = 0; i < count; i++)
                    (label: '圖 ${i + 1}', size: const Size(600, 900), png: () async => _dot),
                ],
              ),
            ),
          ),
          child: const Text('看'),
        ),
      ),
    );
    await tester.tap(find.text('看'));
    await settle(tester);
  }

  final viewer = find.byType(PictureViewer);

  /// The zoom of the picture shown.
  double zoom(WidgetTester tester) => tester
      .widget<Transform>(
        find.descendant(of: find.byType(PhotoZoom).hitTestable(), matching: find.byType(Transform)).at(1),
      )
      .transform
      .getMaxScaleOnAxis();

  Future<void> doubleTap(WidgetTester tester, [Offset by = Offset.zero]) async {
    final at = tester.getCenter(viewer) + by;
    await tester.tapAt(at);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tapAt(at);
    await settle(tester);
  }

  testWidgets('tapped twice it zooms, and back', (tester) async {
    await open(tester);
    expect(zoom(tester), 1);
    await doubleTap(tester);
    expect(zoom(tester), 2);
    await doubleTap(tester);
    expect(zoom(tester), 1);
  });

  testWidgets('two fingers zoom', (tester) async {
    await open(tester);
    final middle = tester.getCenter(viewer);
    final a = await tester.startGesture(middle - const Offset(40, 0));
    final b = await tester.startGesture(middle + const Offset(40, 0));
    for (var i = 0; i < 10; i++) {
      await a.moveBy(const Offset(-8, 0));
      await b.moveBy(const Offset(8, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await a.up();
    await b.up();
    await settle(tester);
    expect(zoom(tester), greaterThan(1.8));
    expect(find.text('1/2'), findsOneWidget);
  });

  testWidgets('swiped, the other; past the last it stays', (tester) async {
    await open(tester);
    expect(find.text('1/2'), findsOneWidget);
    await tester.fling(viewer, const Offset(-200, 0), 1200);
    await settle(tester);
    expect(find.text('2/2'), findsOneWidget);
    await tester.fling(viewer, const Offset(-200, 0), 1200);
    await settle(tester);
    expect(find.text('2/2'), findsOneWidget);
    await tester.fling(viewer, const Offset(200, 0), 1200);
    await settle(tester);
    expect(find.text('1/2'), findsOneWidget);
    expect(viewer, findsOneWidget);
  });

  testWidgets('pulled down it closes; a little, it goes back', (tester) async {
    await open(tester);
    await tester.timedDrag(viewer, const Offset(0, 60), const Duration(seconds: 1));
    await settle(tester);
    expect(viewer, findsOneWidget);
    await tester.timedDrag(viewer, const Offset(0, 300), const Duration(seconds: 1));
    await settle(tester);
    expect(viewer, findsNothing);
  });

  testWidgets('zoomed, a drag moves the picture: neither closes nor turns', (tester) async {
    await open(tester);
    await doubleTap(tester);
    await tester.timedDrag(viewer, const Offset(0, 300), const Duration(milliseconds: 400));
    await settle(tester);
    await tester.timedDrag(viewer, const Offset(-300, 0), const Duration(milliseconds: 400));
    await settle(tester);
    expect(viewer, findsOneWidget);
    expect(find.text('1/2'), findsOneWidget);
    expect(zoom(tester), 2);
  });

  testWidgets('closed, no picture is left in memory', (tester) async {
    await open(tester);
    final images = [for (final i in tester.widgetList<Image>(find.byType(Image, skipOffstage: false))) i.image];
    expect(images, isNotEmpty);
    // Decoded in real time, and so kept by the cache.
    for (var i = 0; i < 20 && imageCache.currentSize == 0; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(images.any((i) => imageCache.statusForKey(i).keepAlive), isTrue);
    await tester.tap(find.byTooltip('關閉'));
    await settle(tester);
    expect(viewer, findsNothing);
    for (final image in images) {
      expect(imageCache.statusForKey(image).tracked, isFalse);
    }
  });

  testWidgets('one picture has no count, and stays', (tester) async {
    await open(tester, count: 1);
    expect(find.text('1/1'), findsNothing);
    await tester.fling(viewer, const Offset(-200, 0), 1200);
    await settle(tester);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('a computer: the wheel zooms, ‹ › and the arrow keys turn, Esc closes', (tester) async {
    await open(tester, arrows: true);
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(tester.getCenter(viewer)));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, -200)));
    await settle(tester);
    expect(zoom(tester), greaterThan(1.5));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await settle(tester);
    expect(find.text('2/2'), findsOneWidget);
    expect(zoom(tester), 1);
    await tester.tap(find.byTooltip('上一頁'));
    await settle(tester);
    expect(find.text('1/2'), findsOneWidget);
    expect(zoom(tester), 1, reason: 'whole again, left zoomed');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(viewer, findsNothing);
  });

  testWidgets('read out: which picture, and the close button', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    expect(find.bySemanticsLabel('圖 1'), findsOneWidget);
    expect(find.bySemanticsLabel('圖 2'), findsNothing);
    expect(find.byTooltip('關閉'), findsOneWidget);
    semantics.dispose();
  });
}
