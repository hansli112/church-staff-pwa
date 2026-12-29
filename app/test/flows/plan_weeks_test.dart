import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderAnimatedOpacity, RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:martha/core/design/tokens.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/family.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/roster_news.dart';
import 'package:martha/domain/share_changes.dart';
import 'package:martha/domain/staff_order.dart';
import 'package:martha/state/providers.dart';
import 'package:martha/features/rosters/roster_image.dart';
import 'package:martha/state/export.dart';
import 'package:martha/state/session.dart';

import 'package:martha/features/rosters/empty_slot.dart';
import 'package:martha/features/rosters/no_service.dart';
import 'package:martha/features/rosters/people_picker.dart';
import 'package:martha/features/rosters/plan_weeks_screen.dart';
import 'package:two_dimensional_scrollables/two_dimensional_scrollables.dart';

import '../support/harness.dart';
import '../support/seed.dart';
import '../support/telemetry.dart';

// 安排服事 (#90). The tests start on Thursday 1 October 2026: 10/4 has
// everyone, 10/11 nobody on 司琴 yet.

Future<void> go(WidgetTester tester, String path) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
  await settle(tester);
}

String path(WidgetTester tester) => GoRouter.of(tester.element(find.byType(Scaffold).last)).state.uri.path;

/// The table's rows, scrolled up and down.
final rows = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last;

/// Six duties: more than a month has Sundays, so a duty a row.
const sixDuties = ['司會', '司琴', '招待', '音控', '投影', '燈光'];

/// [seededChurch] with 主日崇拜's [duties] on [weekdays].
MemoryBackend withDuties(List<String> duties, {List<int> weekdays = const [DateTime.sunday]}) =>
    seededChurch()..setServices('grace', [sundayService.copyWith(duties: duties, weekdays: weekdays), youthService]);

/// Who the rosters show on 司琴 on October 11 now, as every page behind sees them.
List<String> shownSaved(WidgetTester tester) {
  final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
  final rosters = container.read(savedRostersProvider).value ?? const <Roster>[];
  return [
    for (final r in rosters)
      if (r.id == Roster.idFor('sunday', Day(2026, 10, 11)))
        for (final d in r.duties)
          if (d.role == '司琴') ...d.people,
  ];
}

/// The cell of [role] on October [date].
Finder cell(String role, int date) => find.byWidgetPredicate(
  (w) => w is Semantics && w.properties.label == '$role, 10月$date日 週日',
);

/// The date at the start of October [day]'s row.
Finder date(int day) => find.byWidgetPredicate(
  (w) => w is Semantics && w.properties.label == '開啟 10月$day日 週日',
);

/// Picks [name] for [role] on October [day] in the table.
Future<void> pick(WidgetTester tester, String role, int day, String name) async {
  await tester.tap(cell(role, day));
  await settle(tester);
  await tester.tap(find.text(name).last);
  await settle(tester);
}

/// 完成 tells with [notice], or fails with [error].
class NotifyingBackend extends MemoryBackend {
  NotifyingBackend() : super(clock: testClock);

  PlannedNotice notice = (people: 1, later: false);
  Object? error;

  /// Saving the days fails with this.
  Object? saveError;

  /// Holds 完成's telling until completed.
  Completer<void>? held;

  /// Holds saving the days until completed.
  Completer<void>? saveHeld;

  /// What waits for 通知 not read yet: the backend has not read the days
  /// just saved.
  bool lagging = false;

  /// The services each call of 通知 was for, in order.
  final told = <List<String>>[];

  @override
  ChurchData church(String churchId) => _NotifyingData(this, churchId);
}

class _NotifyingData extends MemoryChurchData {
  _NotifyingData(this.backend, String churchId) : super(backend, churchId);

  final NotifyingBackend backend;

  @override
  Future<void> saveRosters(RosterChange change, {required Member? by}) async {
    await backend.saveHeld?.future;
    if (backend.saveError case final e?) throw e;
    return super.saveRosters(change, by: by);
  }

  @override
  Stream<List<PlannedWait>> plannedWaiting(String serviceType) =>
      backend.lagging ? Stream.value(const []) : super.plannedWaiting(serviceType);

  @override
  Future<PlannedNotice> notifyPlanned(List<String> serviceTypes) async {
    backend.told.add(serviceTypes);
    await backend.held?.future;
    final error = backend.error;
    if (error != null) throw error;
    await super.notifyPlanned(serviceTypes);
    return backend.notice;
  }
}

/// Who waits for 完成 to be told, on 主日崇拜's days.
Set<String> waiting(MemoryBackend b) => {
  for (final MapEntry(:key, :value)
      in b.planned['grace']?.entries ?? const <MapEntry<String, ({String service, List<String> roles})>>[])
    if (value.service == 'sunday') key.split('/').last,
};

/// 完成: what was changed saved, and the page gone.
Future<void> finish(WidgetTester tester) async {
  await tester.tap(find.text('完成'));
  await settle(tester);
}

/// 「通知 N 位同工」, as 完成's 已儲存 offers it, or the menu does.
final offered = find.textContaining(RegExp(r'^通知 \d+ 位同工$'));

/// 完成's 「已儲存　通知 N 位同工」 tapped.
Future<void> notify(WidgetTester tester) async {
  await tester.tap(offered);
  await settle(tester);
}

/// The toast gone by itself, untapped.
Future<void> letToastGo(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 6));
  await settle(tester);
}

/// Who is on [role] on October [day] in the table.
Finder shownOn(String role, int day, String name) => find.descendant(of: cell(role, day), matching: find.text(name));

/// Holds [from] until it lifts, then drags it onto [to] and lets go.
Future<void> drag(WidgetTester tester, Finder from, Finder to) async {
  final gesture = await tester.startGesture(tester.getCenter(from));
  await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
  await gesture.moveTo(tester.getCenter(to));
  await tester.pump();
  await gesture.up();
  await settle(tester);
}

class _Saver implements FileSaver {
  final files = <(String, Uint8List, String)>[];

  @override
  Future<bool> save(String name, Uint8List bytes, String mimeType) async {
    files.add((name, bytes, mimeType));
    return true;
  }

  @override
  Future<bool> saveAll(List<(String, Uint8List)> all, String mimeType, {required String title}) async {
    files.addAll([for (final (name, bytes) in all) (name, bytes, mimeType)]);
    return true;
  }
}

