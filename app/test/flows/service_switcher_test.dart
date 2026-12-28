import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/models.dart';

import '../support/harness.dart';
import '../support/seed.dart';

// Switching between services (#310): a segmented control while every name
// fits and they are at most five, else the current one as the bar's title,
// which opens a menu.

const both = TargetPlatformVariant({TargetPlatform.iOS, TargetPlatform.android});

/// Eleven services, three characters each.
const many = ['第一堂', '第二堂', '青崇拜', '少崇拜', '兒主學', '禱告會', '晨禱會', '英崇拜', '台崇拜', '長團契', '查經班'];

/// As long as a name may be.
const longest = '竹圍靈糧福音中心主日上午第一堂中文與英文雙語聯合崇拜暨兒童主日學聚會服事團隊名單';

MemoryBackend churchWith(List<String> names) {
  final b = seededChurch();
  b.setServices('grace', [
    for (final (i, name) in names.indexed)
      switch (i) {
        0 => sundayService.copyWith(name: name),
        1 => youthService.copyWith(name: name),
        _ => Service(id: 's$i', name: name, weekdays: const [DateTime.sunday], duties: const ['司會']),
      },
  ]);
  return b;
}

Future<void> open(
  WidgetTester tester,
  List<String> names, {
  String path = '/rosters',
  double textScale = 1,
  Locale language = const Locale('zh', 'TW'),
}) async {
  await pumpApp(tester, churchWith(names), textScale: textScale, deviceLocales: [language]);
  tester.view.physicalSize = const Size(390, 844) * tester.view.devicePixelRatio;
  await settle(tester);
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
  await settle(tester);
}

Finder get segments => find.byType(SegmentedButton<String>);
Finder inBar(Finder matching) => find.descendant(of: find.byType(AppBar).last, matching: matching);
Finder get arrow => inBar(find.byIcon(Symbols.expand_more_rounded));
Finder item(String name) => find.widgetWithText(PopupMenuItem<String>, name);

/// [name] is the title, whole, it and ▾ in the middle of the screen and
/// clear of the buttons; big enough to tap.
void expectTitle(WidgetTester tester, String name) {
  expect(segments, findsNothing);
  final words = tester.getRect(inBar(find.text(name)));
  final mark = tester.getRect(arrow);
  expect((words.left + mark.right) / 2, moreOrLessEquals(195, epsilon: 1), reason: name);
  final paragraph = tester.renderObject<RenderParagraph>(inBar(find.text(name)));
  expect(paragraph.didExceedMaxLines, isFalse);
  expect(paragraph.getMaxIntrinsicHeight(paragraph.size.width), lessThanOrEqualTo(paragraph.size.height + 0.5));
  final bar = tester.getRect(find.byType(AppBar).last);
  expect(words.top >= bar.top && words.bottom <= bar.bottom, isTrue, reason: '$words in $bar');
  final buttons = inBar(find.byWidgetPredicate((w) => w is IconButton || w is TextButton));
  for (var i = 0; i < buttons.evaluate().length; i++) {
    final button = tester.getRect(buttons.at(i));
    expect(words.expandToInclude(mark).overlaps(button), isFalse, reason: '$name over $button');
  }
  final tap = tester.getSize(inBar(find.ancestor(of: find.text(name), matching: find.byType(InkWell))).first);
  final least = Theme.of(tester.element(arrow)).platform == TargetPlatform.iOS ? 44.0 : 48.0;
  expect(tap.height >= least && tap.width >= least, isTrue, reason: 'to tap: $tap');
}

