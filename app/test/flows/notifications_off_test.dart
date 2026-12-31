import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/core/design/balanced_text.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/state/current_church.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../support/harness.dart';
import '../support/seed.dart';

// 通知同工 says who has notifications off (#341), while the operator has
// `platform/app.showNotificationsOff` on. 10/11 has nobody on 司琴 yet.

/// Counts who asked, and answers late or not at all.
class AskedBackend extends MemoryBackend {
  AskedBackend({bool on = true}) : super(clock: testClock) {
    minimumBuilds = MinimumBuilds(showNotificationsOff: on);
  }

  /// Whom each call asked about.
  final asked = <Set<String>>[];
  final told = <List<String>>[];

  /// The church each of [told] went to.
  final toldIn = <String>[];

  /// Holds the answer until completed; [error] fails it.
  Completer<void>? held;
  Object? error;

  @override
  ChurchData church(String churchId) => _AskedData(this, churchId);
}

class _AskedData extends MemoryChurchData {
  _AskedData(this.backend, String churchId) : super(backend, churchId);

  final AskedBackend backend;

  @override
  Future<Set<String>> notificationsOff(List<String> serviceTypes, List<String> ids) async {
    backend.asked.add({...ids});
    await backend.held?.future;
    if (backend.error case final e?) throw e;
    return super.notificationsOff(serviceTypes, ids);
  }

  @override
  Future<PlannedNotice> notifyPlanned(List<String> serviceTypes) {
    backend.told.add(serviceTypes);
    backend.toldIn.add(churchId);
    return super.notifyPlanned(serviceTypes);
  }
}

Future<void> go(WidgetTester tester, String path) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
  await settle(tester);
}

/// Picks [name] for [role] on October [day] in 安排服事.
Future<void> pick(WidgetTester tester, String role, int day, String name) async {
  await tester.tap(find.byWidgetPredicate((w) => w is Semantics && w.properties.label == '$role, 10月$day日 週日'));
  await settle(tester);
  await tester.tap(find.text(name).last);
  await settle(tester);
}

/// 安排服事 with 李美玉 put on 司琴 and 陳志豪 on 司會, on 10/11.
Future<void> arrange(WidgetTester tester, MemoryBackend b) async {
  await pumpApp(tester, b);
  await go(tester, '/rosters/plan/sunday');
  await pick(tester, '司琴', 11, '李美玉');
  await pick(tester, '司琴', 18, '陳志豪');
}

/// ⋯ → 通知 N 位同工.
Future<void> openAsk(WidgetTester tester) async {
  await tester.tap(find.byIcon(Symbols.more_horiz_rounded));
  await settle(tester);
  await tester.tap(offered);
  await settle(tester);
}

final offered = find.textContaining(RegExp(r'^通知 \d+ 位同工$'));
final dialog = find.byWidgetPredicate((w) => w is Dialog || w.runtimeType.toString() == 'CupertinoAlertDialog');

/// The confirm box's lines, top to bottom.
List<String> lines(WidgetTester tester) => [
  for (final t in tester.widgetList<BalancedText>(find.descendant(of: dialog, matching: find.byType(BalancedText))))
    t.text,
];

Future<void> finish(WidgetTester tester) async {
  await tester.tap(find.text('完成'));
  await settle(tester);
}

