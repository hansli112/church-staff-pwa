import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/features/rosters/share_roster_sheet.dart';
import 'package:martha/state/providers.dart';
import 'package:martha/state/session.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../support/harness.dart';
import '../support/seed.dart';
import '../support/telemetry.dart';

// 複製文字: a service's roster, or an event's, as plain lines on the
// clipboard. The tests start on Thursday 1 October 2026: 10/4 (聖餐) and
// 10/11 are saved, 10/18 and 10/25 are not yet.

const oct4 = '10月4日 週日・聖餐\n司會：林同工\n司琴：李美玉\n招待：陳志豪、李美玉';
const oct11 = '10月11日 週日\n司會：王牧師\n司琴：待定\n招待：李美玉';
String blank(int date) => '10月$date日 週日\n司會：待定\n司琴：待定\n招待：待定';
String copied(List<String> days, {String title = '主日崇拜服事表'}) => [title, ...days].join('\n\n');

Future<void> go(WidgetTester tester, String path) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
  await settle(tester);
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await settle(tester);
}

/// Opens 表格, its 分享服事表, then 文字.
Future<void> openFromTable(WidgetTester tester) async {
  await go(tester, '/rosters/table/sunday');
  await tester.tap(find.byTooltip('分享服事表'));
  await settle(tester);
  await tapText(tester, '文字');
}

/// Picks [range] under 範圍.
Future<void> pick(WidgetTester tester, String range) async {
  await tapText(tester, '範圍');
  await tapText(tester, range);
}

final preview = find.byKey(const ValueKey('copy-preview'));

String previewText(WidgetTester tester) =>
    tester.widget<Text>(find.descendant(of: preview, matching: find.byType(Text))).data!;

FilledButton copyButton(WidgetTester tester) => tester.widget<FilledButton>(find.widgetWithText(FilledButton, '複製'));