void main() {
  testWidgets('two short names: the segmented control, under the usual title', (tester) async {
    await open(tester, ['主日崇拜', '青年崇拜']);
    expect(segments, findsOneWidget);
    expect(inBar(find.text('服事表')), findsOneWidget);
    expect(arrow, findsNothing);
  }, variant: both);

  testWidgets('five that fit stay segmented', (tester) async {
    await open(tester, ['晨禱', '主日', '青崇', '少崇', '查經']);
    expect(segments, findsOneWidget);
  });

  testWidgets('six short names: the current one is the title', (tester) async {
    await open(tester, ['晨禱', '主日', '青崇', '少崇', '查經', '禱告']);
    expectTitle(tester, '晨禱');
  }, variant: both);

  testWidgets('long English names do not fit', (tester) async {
    await open(tester, ['Sunday Morning Service', 'Youth Fellowship', 'Kids Church'], language: const Locale('en'));
    expectTitle(tester, 'Sunday Morning Service');
  }, variant: both);

  testWidgets('three names that fit at 1x do not at 2x', (tester) async {
    await open(tester, ['主日崇拜', '青年崇拜', '禱告聚會'], textScale: 2);
    expectTitle(tester, '主日崇拜');
  }, variant: both);

  testWidgets('eleven three-character names: the menu opens under the title, in the middle, and switches', (
    tester,
  ) async {
    await open(tester, many);
    expectTitle(tester, '第一堂');
    await tester.tap(inBar(find.text('第一堂')));
    await settle(tester);
    final bar = tester.getRect(find.byType(AppBar).last);
    final first = tester.getRect(item('第一堂'));
    expect(first.width, 240);
    expect(first.center.dx, moreOrLessEquals(195, epsilon: 0.5));
    expect(first.top, greaterThanOrEqualTo(bar.bottom));
    final checks = find.byIcon(Symbols.check_rounded);
    expect(checks, findsOneWidget);
    expect(find.descendant(of: item('第一堂'), matching: checks), findsOneWidget);

    await tester.tap(item('第二堂'));
    await settle(tester);
    expectTitle(tester, '第二堂');
    expect(find.byType(PopupMenuItem<String>), findsNothing);
  }, variant: both);

  testWidgets('a menu longer than the screen scrolls, and opens at the current one', (tester) async {
    await open(tester, [for (var i = 1; i <= 30; i++) '第$i堂']);
    await tester.tap(inBar(find.text('第1堂')));
    await settle(tester);
    await tester.ensureVisible(item('第28堂'));
    await settle(tester);
    await tester.tap(item('第28堂'));
    await settle(tester);
    await tester.tap(inBar(find.text('第28堂')));
    await settle(tester);
    expect(item('第28堂').hitTestable(), findsOneWidget);
    expect(tester.getRect(item('第28堂')).top, greaterThanOrEqualTo(tester.getRect(find.byType(AppBar).last).bottom));
  });

  for (final textScale in [1.0, 2.0, 3.0]) {
    testWidgets('the longest name at $textScale takes more lines, none of it cut', (tester) async {
      await open(tester, [longest, '青年崇拜'], textScale: textScale);
      expect(tester.takeException(), isNull);
      expectTitle(tester, longest);
    }, variant: both);
  }

  testWidgets('a screen reader hears the current service and that it opens a menu', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester, many);
    expect(
      tester.getSemantics(inBar(find.text('第一堂'))),
      isSemantics(label: '第一堂', tooltip: '顯示選單', isButton: true, hasTapAction: true),
    );
    semantics.dispose();
  }, variant: both);

  testWidgets('English: the button to arrange says Edit', (tester) async {
    await open(tester, ['主日崇拜', '青年崇拜'], language: const Locale('en'));
    expect(inBar(find.widgetWithText(TextButton, 'Edit')), findsOneWidget);
  });

  for (final (path, caption) in [('/rosters/plan/sunday', '安排服事'), ('/rosters/table/sunday', '服事表')]) {
    testWidgets('$path, eleven services: the title switches, still saying $caption', (tester) async {
      await open(tester, many, path: path);
      expectTitle(tester, '第一堂');
      expect(inBar(find.text(caption)), findsOneWidget);
      await tester.tap(inBar(find.text('第一堂')));
      await settle(tester);
      expect(tester.getRect(item('第一堂')).center.dx, moreOrLessEquals(195, epsilon: 0.5));
      await tester.tap(item('第二堂'));
      await settle(tester);
      expectTitle(tester, '第二堂');
    }, variant: both);

    testWidgets('$path, two services: segmented as before', (tester) async {
      await open(tester, ['主日崇拜', '青年崇拜'], path: path);
      expect(segments, findsOneWidget);
      expect(inBar(find.text(caption)), findsOneWidget);
      expect(arrow, findsNothing);
    });
  }

  testWidgets('安排服事 keeps the month looked at when switching from the title', (tester) async {
    await open(tester, many, path: '/rosters/plan/sunday');
    await tester.tap(find.byTooltip('下個月'));
    await settle(tester);
    expect(find.text('2026年11月'), findsOneWidget);
    await tester.tap(inBar(find.text('第一堂')));
    await settle(tester);
    await tester.tap(item('第二堂'));
    await settle(tester);
    expect(find.text('2026年11月'), findsOneWidget);
  });

  testWidgets('安排服事 with the longest name at large text: nothing cut', (tester) async {
    await open(tester, [longest, '青年崇拜'], path: '/rosters/plan/sunday', textScale: 2);
    expect(tester.takeException(), isNull);
    expectTitle(tester, longest);
  }, variant: both);

  testWidgets('a button too wide at large text shrinks its words, not where it is tapped', (tester) async {
    await open(tester, many, textScale: 2, language: const Locale('de'));
    final button = find.widgetWithText(TextButton, 'Bearbeiten');
    // As drawn on the screen, any scaling counted.
    final drawn = tester.getRect(inBar(button));
    final least = Theme.of(tester.element(arrow)).platform == TargetPlatform.iOS ? 44.0 : 48.0;
    expect(drawn.width >= least && drawn.height >= least, isTrue, reason: '$drawn');
    final words = tester.getRect(find.descendant(of: button, matching: find.text('Bearbeiten')));
    expect(words.left >= drawn.left && words.right <= drawn.right, isTrue, reason: '$words in $drawn');
    expectTitle(tester, '第一堂');
  }, variant: both);

  for (final path in ['/rosters', '/rosters/plan/sunday']) {
    testWidgets('$path: picked from the menu after turning to where segments fit, still switches', (tester) async {
      const names = ['主日上午第一堂中文崇拜', '青年週六晚間聯合崇拜', '週三晚間禱告聚會時段'];
      await open(tester, names, path: path);
      await tester.tap(inBar(find.text(names[0])));
      await settle(tester);
      tester.view.physicalSize = const Size(844, 390) * tester.view.devicePixelRatio;
      await settle(tester);
      expect(segments, findsOneWidget);
      await tester.tap(item(names[1]));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(tester.widget<SegmentedButton<String>>(segments).selected, {'youth'});
    });
  }
}