void main() {
  group('⋯ 通知 N 位同工', () {
    testWidgets('those with notifications off are listed under the others; 通知 tells everyone, and nothing stays', (
      tester,
    ) async {
      final b = AskedBackend()..noDevice.add('mei');
      await arrange(tester, seededChurch(into: b));
      await openAsk(tester);
      expect(find.text('通知 2 位同工？'), findsOneWidget);
      expect(lines(tester), ['陳志豪', '1 位未開啟通知', '李美玉']);
      expect(b.asked, [
        {'mei', 'hao'},
      ], reason: 'asked once, as the menu opened');
      await tester.tap(find.text('通知').last);
      await settle(tester);
      expect(find.text('已通知 2 位同工'), findsOneWidget);
      expect(find.textContaining('未開啟通知'), findsNothing);
      expect(b.told, hasLength(1));
    });

    testWidgets('服事表異動 turned off counts as off; everyone off, only they are listed', (tester) async {
      final b = AskedBackend()..noDevice.add('mei');
      seededChurch(
        into: b,
        extra: [
          staffHao.copyWith(mutedNotifications: {NotificationKind.rosterChange}),
        ],
      );
      await arrange(tester, b);
      await openAsk(tester);
      expect(lines(tester), ['2 位未開啟通知', '李美玉、陳志豪']);
    });

    testWidgets("a duty's 負責人 picks one not on its list, not saved yet: listed as off too", (tester) async {
      final b = AskedBackend()..noDevice.add('john');
      seededChurch(
        into: b,
        extra: [
          staffMei.withIdentities(const [DutyLead('sunday', '司琴')]),
          johnOnSunday,
        ],
        as: staffMei,
      );
      await pumpApp(tester, b);
      await go(tester, '/rosters/plan/sunday');
      await pick(tester, '司琴', 11, 'John Chen');
      await openAsk(tester);
      expect(lines(tester), ['1 位未開啟通知', 'John Chen']);
    });

    testWidgets('all of them have it on: as before', (tester) async {
      final b = AskedBackend();
      await arrange(tester, seededChurch(into: b));
      await openAsk(tester);
      expect(lines(tester), ['李美玉、陳志豪']);
    });

    testWidgets('not turned on by the operator: as before, and the backend is not asked', (tester) async {
      final b = AskedBackend(on: false)..noDevice.add('mei');
      await arrange(tester, seededChurch(into: b));
      await openAsk(tester);
      expect(lines(tester), ['李美玉、陳志豪']);
      expect(b.asked, isEmpty);
      expect(b.warmedUp, isNot(contains(WarmUp.notificationsOff)));
    });

    testWidgets('the answer late: the box is there at once, and fills in when it comes', (tester) async {
      final b = AskedBackend()
        ..noDevice.add('mei')
        ..held = Completer();
      await arrange(tester, seededChurch(into: b));
      await openAsk(tester);
      expect(lines(tester), ['李美玉、陳志豪'], reason: 'not waited for');
      expect(find.byType(CircularProgressIndicator), findsNothing);
      b.held!.complete();
      await settle(tester);
      expect(lines(tester), ['陳志豪', '1 位未開啟通知', '李美玉']);
    });

    testWidgets('no answer: as before, and 通知 still tells them', (tester) async {
      final b = AskedBackend()
        ..noDevice.add('mei')
        ..error = const CloudException(CloudErrorCode.unavailable);
      await arrange(tester, seededChurch(into: b));
      await openAsk(tester);
      expect(lines(tester), ['李美玉、陳志豪']);
      await tester.tap(find.text('通知').last);
      await settle(tester);
      expect(b.told, hasLength(1));
      expect(find.text('已通知 2 位同工'), findsOneWidget);
    });
  });

  // Names alone are laid out as they always were; only the two parts scroll.
  for (final (what, on, off, scrolls) in [
    ('not turned on by the operator', false, true, false),
    ('all of them have it on', true, false, false),
    ('someone off', true, true, true),
  ]) {
    testWidgets('the box on Android, $what: ${scrolls ? 'scrolls' : 'just the names'}', (tester) async {
      final b = AskedBackend(on: on);
      if (off) b.noDevice.add('mei');
      await arrange(tester, seededChurch(into: b));
      await openAsk(tester);
      final content = tester.widget<AlertDialog>(find.byWidgetPredicate((w) => w is AlertDialog)).content;
      if (!on) expect(content, isA<BalancedText>());
      expect(
        find.descendant(of: dialog, matching: find.byType(SingleChildScrollView)),
        scrolls ? findsOneWidget : findsNothing,
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  }

  group('已儲存　通知 N 位同工, after 完成', () {
    testWidgets('someone off: the same box first; 取消 tells nobody', (tester) async {
      final b = AskedBackend()..noDevice.add('mei');
      await arrange(tester, seededChurch(into: b));
      await finish(tester);
      await tester.tap(offered);
      await settle(tester);
      expect(find.text('通知 2 位同工？'), findsOneWidget);
      expect(lines(tester), ['陳志豪', '1 位未開啟通知', '李美玉']);
      expect(b.told, isEmpty);
      await tester.tap(find.text('取消'));
      await settle(tester);
      expect(b.told, isEmpty);
    });

    testWidgets('someone off: 通知 in the box tells them', (tester) async {
      final b = AskedBackend()..noDevice.add('mei');
      await arrange(tester, seededChurch(into: b));
      await finish(tester);
      await tester.tap(offered);
      await settle(tester);
      await tester.tap(find.text('通知').last);
      await settle(tester);
      expect(b.told, hasLength(1));
      expect(find.text('已通知 2 位同工'), findsOneWidget);
    });

    testWidgets('all on: told at once', (tester) async {
      final b = AskedBackend();
      await arrange(tester, seededChurch(into: b));
      await finish(tester);
      expect(b.asked, hasLength(1), reason: 'as the days were saved');
      await tester.tap(offered);
      await settle(tester);
      expect(dialog, findsNothing);
      expect(b.told, hasLength(1));
    });

    testWidgets('no answer two seconds after the tap: told, without asking', (tester) async {
      final b = AskedBackend()
        ..noDevice.add('mei')
        ..held = Completer();
      await arrange(tester, seededChurch(into: b));
      await finish(tester);
      await tester.tap(offered);
      await tester.pump(const Duration(milliseconds: 1500));
      expect(b.told, isEmpty);
      await tester.pump(const Duration(milliseconds: 600));
      await settle(tester);
      expect(dialog, findsNothing);
      expect(b.told, hasLength(1));
      b.held!.complete();
      await settle(tester);
    });

    /// Someone off, 通知 N 位同工 tapped, and no answer yet.
    Future<AskedBackend> tapped(WidgetTester tester) async {
      final b = AskedBackend()
        ..noDevice.add('mei')
        ..held = Completer();
      seededChurch(into: b, id: 'hope');
      await arrange(tester, seededChurch(into: b));
      await finish(tester);
      await tester.tap(offered);
      await tester.pump(const Duration(milliseconds: 100));
      expect(b.told, isEmpty);
      return b;
    }

    testWidgets('another church opened before the answer: told in the one it was tapped in, not asked', (tester) async {
      final b = await tapped(tester);
      final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
      container.read(selectedChurchProvider.notifier).select('hope');
      await tester.pump(const Duration(milliseconds: 100));
      expect(container.read(currentChurchIdProvider), 'hope');
      b.held!.complete();
      await settle(tester);
      expect(dialog, findsNothing);
      expect(b.toldIn, ['grace']);
    });

    testWidgets('another account signed in before the answer: nobody told, nor asked', (tester) async {
      final b = await tapped(tester);
      b.auth.signInAs('editor@example.com', uid: 'editor', name: '林同工');
      b.users['editor'] = const UserProfile(uid: 'editor', name: '林同工', email: 'editor@example.com');
      b.notify();
      await tester.pump(const Duration(milliseconds: 100));
      b.held!.complete();
      await settle(tester);
      await tester.pump(const Duration(seconds: 3));
      await settle(tester);
      expect(dialog, findsNothing);
      expect(b.told, isEmpty);
    });

    testWidgets('tapped again and again: asked once, told once', (tester) async {
      final b = AskedBackend()
        ..noDevice.add('mei')
        ..held = Completer();
      await arrange(tester, seededChurch(into: b));
      await finish(tester);
      final at = tester.getCenter(offered);
      for (var i = 0; i < 3; i++) {
        await tester.tapAt(at);
        await tester.pump(const Duration(milliseconds: 20));
      }
      b.held!.complete();
      await settle(tester);
      expect(dialog, findsOneWidget);
      await tester.tap(find.text('通知').last);
      await settle(tester);
      expect(dialog, findsNothing);
      expect(b.told, hasLength(1));
    });

    testWidgets('all on, tapped again and again: told once', (tester) async {
      final b = AskedBackend();
      await arrange(tester, seededChurch(into: b));
      await finish(tester);
      final at = tester.getCenter(offered);
      for (var i = 0; i < 3; i++) {
        await tester.tapAt(at);
        await tester.pump(const Duration(milliseconds: 20));
      }
      await settle(tester);
      expect(b.told, hasLength(1));
    });

    testWidgets('not turned on by the operator: told at once, the backend not asked', (tester) async {
      final b = AskedBackend(on: false)..noDevice.add('mei');
      await arrange(tester, seededChurch(into: b));
      await finish(tester);
      await tester.tap(offered);
      await settle(tester);
      expect(b.asked, isEmpty);
      expect(b.told, hasLength(1));
    });
  });

  testWidgets('安排服事 warms the question up while it is on', (tester) async {
    final b = AskedBackend();
    await pumpApp(tester, seededChurch(into: b));
    await go(tester, '/rosters/plan/sunday');
    expect(b.warmedUp, contains(WarmUp.notificationsOff));
  });

  for (final (what, size, scale) in [
    ('390 wide', const Size(390, 844), 1.0),
    ('a short phone, its text at twice its size', const Size(390, 640), 2.0),
  ]) {
    testWidgets(
      '21 people of three-character names, 9 of them off: every name whole on $what',
      (tester) async {
        final names = [
          for (final family in [
            '劉',
            '沈',
            '潘',
            '吳',
            '林',
            '高',
            '呂',
            '趙',
            '周',
            '曾',
            '游',
            '謝',
            '賴',
            '詹',
            '盧',
            '許',
            '何',
            '葉',
            '蔡',
            '鍾',
            '蕭',
          ])
            '$family豪淑',
        ];
        final b = AskedBackend();
        seededChurch(
          into: b,
          extra: [for (final (i, n) in names.indexed) Member(uid: 'm$i', name: n)],
        );
        final day = Day(2026, 10, 18);
        final id = Roster.idFor('sunday', day);
        b.rosters['grace']![id] = Roster(
          type: 'sunday',
          day: day,
          duties: [
            Duty(role: '招待', people: names, uids: {for (final (i, n) in names.indexed) n: 'm$i'}),
          ],
        );
        b.planned['grace'] = {
          for (var i = 0; i < 21; i++) '$id/m$i': (service: 'sunday', roles: const <String>[]),
        };
        b.noDevice.addAll([for (var i = 12; i < 21; i++) 'm$i']);
        await pumpApp(tester, b, textScale: scale);
        tester.view.physicalSize = size * tester.view.devicePixelRatio;
        await settle(tester);
        await go(tester, '/rosters/plan/sunday');
        await openAsk(tester);
        expect(tester.takeException(), isNull);
        expect(lines(tester), [names.take(12).join('、'), '9 位未開啟通知', names.skip(12).join('、')]);
        final box = tester.getRect(dialog);
        expect(box.left, greaterThanOrEqualTo(0));
        expect(box.right, lessThanOrEqualTo(size.width));
        for (final e in find.descendant(of: dialog, matching: find.byType(RichText)).evaluate()) {
          final p = e.renderObject! as RenderParagraph;
          expect(p.didExceedMaxLines, isFalse);
          final shown = p.text.toPlainText();
          for (final n in names.where(shown.contains)) {
            final at = shown.indexOf(n);
            final boxes = p.getBoxesForSelection(TextSelection(baseOffset: at, extentOffset: at + n.length));
            expect({for (final b in boxes) b.top.round()}, hasLength(1), reason: '$n on one line');
          }
        }
        expect(find.descendant(of: dialog, matching: find.text('取消')).hitTestable(), findsOneWidget);
        expect(find.descendant(of: dialog, matching: find.text('通知')).hitTestable(), findsOneWidget);
      },
      variant: const TargetPlatformVariant({TargetPlatform.iOS, TargetPlatform.android}),
    );
  }
}