void main() {
  testWidgets('下次 is what shows and what is copied; then the sheet goes and it is said', (tester) async {
    final out = captureOutbox(tester);
    await pumpApp(tester, seededChurch(as: staffHao));
    await openFromTable(tester);
    expect(previewText(tester), copied([oct4]));

    await tapText(tester, '複製');
    expect(out.copied, [
      copied([oct4]),
    ]);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('已複製服事表'), findsOneWidget);
  });

  testWidgets('1 個月 is every meeting from today to the month’s end', (tester) async {
    final out = captureOutbox(tester);
    await pumpApp(tester, seededChurch(as: staffHao));
    await openFromTable(tester);
    await pick(tester, '1 個月');
    await tapText(tester, '複製');
    expect(out.copied, [
      copied([oct4, oct11, blank(18), blank(25)]),
    ]);
  });

  testWidgets('自訂 copies the days picked, in order; with none picked it cannot', (tester) async {
    final out = captureOutbox(tester);
    await pumpApp(tester, seededChurch(as: staffHao));
    await openFromTable(tester);
    await pick(tester, '自訂');
    expect(find.text('還沒選日期'), findsOneWidget);
    expect(copyButton(tester).onPressed, isNull);
    expect(find.text('9月27日'), findsNothing, reason: 'from today on');

    await tapText(tester, '10月18日');
    await tapText(tester, '10月4日');
    expect(previewText(tester), copied([oct4, blank(18)]));
    await tapText(tester, '10月11日');
    await tapText(tester, '10月11日');
    await tapText(tester, '複製');
    expect(out.copied, [
      copied([oct4, blank(18)]),
    ]);
  });

  testWidgets('沒有聚會 with why, or the day it moved to; the 主題 under the date', (tester) async {
    final b = seededChurch(as: staffHao);
    final rosters = b.rosters['grace']!;
    rosters['2026-10-04_sunday'] = rosters['2026-10-04_sunday']!.copyWith(
      events: const [
        EventTag(name: '等候的盼望', color: null),
        EventTag(name: '聖餐', color: 0),
        EventTag(name: '浸禮', color: 1),
      ],
    );
    rosters['2026-10-11_sunday'] = Roster(
      type: 'sunday',
      day: Day(2026, 10, 11),
      duties: const [Duty(role: '司會')],
      noService: true,
      noServiceReason: '聯合聚會',
    );
    rosters['2026-10-18_sunday'] = Roster(
      type: 'sunday',
      day: Day(2026, 10, 18),
      noService: true,
      movedTo: Day(2026, 10, 17),
    );
    rosters['2026-10-25_sunday'] = Roster(type: 'sunday', day: Day(2026, 10, 25), noService: true);
    await pumpApp(tester, b);
    await openFromTable(tester);
    await pick(tester, '1 個月');
    expect(
      previewText(tester),
      copied([
        '10月4日 週日・聖餐・浸禮\n主題：等候的盼望\n司會：林同工\n司琴：李美玉\n招待：陳志豪、李美玉',
        '10月11日 週日\n沒有聚會：聯合聚會',
        '10月18日 週日\n沒有聚會：改到 10月17日',
        '10月25日 週日\n沒有聚會',
      ]),
    );
    await pick(tester, '自訂');
    expect(
      find.descendant(of: find.byType(BottomSheet), matching: find.text('沒有聚會')),
      findsNWidgets(3),
      reason: 'said beside its date',
    );
  });

  testWidgets("安排服事's ⋯ copies only the duties I arrange", (tester) async {
    final out = captureOutbox(tester);
    await pumpApp(
      tester,
      seededChurch(
        extra: [
          staffMei.withIdentities(const [DutyLead('sunday', '司琴')]),
        ],
        as: staffMei,
      ),
    );
    await go(tester, '/rosters/plan/sunday');
    await tester.tap(find.byIcon(Symbols.more_horiz_rounded));
    await settle(tester);
    double at(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(at('分享服事表'), lessThan(at('看整張服事表')));
    await tapText(tester, '分享服事表');
    await tapText(tester, '文字');
    await tapText(tester, '複製');
    expect(out.copied, [
      copied(['10月4日 週日・聖餐\n司琴：李美玉']),
    ]);
  });

  testWidgets('a month with no meeting left says so, and cannot be copied', (tester) async {
    await pumpApp(tester, seededChurch(as: staffHao, clock: () => DateTime.utc(2026, 10, 30, 4)));
    await openFromTable(tester);
    expect(find.text('下次・11月1日'), findsOneWidget, reason: '表格 opens on November, where the next is');
    expect(previewText(tester), startsWith('主日崇拜服事表\n\n11月1日 週日'));
    await pick(tester, '1 個月');
    await tester.tap(find.byTooltip('上個月').last);
    await settle(tester);
    expect(find.text('1 個月'), findsOneWidget);
    expect(find.text('這個月沒有服事表'), findsOneWidget);
    expect(copyButton(tester).onPressed, isNull);
  });

  group('an event’s roster', () {
    MemoryBackend church({required Member as}) {
      final b = seededChurch(as: as);
      b.connectCalendar('grace', calendarName: '教會行事曆');
      b.calendarEvents['grace'] = [
        CalendarEvent(id: 'xmas', title: '聖誕晚會', start: DateTime(2026, 10, 9, 19), end: DateTime(2026, 10, 9, 21)),
      ];
      b.rosters['grace']!['ev_xmas'] = Roster(
        type: '',
        day: Day(2026, 10, 9),
        duties: const [
          Duty(role: '司會', people: ['林同工']),
          Duty(role: '場地佈置'),
        ],
        forEvent: RosterEvent(eventId: 'xmas', title: '聖誕晚會', lastDay: Day(2026, 10, 9)),
      );
      return b;
    }

    for (final (who, member) in [('a 同工 looking', staffHao), ('an admin arranging', pastor)]) {
      testWidgets('one tap copies it, for $who', (tester) async {
        final out = captureOutbox(tester);
        final telemetry = RecordingTelemetry();
        await pumpApp(tester, church(as: member), overrides: [telemetryProvider.overrideWithValue(telemetry)]);
        await go(tester, '/rosters/event/xmas');
        await tester.tap(find.byTooltip('複製文字'));
        await settle(tester);
        expect(find.byType(BottomSheet), findsNothing);
        expect(out.copied, [
          copied(['10月9日 週五\n司會：林同工\n場地佈置：待定'], title: '聖誕晚會服事表'),
        ]);
        expect(find.text('已複製服事表'), findsOneWidget);
        expect(telemetry.named('share'), [
          {'content_type': 'roster_text', 'method': 'copy'},
        ]);
      });
    }
  });

  testWidgets('a browser that refuses the clipboard shows the text to copy by hand', (tester) async {
    captureOutbox(tester, blocked: true);
    await pumpApp(tester, seededChurch(as: staffHao));
    await openFromTable(tester);
    await tapText(tester, '複製');
    expect(find.text(copied([oct4])), findsOneWidget);
    expect(find.text('已複製服事表'), findsNothing);
  });

  testWidgets('by hand, a month of long days scrolls: nothing overflows', (tester) async {
    captureOutbox(tester, blocked: true);
    final b = seededChurch(as: staffHao);
    for (final date in [4, 11, 18]) {
      b.rosters['grace']!['2026-10-${date < 10 ? '0$date' : date}_sunday'] = Roster(
        type: 'sunday',
        day: Day(2026, 10, date),
        duties: [for (var i = 1; i <= 12; i++) Duty(role: '服事$i')],
      );
    }
    await pumpApp(tester, b);
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    await settle(tester);
    await openFromTable(tester);
    await pick(tester, '1 個月');
    await tapText(tester, '複製');
    expect(tester.takeException(), isNull);
    final text = find.byType(SelectableText);
    expect(tester.widget<SelectableText>(text).data, contains(blank(25)));
    await tester.drag(text, const Offset(0, -3000));
    await settle(tester);
    expect(tester.getRect(text).bottom, lessThanOrEqualTo(844), reason: 'its last line reached');
  });

  testWidgets('聚會 that cannot be read is said, not a blank preview', (tester) async {
    await pumpApp(
      tester,
      seededChurch(as: staffHao),
      overrides: [servicesProvider.overrideWith((ref) => Stream.error(StateError('offline')))],
    );
    unawaited(
      showShareRoster(
        tester.element(find.byType(Scaffold).last),
        serviceType: 'sunday',
        month: Day(2026, 10, 1),
        everyDuty: true,
      ),
    );
    await settle(tester);
    await tapText(tester, '文字');
    expect(find.descendant(of: preview, matching: find.text('載入失敗，請檢查網路後再試一次')), findsOneWidget);
    expect(copyButton(tester).onPressed, isNull);
  });

  group('an event’s roster not saved yet, begun with last time’s duties', () {
    CalendarEvent weekly(String id, int date) => CalendarEvent(
      id: id,
      title: '聖誕晚會',
      start: DateTime(2026, 10, date, 19),
      end: DateTime(2026, 10, date, 21),
      recurringEventId: 'series',
    );

    Future<void> open(WidgetTester tester, {Stream<List<Roster>> Function()? rosters}) async {
      final b = seededChurch();
      b.connectCalendar('grace', calendarName: '教會行事曆');
      b.calendarEvents['grace'] = [weekly('xmas', 9)];
      b.rosters['grace']!['ev_before'] = Roster(
        type: '',
        day: Day(2026, 10, 2),
        duties: const [Duty(role: '司會')],
        forEvent: RosterEvent(
          eventId: 'before',
          title: '聖誕晚會',
          lastDay: Day(2026, 10, 2),
          recurringEventId: 'series',
        ),
      );
      await pumpApp(
        tester,
        b,
        overrides: [if (rosters != null) savedRostersProvider.overrideWith((ref) => rosters())],
      );
      unawaited(
        GoRouter.of(tester.element(find.byType(Scaffold).first)).push('/rosters/event/xmas', extra: weekly('xmas', 9)),
      );
      await settle(tester);
      expect(find.text('聖誕晚會'), findsWidgets);
    }

    testWidgets('not copied while what is saved is being read', (tester) async {
      final reading = StreamController<List<Roster>>();
      addTearDown(reading.close);
      await open(tester, rosters: () => reading.stream);
      expect(find.text('司會'), findsOneWidget, reason: 'the draft shows');
      expect(find.byTooltip('複製文字'), findsNothing);
    });

    testWidgets('not copied when it cannot be read', (tester) async {
      await open(tester, rosters: () => Stream.error(StateError('offline')));
      expect(find.byTooltip('複製文字'), findsNothing);
    });

    testWidgets('read, and none saved: the draft is copied', (tester) async {
      final out = captureOutbox(tester);
      await open(tester);
      await tester.tap(find.byTooltip('複製文字'));
      await settle(tester);
      expect(out.copied, [
        copied(['10月9日 週五\n司會：待定'], title: '聖誕晚會服事表'),
      ]);
    });
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('390 wide, long names, text ×$scale: wrapped whole, nothing overflows', (tester) async {
      const long = ['歐陽惠如', 'Christopher Alexander Anderson', '徐豪文', '江豪子'];
      final b = seededChurch(as: staffHao);
      final rosters = b.rosters['grace']!;
      rosters['2026-10-04_sunday'] = rosters['2026-10-04_sunday']!.copyWith(
        duties: const [
          Duty(role: '兒童主日學老師與助教', people: long),
          Duty(role: '招待', people: long),
        ],
      );
      await pumpApp(tester, b, textScale: scale);
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      await settle(tester);
      await openFromTable(tester);
      expect(previewText(tester), contains('兒童主日學老師與助教：${long.join('、')}'));
      expect(tester.getRect(preview).right, lessThanOrEqualTo(390));
      await pick(tester, '自訂');
      await tapText(tester, '10月4日');
      expect(previewText(tester), contains('Christopher Alexander Anderson'));
      expect(tester.takeException(), isNull);
      expect(tester.getRect(find.widgetWithText(FilledButton, '複製')).bottom, lessThanOrEqualTo(844));
    });
  }
}
