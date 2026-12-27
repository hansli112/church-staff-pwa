import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/models.dart';

import '../support/harness.dart';
import '../support/seed.dart';

// 「安排服事」and 「服事表」: the top bar's title in the middle of the screen (#278d).

const both = TargetPlatformVariant({TargetPlatform.iOS, TargetPlatform.android});

Future<void> open(
  WidgetTester tester,
  String path, {
  required double width,
  Locale language = const Locale('zh', 'TW'),
  double textScale = 1,
  String? oneDuty,
}) async {
  // With [oneDuty], 李美玉 leads it and nothing else: it is in the title.
  final MemoryBackend backend;
  if (oneDuty == null) {
    backend = seededChurch();
  } else {
    backend = seededChurch(
      extra: [
        staffMei.withIdentities([DutyLead('sunday', oneDuty)]),
      ],
      as: staffMei,
    );
    backend.setServices('grace', [
      sundayService.copyWith(duties: [oneDuty]),
      youthService,
    ]);
  }
  await pumpApp(tester, backend, deviceLocales: [language], textScale: textScale);
  tester.view.physicalSize = Size(width, 844) * tester.view.devicePixelRatio;
  await settle(tester);
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
  await settle(tester);
}

Finder inBar(Finder matching) => find.descendant(of: find.byType(AppBar).last, matching: matching);

/// [title] is in the middle of the screen, [width] wide, clear of the buttons.
void expectCentred(WidgetTester tester, String title, double width) {
  final words = tester.getRect(inBar(find.text(title)));
  expect(words.center.dx, moreOrLessEquals(width / 2, epsilon: 0.5), reason: title);
  final buttons = inBar(find.byWidgetPredicate((w) => w is IconButton || w is TextButton));
  for (var i = 0; i < buttons.evaluate().length; i++) {
    final button = tester.getRect(buttons.at(i));
    expect(words.overlaps(button), isFalse, reason: '$title $words over $button');
    expect(button.left >= 0 && button.right <= width, isTrue, reason: 'on the screen: $button');
  }
}

void main() {
  for (final width in [360.0, 390.0]) {
    for (final (language, arrange, table) in [
      (const Locale('zh', 'TW'), '安排服事', '服事表'),
      (const Locale('en'), 'Arrange serving', 'Schedule'),
    ]) {
      testWidgets('$language ${width.toInt()} wide: 安排服事 titled in the middle', (tester) async {
        await open(tester, '/rosters/plan/sunday', width: width, language: language);
        expectCentred(tester, arrange, width);
      }, variant: both);

      testWidgets('$language ${width.toInt()} wide: 服事表 to look at titled in the middle', (tester) async {
        await open(tester, '/rosters/table/sunday', width: width, language: language);
        expectCentred(tester, table, width);
      }, variant: both);
    }

    // The longest it can be: the one duty's own name in it, cut to fit.
    for (final textScale in [1.0, 1.5]) {
      testWidgets('a title too long for ${width.toInt()} at $textScale stays in the middle, between the buttons', (
        tester,
      ) async {
        const duty = 'Worship team rehearsal and sound check';
        await open(
          tester,
          '/rosters/plan/sunday',
          width: width,
          language: const Locale('en'),
          textScale: textScale,
          oneDuty: duty,
        );
        expectCentred(tester, 'Arrange $duty', width);
      }, variant: both);
    }
  }

  testWidgets('復原 beside the back button, grey until there is something to take back', (tester) async {
    await open(tester, '/rosters/plan/sunday', width: 390);
    final undo = inBar(find.widgetWithIcon(IconButton, Symbols.undo_rounded));
    final back = inBar(find.byType(BackButton));
    expect(tester.getRect(undo).left, tester.getRect(back).right);
    expect(tester.widget<IconButton>(undo).onPressed, isNull);
  }, variant: both);

  testWidgets('the back button still leaves', (tester) async {
    await open(tester, '/rosters/plan/sunday', width: 390);
    await tester.tap(inBar(find.byType(BackButton)));
    await settle(tester);
    expect(GoRouter.of(tester.element(find.byType(Scaffold).last)).state.uri.path, '/rosters');
  }, variant: both);

  testWidgets('完成 in words where they fit, a tick where they are too wide', (tester) async {
    await open(tester, '/rosters/plan/sunday', width: 390);
    expect(inBar(find.widgetWithText(TextButton, '完成')), findsOneWidget);
  }, variant: both);

  // German at 1.5: too wide in the phone's own font too, not only the
  // wider one tests draw.
  testWidgets('a tick for a 完成 too wide, named for what it does, and it leaves', (tester) async {
    await open(tester, '/rosters/plan/sunday', width: 390, language: const Locale('de'), textScale: 1.5);
    expect(inBar(find.byType(TextButton)), findsNothing);
    await tester.tap(inBar(find.byTooltip('Fertig')));
    await settle(tester);
    expect(GoRouter.of(tester.element(find.byType(Scaffold).last)).state.uri.path, '/rosters');
  }, variant: both);

  testWidgets('a tick too where the title would be cut beside 完成 in words', (tester) async {
    // Fits between two ticks' room, not beside the words.
    const duty = '敬拜團音控彩排預備';
    await open(tester, '/rosters/plan/sunday', width: 390, oneDuty: duty);
    expect(inBar(find.byTooltip('完成')), findsOneWidget);
    final title = inBar(find.text('安排$duty'));
    expect(tester.renderObject<RenderParagraph>(title).didExceedMaxLines, isFalse, reason: 'whole, not cut short');
    expectCentred(tester, '安排$duty', 390);
  }, variant: both);
}