void main() {
  testWidgets('a day with no meeting is 沒有聚會 and why across its row, nothing to pick, and in the picture', (
    tester,
  ) async {
    final saver = _Saver();
    final b = seededChurch();
    b.rosters['grace']!['2026-10-11_sunday'] = Roster(
      type: 'sunday',
      day: Day(2026, 10, 11),
      duties: const [Duty(role: '司琴')],
      noService: true,
      noServiceReason: '過年暫停',
    );
    await pumpApp(tester, b, overrides: [fileSaverProvider.overrideWithValue(saver)]);
    await go(tester, '/rosters/plan/sunday');
    expect(find.text('沒有聚會・過年暫停'), findsOneWidget);
    // Along its day's row from its first duty, level with its date.
    final (words, date) = (
      tester.getRect(find.text('沒有聚會・過年暫停')),
      tester.getRect(find.bySemanticsLabel(RegExp('^開啟.*10月11日'))),
    );
    expect(words.left, greaterThanOrEqualTo(date.right - 1));
    expect(words.top, inInclusiveRange(date.top, date.top + Space.m));
    expect(cell('司琴', 11), findsNothing, reason: 'nothing to pick');
    await tester.tap(find.text('沒有聚會・過年暫停'));
    await settle(tester);
    expect(find.text('恢復聚會'), findsOneWidget, reason: 'its day opens, where it is undone');
    Navigator.of(tester.element(find.text('恢復聚會'))).pop();
    await settle(tester);
    await tester.tap(find.byIcon(Symbols.more_horiz_rounded));
    await settle(tester);
    await tester.tap(find.text('分享服事表'));
    await settle(tester);
    final picture = find.byType(RosterImage);
    expect(
      find.descendant(of: picture, matching: find.text('10月11日')),
      findsOneWidget,
      reason: 'kept, as 沒有聚會',
    );
    expect(find.descendant(of: picture, matching: find.text('10月4日')), findsOneWidget);
    final block = find.descendant(of: picture, matching: find.byType(NoServiceBlock));
    expect(block, findsOneWidget);
    expect(find.descendant(of: block, matching: find.bySemanticsLabel('沒有聚會・過年暫停')), findsOneWidget);
    // Under 10/11's date, from the first duty's row to the last's.
    final (head, first, last) = (
      tester.getRect(find.descendant(of: picture, matching: find.text('10月11日'))),
      tester.getRect(find.descendant(of: picture, matching: find.text('司會'))),
      tester.getRect(find.descendant(of: picture, matching: find.text('招待'))),
    );
    final area = tester.getRect(block);
    expect(area.left, lessThanOrEqualTo(head.left));
    expect(area.top, lessThanOrEqualTo(first.top));
    expect(area.bottom, greaterThanOrEqualTo(last.bottom));
  });

  group('a duty a row: 沒有聚會 one block down its day’s column, a card in its middle', () {
    /// Six duties, 10/11 沒有聚會, two on 10/4's 司會 so its row is tall.
    MemoryBackend noServiceWeek({String reason = ''}) {
      final b = withDuties(sixDuties);
      final sunday = b.rosters['grace']!;
      final four = sunday['2026-10-04_sunday']!;
      sunday['2026-10-04_sunday'] = four.copyWith(
        duties: [
          for (final d in four.duties) d.role == '司會' ? const Duty(role: '司會', people: ['林同工', '王牧師']) : d,
        ],
      );
      sunday['2026-10-11_sunday'] = Roster(
        type: 'sunday',
        day: Day(2026, 10, 11),
        duties: const [Duty(role: '司琴')],
        noService: true,
        noServiceReason: reason,
      );
      return b;
    }

    /// The cells of [role] across the days, left to right.
    List<Rect> rowOf(WidgetTester tester, String role) {
      final row = find.byWidgetPredicate((w) => w is Semantics && (w.properties.label ?? '').startsWith('$role, '));
      return [for (var i = 0; i < row.evaluate().length; i++) tester.getRect(row.at(i))]
        ..sort((a, b) => a.left.compareTo(b.left));
    }

    for (final (width, language, label, reason) in [
      (390.0, const Locale('zh', 'TW'), '沒有聚會', ''),
      (390.0, const Locale('zh', 'TW'), '沒有聚會・過年暫停', '過年暫停'),
      (390.0, const Locale('en'), 'No service · Joint service', 'Joint service'),
      (1200.0, const Locale('zh', 'TW'), '沒有聚會', ''),
    ]) {
      testWidgets('$language, ${width.toInt()} wide${reason.isEmpty ? '' : ', with why'}', (tester) async {
        await pumpApp(tester, noServiceWeek(reason: reason), deviceLocales: [language]);
        tester.view.physicalSize = Size(width, 844) * tester.view.devicePixelRatio;
        await settle(tester);
        await go(tester, '/rosters/plan/sunday');
        final block = find.byType(NoServiceBlock);
        expect(block, findsOneWidget, reason: 'one block, merged over its rows');
        final area = tester.getRect(block);
        final (first, last) = (rowOf(tester, '司會'), rowOf(tester, '燈光'));
        expect(area.top, moreOrLessEquals(first.first.top, epsilon: 1), reason: 'from the first duty’s row');
        expect(area.bottom, moreOrLessEquals(last.first.bottom, epsilon: 1), reason: 'to the last’s');
        expect(area.left, moreOrLessEquals(first[0].right, epsilon: 1), reason: 'in 10/11’s column');
        expect(area.right, moreOrLessEquals(first[1].left, epsilon: 1), reason: 'up to 10/18’s');

        final card = find.descendant(of: block, matching: find.bySemanticsLabel(label));
        expect(card, findsOneWidget);
        expect(tester.getRect(card).center.dy, moreOrLessEquals(area.center.dy, epsilon: 1), reason: 'in its middle');
        expect(tester.getRect(card).center.dx, moreOrLessEquals(area.center.dx, epsilon: 1));
        if (language.languageCode == 'zh') {
          // Down, a character a line; why in a column to its left.
          final words = tester.getRect(find.text('沒\n有\n聚\n會'));
          expect(words.height, greaterThan(words.width * 3));
          if (reason.isNotEmpty) {
            expect(tester.getRect(find.text('過\n年\n暫\n停')).right, lessThanOrEqualTo(words.left));
          }
        } else {
          expect(find.descendant(of: block, matching: find.text('No service')), findsOneWidget);
          expect(find.descendant(of: block, matching: find.text(reason)), findsOneWidget);
        }
        // The rows no taller for it.
        for (final role in sixDuties) {
          expect(rowOf(tester, role).first.height, lessThanOrEqualTo(64), reason: '$role’s row');
        }

        await tester.tap(block);
        await settle(tester);
        expect(
          find.text(language.languageCode == 'zh' ? '恢復聚會' : 'Restore service'),
          findsOneWidget,
          reason: 'its day opens, where it is undone',
        );
      });
    }
  });

  testWidgets('⋯ each item has an icon before a short name, set in groups by dividers: 看, then 匯入 and 分享', (
    tester,
  ) async {
    await pumpApp(tester, seededChurch());
    await go(tester, '/rosters/plan/sunday');
    await tester.tap(find.byIcon(Symbols.more_horiz_rounded));
    await settle(tester);
    final items = find.byType(PopupMenuItem<String>);
    expect(items, findsNWidgets(5));
    final expected = [
      (Symbols.event_busy_rounded, '不能服事的日子'),
      (Symbols.bar_chart_rounded, '排了幾次'),
      (Symbols.photo_camera_rounded, '匯入服事表'),
      (Symbols.ios_share_rounded, '分享服事表'),
      (Symbols.delete_rounded, '移除服事項目'),
    ];
    for (var i = 0; i < expected.length; i++) {
      final (icon, text) = expected[i];
      expect(
        find.descendant(of: items.at(i), matching: find.byIcon(icon)),
        findsOneWidget,
        reason: text,
      );
      expect(find.descendant(of: items.at(i), matching: find.text(text)), findsOneWidget);
    }
    final dividers = find.byType(PopupMenuDivider);
    expect(dividers, findsNWidgets(2), reason: 'between 排了幾次 and 匯入服事表, and before 移除服事項目');
    expect(tester.getTopLeft(dividers.first).dy, greaterThan(tester.getTopLeft(find.text('排了幾次')).dy));
    expect(tester.getTopLeft(dividers.first).dy, lessThan(tester.getTopLeft(find.text('匯入服事表')).dy));
    expect(tester.getTopLeft(dividers.last).dy, greaterThan(tester.getTopLeft(find.text('分享服事表')).dy));
  });

  testWidgets('⋯ 分享服事表: a month of the roster as a picture, the months around it a tap away', (tester) async {
    final saver = _Saver();
    final b = seededChurch();
    await pumpApp(tester, b, overrides: [fileSaverProvider.overrideWithValue(saver)]);
    await go(tester, '/rosters/plan/sunday');
    await tester.tap(find.byIcon(Symbols.more_horiz_rounded));
    await settle(tester);
    await tester.tap(find.text('分享服事表'));
    await settle(tester);
    final picture = find.byType(RosterImage);
    expect(find.descendant(of: picture, matching: find.text('主日崇拜')), findsOneWidget);
    expect(find.descendant(of: picture, matching: find.text('2026年10月')), findsOneWidget);
    expect(find.descendant(of: picture, matching: find.text('恩典堂')), findsOneWidget);
    expect(
      find.descendant(of: picture, matching: find.text('聖餐')),
      findsOneWidget,
      reason: "the day's 特別活動",
    );
    expect(
      find.descendant(of: picture, matching: find.text('待定')),
      findsNothing,
      reason: 'only who is arranged',
    );
    // A duty a row, a day a column: tall like a phone however many duties.
    final day11 = find.descendant(of: picture, matching: find.text('10月11日'));
    final day18 = find.descendant(of: picture, matching: find.text('10月18日'));
    expect(tester.getTopLeft(day11).dy, tester.getTopLeft(day18).dy);
    expect(tester.getTopLeft(day11).dx, lessThan(tester.getTopLeft(day18).dx));
    final duty = find.descendant(of: picture, matching: find.text('司會'));
    final person = find.descendant(of: picture, matching: find.text('王牧師')).first;
    expect(tester.getTopLeft(duty).dy, tester.getTopLeft(person).dy);
    expect(tester.getTopLeft(duty).dx, lessThan(tester.getTopLeft(person).dx));
    expect(tester.getCenter(person).dx, closeTo(tester.getCenter(day11).dx, 60));

    await tester.tap(find.byTooltip('下個月').last);
    await settle(tester);
    expect(find.descendant(of: picture, matching: find.text('主日崇拜')), findsOneWidget);
    expect(find.descendant(of: picture, matching: find.text('2026年11月')), findsOneWidget);

    await tester.tap(find.text('分享'));
    // Drawn off the test's clock: as long as it takes, under load too.
    for (var i = 0; i < 50 && saver.files.isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    await settle(tester);
    final (name, bytes, mime) = saver.files.single;
    expect(name, '主日崇拜 2026年11月.png');
    expect(mime, 'image/png');
    expect(bytes.take(4), [0x89, 0x50, 0x4E, 0x47]);
    expect(find.textContaining('分享後'), findsNothing, reason: 'shared the first time: nothing to mark');
    final kept = b.shareSnapshots['grace']!['sunday_2026-11']!;
    expect(kept.by, 'pastor');
    expect(kept.month.duties, ['司會', '司琴', '招待']);
  });

  group('分享圖片 marks what changed since the month was last shared', () {
    /// [b] with October as it is now shared on 9月20日.
    void sharedOctober(MemoryBackend b) {
      final days = [savedDay(b, 4), savedDay(b, 11)];
      b.shareSnapshots['grace'] = {
        'sunday_2026-10': ShareSnapshot(
          month: SharedMonth.of(service: 'sunday', month: Day(2026, 10, 1), duties: sundayService.duties, days: days),
          at: DateTime.utc(2026, 9, 20, 4),
          by: 'editor',
        ),
      };
    }

    Future<Finder> openPicture(WidgetTester tester, MemoryBackend b) async {
      await pumpApp(tester, b);
      await go(tester, '/rosters/plan/sunday');
      await tester.tap(find.byIcon(Symbols.more_horiz_rounded));
      await settle(tester);
      await tester.tap(find.text('分享服事表'));
      await settle(tester);
      return find.byType(RosterImage);
    }

    /// [name] in [picture] on the mark, struck through or not.
    Finder marked(Finder picture, String name, {bool struck = false}) => find.descendant(
      of: picture,
      matching: find.byWidgetPredicate(
        (w) =>
            w is Container &&
            (w.decoration as BoxDecoration?)?.color == RosterImage.marked &&
            w.child is Text &&
            (w.child as Text).data == name &&
            ((w.child as Text).style?.decoration == TextDecoration.lineThrough) == struck,
      ),
    );

    testWidgets('換人 marked, 拿掉 struck through, filled in left as it is; the switch takes them off', (tester) async {
      final b = seededChurch();
      sharedOctober(b);
      final day4 = savedDay(b, 4);
      final day11 = savedDay(b, 11);
      b.rosters['grace']![day4.id] = day4.copyWith(
        duties: const [
          Duty(role: '司會', people: ['王牧師'], uids: {'王牧師': 'pastor'}),
          Duty(role: '司琴', people: ['李美玉'], uids: {'李美玉': 'mei'}),
          Duty(role: '招待', people: ['陳志豪'], uids: {'陳志豪': 'hao'}),
        ],
      );
      b.rosters['grace']![day11.id] = day11.copyWith(
        duties: const [
          Duty(role: '司會', people: ['王牧師'], uids: {'王牧師': 'pastor'}),
          Duty(role: '司琴', people: ['陳志豪'], uids: {'陳志豪': 'hao'}),
          Duty(role: '招待', people: ['李美玉'], uids: {'李美玉': 'mei'}),
        ],
      );
      final picture = await openPicture(tester, b);
      expect(marked(picture, '王牧師'), findsOneWidget, reason: 'on in 林同工’s place');
      expect(marked(picture, '李美玉', struck: true), findsOneWidget, reason: 'taken off 招待 on the 4th');
      expect(marked(picture, '陳志豪'), findsNothing, reason: '司琴 on the 11th was empty');
      expect(find.descendant(of: picture, matching: find.text('9月20日分享後有 2 處異動')), findsOneWidget);
      expect(find.text('標出 9月20日分享後的異動'), findsOneWidget);

      await tester.tap(find.text('標出 9月20日分享後的異動'));
      await settle(tester);
      expect(marked(picture, '王牧師'), findsNothing);
      expect(
        find.descendant(of: picture, matching: find.text('李美玉')),
        findsNWidgets(2),
        reason: 'only who is on',
      );
      expect(find.descendant(of: picture, matching: find.textContaining('異動')), findsNothing);
    });

    testWidgets('changed past half the names shared: nothing marked, an update', (tester) async {
      final b = seededChurch();
      sharedOctober(b);
      final day4 = savedDay(b, 4);
      b.rosters['grace']![day4.id] = day4.copyWith(
        duties: const [
          Duty(role: '司會', people: ['王牧師'], uids: {'王牧師': 'pastor'}),
          Duty(role: '司琴', people: ['陳志豪'], uids: {'陳志豪': 'hao'}),
          Duty(role: '招待', people: ['John Chen'], uids: {'John Chen': 'john'}),
        ],
      );
      final picture = await openPicture(tester, b);
      expect(marked(picture, '王牧師'), findsNothing);
      expect(find.descendant(of: picture, matching: find.text('9月20日分享後的更新版')), findsOneWidget);
      expect(find.textContaining('標出'), findsNothing, reason: 'nothing to mark, no switch');
    });

    testWidgets('as shared: nothing marked, no switch', (tester) async {
      final b = seededChurch();
      sharedOctober(b);
      final picture = await openPicture(tester, b);
      expect(find.descendant(of: picture, matching: find.textContaining('分享後')), findsNothing);
      expect(find.textContaining('標出'), findsNothing);
    });
  });

  testWidgets('分享圖片 of a month half gone: its arranged days gone by are in it, the empty ones not', (tester) async {
    await pumpApp(tester, seededChurch(clock: () => ChurchTimeZone.taipei.instantOf(DateTime.utc(2026, 10, 20, 1))));
    await go(tester, '/rosters/plan/sunday');
    await tester.tap(find.byIcon(Symbols.more_horiz_rounded));
    await settle(tester);
    await tester.tap(find.text('分享服事表'));
    await settle(tester);
    final picture = find.byType(RosterImage);
    expect(find.descendant(of: picture, matching: find.text('主日崇拜')), findsOneWidget);
    expect(find.descendant(of: picture, matching: find.text('2026年10月')), findsOneWidget);
    expect(
      find.descendant(of: picture, matching: find.text('林同工')),
      findsOneWidget,
      reason: 'the 4th, arranged',
    );
    expect(
      find.descendant(of: picture, matching: find.text('王牧師')),
      findsOneWidget,
      reason: 'the 11th, arranged',
    );
    expect(
      find.descendant(of: picture, matching: find.text('10月18日')),
      findsNothing,
      reason: 'gone by, nobody on it',
    );
    expect(
      find.descendant(of: picture, matching: find.text('10月25日')),
      findsOneWidget,
      reason: 'still to come',
    );
  });

  for (final width in [360.0, 390.0]) {
    testWidgets('完成\'s 「已儲存　通知 N 位同工」 is one line, ${width.toInt()} wide (#197)', (tester) async {
      await pumpApp(tester, seededChurch());
      tester.view.physicalSize = Size(width, 844) * tester.view.devicePixelRatio;
      await settle(tester);
      await go(tester, '/rosters/plan/sunday');
      await pick(tester, '司琴', 11, '李美玉');
      await finish(tester);
      final (saved, action) = (tester.getRect(find.text('已儲存')), tester.getRect(offered));
      expect(action.left, greaterThan(saved.right), reason: 'beside it, not under it');
      expect(action.center.dy, moreOrLessEquals(saved.center.dy, epsilon: 2), reason: 'on the same line');
      expect(tester.getSize(find.byType(SnackBar)).height, lessThan(64), reason: 'one row high');
      for (final text in [find.text('已儲存'), offered]) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find.descendant(of: text, matching: find.byType(RichText)),
        );
        expect(paragraph.didExceedMaxLines, isFalse, reason: 'not cut');
      }
    });
  }

  testWidgets('a cell picks its people on screen; 完成 saves them all, asks, and 通知 tells each once, going back', (
    tester,
  ) async {
    final b = seededChurch();
    final telemetry = RecordingTelemetry();
    await pumpApp(tester, b, overrides: [telemetryProvider.overrideWithValue(telemetry)]);
    await go(tester, '/rosters/plan/sunday');
    expect(find.text('2026年10月'), findsOneWidget);
    expect(find.text('2026年11月'), findsNothing, reason: 'a month at a time');

    await tester.tap(cell('司琴', 11));
    await settle(tester);
    await tester.tap(find.text('李美玉').last);
    await settle(tester);
    expect(find.descendant(of: cell('司琴', 11), matching: find.text('李美玉')), findsOneWidget);
    expect(peopleOn(b, 11, '司琴'), isEmpty, reason: 'not saved until 完成');
    expect(waiting(b), isEmpty);
    await pick(tester, '司琴', 18, '李美玉');
    expect(telemetry.named('roster_edit'), isEmpty);

    await tester.tap(find.text('完成'));
    await settle(tester);
    expect(peopleOn(b, 11, '司琴'), ['李美玉']);
    expect(peopleOn(b, 18, '司琴'), ['李美玉']);
    expect(telemetry.named('roster_edit'), [
      {'via': 'plan'},
    ], reason: 'saved at once, together');
    expect(path(tester), '/rosters', reason: '完成 asks nothing and goes');
    expect(find.text('已儲存'), findsOneWidget);
    expect(find.text('通知 1 位同工'), findsOneWidget, reason: 'one person on two days');
    expect(telemetry.named('roster_notify'), isEmpty, reason: 'not before 通知');
    await notify(tester);
    expect(find.text('已通知 1 位同工'), findsOneWidget);
    expect(telemetry.named('roster_notify'), [
      {'people': 1},
    ], reason: 'once, at 完成');
    expect(waiting(b), isEmpty);
    expect(path(tester), '/rosters');
  });

  testWidgets('a picker left open after 安排服事 is gone still lays out (prod error 2026-11-07)', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await tester.tap(cell('司琴', 11));
    await settle(tester);
    expect(find.text('李美玉'), findsWidgets);

    // The page that opened the sheet goes (a back, a link), the sheet stays.
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/rosters');
    await settle(tester);
    expect(find.byType(PlanWeeksScreen, skipOffstage: false), findsNothing);
    expect(find.byType(PeoplePicker), findsOneWidget);
    // The sheet lays out again: the window turns, or the keyboard comes up.
    tester.view.physicalSize = tester.view.physicalSize.flipped;
    addTearDown(tester.view.resetPhysicalSize);
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('李美玉'), findsWidgets);
  });

  testWidgets('what it reads fails: says so with 再試一次, not an empty table', (tester) async {
    final b = seededChurch();
    var fail = true;
    await pumpApp(
      tester,
      b,
      overrides: [
        staffOrderProvider.overrideWith(
          (ref, type) => fail
              ? Stream.error(const CloudException(CloudErrorCode.unavailable))
              : Stream.value(b.staffOrders['grace']?[type] ?? StaffOrder()),
        ),
      ],
    );
    await go(tester, '/rosters/plan/sunday');
    expect(find.text('載入失敗，請檢查網路後再試一次'), findsOneWidget);
    fail = false;
    await tester.tap(find.text('再試一次'));
    await settle(tester);
    expect(find.text('2026年10月'), findsOneWidget);
  });

  testWidgets('完成\'s 已儲存 stays out of the first frames of going back, then offers 通知 as before (#189b)', (
    tester,
  ) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await pick(tester, '司琴', 11, '李美玉');

    await tester.tap(find.text('完成'));
    for (var i = 0; i < 20 && path(tester) != '/rosters'; i++) {
      await tester.pump();
    }
    expect(path(tester), '/rosters', reason: 'going back');
    for (var i = 0; i < 6; i++) {
      expect(find.text('已儲存'), findsNothing, reason: 'frame $i of the slide');
      await tester.pump(const Duration(milliseconds: 16));
    }
    await settle(tester);
    expect(find.text('已儲存'), findsOneWidget);
    expect(find.text('通知 1 位同工'), findsOneWidget);
    await notify(tester);
    expect(find.text('已通知 1 位同工'), findsOneWidget);
  });

  testWidgets('完成 with nobody to tell just goes back', (tester) async {
    final b = NotifyingBackend();
    await pumpApp(tester, seededChurch(into: b));
    await go(tester, '/rosters/plan/sunday');
    await tester.tap(find.text('完成'));
    await settle(tester);
    expect(path(tester), '/rosters');
    expect(offered, findsNothing);
    expect(find.textContaining('已通知'), findsNothing);
    expect(b.told, isEmpty, reason: 'nothing changed here');
  });

  testWidgets('完成 with none of the 同工 to tell asks nothing, and still tells who oversees the days, quietly', (
    tester,
  ) async {
    final b = NotifyingBackend()..notice = (people: 0, later: false);
    seededChurch(into: b);
    // Without an account, and nobody in a family to hear of them.
    b.pendingMembers['grace'] = {
      'kid': const PendingMember(
        id: 'kid',
        name: '林小恩',
        zones: [
          Zone(serviceType: 'sunday', duties: ['司琴']),
        ],
      ),
    };
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await pick(tester, '司琴', 11, '林小恩');
    await finish(tester);
    expect(offered, findsNothing, reason: 'none of the 同工 to tell');
    expect(path(tester), '/rosters');
    expect(peopleOn(b, 11, '司琴'), ['林小恩']);
    expect(b.told, [
      ['sunday'],
    ], reason: 'who oversees the day hears');
    expect(find.textContaining('通知'), findsNothing, reason: 'nothing said');

    // A failure says nothing either.
    b.error = const CloudException(CloudErrorCode.unavailable);
    await go(tester, '/rosters/plan/sunday');
    await pick(tester, '司琴', 18, '林小恩');
    await finish(tester);
    expect(b.told, [
      ['sunday'],
      ['sunday'],
    ]);
    expect(path(tester), '/rosters');
    expect(find.text('再試一次'), findsNothing);
  });

  testWidgets('完成 with only myself changed asks nothing, and tells who oversees the day', (tester) async {
    final b = NotifyingBackend()..notice = (people: 0, later: false);
    seededChurch(into: b, as: editor);
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await pick(tester, '司會', 18, '林同工');
    await finish(tester);
    expect(peopleOn(b, 18, '司會'), ['林同工']);
    expect(offered, findsNothing, reason: 'nobody else to tell');
    expect(path(tester), '/rosters');
    expect(b.told, [
      ['sunday'],
    ]);
  });

  testWidgets('通知 left untapped tells nobody, then or later; the next 完成 offers them too', (tester) async {
    final b = seededChurch(into: NotifyingBackend());
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await pick(tester, '司琴', 11, '李美玉');
    await finish(tester);
    expect(find.text('通知 1 位同工'), findsOneWidget);
    await letToastGo(tester);
    expect(path(tester), '/rosters');
    expect((b as NotifyingBackend).told, isEmpty, reason: 'not even who oversees it');
    expect(peopleOn(b, 11, '司琴'), ['李美玉'], reason: 'saved, shown as it is');
    expect(waiting(b), {'mei'}, reason: 'nobody told');
    expect(find.textContaining('通知'), findsNothing, reason: 'nothing offered on the page behind');

    // Back and out again: nothing asked, nothing said.
    await go(tester, '/rosters/plan/sunday');
    expect(shownOn('司琴', 11, '李美玉'), findsOneWidget, reason: 'not hidden while untold');
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(path(tester), '/rosters');
    expect(find.textContaining('通知'), findsNothing);
    expect(waiting(b), {'mei'});

    await go(tester, '/rosters/plan/sunday');
    await pick(tester, '招待', 11, '陳志豪');
    // Several on 招待: its own 完成.
    await tester.tap(find.text('完成').last);
    await settle(tester);
    await finish(tester);
    expect(find.text('通知 2 位同工'), findsOneWidget, reason: 'the one not told before, and the one now');
    await notify(tester);
    expect(waiting(b), isEmpty);
  });

  testWidgets(
    '⋯ offers 通知 N 位同工 first while someone waits; asked with their names, 取消 tells nobody, 通知 saves and tells, staying',
    (
      tester,
    ) async {
      final b = seededChurch(into: NotifyingBackend());
      await pumpApp(tester, b);
      await go(tester, '/rosters/plan/sunday');
      await tester.tap(find.byIcon(Symbols.more_horiz_rounded));
      await settle(tester);
      expect(offered, findsNothing, reason: 'nobody to tell');
      await tester.tapAt(const Offset(8, 8));
      await settle(tester);

      await pick(tester, '司琴', 11, '李美玉');
      await tester.tap(find.byIcon(Symbols.more_horiz_rounded));
      await settle(tester);
      final items = find.byType(PopupMenuItem<String>);
      expect(
        find.descendant(of: items.first, matching: find.text('通知 1 位同工')),
        findsOneWidget,
        reason: 'first',
      );
      await tester.tap(find.text('通知 1 位同工'));
      await settle(tester);
      expect(find.text('通知 1 位同工？'), findsOneWidget);
      expect(find.text('李美玉'), findsWidgets, reason: 'whom');
      await tester.tap(find.text('取消'));
      await settle(tester);
      expect((b as NotifyingBackend).told, isEmpty);
      expect(peopleOn(b, 11, '司琴'), isEmpty, reason: 'not saved either');
      expect(path(tester), '/rosters/plan/sunday');

      await tester.tap(find.byIcon(Symbols.more_horiz_rounded));
      await settle(tester);
      await tester.tap(find.text('通知 1 位同工'));
      await settle(tester);
      await tester.tap(find.text('通知').last);
      await settle(tester);
      expect(peopleOn(b, 11, '司琴'), ['李美玉'], reason: 'saved first');
      expect(b.told, [
        ['sunday'],
      ]);
      expect(waiting(b), isEmpty);
      expect(find.text('已通知 1 位同工'), findsOneWidget);
      expect(path(tester), '/rosters/plan/sunday', reason: 'still arranging');

      await tester.tap(find.byIcon(Symbols.more_horiz_rounded));
      await settle(tester);
      expect(offered, findsNothing, reason: 'all told');
    },
  );

  testWidgets('what waits put back as it was: nobody left to tell, nothing asked', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await pick(tester, '司琴', 11, '李美玉');
    await finish(tester);
    await letToastGo(tester);
    expect(waiting(b), {'mei'});

    await go(tester, '/rosters/plan/sunday');
    // Taken off again: as it was before she waited.
    await tester.tap(cell('司琴', 11));
    await settle(tester);
    await tester.tap(find.text('李美玉').last);
    await settle(tester);
    await tester.tap(find.text('完成').last);
    await settle(tester);
    expect(shownOn('司琴', 11, '李美玉'), findsNothing);
    await finish(tester);
    expect(offered, findsNothing, reason: 'on and off again');
    expect(path(tester), '/rosters');
  });

  testWidgets('a day gone by left untold is not asked about', (tester) async {
    final b = seededChurch();
    b.planned['grace'] = {
      '${Roster.idFor('sunday', Day(2026, 9, 27))}/mei': (service: 'sunday', roles: const ['司琴']),
    };
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await finish(tester);
    expect(offered, findsNothing);
  });

  testWidgets('a duty’s 負責人 is asked only about the duties they lead', (tester) async {
    final b = seededChurch(
      extra: [
        staffMei.withIdentities(const [DutyLead('sunday', '司琴')]),
        const Member(
          uid: 'hao',
          name: '陳志豪',
          zones: [
            Zone(serviceType: 'sunday', duties: ['司琴', '招待']),
          ],
        ),
        johnOnSunday,
      ],
      as: staffMei,
    );
    // Someone else's change to 招待, waiting since a 先不要.
    b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 11))] = savedDay(b, 11).copyWith(
      duties: [
        ...savedDay(b, 11).duties.where((d) => d.role != '招待'),
        const Duty(role: '招待', people: ['John Chen'], uids: {'John Chen': 'john'}),
      ],
    );
    b.planned['grace'] = {
      '${Roster.idFor('sunday', Day(2026, 10, 11))}/john': (service: 'sunday', roles: const <String>[]),
    };
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await finish(tester);
    expect(offered, findsNothing, reason: 'not a duty she leads');

    await go(tester, '/rosters/plan/sunday');
    await pick(tester, '司琴', 11, '陳志豪');
    await finish(tester);
    expect(find.text('通知 1 位同工'), findsOneWidget, reason: 'only 司琴');
    await notify(tester);
    expect(find.text('已通知 1 位同工'), findsOneWidget, reason: 'as many as asked about');
    expect(waiting(b), {'john'}, reason: 'his 招待 still waits for whoever arranges it');
  });

  testWidgets('通知 for two services is one call, so each person hears once', (tester) async {
    final b = NotifyingBackend()..notice = (people: 2, later: false);
    seededChurch(into: b, extra: [johnOnSunday]);
    // 青年崇拜's change, waiting since a 先不要.
    b.rosters['grace']![Roster.idFor('youth', Day(2026, 10, 10))] = Roster(
      type: 'youth',
      day: Day(2026, 10, 10),
      duties: const [
        Duty(role: '司會', people: ['John Chen'], uids: {'John Chen': 'john'}),
      ],
    );
    b.planned['grace'] = {
      '${Roster.idFor('youth', Day(2026, 10, 10))}/john': (service: 'youth', roles: const <String>[]),
    };
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await pick(tester, '司琴', 11, '李美玉');
    await finish(tester);
    expect(find.text('通知 2 位同工'), findsOneWidget, reason: 'one of each service');
    await notify(tester);
    expect(b.told, hasLength(1), reason: 'one call for both services');
    expect(b.told.single.toSet(), {'sunday', 'youth'});
  });

  testWidgets('one without an account whose family hears of them is counted, and told', (tester) async {
    final b = seededChurch();
    b.pendingMembers['grace'] = {
      'kid': const PendingMember(
        id: 'kid',
        name: '林小恩',
        zones: [
          Zone(serviceType: 'sunday', duties: ['司琴']),
        ],
      ),
    };
    b.households['grace'] = {
      'f1': const Household(id: 'f1', people: ['mei', 'kid'], noAccount: ['kid']),
    };
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await pick(tester, '司琴', 11, '林小恩');
    await finish(tester);
    expect(find.text('通知 1 位同工'), findsOneWidget, reason: 'her family hears of her');
    await notify(tester);
    expect(find.text('已通知 1 位同工'), findsOneWidget);
  });

  testWidgets('back from a date and 完成 at once, before the backend has read the day: still asks', (tester) async {
    final b = seededChurch(into: NotifyingBackend()..lagging = true);
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await pick(tester, '司琴', 11, '李美玉');
    await tester.tap(date(11));
    await settle(tester);
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    await finish(tester);
    expect(find.text('通知 1 位同工'), findsOneWidget, reason: 'saved here, not told');
  });

  testWidgets('leaving with changes not saved asks first: 放棄變更 drops them, 繼續編輯 stays', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await pick(tester, '司琴', 11, '李美玉');
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(find.text('放棄變更？'), findsOneWidget);
    await tester.tap(find.text('繼續編輯'));
    await settle(tester);
    expect(path(tester), '/rosters/plan/sunday');
    expect(find.descendant(of: cell('司琴', 11), matching: find.text('李美玉')), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await settle(tester);
    await tester.tap(find.text('放棄變更').last);
    await settle(tester);
    expect(path(tester), '/rosters');
    expect(peopleOn(b, 11, '司琴'), isEmpty);
    expect(waiting(b), isEmpty, reason: 'nothing saved, nobody to tell');

    await go(tester, '/rosters/plan/sunday');
    expect(
      find.descendant(of: cell('司琴', 11), matching: find.text('李美玉')),
      findsNothing,
      reason: 'dropped',
    );
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(path(tester), '/rosters', reason: 'nothing changed: gone at once');
  });

  testWidgets('people saved here before a date opened, not yet told: leaving says nothing; 完成 asks', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await pick(tester, '司琴', 11, '李美玉');
    // A date saves what was changed, and tells nobody yet.
    await tester.tap(date(11));
    await settle(tester);
    expect(peopleOn(b, 11, '司琴'), ['李美玉']);
    expect(waiting(b), {'mei'});
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(path(tester), '/rosters');
    expect(find.textContaining('通知'), findsNothing);
    expect(waiting(b), {'mei'});

    await go(tester, '/rosters/plan/sunday');
    await finish(tester);
    expect(find.text('通知 1 位同工'), findsOneWidget, reason: 'nothing changed now, someone waiting');
    await notify(tester);
    expect(find.text('已通知 1 位同工'), findsOneWidget);
    expect(waiting(b), isEmpty);
  });

  testWidgets('on an iPhone a swipe from the edge leaves at once with nothing changed, and asks first with', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/plan/sunday');
      await tester.dragFrom(const Offset(2, 300), const Offset(500, 0));
      await settle(tester);
      expect(path(tester), '/rosters');

      await go(tester, '/rosters/plan/sunday');
      await pick(tester, '司琴', 11, '李美玉');
      await tester.tap(find.byType(BackButton));
      await settle(tester);
      expect(find.text('放棄變更？'), findsOneWidget, reason: 'from below, as iPhone asks');
      await tester.tap(find.text('放棄變更').last);
      await settle(tester);
      expect(path(tester), '/rosters');
      expect(peopleOn(b, 11, '司琴'), isEmpty);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('more duties than days: a duty a row, a day a column, a month at a time; ‹ › and a swipe', (
    tester,
  ) async {
    await pumpApp(tester, withDuties(sixDuties));
    await go(tester, '/rosters/plan/sunday');
    final (four, eleven, host) = (
      tester.getRect(cell('司琴', 4)),
      tester.getRect(cell('司琴', 11)),
      tester.getRect(cell('司會', 4)),
    );
    expect(eleven.top, four.top, reason: 'one duty along a row');
    expect(eleven.left, greaterThan(four.left));
    expect(host.left, four.left, reason: 'one day down a column');
    expect(host.bottom, lessThanOrEqualTo(four.top));
    final name = tester.getRect(find.text('司琴'));
    expect(name.right, lessThanOrEqualTo(four.left), reason: 'the duties named at the start of their rows');
    expect(name.center.dy, moreOrLessEquals(four.center.dy, epsilon: 1));

    expect(find.text('2026年10月'), findsOneWidget);
    expect(tester.widget<IconButton>(find.widgetWithIcon(IconButton, Symbols.chevron_left_rounded)).onPressed, isNull);
    await tester.tap(find.byTooltip('下個月'));
    await settle(tester);
    expect(find.text('2026年11月'), findsOneWidget);
    expect(find.bySemanticsLabel('司琴, 11月1日 週日'), findsOneWidget);
    expect(cell('司琴', 4), findsNothing);
    await tester.tap(find.byTooltip('上個月'));
    await settle(tester);
    expect(find.text('2026年10月'), findsOneWidget);

    // Its days fit: a swipe across it changes the month too.
    await tester.fling(cell('司琴', 11), const Offset(200, 0), 800);
    await settle(tester);
    expect(find.text('2026年10月'), findsOneWidget, reason: 'nothing before this month');
    await tester.fling(cell('司琴', 11), const Offset(-200, 0), 800);
    await settle(tester);
    expect(find.text('2026年11月'), findsOneWidget);
  });

  testWidgets('no more duties than days: a day a row, a duty a column, a month at a time; ‹ › and a swipe', (
    tester,
  ) async {
    await pumpApp(tester, seededChurch());
    await go(tester, '/rosters/plan/sunday');
    final (four, eleven, host) = (
      tester.getRect(cell('司琴', 4)),
      tester.getRect(cell('司琴', 11)),
      tester.getRect(cell('司會', 4)),
    );
    expect(eleven.left, four.left, reason: 'one duty down a column');
    expect(eleven.top, greaterThan(four.top));
    expect(host.top, four.top, reason: 'one day along a row');
    expect(host.right, lessThanOrEqualTo(four.left));
    final name = tester.getRect(find.text('司琴'));
    expect(name.bottom, lessThanOrEqualTo(four.top), reason: 'the duties named at the top');
    expect(tester.getRect(date(4)).right, lessThanOrEqualTo(host.left), reason: 'the dates at the start');

    expect(find.text('2026年10月'), findsOneWidget);
    await tester.tap(find.byTooltip('下個月'));
    await settle(tester);
    expect(find.text('2026年11月'), findsOneWidget);
    expect(cell('司琴', 4), findsNothing);
    await tester.fling(find.bySemanticsLabel('司琴, 11月8日 週日'), const Offset(200, 0), 800);
    await settle(tester);
    expect(find.text('2026年10月'), findsOneWidget, reason: 'a swipe back');
  });

  testWidgets('which way is the month’s: five duties run a duty a row through four Sundays, a day a row through five', (
    tester,
  ) async {
    await pumpApp(tester, withDuties(['司會', '司琴', '招待', '音控', '投影']));
    await go(tester, '/rosters/plan/sunday');
    expect(tester.getRect(cell('司琴', 11)).top, tester.getRect(cell('司琴', 4)).top, reason: 'October: along a row');
    await tester.tap(find.byTooltip('下個月'));
    await settle(tester);
    Finder nov(String role, int day) => find.bySemanticsLabel('$role, 11月$day日 週日');
    expect(tester.getRect(nov('司琴', 8)).left, tester.getRect(nov('司琴', 1)).left, reason: 'November: down a column');
    expect(tester.getRect(nov('司琴', 8)).top, greaterThan(tester.getRect(nov('司琴', 1)).top));
  });

  testWidgets('a 負責人 of two duties sees a day a row, the two across', (tester) async {
    const worship = Ministry(id: 'worship', name: '敬拜團');
    final b = seededChurch(
      extra: [
        staffMei.withIdentities(const [DutyLead('sunday', '司琴'), DutyLead('sunday', '招待')]),
      ],
      as: staffMei,
    );
    b.ministries['grace'] = const MinistrySettings(ministries: [worship], ids: ['worship']);
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    expect(cell('司會', 4), findsNothing);
    expect(tester.getRect(cell('招待', 4)).top, tester.getRect(cell('司琴', 4)).top);
    expect(tester.getRect(cell('司琴', 11)).top, greaterThan(tester.getRect(cell('司琴', 4)).top));
  });

  testWidgets('a day a row: its date at its top whatever is under it; the duties’ names at the top of theirs', (
    tester,
  ) async {
    await pumpApp(tester, seededChurch());
    await go(tester, '/rosters/plan/sunday');
    double inset(int day) =>
        tester.getRect(find.descendant(of: date(day), matching: find.text('$day'))).top - tester.getRect(date(day)).top;
    expect(inset(4), inset(11), reason: '聖餐 under the 4th moves nothing');
    final weekday = find.descendant(of: date(4), matching: find.text('週日'));
    final four = find.descendant(of: date(4), matching: find.text('4'));
    expect(tester.getRect(weekday).left, greaterThan(tester.getRect(four).right), reason: 'on the one line');
    expect(
      tester.getRect(shownOn('司會', 4, '林同工')).top,
      lessThan(tester.getRect(four).bottom),
      reason: 'who serves level with the date',
    );
    for (final role in ['司會', '司琴', '招待']) {
      expect(tester.getRect(find.text(role)).top, tester.getRect(find.text('司會')).top, reason: role);
    }
  });

  testWidgets('a date and its weekday at the top of their column, its 特別活動 under; the heads all as tall', (
    tester,
  ) async {
    await pumpApp(tester, withDuties(sixDuties));
    await go(tester, '/rosters/plan/sunday');
    // The 4th has 聖餐 under it, the 11th nothing.
    final (four, eleven) = (
      find.descendant(of: date(4), matching: find.text('4')),
      find.descendant(of: date(11), matching: find.text('11')),
    );
    expect(tester.getRect(four).top, tester.getRect(eleven).top, reason: 'dates do not move for what is under them');
    final weekday = find.descendant(of: date(4), matching: find.text('週日'));
    expect(tester.getRect(weekday).left, greaterThan(tester.getRect(four).right), reason: 'on the one line');
    expect(tester.getRect(weekday).top, lessThan(tester.getRect(four).bottom));
    final event = find.descendant(of: date(4), matching: find.text('聖餐'));
    expect(tester.getRect(event).top, greaterThanOrEqualTo(tester.getRect(four).bottom));
    expect(tester.getRect(date(4)).height, tester.getRect(date(11)).height);
  });

  testWidgets('five Sundays fit a phone, three-character names whole; a longer one on two lines, not cut', (
    tester,
  ) async {
    final b = withDuties(sixDuties);
    final id = Roster.idFor('sunday', Day(2026, 11, 8));
    b.rosters['grace']![id] = Roster(
      type: 'sunday',
      day: Day(2026, 11, 8),
      duties: const [
        Duty(role: '司會', people: ['歐陽美玉']),
        Duty(role: '司琴', people: ['李美玉']),
        Duty(role: '招待', people: ['陳志豪', '李美玉']),
      ],
    );
    await pumpApp(tester, b);
    // A phone 390pt wide fits five; the test font draws a date's digits a
    // whole em wide, twice as a phone's font does, so here it takes 440.
    tester.view.physicalSize = const Size(440 * 3, 844 * 3);
    await settle(tester);
    await go(tester, '/rosters/plan/sunday');
    await tester.tap(find.byTooltip('下個月'));
    await settle(tester);
    Finder nov(String role, int day) => find.bySemanticsLabel('$role, 11月$day日 週日');
    for (final day in [1, 8, 15, 22, 29]) {
      expect(tester.getRect(nov('司琴', day)).right, lessThanOrEqualTo(440.5), reason: '11/$day whole');
    }
    expect(tester.getRect(nov('司琴', 1)).width, greaterThanOrEqualTo(64));
    final three = tester.renderObject<RenderParagraph>(find.descendant(of: nov('司琴', 8), matching: find.text('李美玉')));
    expect(three.size.height, lessThan(15 * 1.3 * 1.5), reason: 'three characters on one line');
    final four = tester.renderObject<RenderParagraph>(find.descendant(of: nov('司會', 8), matching: find.text('歐陽美玉')));
    expect(four.didExceedMaxLines, isFalse, reason: 'not cut short');
  });

  testWidgets('five duties fit across a phone a day a row', (tester) async {
    await pumpApp(tester, withDuties(['司會', '司琴', '招待', '音控', '投影']));
    // As five Sundays: 440 here is a phone's 390.
    tester.view.physicalSize = const Size(440 * 3, 844 * 3);
    await settle(tester);
    await go(tester, '/rosters/plan/sunday');
    await tester.tap(find.byTooltip('下個月'));
    await settle(tester);
    for (final role in ['司會', '司琴', '招待', '音控', '投影']) {
      final r = tester.getRect(find.bySemanticsLabel('$role, 11月8日 週日'));
      expect(r.right, lessThanOrEqualTo(440.5), reason: role);
      expect(r.width, greaterThanOrEqualTo(64));
    }
  });

  testWidgets('more days than fit: the next shows in part, so the table says it goes on; no swipe then', (
    tester,
  ) async {
    final b = withDuties([...sixDuties, '直播', '接待', '音樂'], weekdays: [DateTime.sunday, DateTime.wednesday]);
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;
    final row = find.byWidgetPredicate(
      (w) => w is Semantics && (w.properties.label?.startsWith('司琴, 10月') ?? false),
    );
    final days = [for (var i = 0; i < row.evaluate().length; i++) tester.getRect(row.at(i))];
    final cut = [
      for (final r in days)
        if (r.left < width && r.right > width) r,
    ];
    expect(cut, hasLength(1));
    expect((width - cut.single.left) / cut.single.width, inInclusiveRange(0.25, 0.6));
    final eleven = tester.getRect(cell('司琴', 11));
    await tester.drag(cell('司琴', 11), const Offset(-300, 0));
    await settle(tester);
    expect(find.text('2026年10月'), findsOneWidget, reason: 'sideways scrolls the days instead');
    expect(tester.getRect(cell('司琴', 11)).left, lessThan(eleven.left));
  });

  testWidgets('more duties than fit a day’s row: the next shows in part, so the table says it goes on', (tester) async {
    final duties = ['司會', '司琴', '招待', '音控', '投影', '燈光', '直播', '接待'];
    await pumpApp(tester, withDuties(duties, weekdays: [DateTime.sunday, DateTime.wednesday]));
    await go(tester, '/rosters/plan/sunday');
    final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;
    final cut = [
      for (final role in duties)
        // Columns well past the edge are not there yet.
        if (cell(role, 11).evaluate().isNotEmpty)
          if (tester.getRect(cell(role, 11)) case final r when r.left < width && r.right > width) role,
    ];
    expect(cut, hasLength(1));
    final shown = tester.getRect(cell(cut.single, 11));
    expect((width - shown.left) / shown.width, inInclusiveRange(0.25, 0.6));
  });

  testWidgets('a column is as wide as its names: a long one widens them all', (tester) async {
    final b = withDuties(sixDuties);
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    final narrow = tester.getRect(cell('司會', 11)).width;
    await tester.tap(find.byTooltip('下個月'));
    await settle(tester);
    final november = tester.getRect(find.bySemanticsLabel('司會, 11月1日 週日')).width;
    expect(november, lessThan(narrow), reason: 'five days share what four did');
    expect(november, greaterThanOrEqualTo(64));
    await tester.tap(find.byTooltip('上個月'));
    await settle(tester);

    final id = Roster.idFor('sunday', Day(2026, 10, 11));
    final day = b.rosters['grace']![id]!;
    b.rosters['grace']![id] = day.copyWith(
      duties: [
        for (final d in day.duties) d.role == '司琴' ? const Duty(role: '司琴', people: ['Christopher Lee']) : d,
      ],
    );
    b.notify();
    await settle(tester);
    expect(tester.getRect(cell('司會', 11)).width, greaterThan(narrow), reason: 'every column as wide as the widest');
  });

  testWidgets('a column is as wide as most names: a long one now and then takes more lines, not every column widened', (
    tester,
  ) async {
    final b = seededChurch();
    Roster sunday(int day, String pianist) => Roster(
      type: 'sunday',
      day: Day(2026, 10, day),
      duties: [
        const Duty(role: '司會', people: ['王牧師']),
        Duty(role: '司琴', people: [pianist]),
        const Duty(role: '招待', people: ['陳志豪', '李美玉']),
      ],
    );
    for (final day in [18, 25]) {
      b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, day))] = sunday(day, '李美玉');
    }
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    final narrow = tester.getRect(cell('司會', 11)).width;

    final eleventh = Roster.idFor('sunday', Day(2026, 10, 11));
    b.rosters['grace']![eleventh] = b.rosters['grace']![eleventh]!.copyWith(
      duties: [
        for (final d in b.rosters['grace']![eleventh]!.duties)
          d.role == '司琴' ? const Duty(role: '司琴', people: ['Christopher Lee']) : d,
      ],
    );
    b.notify();
    await settle(tester);
    expect(tester.getRect(cell('司會', 11)).width, narrow, reason: 'one name in nineteen');
    final long = find.descendant(of: cell('司琴', 11), matching: find.text('Christopher\nLee'));
    expect(long, findsOneWidget, reason: 'broken at its space');
    expect(tester.renderObject<RenderParagraph>(long).didExceedMaxLines, isFalse, reason: 'whole, on more lines');
    expect(tester.getRect(long).bottom, lessThanOrEqualTo(tester.getRect(cell('司琴', 11)).bottom));

    for (final day in [18, 25]) {
      b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, day))] = sunday(day, 'Christopher Lee');
    }
    b.notify();
    await settle(tester);
    expect(tester.getRect(cell('司會', 11)).width, greaterThan(narrow), reason: 'three in nineteen');
  });

  testWidgets('each duty’s name starts where the names and ＋ under it do', (tester) async {
    await pumpApp(tester, seededChurch());
    await go(tester, '/rosters/plan/sunday');
    for (final role in ['司會', '司琴', '招待']) {
      final name = tester.getRect(find.text(role)).left;
      for (final day in [4, 11]) {
        final inside = find.descendant(of: cell(role, day), matching: find.byType(Text));
        final what = inside.evaluate().isEmpty
            ? find.descendant(of: cell(role, day), matching: find.byType(CustomPaint))
            : inside;
        expect(tester.getRect(what.first).left, moreOrLessEquals(name, epsilon: 1), reason: '$role 10/$day');
      }
    }
  });

  testWidgets('each date starts where the names and ＋ under it do', (tester) async {
    await pumpApp(tester, withDuties(sixDuties));
    await go(tester, '/rosters/plan/sunday');
    expect(find.text('安排服事'), findsOneWidget);
    for (final day in [4, 11]) {
      final number = tester.getRect(find.descendant(of: date(day), matching: find.text('$day'))).left;
      for (final role in ['司會', '司琴', '招待']) {
        final inside = find.descendant(of: cell(role, day), matching: find.byType(Text));
        final what = inside.evaluate().isEmpty
            ? find.descendant(of: cell(role, day), matching: find.byType(CustomPaint))
            : inside;
        expect(tester.getRect(what.first).left, moreOrLessEquals(number, epsilon: 1), reason: '$role 10/$day');
      }
    }
  });

  testWidgets(
    'long names and duty names break only at a space; each row as tall as its tallest cell, none over the next',
    (
      tester,
    ) async {
      const duties = ['司会', '賛美リード', '奏楽', 'Offering', 'Worship Leader', '受付'];
      final b = withDuties(duties);
      for (final (date, people) in [
        (4, (lead: ['山下 創', '鈴木 大輔'], host: ['佐藤 美咲'])),
        (11, (lead: ['鈴木 大輔', '中村 健太'], host: ['山本 陽子'])),
      ]) {
        final on = Day(2026, 10, date);
        b.rosters['grace']![Roster.idFor('sunday', on)] = Roster(
          type: 'sunday',
          day: on,
          duties: [
            Duty(role: '司会', people: people.host),
            Duty(role: '賛美リード', people: people.lead),
            const Duty(role: '奏楽'),
            const Duty(role: 'Offering', people: ['山崎 千尋']),
            const Duty(role: 'Worship Leader', people: ['木村 友美']),
            const Duty(role: '受付', people: ['石川 結衣', '佐藤 真理']),
          ],
        );
      }
      await pumpApp(tester, b);
      // A phone 390pt wide: the test font draws a date's digits a whole em
      // wide, twice as a phone's font does, so here it takes 440.
      tester.view.physicalSize = const Size(440 * 3, 844 * 3);
      await settle(tester);
      await go(tester, '/rosters/plan/sunday');

      Finder shown(String role, int date, String text) =>
          find.descendant(of: cell(role, date), matching: find.text(text));
      // How many lines [text] takes, as drawn.
      int lines(Finder text) {
        final p = tester.renderObject<RenderParagraph>(text);
        final all = TextSelection(baseOffset: 0, extentOffset: p.text.toPlainText().length);
        return {for (final box in p.getBoxesForSelection(all)) box.top.round()}.length;
      }

      // A name breaks at its space, never inside a word.
      expect(shown('司会', 4, '佐藤\n美咲'), findsOneWidget);
      expect(shown('賛美リード', 4, '鈴木\n大輔'), findsOneWidget);
      expect(lines(shown('賛美リード', 4, '鈴木\n大輔')), 2, reason: '鈴木／大輔');
      // A duty's name too: its longest word whole, the column as wide as it.
      expect(lines(find.text('賛美リード')), 1);
      expect(lines(find.text('Offering')), 1, reason: 'not Offerin／g');
      expect(find.text('Worship\nLeader'), findsOneWidget);
      expect(lines(find.text('Worship\nLeader')), 2);

      // Two people in a cell, a little apart.
      final (first, second) = (
        tester.getRect(shown('賛美リード', 4, '山下 創')),
        tester.getRect(shown('賛美リード', 4, '鈴木\n大輔')),
      );
      expect(second.top - first.bottom, moreOrLessEquals(6, epsilon: 0.01));

      // Every row as tall as what its tallest cell holds, and nothing in a
      // cell past its bottom, over the row under it.
      // A row with only a ＋ is the least a row is, for a tap.
      final least = tester.getRect(cell('奏楽', 4)).height;
      for (final role in duties) {
        final cells = [
          for (final date in [4, 11, 18, 25]) tester.getRect(cell(role, date)),
        ];
        final row = cells.first;
        for (final r in cells) {
          expect(r.height, row.height, reason: '$role: one row');
        }
        var tallest = 0.0;
        for (final date in [4, 11]) {
          final texts = find.descendant(of: cell(role, date), matching: find.byType(RichText));
          if (texts.evaluate().isEmpty) continue;
          final bottom = [for (var i = 0; i < texts.evaluate().length; i++) tester.getRect(texts.at(i)).bottom].reduce(
            math.max,
          );
          expect(bottom, lessThanOrEqualTo(row.bottom), reason: '$role on 10/$date: inside its cell');
          // What it holds, the padding and the line under it.
          tallest = math.max(tallest, bottom + Space.s + 0.5 - row.top);
        }
        if (tallest > least) {
          // Rounded up to a whole point.
          expect(row.height - tallest, inInclusiveRange(-0.01, 1), reason: '$role: as tall as its tallest cell');
        }
      }
      final rowsDown = [for (final role in duties) tester.getRect(cell(role, 4))];
      for (var i = 1; i < rowsDown.length; i++) {
        expect(
          rowsDown[i].top,
          moreOrLessEquals(rowsDown[i - 1].bottom, epsilon: 0.01),
          reason: 'rows one under the next',
        );
      }
      // The four Sundays still across the phone.
      final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;
      expect(tester.getRect(cell('受付', 25)).right, lessThanOrEqualTo(width + 0.5));
    },
  );

  testWidgets('two people on a duty, a line each: a name too long for one line takes two', (tester) async {
    final b = seededChurch();
    final id = Roster.idFor('sunday', Day(2026, 10, 11));
    final day = b.rosters['grace']![id]!;
    b.rosters['grace']![id] = day.copyWith(
      duties: [
        for (final d in day.duties) d.role == '司琴' ? const Duty(role: '司琴', people: ['歐陽美玉玲', '李美玉']) : d,
      ],
    );
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    Rect line(int date, String name) =>
        tester.getRect(find.descendant(of: cell(date == 4 ? '招待' : '司琴', date), matching: find.text(name)));
    expect(line(4, '李美玉').top, greaterThan(line(4, '陳志豪').top), reason: 'one under the other');
    expect(
      tester.renderObject<RenderParagraph>(find.text('歐陽美玉玲')).didExceedMaxLines,
      isFalse,
      reason: 'wrapped, not cut short',
    );
    expect(line(11, '李美玉').top, greaterThanOrEqualTo(line(11, '歐陽美玉玲').bottom));
    expect(
      line(11, '李美玉').bottom,
      lessThanOrEqualTo(tester.getRect(cell('司琴', 11)).bottom),
      reason: 'the second still shows',
    );
  });

  testWidgets('three or more: the first two and how many more under them; a reader hears them all', (tester) async {
    final b = seededChurch();
    final id = Roster.idFor('sunday', Day(2026, 10, 4));
    final day = b.rosters['grace']![id]!;
    b.rosters['grace']![id] = day.copyWith(
      duties: [
        for (final d in day.duties) d.role == '招待' ? const Duty(role: '招待', people: ['陳志豪', '李美玉', '王牧師']) : d,
      ],
    );
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    String said() => tester
        .widgetList<Text>(find.descendant(of: cell('招待', 4), matching: find.byType(Text)))
        .map((t) => t.data)
        .join('|');
    expect(said(), '陳志豪|李美玉|+1', reason: 'two to hold, one at a time');
    expect(tester.widget<Semantics>(cell('招待', 4)).properties.value, '陳志豪、李美玉、王牧師');
  });

  testWidgets('three or more on the one duty’s list: two names, the count after the second', (tester) async {
    const worship = Ministry(id: 'worship', name: '敬拜團');
    final b = seededChurch(
      extra: [
        staffMei.withIdentities(const [DutyLead('sunday', '招待')]),
      ],
      as: staffMei,
    );
    b.ministries['grace'] = const MinistrySettings(ministries: [worship], ids: ['worship']);
    final id = Roster.idFor('sunday', Day(2026, 10, 4));
    b.rosters['grace']![id] = b.rosters['grace']![id]!.copyWith(
      duties: [
        for (final d in b.rosters['grace']![id]!.duties)
          d.role == '招待' ? const Duty(role: '招待', people: ['陳志豪', '李美玉', '王牧師']) : d,
      ],
    );
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    expect(find.text('安排招待'), findsOneWidget);
    final (second, count) = (tester.getRect(shownOn('招待', 4, '李美玉')), tester.getRect(shownOn('招待', 4, '+1')));
    expect(count.left, greaterThan(second.right), reason: 'on its line: the row stays two lines tall');
    expect(count.center.dy, moreOrLessEquals(second.center.dy, epsilon: 1));
    expect(tester.takeException(), isNull);
  });

  group('on two duties at one 聚會: how many, a small number raised after the name, in each', () {
    // 10/4: 李美玉 on 司琴 and 招待.
    Finder countIn(String role, int date, String n) => find.descendant(of: cell(role, date), matching: find.text(n));

    for (final (layout, duties) in [('a day a row', null), ('a duty a row', sixDuties)]) {
      testWidgets('$layout: 「2」 in both her cells and in no other', (tester) async {
        final b = duties == null ? seededChurch() : withDuties(duties);
        if (duties != null) {
          final id = Roster.idFor('sunday', Day(2026, 10, 4));
          b.rosters['grace']![id] = b.rosters['grace']![id]!.copyWith(
            duties: [
              const Duty(role: '司會', people: ['林同工'], uids: {'林同工': 'editor'}),
              const Duty(role: '司琴', people: ['李美玉'], uids: {'李美玉': 'mei'}),
              const Duty(role: '招待', people: ['陳志豪', '李美玉'], uids: {'陳志豪': 'hao', '李美玉': 'mei'}),
              for (final role in sixDuties.skip(3)) Duty(role: role),
            ],
          );
        }
        await pumpApp(tester, b);
        await go(tester, '/rosters/plan/sunday');
        for (final role in ['司琴', '招待']) {
          expect(countIn(role, 4, '2'), findsOneWidget, reason: role);
          final name = tester.getRect(find.descendant(of: cell(role, 4), matching: find.text('李美玉')));
          final number = tester.getRect(countIn(role, 4, '2'));
          expect(number.height, 11, reason: '11 points');
          expect(number.left - name.right, moreOrLessEquals(1, epsilon: 0.5), reason: 'right after her name');
          expect(number.top, greaterThanOrEqualTo(name.top));
          expect(number.center.dy, lessThan(name.center.dy), reason: 'raised');
          expect(number.right, lessThanOrEqualTo(tester.getRect(cell(role, 4)).right), reason: 'inside the cell');
          expect(
            tester.widget<Semantics>(cell(role, 4)).properties.value,
            contains('李美玉, 這天有 2 項服事'),
          );
        }
        expect(countIn('司會', 4, '2'), findsNothing);
        for (final role in ['司會', '司琴', '招待']) {
          expect(countIn(role, 11, '2'), findsNothing, reason: '10/11, one duty each');
        }

        // Tapped, the picker opens, as ever.
        await tester.tap(find.descendant(of: cell('司琴', 4), matching: find.text('2')));
        await settle(tester);
        expect(find.byType(PeoplePicker), findsOneWidget);
      });
    }

    testWidgets('four Sundays still fit 390 wide: the number widens no column', (tester) async {
      // Six duties: a duty a row, October's four Sundays across.
      await pumpApp(tester, withDuties(sixDuties));
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      await settle(tester);
      await go(tester, '/rosters/plan/sunday');
      final row = find.byWidgetPredicate(
        (w) => w is Semantics && (w.properties.label?.startsWith('司琴, 10月') ?? false),
      );
      expect(row, findsNWidgets(4));
      for (var i = 0; i < 4; i++) {
        expect(tester.getRect(row.at(i)).right, lessThanOrEqualTo(390.5), reason: 'no day cut at the edge');
      }
      for (final role in ['司琴', '招待']) {
        expect(shownOn(role, 4, '李美玉'), findsOneWidget, reason: role);
        expect(countIn(role, 4, '2'), findsOneWidget, reason: role);
        final number = tester.getRect(countIn(role, 4, '2'));
        expect(number.right, lessThanOrEqualTo(tester.getRect(cell(role, 4)).right), reason: role);
      }
    });

    testWidgets('on one duty here and one at another 聚會 that day: no number', (tester) async {
      final b = seededChurch();
      b.rosters['grace']![Roster.idFor('youth', Day(2026, 10, 11))] = Roster(
        type: 'youth',
        day: Day(2026, 10, 11),
        duties: const [
          Duty(role: '司會', people: ['李美玉'], uids: {'李美玉': 'mei'}),
        ],
      );
      await pumpApp(tester, b);
      await go(tester, '/rosters/plan/sunday');
      expect(shownOn('招待', 11, '李美玉'), findsOneWidget);
      expect(countIn('招待', 11, '2'), findsNothing);
    });

    testWidgets('one who cannot serve that day: grey, and the number still', (tester) async {
      final b = seededChurch();
      b.unavailable['grace'] = {'mei': const UnavailableDays().add(Day(2026, 10, 4), Day(2026, 10, 4))};
      await pumpApp(tester, b);
      await go(tester, '/rosters/plan/sunday');
      final name = tester.widget<Text>(shownOn('司琴', 4, '李美玉'));
      expect(name.style?.color, AppColors.light.secondaryLabel);
      expect(countIn('司琴', 4, '2'), findsOneWidget);
      expect(countIn('招待', 4, '2'), findsOneWidget);
    });

    testWidgets('five Sundays, five duties, as narrow as a phone 390 wide: a three-character name on two whole', (
      tester,
    ) async {
      // November: five Sundays; five duties, a day a row. 李美玉 on 司琴
      // and 招待 on 11/8.
      final b = withDuties(['司會', '司琴', '招待', '音控', '投影']);
      final id = Roster.idFor('sunday', Day(2026, 11, 8));
      b.rosters['grace']![id] = Roster(
        type: 'sunday',
        day: Day(2026, 11, 8),
        duties: const [
          Duty(role: '司會', people: ['林同工'], uids: {'林同工': 'editor'}),
          Duty(role: '司琴', people: ['李美玉'], uids: {'李美玉': 'mei'}),
          Duty(role: '招待', people: ['陳志豪', '李美玉'], uids: {'陳志豪': 'hao', '李美玉': 'mei'}),
          Duty(role: '音控'),
          Duty(role: '投影'),
        ],
      );
      await pumpApp(tester, b);
      // The test's font sets the dates' 30 and 週日 14 wider than a phone
      // does (74, not 60), and a digit 11 wide, not 7: 410 here is about
      // as tight for a name and its number as a phone 390 wide (67 a
      // column here, 66 there). The circle before it cut her short here.
      tester.view.physicalSize = const Size(410 * 3, 844 * 3);
      await settle(tester);
      await go(tester, '/rosters/plan/sunday');
      await tester.tap(find.byTooltip('下個月'));
      await settle(tester);
      Finder nov(String role) => find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == '$role, 11月8日 週日',
      );
      for (final role in ['司會', '司琴', '招待', '音控', '投影']) {
        final r = tester.getRect(nov(role));
        expect(r.right, lessThanOrEqualTo(410.5), reason: role);
        expect(r.width, lessThan(68), reason: 'about as narrow as on a phone');
      }
      for (final role in ['司琴', '招待']) {
        final text = find.descendant(of: nov(role), matching: find.text('李美玉'));
        final name = tester.renderObject<RenderParagraph>(text);
        expect(name.didExceedMaxLines, isFalse, reason: '$role: not cut short');
        expect(name.text.toPlainText(), '李美玉');
        expect(
          tester.getRect(text).width,
          greaterThanOrEqualTo(name.getMaxIntrinsicWidth(double.infinity)),
          reason: '$role: all three characters',
        );
        final number = tester.getRect(find.descendant(of: nov(role), matching: find.text('2')));
        expect(number.right, lessThanOrEqualTo(tester.getRect(nov(role)).right), reason: '$role: inside the cell');
      }
    });

    testWidgets('a name too long for any column: cut short as ever, its number kept', (tester) async {
      final b = seededChurch(
        extra: const [Member(uid: 'long', name: 'Bartholomew Montgomery-Fitzgerald')],
      );
      final id = Roster.idFor('sunday', Day(2026, 10, 11));
      const long = 'Bartholomew Montgomery-Fitzgerald';
      b.rosters['grace']![id] = b.rosters['grace']![id]!.copyWith(
        duties: const [
          Duty(role: '司會', people: [long], uids: {long: 'long'}),
          Duty(role: '司琴', people: [long], uids: {long: 'long'}),
          Duty(role: '招待', people: ['李美玉'], uids: {'李美玉': 'mei'}),
        ],
      );
      await pumpApp(tester, b);
      await go(tester, '/rosters/plan/sunday');
      for (final role in ['司會', '司琴']) {
        final number = tester.getRect(countIn(role, 11, '2'));
        expect(number.right, lessThanOrEqualTo(tester.getRect(cell(role, 11)).right), reason: role);
      }
    });
  });

  testWidgets('nobody yet is a ＋ to fill, not 待定 down the table; a reader still hears 待定', (tester) async {
    await pumpApp(tester, seededChurch());
    await go(tester, '/rosters/plan/sunday');
    expect(find.descendant(of: cell('司琴', 11), matching: find.byIcon(Symbols.add_rounded)), findsOneWidget);
    expect(find.descendant(of: cell('司琴', 11), matching: find.text('待定')), findsNothing);
    expect(tester.widget<Semantics>(cell('司琴', 11)).properties.value, '待定');
  });

  testWidgets('a duty’s 負責人 sees only the duties they lead', (tester) async {
    const worship = Ministry(id: 'worship', name: '敬拜團');
    final b = seededChurch(
      extra: [
        staffMei.withIdentities(const [DutyLead('sunday', '司琴')]),
      ],
      as: staffMei,
    );
    b.ministries['grace'] = const MinistrySettings(ministries: [worship], ids: ['worship']);
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    expect(cell('司琴', 11), findsOneWidget);
    expect(cell('司會', 11), findsNothing);
    expect(cell('招待', 11), findsNothing);
    expect(find.text('安排司琴'), findsOneWidget, reason: 'the one duty named in the title');
    expect(find.text('司琴'), findsNothing, reason: 'no row of duty names over one column');
    final slot = tester.getRect(find.descendant(of: cell('司琴', 11), matching: find.byType(CustomPaint)).first);
    expect(slot.width, greaterThan(tester.getRect(cell('司琴', 11)).width * 0.8), reason: 'a row-wide place to fill');
  });

  testWidgets('switching services shows the other table at once, not a blank page first', (tester) async {
    await pumpApp(tester, seededChurch());
    await go(tester, '/rosters/plan/sunday');
    await tester.tap(find.descendant(of: find.byType(SegmentedButton<String>), matching: find.text('青年崇拜')));
    await tester.pump();
    expect(find.byType(TableView), findsOneWidget, reason: 'its days were read while the page was open');
  });

  testWidgets('switching services keeps the month shown, both ways; a one duty’s list still starts from today', (
    tester,
  ) async {
    final b = seededChurch();
    b.setServices('grace', [
      sundayService,
      youthService.copyWith(duties: ['司會', '司琴']),
    ]);
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    Future<void> to(String name) async {
      await tester.tap(find.descendant(of: find.byType(SegmentedButton<String>), matching: find.text(name)));
      await settle(tester);
    }

    await tester.tap(find.byTooltip('下個月'));
    await settle(tester);
    await tester.fling(find.bySemanticsLabel('司琴, 11月8日 週日'), const Offset(-200, 0), 800);
    await settle(tester);
    expect(find.text('2026年12月'), findsOneWidget);

    await to('青年崇拜');
    expect(find.text('2026年12月'), findsOneWidget, reason: 'the month looked at, not the one it opens at');
    expect(find.bySemanticsLabel('司琴, 12月5日 週六'), findsOneWidget);
    await tester.tap(find.byTooltip('下個月'));
    await settle(tester);
    await to('主日崇拜');
    expect(find.text('2027年1月'), findsOneWidget, reason: 'back again, the month turned to there');
    expect(find.bySemanticsLabel(RegExp(r'^司琴, (2027年)?1月3日 週日$')), findsOneWidget);

    b.setServices('grace', [sundayService, youthService]);
    await settle(tester);
    await to('青年崇拜');
    expect(find.text('2027年1月'), findsNothing, reason: 'one duty: a list from today on');
    expect(find.textContaining('10月'), findsWidgets);
  });

  testWidgets('switching between a service whose days fit and one whose do not keeps the table whole', (
    tester,
  ) async {
    final b = seededChurch();
    b.setServices('grace', [
      sundayService.copyWith(
        duties: ['司會', '司琴', '招待', '音控', '投影', '燈光', '直播', '接待'],
        weekdays: [DateTime.sunday, DateTime.wednesday],
      ),
      youthService,
    ]);
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    for (final name in ['青年崇拜', '主日崇拜', '青年崇拜']) {
      await tester.tap(find.descendant(of: find.byType(SegmentedButton<String>), matching: find.text(name)));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'to $name: one table, never two at once');
      final edge = find.byWidgetPredicate((w) => w is AnimatedOpacity && w.child is DecoratedBox);
      double fade() => tester.renderObject<RenderAnimatedOpacity>(edge).opacity.value;
      if (name == '青年崇拜') expect(fade(), 0, reason: 'its one duty fits: no fade, not even fading out');
      await settle(tester);
      if (name == '主日崇拜') expect(fade(), 1, reason: 'its duties go on past the edge');
    }
  });

  testWidgets('a long name months ahead widens the columns from the start, not once scrolled to', (tester) async {
    final b = seededChurch();
    b.setServices('grace', [
      sundayService.copyWith(duties: ['司會', '司琴', '招待', '音控', '投影']),
    ]);
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    final narrow = tester.getRect(cell('司會', 11)).width;
    await go(tester, '/rosters');

    final later = Day(2027, 3, 7);
    b.rosters['grace']![Roster.idFor('sunday', later)] = Roster(
      type: 'sunday',
      day: later,
      duties: const [
        Duty(role: '司琴', people: ['Christopher Lee']),
      ],
    );
    b.notify();
    await go(tester, '/rosters/plan/sunday');
    expect(tester.getRect(cell('司會', 11)).width, greaterThan(narrow));
  });

  testWidgets('a long duty name takes two whole lines, not cut short', (tester) async {
    final b = seededChurch();
    b.setServices('grace', [
      sundayService.copyWith(duties: ['司會', '兒童主日學老師', '招待']),
    ]);
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    final head = tester.renderObject<RenderParagraph>(find.text('兒童主日學老師'));
    expect(head.didExceedMaxLines, isFalse);
  });

  testWidgets('opens at this month even when it is all arranged; the months after a tap away', (tester) async {
    final b = seededChurch();
    for (final date in [11, 18, 25]) {
      b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, date))] = savedDay(
        b,
        4,
      ).copyWith(day: Day(2026, 10, date));
    }
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    expect(find.text('2026年10月'), findsOneWidget, reason: 'what is arranged now is where they look first');
    await tester.tap(find.byTooltip('下個月'));
    await settle(tester);
    expect(find.text('2026年11月'), findsOneWidget);
  });

  testWidgets('this month’s last day gone by: opens at the next', (tester) async {
    await pumpApp(tester, seededChurch(clock: () => ChurchTimeZone.taipei.instantOf(DateTime.utc(2026, 10, 26, 1))));
    await go(tester, '/rosters/plan/sunday');
    expect(find.text('2026年11月'), findsOneWidget);
    expect(find.bySemanticsLabel('司琴, 11月1日 週日'), findsOneWidget);
  });

  testWidgets('› goes month by month through next December: all of next year', (tester) async {
    await pumpApp(tester, seededChurch());
    await go(tester, '/rosters/plan/sunday');
    final next = find.widgetWithIcon(IconButton, Symbols.chevron_right_rounded);
    for (var i = 0; i < 20 && tester.widget<IconButton>(next).onPressed != null; i++) {
      await tester.tap(next);
      await settle(tester);
    }
    expect(find.text('2027年12月'), findsOneWidget);
  });

  testWidgets('the picker says what else someone serves there, how often that month, and what else that day', (
    tester,
  ) async {
    final b = seededChurch();
    b.rosters['grace']![Roster.idFor('youth', Day(2026, 10, 11))] = Roster(
      type: 'youth',
      day: Day(2026, 10, 11),
      duties: const [
        Duty(role: '司會', people: ['李美玉'], uids: {'李美玉': 'mei'}),
      ],
    );
    await pumpApp(tester, b);
    await go(tester, '/rosters/sunday/2026-10-11');
    await tester.tap(find.text('司琴'));
    await settle(tester);
    // 10/4 主日 and 10/11 青年; not the day being arranged.
    // 招待 at this 主日 too: said, and the 主日 not counted again.
    expect(findShown('同一場：招待 · 這個月另有 2 次服事 · 同一天：青年崇拜 司會'), findsOneWidget);
  });

  testWidgets(
    'the picker suggests who serves nothing else there first, who does after, and says it searches everyone',
    (
      tester,
    ) async {
      final b = seededChurch();
      b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 11))] = Roster(
        type: 'sunday',
        day: Day(2026, 10, 11),
        duties: const [
          Duty(role: '司會', people: ['陳志豪'], uids: {'陳志豪': 'hao'}),
          Duty(role: '招待', people: []),
        ],
      );
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-11');
      await tester.tap(find.text('招待'));
      await settle(tester);
      expect(find.text('建議'), findsOneWidget);
      expect(find.widgetWithText(TextField, '搜尋或新增同工'), findsOneWidget);
      // 陳志豪 comes first in 招待's order, but is 司會 at this 主日.
      final mei = tester.getTopLeft(find.text('李美玉').last).dy;
      final hao = tester.getTopLeft(find.text('陳志豪').last).dy;
      expect(mei, lessThan(hao));
      expect(findShown('同一場：司會 · 這個月另有 1 次服事'), findsOneWidget);
    },
  );

  testWidgets('a cell’s picker lists the service’s 同工 after 建議, and everyone else shut (#194)', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await tester.tap(cell('司琴', 11));
    await settle(tester);
    expect(findShown('主日崇拜的同工'), findsOneWidget);
    expect(find.descendant(of: find.byType(PeoplePicker), matching: find.text('王牧師')), findsNothing);
    await tester.tap(findShown('其他同工（2）'));
    await settle(tester);
    final pastor = find.descendant(of: find.byType(PeoplePicker), matching: find.text('王牧師'));
    await tester.tap(pastor);
    await settle(tester);
    expect(find.descendant(of: cell('司琴', 11), matching: findShown('王牧師')), findsOneWidget);
  });

  testWidgets('復原 here takes back what waits for 完成; the day’s own page saves and tells at once', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await pick(tester, '司琴', 11, '李美玉');
    await tester.tap(find.text('復原'));
    await settle(tester);
    expect(find.descendant(of: cell('司琴', 11), matching: find.text('李美玉')), findsNothing);
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(path(tester), '/rosters', reason: 'on and off again: nothing to save');
    expect(peopleOn(b, 11, '司琴'), isEmpty);

    await go(tester, '/rosters/sunday/2026-10-11');
    await tester.tap(find.text('司琴'));
    await settle(tester);
    await tester.tap(find.text('李美玉').last);
    await settle(tester);
    expect(peopleOn(b, 11, '司琴'), ['李美玉']);
    expect(waiting(b), isEmpty);
  });

  testWidgets('a duty taken off a day shows a dash, centered; tapped, it opens the picker and comes back', (
    tester,
  ) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await tester.tap(cell('司琴', 11));
    await settle(tester);
    await pickerMenu(tester, '這一天沒有這項服事');
    final dash = find.descendant(of: cell('司琴', 11), matching: find.text('—'));
    expect(dash, findsOneWidget);
    expect(
      tester.getCenter(dash).dx,
      moreOrLessEquals(tester.getCenter(cell('司琴', 11)).dx, epsilon: 1),
      reason: 'in the middle, where ＋ is',
    );
    await tester.tap(cell('司琴', 11));
    await settle(tester);
    expect(
      find.descendant(of: find.byType(PeoplePicker), matching: find.byIcon(Symbols.more_horiz_rounded)),
      findsNothing,
      reason: 'nothing to do to a duty already off: no empty ⋯',
    );
    await tester.tap(find.text('李美玉').last);
    await settle(tester);
    expect(find.descendant(of: cell('司琴', 11), matching: find.text('李美玉')), findsOneWidget);
    await finish(tester);
    expect(peopleOn(b, 11, '司琴'), ['李美玉']);
  });

  group('空格', () {
    /// What is under October [day]'s date in the table.
    Finder under(int day, String text) => find.descendant(of: date(day), matching: find.text(text));

    testWidgets('「空 N 格」 under each date, none under the month; 先空著 leaves it counted', (
      tester,
    ) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/rosters/plan/sunday');
      // 10/11 司琴; 10/18 and 10/25 not saved, nobody on any of the three.
      expect(find.text('空 7 格'), findsNothing, reason: 'no line under the month');
      expect(find.descendant(of: date(4), matching: find.textContaining('空 ')), findsNothing);
      expect(under(11, '空 1 格'), findsOneWidget);
      expect(under(18, '空 3 格'), findsOneWidget);
      expect(under(25, '空 3 格'), findsOneWidget);
      await tester.tap(cell('司琴', 11));
      await settle(tester);
      expect(find.byType(PeoplePicker), findsOneWidget);
      expect(
        find.descendant(of: find.byType(PeoplePicker), matching: find.text('10月11日 週日')),
        findsOneWidget,
        reason: 'the picker says which day',
      );
      await tester.tap(find.text('李美玉').last);
      await settle(tester);
      expect(find.descendant(of: date(11), matching: find.textContaining('空 ')), findsNothing);
      await tester.tap(cell('司琴', 11));
      await settle(tester);
      await pickerMenu(tester, '先空著');
      expect(under(11, '空 1 格'), findsOneWidget);
      expect(find.descendant(of: cell('司琴', 11), matching: find.text('待定')), findsNothing);
      expect(find.descendant(of: cell('司琴', 11), matching: find.byIcon(Symbols.add_rounded)), findsOneWidget);
      await finish(tester);
      expect(peopleOn(b, 11, '司琴'), isEmpty);
    });

    testWidgets('「待定」 typed in the picker of an empty cell is no name', (tester) async {
      await pumpApp(tester, seededChurch());
      await go(tester, '/rosters/plan/sunday');
      await tester.tap(cell('司琴', 18));
      await settle(tester);
      await tester.enterText(find.byType(TextField), '待定');
      await settle(tester);
      expect(find.textContaining('只排這一次'), findsNothing);
      await openPickerMenu(tester);
      expect(find.text('先空著'), findsNothing);
    });

    testWidgets('turning the month by a swipe: the count is under the new month\'s dates as it slides in', (
      tester,
    ) async {
      await pumpApp(tester, seededChurch());
      await go(tester, '/rosters/plan/sunday');
      await tester.timedDrag(find.byType(TableView).first, const Offset(-300, 0), const Duration(milliseconds: 200));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('2026年11月'), findsOneWidget);
      expect(
        find.byWidgetPredicate((w) => w is Semantics && w.properties.label == '開啟 11月1日 週日'),
        findsOneWidget,
      );
      expect(find.text('空 3 格'), findsWidgets, reason: 'November, nothing saved: three a day, while it slides');
      await settle(tester);
    });

    testWidgets('the day\'s own page: every empty duty a dashed ＋', (tester) async {
      await pumpApp(tester, seededChurch());
      await go(tester, '/rosters/sunday/2026-10-18');
      Finder row(String role) => find.ancestor(of: find.text(role), matching: find.byType(InkWell)).first;
      for (final role in ['司會', '司琴', '招待']) {
        expect(
          find.descendant(of: row(role), matching: find.byType(EmptySlot)),
          findsOneWidget,
          reason: role,
        );
        expect(
          find.descendant(of: row(role), matching: find.text('待定')),
          findsNothing,
          reason: role,
        );
      }
      await tester.tap(row('司琴'));
      await settle(tester);
      expect(
        find.descendant(of: find.byType(PeoplePicker), matching: find.text('10月18日 週日')),
        findsOneWidget,
        reason: 'the picker says which day',
      );
    });

    for (final (layout, duties) in [
      ('a day a row', ['司會', '司琴', '招待', '音控', '投影']),
      ('a duty a row', sixDuties),
    ]) {
      testWidgets('five Sundays, 390 wide, $layout: each date\'s count whole under it, three-character names whole', (
        tester,
      ) async {
        // November: five Sundays; 11/8 has three-character names on all
        // but two, the other days nobody.
        final b = withDuties(duties);
        final day = Day(2026, 11, 8);
        b.rosters['grace']![Roster.idFor('sunday', day)] = Roster(
          type: 'sunday',
          day: day,
          duties: [
            for (final (i, role) in duties.indexed)
              i < 2 ? Duty(role: role) : Duty(role: role, people: const ['李美玉'], uids: const {'李美玉': 'mei'}),
          ],
        );
        await pumpApp(tester, b);
        tester.view.physicalSize = const Size(390 * 3, 844 * 3);
        await settle(tester);
        await go(tester, '/rosters/plan/sunday');
        await tester.tap(find.byTooltip('下個月'));
        await settle(tester);
        // What is on screen whole: a column cut at the edge says the table
        // goes on sideways, and scrolls there.
        bool whole(Finder f) => tester.getRect(f).right <= 390.5;
        final all = '空 ${duties.length} 格';
        var heads = 0;
        for (final d in [1, 8, 15, 22, 29]) {
          final head = find.byWidgetPredicate((w) => w is Semantics && w.properties.label == '開啟 11月$d日 週日');
          if (head.evaluate().isEmpty || !whole(head)) continue;
          heads++;
          final text = find.descendant(of: head, matching: find.text(d == 8 ? '空 2 格' : all));
          expect(text, findsOneWidget, reason: '11/$d');
          expect(tester.renderObject<RenderParagraph>(text).didExceedMaxLines, isFalse, reason: '11/$d');
          expect(
            tester.getRect(text).width,
            greaterThanOrEqualTo(tester.renderObject<RenderParagraph>(text).getMaxIntrinsicWidth(double.infinity)),
            reason: '11/$d: the count whole',
          );
          expect(tester.getRect(text).right, lessThanOrEqualTo(tester.getRect(head).right + 0.5), reason: '11/$d');
        }
        expect(heads, greaterThanOrEqualTo(3), reason: 'most of the month on screen');
        var names = 0;
        for (final role in duties.skip(2)) {
          final cellOf = find.byWidgetPredicate((w) => w is Semantics && w.properties.label == '$role, 11月8日 週日');
          if (cellOf.evaluate().isEmpty || !whole(cellOf)) continue;
          names++;
          final text = find.descendant(of: cellOf, matching: find.text('李美玉'));
          final name = tester.renderObject<RenderParagraph>(text);
          expect(name.didExceedMaxLines, isFalse, reason: role);
          expect(
            tester.getRect(text).width,
            greaterThanOrEqualTo(name.getMaxIntrinsicWidth(double.infinity)),
            reason: '$role: all three characters',
          );
        }
        expect(names, greaterThanOrEqualTo(1), reason: 'a name on screen to check');
      });
    }
  });

  group('the picker', () {
    testWidgets('前 N 週都有服事, from four weeks running at this 聚會', (tester) async {
      final b = seededChurch();
      for (final d in [18, 25]) {
        b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, d))] = Roster(
          type: 'sunday',
          day: Day(2026, 10, d),
          duties: const [
            Duty(role: '司琴', people: ['李美玉'], uids: {'李美玉': 'mei'}),
          ],
        );
      }
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-11-01');
      await tester.tap(find.text('司琴'));
      await settle(tester);
      // 10/4 to 10/25: 招待 on 10/11 counts, at this 聚會.
      expect(findShown('前 4 週都有服事'), findsOneWidget);
      expect(findShownContaining('週都有服事'), findsOneWidget, reason: 'nobody else four weeks running');
    });

    testWidgets('「…還沒填不能服事的日子 ›」 last under the names; tapped, 不能服事的日子 over the picker', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      final b = seededChurch(
        extra: const [
          Member(
            uid: 'wu',
            name: '吳宗翰',
            zones: [
              Zone(serviceType: 'sunday', duties: ['招待']),
            ],
          ),
          Member(
            uid: 'huang',
            name: '黃鎮台',
            zones: [
              Zone(serviceType: 'sunday', duties: ['招待']),
            ],
          ),
        ],
      );
      await pumpApp(tester, b);
      await go(tester, '/rosters/plan/sunday');
      await tester.tap(cell('招待', 18));
      await settle(tester);
      final line = find.text('陳志豪、李美玉、黃鎮台、吳宗翰還沒填不能服事的日子');
      expect(line, findsOneWidget);
      expect(tester.getRect(line).right, lessThanOrEqualTo(390));
      expect(tester.getTopLeft(line).dy, greaterThan(tester.getTopLeft(find.text('黃鎮台').last).dy));
      await tester.tap(line);
      await settle(tester);
      expect(find.text('不能服事的日子'), findsOneWidget);
      await tester.tap(find.text('完成').last);
      await settle(tester);
      expect(find.byType(PeoplePicker), findsOneWidget, reason: 'back in the picker');
    });

    testWidgets('the day\'s own page has no such line', (tester) async {
      await pumpApp(tester, seededChurch());
      await go(tester, '/rosters/sunday/2026-10-11');
      await tester.tap(find.text('招待'));
      await settle(tester);
      expect(find.textContaining('還沒填不能服事的日子'), findsNothing);
    });
  });

  testWidgets('a date is its day’s number and weekday, its 特別活動 under them, each a line', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    final narrow = tester.getRect(date(11)).width;

    for (final (on, events) in [
      (Day(2026, 10, 18), const [EventTag(name: 'Thanksgiving Service', color: 1)]),
      (Day(2026, 10, 25), const [EventTag(name: '聖餐', color: 0), EventTag(name: '洗禮', color: 3)]),
      (
        Day(2026, 11, 1),
        const [EventTag(name: '聖餐', color: 0), EventTag(name: '洗禮', color: 3), EventTag(name: '感恩', color: 2)],
      ),
    ]) {
      b.rosters['grace']![Roster.idFor('sunday', on)] = Roster(
        type: 'sunday',
        day: on,
        events: events,
        duties: const [
          Duty(role: '司會'),
          Duty(role: '司琴'),
          Duty(role: '招待'),
        ],
      );
    }
    b.notify();
    await settle(tester);
    String said(Finder date) =>
        tester.widgetList<Text>(find.descendant(of: date, matching: find.byType(Text))).map((t) => t.data).join('|');
    expect(said(date(4)), '4|週日|聖餐');
    expect(said(date(11)), '11|週日|空 1 格', reason: '空格 last');
    expect(said(date(18)), '18|週日|Thanksgiving Service|空 3 格', reason: 'one, on two lines if it needs them');
    expect(said(date(25)), '25|週日|聖餐|洗禮|空 3 格', reason: 'each a line of its own');
    expect(tester.getRect(date(18)).width, narrow, reason: 'a long one is cut short, the column not widened');
    final long = tester.renderObject<RenderParagraph>(
      find.descendant(of: date(18), matching: find.text('Thanksgiving Service')),
    );
    expect(long.size.height, greaterThan(12 * 1.3 * 1.5), reason: 'on two lines');

    await tester.tap(find.byTooltip('下個月'));
    await settle(tester);
    final november = find.byWidgetPredicate((w) => w is Semantics && w.properties.label == '開啟 11月1日 週日');
    expect(said(november), '1|週日|聖餐|+2|空 3 格', reason: 'past two, the first and how many more');
  });

  group('a 每週主題: the first line under the date, plain, the day’s tags after it', () {
    const theme = EventTag(name: '恩典夠用', color: null);
    const long = EventTag(name: '凡勞苦擔重擔的人可以到我這裡來', color: null);

    /// [b] with October 4th's 特別活動 [events].
    void fourth(MemoryBackend b, List<EventTag> events) {
      final day = savedDay(b, 4);
      b.rosters['grace']![day.id] = day.copyWith(events: events);
    }

    String said(WidgetTester tester, Finder date) =>
        tester.widgetList<Text>(find.descendant(of: date, matching: find.byType(Text))).map((t) => t.data).join('|');

    testWidgets('a month’s table: 12 points, regular, under the weekday', (tester) async {
      final b = seededChurch();
      fourth(b, const [EventTag(name: '聖餐', color: 0), theme]);
      await pumpApp(tester, b);
      await go(tester, '/rosters/plan/sunday');
      expect(said(tester, date(4)), '4|週日|恩典夠用|聖餐');
      final style = tester.widget<Text>(find.descendant(of: date(4), matching: find.text('恩典夠用'))).style!;
      expect(style.fontSize, 12);
      expect(style.fontWeight, FontWeight.w400);
    });

    testWidgets('one duty’s list of days: in the weekday’s place, the tags after it', (tester) async {
      const worship = Ministry(id: 'worship', name: '敬拜團');
      final b = seededChurch(
        extra: [
          staffMei.withIdentities(const [DutyLead('sunday', '司琴')]),
        ],
        as: staffMei,
      );
      b.ministries['grace'] = const MinistrySettings(ministries: [worship], ids: ['worship']);
      fourth(b, const [EventTag(name: '聖餐', color: 0), theme]);
      await pumpApp(tester, b);
      await go(tester, '/rosters/plan/sunday');
      expect(said(tester, date(4)), '4|恩典夠用|聖餐');
    });

    testWidgets('a day a column: alone up to two lines; with tags one, the tags the next; the heads no taller', (
      tester,
    ) async {
      final b = withDuties(sixDuties);
      fourth(b, const [EventTag(name: '聖餐', color: 0), EventTag(name: '洗禮', color: 3)]);
      await pumpApp(tester, b);
      await go(tester, '/rosters/plan/sunday');
      final twoTags = tester.getRect(date(4)).height;

      fourth(b, const [EventTag(name: '聖餐', color: 0), EventTag(name: '洗禮', color: 3), long]);
      b.notify();
      await settle(tester);
      expect(said(tester, date(4)), startsWith('4|週日|${long.name}|聖餐'));
      final first = find.descendant(of: date(4), matching: find.text(long.name));
      expect(tester.widget<Text>(first).style!.fontSize, 12);
      expect(tester.widget<Text>(first).maxLines, 1);
      expect(tester.getRect(date(4)).height, twoTags, reason: 'within the two lines');

      fourth(b, const [long]);
      b.notify();
      await settle(tester);
      expect(said(tester, date(4)), '4|週日|${long.name}');
      expect(tester.widget<Text>(find.descendant(of: date(4), matching: find.text(long.name))).maxLines, 2);
      expect(tester.getRect(date(4)).height, twoTags, reason: 'alone, on the two lines');
    });

    testWidgets('分享圖片: 13 points, at most two lines, over the tags', (tester) async {
      final b = seededChurch();
      fourth(b, const [EventTag(name: '聖餐', color: 0), theme]);
      await pumpApp(tester, b);
      await go(tester, '/rosters/plan/sunday');
      await tester.tap(find.byIcon(Symbols.more_horiz_rounded));
      await settle(tester);
      await tester.tap(find.text('分享服事表'));
      await settle(tester);
      final picture = find.byType(RosterImage);
      final shown = find.descendant(of: picture, matching: find.text('恩典夠用'));
      expect(tester.widget<Text>(shown).style!.fontSize, 13);
      expect(tester.widget<Text>(shown).maxLines, 2);
      expect(
        tester.getRect(shown).bottom,
        lessThanOrEqualTo(tester.getRect(find.descendant(of: picture, matching: find.text('聖餐'))).top),
      );
      expect(
        tester.getRect(shown).top,
        greaterThanOrEqualTo(tester.getRect(find.descendant(of: picture, matching: find.text('10月4日'))).bottom),
      );
    });
  });

  testWidgets(
    '390 wide, five Sundays, names of three: a theme of 9 or 10 set from the date fits its head, the names whole',
    (
      tester,
    ) async {
      final b = withDuties(['司會', '司琴', '招待', '音控', '投影']);
      const themes = {
        1: '新年新心：更新而變化',
        15: '鹽和光：活出影響力',
        22: '不要憂慮：天父看顧',
        29: '主禱文：願你的國降臨',
      };
      for (final d in [1, 8, 15, 22, 29]) {
        final day = Day(2026, 11, d);
        b.rosters['grace']![Roster.idFor('sunday', day)] = Roster(
          type: 'sunday',
          day: day,
          events: [
            if (themes[d] case final t?) EventTag(name: t, color: null),
            if (d == 22) const EventTag(name: '聖餐', color: 0),
          ],
          duties: const [
            Duty(role: '司會', people: ['陳志豪'], uids: {'陳志豪': 'hao'}),
            Duty(role: '招待', people: ['李美玉', '陳志豪'], uids: {'李美玉': 'mei', '陳志豪': 'hao'}),
          ],
        );
      }
      await pumpApp(tester, b);
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      await settle(tester);
      await go(tester, '/rosters/plan/sunday');
      await tester.tap(find.byTooltip('下個月'));
      await settle(tester);

      Finder head(int d) => find.byWidgetPredicate((w) => w is Semantics && w.properties.label == '開啟 11月$d日 週日');
      await tester.tap(head(8));
      await settle(tester);
      await tester.tap(find.text('主題'));
      await settle(tester);
      await tester.enterText(find.byType(TextField), '新年感恩：數算主恩');
      await tester.tap(find.text('完成').last);
      await settle(tester);
      expect(b.rosters['grace']![Roster.idFor('sunday', Day(2026, 11, 8))]!.events, const [
        EventTag(name: '新年感恩：數算主恩', color: null),
      ]);
      await tester.tap(find.byType(BackButton));
      await settle(tester);

      for (final d in [1, 8, 15, 22, 29]) {
        final rect = tester.getRect(head(d));
        expect(rect.right, lessThanOrEqualTo(390), reason: '11/$d on the screen');
        final theme = find.descendant(of: head(d), matching: find.text(d == 8 ? '新年感恩：數算主恩' : themes[d]!));
        expect(theme, findsOneWidget, reason: '11/$d');
        expect(tester.getRect(theme).right, lessThanOrEqualTo(rect.right), reason: 'inside its head');
        expect(tester.widget<Text>(theme).maxLines, d == 22 ? 1 : 2, reason: 'with 聖餐 one line, else two');
      }
      final heights = {
        for (final d in [1, 8, 15, 22, 29]) tester.getRect(head(d)).height,
      };
      expect(heights, hasLength(1), reason: 'every head as tall');
      for (final name in tester.renderObjectList<RenderParagraph>(find.text('陳志豪'))) {
        expect(name.didExceedMaxLines, isFalse);
        expect(
          name.size.width,
          greaterThanOrEqualTo(name.getMaxIntrinsicWidth(double.infinity) - 0.5),
          reason: 'whole',
        );
      }
    },
  );

  for (final (layout, duties) in [
    ('a day a row', ['司會', '司琴', '招待', '音控', '投影']),
    ('a duty a row', sixDuties),
  ]) {
    testWidgets('390 wide, five Sundays, $layout: a theme, a 特別活動 and 「空 N 格」 under one date, '
        'inside its head, the names of three whole', (tester) async {
      // Every Sunday of November has a theme and two cells nobody is on;
      // 11/8 has 聖餐 too, and three-character names on the rest.
      final b = withDuties(duties);
      for (final d in [1, 8, 15, 22, 29]) {
        final day = Day(2026, 11, d);
        b.rosters['grace']![Roster.idFor('sunday', day)] = Roster(
          type: 'sunday',
          day: day,
          events: [
            const EventTag(name: '鹽和光：活出影響力', color: null),
            if (d == 8) const EventTag(name: '聖餐', color: 0),
          ],
          duties: [
            for (final (i, role) in duties.indexed)
              i < 2 ? Duty(role: role) : Duty(role: role, people: const ['陳志豪'], uids: const {'陳志豪': 'hao'}),
          ],
        );
      }
      await pumpApp(tester, b);
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      await settle(tester);
      await go(tester, '/rosters/plan/sunday');
      await tester.tap(find.byTooltip('下個月'));
      await settle(tester);

      bool whole(Finder f) => tester.getRect(f).right <= 390.5;
      Finder head(int d) => find.byWidgetPredicate((w) => w is Semantics && w.properties.label == '開啟 11月$d日 週日');
      final rect = tester.getRect(head(8));
      expect(rect.right, lessThanOrEqualTo(390.5), reason: '11/8 on the screen');
      for (final text in ['鹽和光：活出影響力', '聖餐', '空 2 格']) {
        final f = find.descendant(of: head(8), matching: find.text(text));
        expect(f, findsOneWidget, reason: text);
        final r = tester.getRect(f);
        expect(r.right, lessThanOrEqualTo(rect.right + 0.5), reason: '$text inside its head');
        expect(r.bottom, lessThanOrEqualTo(rect.bottom + 0.5), reason: '$text not below its head');
      }
      for (final text in ['聖餐', '空 2 格']) {
        final p = tester.renderObject<RenderParagraph>(find.descendant(of: head(8), matching: find.text(text)));
        expect(p.didExceedMaxLines, isFalse, reason: '$text whole');
      }
      final heights = {
        for (final d in [1, 8, 15, 22, 29])
          if (head(d).evaluate().isNotEmpty && whole(head(d))) tester.getRect(head(d)).height,
      };
      expect(heights, hasLength(1), reason: 'every head as tall');
      var names = 0;
      for (final role in duties.skip(2)) {
        final cellOf = find.byWidgetPredicate((w) => w is Semantics && w.properties.label == '$role, 11月8日 週日');
        if (cellOf.evaluate().isEmpty || !whole(cellOf)) continue;
        names++;
        final name = tester.renderObject<RenderParagraph>(find.descendant(of: cellOf, matching: find.text('陳志豪')));
        expect(name.didExceedMaxLines, isFalse, reason: role);
        expect(
          name.size.width,
          greaterThanOrEqualTo(name.getMaxIntrinsicWidth(double.infinity) - 0.5),
          reason: '$role: all three characters',
        );
      }
      expect(names, greaterThanOrEqualTo(1), reason: 'a name on screen to check');
    });
  }

  testWidgets('a date opens its day', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await tester.tap(date(11));
    await settle(tester);
    expect(GoRouterState.of(tester.element(find.byType(Scaffold).last)).uri.path, '/rosters/sunday/2026-10-11');
  });

  testWidgets('one duty, a list of days down the months: more join on near its end, through next December', (
    tester,
  ) async {
    const worship = Ministry(id: 'worship', name: '敬拜團');
    final b = seededChurch(
      extra: [
        staffMei.withIdentities(const [DutyLead('sunday', '司琴')]),
      ],
      as: staffMei,
    );
    b.ministries['grace'] = const MinistrySettings(ministries: [worship], ids: ['worship']);
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    expect(find.byTooltip('下個月'), findsNothing, reason: 'not a month at a time');
    expect(tester.getRect(cell('司琴', 11)).top, greaterThan(tester.getRect(cell('司琴', 4)).top));
    expect(find.text('顯示更多'), findsNothing);
    var last = '';
    for (var i = 0; i < 40; i++) {
      await tester.drag(rows, const Offset(0, -2000));
      await settle(tester);
      final titles = [
        for (final e in find.textContaining(RegExp(r'^\d{4}年\d+月$')).evaluate()) (e.widget as Text).data!,
      ];
      if (titles.isNotEmpty && titles.last == last) break;
      if (titles.isNotEmpty) last = titles.last;
    }
    expect(last, '2027年12月');
  });

  testWidgets('another service, from this month', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await tester.tap(find.byTooltip('下個月'));
    await settle(tester);

    await tester.tap(find.text('青年崇拜'));
    await settle(tester);
    expect(
      find.byWidgetPredicate((w) => w is Semantics && w.properties.label == '司會, 10月3日 週六'),
      findsOneWidget,
    );
    expect(cell('司琴', 11), findsNothing);
  });

  testWidgets('pressed at night: says when they will hear', (tester) async {
    final b = seededChurch(into: NotifyingBackend()..notice = (people: 2, later: true));
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await pick(tester, '司琴', 11, '李美玉');
    await finish(tester);
    await notify(tester);
    expect(find.text('早上 7 點會通知 2 位同工'), findsOneWidget);
  });

  testWidgets('通知 goes back at once, telling them behind it; told, it says so', (tester) async {
    final backend = NotifyingBackend()..held = Completer();
    final b = seededChurch(into: backend);
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await pick(tester, '司琴', 11, '李美玉');
    await finish(tester);
    await notify(tester);
    expect(path(tester), '/rosters', reason: 'not waiting for the backend to start');
    expect(waiting(b), {'mei'});
    backend.held!.complete();
    await settle(tester);
    expect(find.text('已通知 1 位同工'), findsOneWidget);
    expect(waiting(b), isEmpty);
  });

  testWidgets('a date tapped while saving, then back: leaves once saved, and opens no day', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await pick(tester, '司琴', 11, '李美玉');
    b.writeHeld = Completer<void>();
    await tester.tap(date(11));
    await settle(tester);
    expect(tester.widget<TextButton>(find.widgetWithText(TextButton, '完成')).onPressed, isNull);
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(find.text('放棄變更？'), findsNothing);
    b.writeHeld!.complete();
    b.writeHeld = null;
    await settle(tester);
    expect(peopleOn(b, 11, '司琴'), ['李美玉']);
    expect(path(tester), '/rosters');
  });

  testWidgets('⋯ 通知 while saving, then back: no 放棄變更？, leaves once saved, and still tells (#189b)', (tester) async {
    final backend = NotifyingBackend();
    final b = seededChurch(into: backend);
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await pick(tester, '司琴', 11, '李美玉');
    await tester.tap(find.byIcon(Symbols.more_horiz_rounded));
    await settle(tester);
    await tester.tap(find.text('通知 1 位同工'));
    await settle(tester);
    backend.saveHeld = Completer<void>();
    await tester.tap(find.text('通知').last);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(find.text('放棄變更？'), findsNothing);
    backend.saveHeld!.complete();
    backend.saveHeld = null;
    await settle(tester);
    expect(path(tester), '/rosters');
    expect(peopleOn(b, 11, '司琴'), ['李美玉']);
    expect(backend.told, [
      ['sunday'],
    ]);
  });

  testWidgets('完成 goes back at once; the save finishes behind, then 已儲存 and 通知 show (#189b)', (tester) async {
    final backend = NotifyingBackend()..saveHeld = Completer<void>();
    final b = seededChurch(into: backend);
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await pick(tester, '司琴', 11, '李美玉');
    await tester.tap(find.text('完成'));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(path(tester), '/rosters', reason: 'back while the server has not answered');
    expect(find.text('已儲存'), findsNothing);
    backend.saveHeld!.complete();
    backend.saveHeld = null;
    await settle(tester);
    expect(find.text('已儲存'), findsOneWidget);
    expect(offered, findsOneWidget);
    await notify(tester);
    expect(peopleOn(b, 11, '司琴'), ['李美玉']);
  });

  testWidgets('opened again while the page before saves: back asks as usual, and a date later does not leave (#189b)', (
    tester,
  ) async {
    final backend = NotifyingBackend()..saveHeld = Completer<void>();
    final b = seededChurch(into: backend);
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await pick(tester, '司琴', 11, '李美玉');
    await tester.tap(find.text('完成'));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(path(tester), '/rosters');
    await go(tester, '/rosters/plan/sunday');
    await pick(tester, '司琴', 18, '李美玉');
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(find.text('放棄變更？'), findsOneWidget, reason: 'back is not a no-op');
    await tester.tap(find.text('繼續編輯'));
    await settle(tester);
    backend.saveHeld!.complete();
    backend.saveHeld = null;
    await settle(tester);
    await tester.tap(date(18));
    await settle(tester);
    expect(path(tester), isNot('/rosters'), reason: 'a date tap does not leave the page');
  });

  testWidgets('完成 not saved: already back, says why, and the edits are still there (#189b)', (tester) async {
    final backend = NotifyingBackend()..saveError = const CloudException(CloudErrorCode.unavailable);
    final b = seededChurch(into: backend);
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await pick(tester, '司琴', 11, '李美玉');
    await finish(tester);
    expect(path(tester), '/rosters');
    expect(offered, findsNothing, reason: 'nothing offered: not saved');
    expect(find.textContaining('網路'), findsOneWidget, reason: 'says why');
    expect(shownSaved(tester), isEmpty, reason: 'not saved: the rosters do not show it as saved');
    backend.saveError = null;
    await go(tester, '/rosters/plan/sunday');
    expect(shownOn('司琴', 11, '李美玉'), findsOneWidget, reason: 'the draft was kept');
    await finish(tester);
    await notify(tester);
    expect(path(tester), '/rosters');
    expect(shownSaved(tester), contains('李美玉'), reason: 'saved: the rosters show it');
    expect(peopleOn(b, 11, '司琴'), ['李美玉']);
  });

  testWidgets('a failed 完成 says so on the page behind; 再試一次 tells them', (tester) async {
    final backend = NotifyingBackend()..error = const CloudException(CloudErrorCode.unavailable);
    final b = seededChurch(into: backend);
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await pick(tester, '司琴', 11, '李美玉');
    await finish(tester);
    await notify(tester);
    expect(waiting(b), {'mei'}, reason: 'nobody told');
    expect(path(tester), '/rosters');
    backend.error = null;
    await tester.tap(find.text('再試一次'));
    await settle(tester);
    expect(find.text('已通知 1 位同工'), findsOneWidget);
    expect(waiting(b), isEmpty);
  });

  testWidgets('fits with text at twice its size', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b, textScale: 2);
    await go(tester, '/rosters/plan/sunday');
    expect(tester.takeException(), isNull);
    await pick(tester, '司琴', 11, '李美玉');
    expect(tester.takeException(), isNull);
  });
  testWidgets('和別週交換 in the picker: to a day nobody is on, moves them; nobody told yet', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await tester.tap(cell('司琴', 4));
    await settle(tester);
    await pickerMenu(tester, '和別週交換');
    expect(find.text('和誰交換司琴？'), findsOneWidget);
    await tester.tap(find.text('10月11日 週日').last);
    await settle(tester);
    expect(shownOn('司琴', 4, '李美玉'), findsNothing);
    expect(shownOn('司琴', 11, '李美玉'), findsOneWidget);
    expect(findShown('已把「李美玉」移到 10月11日 週日'), findsOneWidget);
    expect(waiting(b), isEmpty, reason: 'not saved yet');

    await tester.tap(find.text('復原'));
    await settle(tester);
    expect(shownOn('司琴', 4, '李美玉'), findsOneWidget);
    expect(shownOn('司琴', 11, '李美玉'), findsNothing);

    await tester.tap(cell('司琴', 4));
    await settle(tester);
    await pickerMenu(tester, '和別週交換');
    await tester.tap(find.text('10月11日 週日').last);
    await settle(tester);
    await finish(tester);
    expect(peopleOn(b, 4, '司琴'), isEmpty);
    expect(peopleOn(b, 11, '司琴'), ['李美玉']);
  });

  testWidgets('dragging someone onto another day of the duty trades them', (tester) async {
    final backend = NotifyingBackend()..held = Completer();
    final b = seededChurch(into: backend);
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await drag(tester, cell('司琴', 4), cell('司琴', 11));
    expect(findShown('已把「李美玉」移到 10月11日 週日'), findsOneWidget);
    await drag(tester, cell('司會', 4), cell('司會', 11));
    expect(findShown('已交換「林同工」和「王牧師」'), findsOneWidget);
    await finish(tester);
    expect(peopleOn(b, 4, '司琴'), isEmpty);
    expect(peopleOn(b, 11, '司琴'), ['李美玉']);
    expect(peopleOn(b, 4, '司會'), ['王牧師']);
    expect(peopleOn(b, 11, '司會'), ['林同工']);
    backend.held!.complete();
  });

  testWidgets('of several on a duty, the one held goes alone, trading with the one dropped on', (tester) async {
    final b = seededChurch();
    b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 18))] = Roster(
      type: 'sunday',
      day: Day(2026, 10, 18),
      duties: const [
        Duty(role: '司會'),
        Duty(role: '司琴'),
        Duty(role: '招待', people: ['張小華', '王大明']),
      ],
    );
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    // Onto someone already on it where they come from: nothing.
    await drag(tester, shownOn('招待', 4, '陳志豪'), shownOn('招待', 11, '李美玉'));
    expect(shownOn('招待', 4, '陳志豪'), findsOneWidget);
    expect(shownOn('招待', 11, '李美玉'), findsOneWidget);

    // The second of two, onto the second of two.
    await drag(tester, shownOn('招待', 4, '李美玉'), shownOn('招待', 18, '王大明'));
    expect(findShown('已交換「李美玉」和「王大明」'), findsOneWidget);
    expect(shownOn('招待', 4, '陳志豪'), findsOneWidget, reason: 'the one not held stays');
    expect(shownOn('招待', 4, '王大明'), findsOneWidget);
    expect(shownOn('招待', 18, '張小華'), findsOneWidget, reason: 'the one not dropped on stays');
    expect(shownOn('招待', 18, '李美玉'), findsOneWidget);
    await finish(tester);
    expect(peopleOn(b, 4, '招待'), unorderedEquals(['陳志豪', '王大明']));
    expect(peopleOn(b, 18, '招待'), unorderedEquals(['張小華', '李美玉']));
  });

  testWidgets('a cell dropped on another duty, or let go of where it was, changes nothing', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await drag(tester, cell('司琴', 4), cell('招待', 11));
    await drag(tester, cell('司琴', 4), cell('司琴', 4));
    expect(peopleOn(b, 4, '司琴'), ['李美玉']);
    expect(peopleOn(b, 11, '司琴'), isEmpty);
    expect(peopleOn(b, 11, '招待'), ['李美玉']);
    expect(waiting(b), isEmpty);
  });
  testWidgets('held at the end, the days scroll on sideways; let go, it lands under the finger', (tester) async {
    final b = withDuties([...sixDuties, '直播', '接待', '音樂'], weekdays: [DateTime.sunday, DateTime.wednesday]);
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    final table = tester.getRect(rows);
    final edge = Offset(table.right - 4, tester.getCenter(cell('司琴', 4)).dy);
    final gesture = await tester.startGesture(tester.getCenter(cell('司琴', 4)));
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await gesture.moveTo(edge);
    final under = find.byWidgetPredicate(
      (w) =>
          w is Semantics &&
          (w.properties.label?.startsWith('司琴, ') ?? false) &&
          tester.getRect(find.byWidget(w)).contains(edge),
    );
    // The day under the finger, if a day (not a month's name).
    Day? there() {
      if (under.evaluate().length != 1) return null;
      final label = tester.widget<Semantics>(under).properties.label!;
      final [month, date] = [for (final m in RegExp(r'\d+').allMatches(label)) int.parse(m[0]!)];
      return Day(2026, month, date);
    }

    // The finger stays put; the table scrolls under it till a later day
    // is there.
    final first = there();
    bool scrolledOn() => there() != null && (first == null || there()!.isAfter(first));
    for (var i = 0; i < 40 && !scrolledOn(); i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(scrolledOn(), isTrue);
    final day = there()!;
    await gesture.up();
    await settle(tester);
    await finish(tester);
    final landed = b.rosters['grace']![Roster.idFor('sunday', day)]!;
    expect(landed.duties.firstWhere((d) => d.role == '司琴').people, ['李美玉']);
    expect(peopleOn(b, 4, '司琴'), isEmpty);
  });
  testWidgets('held at the bottom, the days scroll on down; let go, it lands under the finger', (tester) async {
    final b = withDuties(['司會', '司琴', '招待'], weekdays: [DateTime.sunday, DateTime.wednesday, DateTime.saturday]);
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    final table = tester.getRect(rows);
    final edge = Offset(tester.getCenter(cell('司琴', 4)).dx, table.bottom - 4);
    final gesture = await tester.startGesture(tester.getCenter(cell('司琴', 4)));
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await gesture.moveTo(edge);
    final under = find.byWidgetPredicate(
      (w) =>
          w is Semantics &&
          (w.properties.label?.startsWith('司琴, ') ?? false) &&
          tester.getRect(find.byWidget(w)).contains(edge),
    );
    // The day under the finger, if a day (not a month's name).
    Day? there() {
      if (under.evaluate().length != 1) return null;
      final label = tester.widget<Semantics>(under).properties.label!;
      final [month, date] = [for (final m in RegExp(r'\d+').allMatches(label)) int.parse(m[0]!)];
      return Day(2026, month, date);
    }

    // The finger stays put; the table scrolls under it till a later day
    // is there.
    final first = there();
    bool scrolledOn() => there() != null && (first == null || there()!.isAfter(first));
    for (var i = 0; i < 40 && !scrolledOn(); i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(scrolledOn(), isTrue);
    final day = there()!;
    await gesture.up();
    await settle(tester);
    await finish(tester);
    final landed = b.rosters['grace']![Roster.idFor('sunday', day)]!;
    expect(landed.duties.firstWhere((d) => d.role == '司琴').people, ['李美玉']);
    expect(peopleOn(b, 4, '司琴'), isEmpty);
  });
  testWidgets('a duty’s 負責人 moves a duty onto a day not saved yet, and 復原 puts it back', (tester) async {
    const worship = Ministry(id: 'worship', name: '敬拜團');
    final b = seededChurch(
      extra: [
        staffMei.withIdentities(const [DutyLead('sunday', '司琴')]),
      ],
      as: staffMei,
    );
    b.ministries['grace'] = const MinistrySettings(ministries: [worship], ids: ['worship']);
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await drag(tester, cell('司琴', 4), cell('司琴', 18));
    expect(shownOn('司琴', 18, '李美玉'), findsOneWidget);
    await tester.tap(find.text('復原'));
    await settle(tester);
    expect(find.textContaining('權限'), findsNothing);
    expect(shownOn('司琴', 4, '李美玉'), findsOneWidget);
    expect(shownOn('司琴', 18, '李美玉'), findsNothing);

    await drag(tester, cell('司琴', 4), cell('司琴', 18));
    await finish(tester);
    expect(find.textContaining('權限'), findsNothing, reason: 'saved as only the duty it leads');
    expect(peopleOn(b, 4, '司琴'), isEmpty);
    expect(peopleOn(b, 18, '司琴'), ['李美玉']);
  });
  testWidgets('a cell emptied elsewhere while held still lets go', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    final gesture = await tester.startGesture(tester.getCenter(cell('司琴', 4)));
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await gesture.moveTo(tester.getCenter(cell('司琴', 11)));
    await tester.pump();
    b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 4))] = savedDay(b, 4).copyWith(
      duties: const [
        Duty(role: '司會'),
        Duty(role: '司琴'),
        Duty(role: '招待'),
      ],
    );
    b.notify();
    await tester.pump();
    await gesture.up();
    await settle(tester);
    expect(
      tester
          .widgetList<AnimatedOpacity>(
            find.descendant(of: find.byType(TableView), matching: find.byType(AnimatedOpacity)),
          )
          .map((o) => o.opacity),
      everyElement(1),
      reason: 'nothing left held',
    );
  });
  testWidgets('和別週交換 goes once someone is picked or unpicked: a swap would not keep it', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await tester.tap(cell('招待', 4));
    await settle(tester);
    await openPickerMenu(tester);
    expect(find.text('和別週交換'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await settle(tester);
    await tester.tap(find.text('李美玉').last);
    await settle(tester);
    await openPickerMenu(tester);
    expect(find.text('和別週交換'), findsNothing);
  });

  group('the months gone by, only to look at', () {
    /// 11/30, a Monday: November's Sundays are all gone by.
    DateTime monthEnd() => ChurchTimeZone.taipei.instantOf(DateTime.utc(2026, 11, 30, 1));

    /// A church on [monthEnd] whose reads of days gone by are counted, by
    /// the month read from.
    PastReadingBackend church({List<String> duties = sixDuties}) {
      final b = PastReadingBackend(clock: monthEnd);
      seededChurch(into: b, clock: monthEnd);
      b.setServices('grace', [sundayService.copyWith(duties: duties), youthService]);
      return b;
    }

    testWidgets('at the month’s end it opens at the next; ‹ reads a month gone by only then, greyed, nothing to pick', (
      tester,
    ) async {
      final b = church();
      await pumpApp(tester, b);
      await go(tester, '/rosters/plan/sunday');
      expect(find.text('2026年12月'), findsOneWidget, reason: 'November has no Sunday left');
      expect(b.readFrom, isNot(contains(Day(2026, 10, 1))), reason: 'October not read till gone back to');

      await tester.tap(find.byTooltip('上個月'));
      await settle(tester);
      expect(find.text('2026年10月'), findsOneWidget, reason: 'November, with nothing saved, passed over');
      expect(b.readFrom, contains(Day(2026, 10, 1)));
      expect(find.text('李美玉'), findsWidgets);
      final name = tester.widget<Text>(find.text('林同工'));
      expect(name.style?.color, AppColors.light.secondaryLabel, reason: 'grey, as the 服事表 tab has it');

      await tester.tap(cell('司琴', 11), warnIfMissed: false);
      await settle(tester);
      expect(find.byType(PeoplePicker), findsNothing, reason: 'gone by: nobody picked');
      expect(find.byIcon(Symbols.add_rounded), findsNothing, reason: 'no ＋ on a day gone by');
      expect(
        tester.widget<IconButton>(find.widgetWithIcon(IconButton, Symbols.chevron_left_rounded)).onPressed,
        isNull,
        reason: 'no roster before October',
      );

      await tester.tap(find.byTooltip('下個月'));
      await settle(tester);
      expect(find.text('2026年12月'), findsOneWidget);
    });

    testWidgets('gone back to a month gone by, it stays the next day, with yesterday gone by too', (tester) async {
      var now = ChurchTimeZone.taipei.instantOf(DateTime.utc(2026, 11, 29, 1));
      final b = PastReadingBackend(clock: () => now);
      seededChurch(into: b, clock: () => now);
      b.setServices('grace', [sundayService.copyWith(duties: sixDuties), youthService]);
      final last = Day(2026, 11, 29);
      b.rosters['grace']![Roster.idFor('sunday', last)] = Roster(
        type: 'sunday',
        day: last,
        duties: savedDay(b, 4).duties,
      );
      await pumpApp(tester, b);
      await go(tester, '/rosters/plan/sunday');
      expect(find.text('2026年11月'), findsOneWidget);
      await tester.tap(find.byTooltip('上個月'));
      await settle(tester);
      expect(find.text('2026年10月'), findsOneWidget);

      now = now.add(const Duration(days: 1));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.text('2026年10月'), findsOneWidget);
      }
      expect(find.text('李美玉'), findsWidgets);
      await tester.tap(find.byTooltip('下個月'));
      await settle(tester);
      expect(find.text('2026年11月'), findsOneWidget);
      expect(find.text('林同工'), findsOneWidget, reason: 'the 29th, gone by since');
    });

    testWidgets('a month gone by has its own columns: a duty since taken off shows there only', (tester) async {
      final b = church();
      b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 4))] = savedDay(b, 4).copyWith(
        duties: [
          ...savedDay(b, 4).duties,
          const Duty(role: '讀經', people: ['陳志豪']),
        ],
      );
      await pumpApp(tester, b);
      await go(tester, '/rosters/plan/sunday');
      expect(find.text('讀經'), findsNothing);
      expect(find.text('音控'), findsOneWidget);
      await tester.tap(find.byTooltip('上個月'));
      await settle(tester);
      expect(find.text('讀經'), findsOneWidget, reason: 'October had it');
      expect(find.text('音控'), findsNothing, reason: 'none of October’s days had it');
    });

    testWidgets('a finger dragged right turns back to the month gone by with a roster, read as it is let go; '
        'turning, each month has its own columns', (tester) async {
      final b = church();
      b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 4))] = savedDay(b, 4).copyWith(
        duties: [
          ...savedDay(b, 4).duties,
          const Duty(role: '讀經', people: ['陳志豪']),
        ],
      );
      await pumpApp(tester, b);
      await go(tester, '/rosters/plan/sunday');
      expect(find.text('2026年12月'), findsOneWidget);
      final width = tester.getSize(find.byType(TableView)).width;

      /// A finger on the table moved [dx] slowly, over a second: no flick.
      Future<TestGesture> held(double dx) async {
        final gesture = await tester.startGesture(tester.getCenter(find.byType(TableView).first));
        for (var i = 0; i < 10; i++) {
          await gesture.moveBy(Offset(dx / 10, 0), timeStamp: Duration(milliseconds: 100 * (i + 1)));
          await tester.pump(const Duration(milliseconds: 100));
        }
        return gesture;
      }

      var gesture = await held(width * 0.6);
      expect(b.readFrom, isNot(contains(Day(2026, 10, 1))), reason: 'not read while held');
      expect(
        find.byType(CircularProgressIndicator),
        findsOneWidget,
        reason: 'October, November passed over, comes in from the left, to be read',
      );
      expect(find.text('2026年12月'), findsOneWidget);
      await gesture.up();
      await settle(tester);
      expect(b.readFrom, contains(Day(2026, 10, 1)), reason: 'read as it is let go');
      expect(find.text('2026年10月'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(TableView), findsOneWidget);
      expect(find.text('李美玉'), findsWidgets);

      // Part way back to December: both months, each with its own columns.
      gesture = await held(-width * 0.3);
      expect(find.byType(TableView), findsNWidgets(2));
      final october = find.ancestor(of: find.text('讀經'), matching: find.byType(TableView));
      final december = find.ancestor(of: find.text('音控'), matching: find.byType(TableView));
      expect(october, findsOneWidget);
      expect(december, findsOneWidget);
      expect(
        find.descendant(of: october, matching: find.text('音控')),
        findsNothing,
        reason: 'none of October’s had it',
      );
      expect(
        find.descendant(of: december, matching: find.text('讀經')),
        findsNothing,
        reason: 'taken off the service',
      );
      expect(tester.getTopLeft(october).dx, lessThan(0), reason: 'October under the finger');
      await gesture.up();
      await settle(tester);
      expect(find.text('2026年10月'), findsOneWidget, reason: 'short of half: back');
      expect(find.byType(TableView), findsOneWidget);
    });

    testWidgets('with 減少動態效果 on, dragged right, the month gone by shows at once once read', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
      final b = church();
      await pumpApp(tester, b);
      await go(tester, '/rosters/plan/sunday');
      await tester.fling(find.byType(TableView), const Offset(200, 0), 1500);
      await tester.pump();
      await tester.pump();
      expect(b.readFrom, contains(Day(2026, 10, 1)));
      expect(find.text('2026年10月'), findsOneWidget);
      expect(find.byType(TableView), findsOneWidget, reason: 'no slide');
      expect(tester.getTopLeft(find.byType(TableView)).dx, 0);
      expect(find.text('2026年12月'), findsNothing);
    });

    testWidgets('one duty’s list: 顯示上個月 goes back a month, read then; greyed, nothing to pick', (tester) async {
      const worship = Ministry(id: 'worship', name: '敬拜團');
      final b = PastReadingBackend(clock: monthEnd);
      seededChurch(
        into: b,
        clock: monthEnd,
        extra: [
          staffMei.withIdentities(const [DutyLead('sunday', '司琴')]),
        ],
        as: staffMei,
      );
      b.ministries['grace'] = const MinistrySettings(ministries: [worship], ids: ['worship']);
      await pumpApp(tester, b);
      await go(tester, '/rosters/plan/sunday');
      expect(find.text('2026年10月'), findsNothing);
      expect(b.readFrom, isNot(contains(Day(2026, 10, 1))));
      await tester.tap(find.text('顯示上個月'));
      await settle(tester);
      expect(b.readFrom, contains(Day(2026, 10, 1)));
      expect(find.text('2026年10月'), findsOneWidget);
      expect(find.text('李美玉'), findsOneWidget, reason: 'the 4th');
      expect(find.text('顯示上個月'), findsNothing, reason: 'no roster before October');
      await tester.tap(cell('司琴', 11), warnIfMissed: false);
      await settle(tester);
      expect(find.byType(PeoplePicker), findsNothing);
    });
  });
}

/// Counts which months gone by are read, by their first day.
class PastReadingBackend extends MemoryBackend {
  PastReadingBackend({required super.clock});

  final readFrom = <Day>[];

  @override
  ChurchData church(String churchId) => _PastReadingData(this, churchId);
}

class _PastReadingData extends MemoryChurchData {
  _PastReadingData(this.backend, String churchId) : super(backend, churchId);

  final PastReadingBackend backend;

  @override
  Future<List<Roster>> pastRosters({required Day from, required Day before}) {
    backend.readFrom.add(from);
    return super.pastRosters(from: from, before: before);
  }
}
