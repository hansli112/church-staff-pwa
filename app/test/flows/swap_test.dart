import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/features/rosters/people_picker.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/staff_order.dart';
import 'package:martha/domain/swap.dart';
import 'package:martha/state/session.dart';

import '../support/harness.dart';
import '../support/seed.dart';
import '../support/telemetry.dart';

// 找人代／交換 (#92). The tests start on Thursday 1 October 2026: 李美玉
// plays on 10/4, 張雅雨 on 10/18; both are on 司琴's list. 林同工 (who
// arranges) leads on 10/4, with 周主恩 on 司會's list too.

const yu = Member(
  uid: 'yu',
  name: '張雅雨',
  zones: [
    Zone(serviceType: 'sunday', duties: ['司琴']),
  ],
);

const host = Member(
  uid: 'host',
  name: '周主恩',
  zones: [
    Zone(serviceType: 'sunday', duties: ['司會']),
  ],
);

MemoryBackend church({Member as = staffMei, DateTime Function() clock = testClock}) {
  final b = seededChurch(as: as, extra: const [yu, host], clock: clock);
  b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 18))] = Roster(
    type: 'sunday',
    day: Day(2026, 10, 18),
    duties: const [
      Duty(role: '司琴', people: ['張雅雨'], uids: {'張雅雨': 'yu'}),
    ],
  );
  b.notify();
  return b;
}

Future<void> go(WidgetTester tester, String path) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
  await settle(tester);
}

String path(WidgetTester tester) => GoRouter.of(tester.element(find.byType(Scaffold).last)).state.uri.path;

List<SwapRequest> requests(MemoryBackend b) => [...?b.swapRequests['grace']?.values];

/// My row of [duty] in the day's roster, tapped.
Future<void> myRow(WidgetTester tester, String duty) async {
  await tester.tap(find.text(duty).last);
  await settle(tester);
}

/// [label] on my [duty]'s row in 你的服事, first on the day's page.
Finder onMine(String duty, String label) =>
    find.descendant(of: find.widgetWithText(ListRow, duty), matching: find.text(label));

void main() {
  testWidgets("my own duty, first on the day's page: 我不行 asks those free on the list, and 收回 takes it back", (
    tester,
  ) async {
    final b = church();
    final telemetry = RecordingTelemetry();
    await pumpApp(tester, b, overrides: [telemetryProvider.overrideWithValue(telemetry)]);
    await go(tester, '/rosters/sunday/2026-10-04');
    expect(find.text('你的服事'), findsOneWidget);
    expect(find.text('我不行'), findsNWidgets(2), reason: '司琴 and 招待');
    expect(b.warmedUp, contains(WarmUp.swapAsk), reason: 'asking waits on it');
    await tester.tap(onMine('司琴', '我不行'));
    await settle(tester);
    await tester.tap(find.text('請有空的人代'));
    await settle(tester);
    expect(find.text('已請 1 位同工代，有人接手會通知你'), findsOneWidget);
    final r = requests(b).single;
    expect((r.kind, r.from, r.duty), (SwapKind.cover, 'mei', '司琴'));
    expect(r.asked, ['yu']);
    expect(telemetry.named('swap_ask'), [
      {'kind': 'cover'},
    ]);

    expect(find.text('已請人代'), findsOneWidget, reason: 'said on the row');
    expect(onMine('司琴', '已請人代，還沒有人接手'), findsOneWidget);
    expect(onMine('司琴', '我不行'), findsNothing);
    await tester.tap(onMine('司琴', '收回'));
    await settle(tester);
    expect(find.text('已收回'), findsOneWidget);
    expect(requests(b).single.status, SwapStatus.withdrawn);
    expect(onMine('司琴', '我不行'), findsOneWidget);
  });

  testWidgets('an ask on its way: the same duty is not asked again, from its row or the roster', (tester) async {
    final b = church();
    await pumpApp(tester, b);
    await go(tester, '/rosters/sunday/2026-10-04');
    b.writeHeld = Completer<void>();
    await myRow(tester, '司琴');
    await tester.tap(find.text('和別週交換'));
    await settle(tester);
    await tester.tap(findShown('張雅雨'));
    await settle(tester);
    expect(requests(b), isEmpty, reason: 'still on its way');

    await tester.tap(onMine('司琴', '我不行'));
    await settle(tester);
    expect(find.text('請有空的人代'), findsNothing, reason: 'its row waits');
    await myRow(tester, '司琴');
    expect(find.text('和別週交換'), findsNothing, reason: 'nor does the roster open its menu');

    b.writeHeld!.complete();
    b.writeHeld = null;
    await settle(tester);
    expect(requests(b), hasLength(1));
    expect(onMine('司琴', '收回'), findsOneWidget);
  });

  testWidgets('a day ahead I am not on, or one gone, has no 你的服事', (tester) async {
    final b = church();
    await pumpApp(tester, b);
    await go(tester, '/rosters/sunday/2026-10-18');
    expect(findShown('張雅雨'), findsOneWidget);
    expect(find.text('你的服事'), findsNothing);
    await go(tester, '/rosters/sunday/2026-09-27');
    expect(find.text('你的服事'), findsNothing);
  });

  testWidgets('nobody free on the list: the leads and those serving that day are told instead', (tester) async {
    final b = church();
    b.unavailable['grace'] = {'yu': const UnavailableDays().add(Day(2026, 10, 4), Day(2026, 10, 4))};
    await pumpApp(tester, b);
    await go(tester, '/rosters/sunday/2026-10-04');
    await tester.tap(onMine('司琴', '我不行'));
    await settle(tester);
    await tester.tap(find.text('請有空的人代'));
    await settle(tester);
    expect(find.text('已告訴負責人和同工你不行'), findsNWidgets(2), reason: 'the toast, and my row');
    final r = requests(b).single;
    expect((r.kind, r.asked.length, r.isOpen), (SwapKind.cover, 0, true));

    expect(find.text('已說不行'), findsOneWidget, reason: 'said on the row');
    expect(onMine('司琴', '已告訴負責人和同工你不行'), findsOneWidget);
    await tester.tap(onMine('司琴', '收回'));
    await settle(tester);
    expect(requests(b).single.status, SwapStatus.withdrawn);
  });

  testWidgets('和別週交換 lists who is on it on later days, and asks the one picked', (tester) async {
    final b = church();
    final telemetry = RecordingTelemetry();
    await pumpApp(tester, b, overrides: [telemetryProvider.overrideWithValue(telemetry)]);
    await go(tester, '/rosters/sunday/2026-10-04');
    await myRow(tester, '司琴');
    await tester.tap(find.text('和別週交換'));
    await settle(tester);
    expect(find.text('和誰交換司琴？'), findsOneWidget);
    await tester.tap(findShown('張雅雨'));
    await settle(tester);
    expect(find.text('已請「張雅雨」交換，對方接受才換'), findsOneWidget);
    final r = requests(b).single;
    expect((r.kind, r.to, r.toDay), (SwapKind.swap, 'yu', Day(2026, 10, 18)));
    expect(telemetry.named('swap_ask'), [
      {'kind': 'swap'},
    ]);
  });

  testWidgets('asked to cover: 我來 takes it, goes to the day, and 復原 gives it back', (tester) async {
    final b = church(as: yu);
    b.swapRequests['grace'] = {
      'r1': SwapRequest(
        id: 'r1',
        kind: SwapKind.cover,
        serviceId: 'sunday',
        day: Day(2026, 10, 4),
        duty: '司琴',
        from: 'mei',
        fromName: '李美玉',
        asked: const ['yu'],
      ),
    };
    final telemetry = RecordingTelemetry();
    await pumpApp(tester, b, overrides: [telemetryProvider.overrideWithValue(telemetry)]);
    await go(tester, '/rosters/request/r1');
    expect(find.text('「李美玉」想請你代'), findsOneWidget);
    await tester.tap(find.text('我來'));
    await settle(tester);
    expect(peopleOn(b, 4, '司琴'), ['張雅雨']);
    expect(telemetry.named('swap_answer'), [
      {'kind': 'cover', 'result': 'yes'},
    ]);
    expect(path(tester), '/rosters/sunday/2026-10-04');
    expect(find.text('已接手'), findsOneWidget);
    await tester.tap(find.text('復原'));
    await settle(tester);
    expect(peopleOn(b, 4, '司琴'), ['李美玉']);
    expect(requests(b).single.isOpen, isTrue);
  });

  // #191: 李美玉 plays on Sunday 10/4.
  for (final (which, zone, now, said) in [
    ('four days before', 'Asia/Taipei', DateTime.utc(2026, 9, 30, 2), null),
    ('three days before', 'Asia/Taipei', DateTime.utc(2026, 10, 1, 2), '離服事只剩 3 天，也請直接跟負責人說一聲'),
    ('the day before', 'Asia/Taipei', DateTime.utc(2026, 10, 3, 2), '離服事只剩 1 天，也請直接跟負責人說一聲'),
    ('on the day', 'Asia/Taipei', DateTime.utc(2026, 10, 4, 1), '今天就要服事，也請直接跟負責人說一聲'),
    // 10/1 in Taipei, still the evening of 9/30 in New York.
    ("four days before on the church's clock", 'America/New_York', DateTime.utc(2026, 10, 1, 2), null),
  ]) {
    testWidgets('我不行 $which: ${said == null ? 'the menu as ever' : 'the menu says to tell the lead too'}', (
      tester,
    ) async {
      final b = church(clock: () => now);
      b.churches['grace'] = b.churches['grace']!.copyWith(timeZone: ChurchTimeZone.of(zone));
      await pumpApp(tester, b);
      await go(tester, '/rosters/sunday/2026-10-04');
      await tester.tap(onMine('司琴', '我不行'));
      await settle(tester);
      expect(find.text('請有空的人代'), findsOneWidget);
      expect(find.textContaining('也請直接跟負責人說一聲'), said == null ? findsNothing : findsOneWidget);
      if (said != null) expect(find.text(said), findsOneWidget);
      // Nothing is locked: asking goes as ever, and with one open there is only 收回.
      await tester.tap(find.text('請有空的人代'));
      await settle(tester);
      expect(requests(b), hasLength(1));
      await myRow(tester, '司琴');
      expect(find.textContaining('也請直接跟負責人說一聲'), findsNothing);
    });
  }

  testWidgets('我不行, then closed without picking: nobody is asked', (tester) async {
    final b = church();
    await pumpApp(tester, b);
    await go(tester, '/rosters/sunday/2026-10-04');
    await tester.tap(onMine('司琴', '我不行'));
    await settle(tester);
    expect(find.text('請有空的人代'), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await settle(tester);
    expect(requests(b), isEmpty);
    expect(onMine('司琴', '我不行'), findsOneWidget);
  });

  testWidgets('asked to cover: on the home page under 等你回覆, and 我來 on the day itself', (tester) async {
    final b = church(as: yu);
    b.swapRequests['grace'] = {
      'r1': SwapRequest(
        id: 'r1',
        kind: SwapKind.cover,
        serviceId: 'sunday',
        day: Day(2026, 10, 4),
        duty: '司琴',
        from: 'mei',
        fromName: '李美玉',
        asked: const ['yu'],
      ),
    };
    await pumpApp(tester, b);
    expect(find.text('等你回覆'), findsOneWidget);
    expect(find.text('「李美玉」想請你代'), findsOneWidget);
    await tester.tap(find.text('「李美玉」想請你代'));
    await settle(tester);
    expect(path(tester), '/rosters/request/r1');

    await go(tester, '/rosters/sunday/2026-10-04');
    expect(b.warmedUp, contains(WarmUp.swapAnswer));
    await tester.tap(onMine('司琴', '我來'));
    await settle(tester);
    expect(peopleOn(b, 4, '司琴'), ['張雅雨']);
    expect(find.text('已接手'), findsOneWidget);
    expect(find.text('等你回覆'), findsNothing);
    expect(onMine('司琴', '我不行'), findsOneWidget, reason: 'mine now');
  });

  testWidgets('asked and said 不方便: no longer waiting on me', (tester) async {
    final b = church(as: yu);
    b.swapRequests['grace'] = {
      'r1': SwapRequest(
        id: 'r1',
        kind: SwapKind.cover,
        serviceId: 'sunday',
        day: Day(2026, 10, 4),
        duty: '司琴',
        from: 'mei',
        fromName: '李美玉',
        asked: const ['yu', 'host'],
        passed: const ['yu'],
      ),
    };
    await pumpApp(tester, b);
    expect(find.text('等你回覆'), findsNothing);
    await go(tester, '/rosters/sunday/2026-10-04');
    expect(find.text('等你回覆'), findsNothing);
  });

  testWidgets('asked to swap: 不方便 closes it, and the page says so', (tester) async {
    final b = church(as: yu);
    b.swapRequests['grace'] = {
      'r1': SwapRequest(
        id: 'r1',
        kind: SwapKind.swap,
        serviceId: 'sunday',
        day: Day(2026, 10, 4),
        duty: '司琴',
        from: 'mei',
        fromName: '李美玉',
        to: 'yu',
        toName: '張雅雨',
        toDay: Day(2026, 10, 18),
      ),
    };
    final telemetry = RecordingTelemetry();
    await pumpApp(tester, b, overrides: [telemetryProvider.overrideWithValue(telemetry)]);
    await go(tester, '/rosters/request/r1');
    expect(find.text('「李美玉」想和你交換'), findsOneWidget);
    expect(find.text('「李美玉」改成'), findsOneWidget);
    await tester.tap(find.text('不方便'));
    await settle(tester);
    expect(requests(b).single.status, SwapStatus.declined);
    expect(find.text('你說了不方便'), findsOneWidget);
    expect(find.text('接受'), findsNothing);
    expect(telemetry.named('swap_answer'), [
      {'kind': 'swap', 'result': 'no'},
    ]);
  });

  testWidgets('a request the roster no longer bears is void', (tester) async {
    final b = church(as: yu);
    b.swapRequests['grace'] = {
      'r1': SwapRequest(
        id: 'r1',
        kind: SwapKind.cover,
        serviceId: 'sunday',
        day: Day(2026, 10, 11),
        duty: '司琴',
        from: 'mei',
        fromName: '李美玉',
        asked: const ['yu'],
      ),
    };
    await pumpApp(tester, b);
    await go(tester, '/rosters/request/r1');
    expect(find.text('這個請求已經不算了：服事表改過，或日子已經過了'), findsOneWidget);
    expect(find.text('我來'), findsNothing);
  });

  testWidgets("whoever arranges: 我不行 on the day's page asks as anyone does, 交換 too; outright 和別週交換 in the picker", (
    tester,
  ) async {
    final b = church(as: editor);
    await pumpApp(tester, b);
    await go(tester, '/rosters/sunday/2026-10-04');
    await tester.tap(findShown('林同工'));
    await settle(tester);
    final picker = find.byType(PeoplePicker);
    await openPickerMenu(tester);
    expect(find.text('和別週交換'), findsOneWidget, reason: 'they swap outright');
    expect(find.descendant(of: picker, matching: find.text('我不行')), findsNothing);
    await tester.tapAt(const Offset(5, 5));
    await settle(tester);
    await tester.tap(find.text('取消'));
    await settle(tester);

    await tester.tap(find.text('我不行'));
    await settle(tester);
    expect(find.text('和別週交換'), findsOneWidget, reason: 'asking, not swapping outright');
    await tester.tap(find.text('請有空的人代'));
    await settle(tester);
    expect(requests(b).single.kind, SwapKind.cover);
    expect(requests(b).single.asked, ['host']);
    expect(find.text('已請人代，還沒有人接手'), findsOneWidget);
    await tester.tap(find.text('收回'));
    await settle(tester);
    expect(requests(b).single.status, SwapStatus.withdrawn);
  });

  testWidgets('找一位同工代: asks the one picked alone', (tester) async {
    final b = church();
    final telemetry = RecordingTelemetry();
    await pumpApp(tester, b, overrides: [telemetryProvider.overrideWithValue(telemetry)]);
    await go(tester, '/rosters/sunday/2026-10-04');
    await tester.tap(onMine('司琴', '我不行'));
    await settle(tester);
    await tester.tap(find.text('找一位同工代'));
    await settle(tester);
    expect(find.text('司琴的同工'), findsOneWidget);
    await tester.tap(findShown('張雅雨'));
    await settle(tester);
    expect(find.text('已請「張雅雨」代，對方按「我來」才換'), findsOneWidget);
    final r = requests(b).single;
    expect((r.kind, r.to, r.toName, r.chosen), (SwapKind.cover, 'yu', '張雅雨', true));
    expect(r.asked, ['yu']);
    expect(telemetry.named('swap_ask'), [
      {'kind': 'one'},
    ]);
    expect(onMine('司琴', '已請「張雅雨」代，還沒有回應'), findsOneWidget);
  });

  testWidgets('asked alone to cover: 不方便 ends it, nobody else to leave it to', (tester) async {
    final b = church(as: yu);
    b.swapRequests['grace'] = {
      'r1': SwapRequest(
        id: 'r1',
        kind: SwapKind.cover,
        serviceId: 'sunday',
        day: Day(2026, 10, 4),
        duty: '司琴',
        from: 'mei',
        fromName: '李美玉',
        asked: const ['yu'],
        to: 'yu',
        toName: '張雅雨',
      ),
    };
    await pumpApp(tester, b);
    await go(tester, '/rosters/request/r1');
    expect(find.text('「李美玉」想請你代'), findsOneWidget);
    await tester.tap(find.text('不方便'));
    await settle(tester);
    expect(requests(b).single.status, SwapStatus.declined);
  });

  testWidgets('找一位同工代 lists only who is free that day; the backend knows who is away', (tester) async {
    final b = church();
    b.unavailable['grace'] = {'yu': const UnavailableDays().add(Day(2026, 10, 4), Day(2026, 10, 4))};
    await pumpApp(tester, b);
    await go(tester, '/rosters/sunday/2026-10-04');
    await tester.tap(onMine('司琴', '我不行'));
    await settle(tester);
    await tester.tap(find.text('找一位同工代'));
    await settle(tester);
    expect(findShown('張雅雨'), findsNothing);
    expect(find.text('司琴的同工'), findsNothing, reason: 'nobody else on the list is free');
    expect(find.text('其他同工'), findsOneWidget);
    expect(findShown('周主恩'), findsOneWidget);
    expect(requests(b), isEmpty);
  });

  testWidgets('找一位同工代 may pick one off the duty list too, under 其他同工, and asks them alone', (tester) async {
    final b = church();
    await pumpApp(tester, b);
    await go(tester, '/rosters/sunday/2026-10-04');
    await tester.tap(onMine('司琴', '我不行'));
    await settle(tester);
    await tester.tap(find.text('找一位同工代'));
    await settle(tester);
    final listed = find.ancestor(of: find.text('司琴的同工'), matching: find.byType(ListSection));
    final others = find.ancestor(of: find.text('其他同工'), matching: find.byType(ListSection));
    expect(find.descendant(of: listed, matching: find.text('張雅雨')), findsOneWidget);
    expect(find.descendant(of: others, matching: find.text('周主恩')), findsOneWidget);
    await tester.tap(find.descendant(of: others, matching: find.text('周主恩')));
    await settle(tester);
    final r = requests(b).single;
    expect((r.kind, r.to, r.toName, r.chosen), (SwapKind.cover, 'host', '周主恩', true));
    expect(r.asked, ['host']);
  });

  testWidgets('找一位同工代 someone away by the time it is sent: says so, and nothing is asked', (tester) async {
    final b = church();
    await pumpApp(tester, b);
    await go(tester, '/rosters/sunday/2026-10-04');
    await tester.tap(onMine('司琴', '我不行'));
    await settle(tester);
    await tester.tap(find.text('找一位同工代'));
    await settle(tester);
    b.unavailable['grace'] = {'yu': const UnavailableDays().add(Day(2026, 10, 4), Day(2026, 10, 4))};
    await tester.tap(findShown('張雅雨'));
    await settle(tester);
    expect(find.text('對方那天不能服事，請找別人'), findsOneWidget);
    expect(requests(b), isEmpty);
  });

  testWidgets('找一位同工代 lists them as picking does: by 同工排序, the rest by name, those on another duty that day last', (
    tester,
  ) async {
    final b = church();
    for (final (uid, name) in [('ting', '陳以婷'), ('ling', '吳美玲')]) {
      b.addMember(
        'grace',
        Member(
          uid: uid,
          name: name,
          zones: const [
            Zone(serviceType: 'sunday', duties: ['司琴', '招待']),
          ],
        ),
      );
    }
    final day = Roster.idFor('sunday', Day(2026, 10, 4));
    b.rosters['grace']![day] = b.rosters['grace']![day]!.copyWith(
      duties: [
        for (final d in b.rosters['grace']![day]!.duties)
          d.role == '招待' ? d.copyWith(people: [...d.people, '陳以婷'], uids: {...d.uids, '陳以婷': 'ting'}) : d,
      ],
    );
    b.staffOrders['grace']!['sunday'] = StaffOrder({
      '司琴': ['陳以婷', '吳美玲'],
    });
    b.notify();
    await pumpApp(tester, b);
    await go(tester, '/rosters/sunday/2026-10-04');
    await tester.tap(onMine('司琴', '我不行'));
    await settle(tester);
    await tester.tap(find.text('找一位同工代'));
    await settle(tester);
    final sheet = find.ancestor(of: find.text('司琴的同工'), matching: find.byType(ListSection));
    double top(String name) => tester.getTopLeft(find.descendant(of: sheet, matching: find.text(name))).dy;
    expect(top('吳美玲'), lessThan(top('張雅雨')));
    expect(top('張雅雨'), lessThan(top('陳以婷')));
  });

  testWidgets('和別週交換 leaves out one who cannot serve my day, and a day I cannot serve', (tester) async {
    final b = church();
    b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 25))] = Roster(
      type: 'sunday',
      day: Day(2026, 10, 25),
      duties: const [
        Duty(role: '司琴', people: ['周主恩'], uids: {'周主恩': 'host'}),
      ],
    );
    b.unavailable['grace'] = {'mei': const UnavailableDays().add(Day(2026, 10, 25), Day(2026, 10, 25))};
    b.notify();
    await pumpApp(tester, b);
    await go(tester, '/rosters/sunday/2026-10-04');
    await myRow(tester, '司琴');
    await tester.tap(find.text('和別週交換'));
    await settle(tester);
    expect(find.text('和誰交換司琴？'), findsOneWidget);
    expect(findShown('張雅雨'), findsOneWidget);
    expect(find.text('周主恩'), findsNothing, reason: 'I cannot serve 10/25');

    b.unavailable['grace'] = {
      ...b.unavailable['grace']!,
      'yu': const UnavailableDays().add(Day(2026, 10, 4), Day(2026, 10, 4)),
    };
    await tester.tap(findShown('張雅雨'));
    await settle(tester);
    expect(find.text('對方那天不能服事，請找別人'), findsOneWidget);
    expect(requests(b), isEmpty);
  });

  testWidgets('和別週交換 with everyone on later days unable to: nobody to swap with', (tester) async {
    final b = church();
    b.unavailable['grace'] = {'yu': const UnavailableDays().add(Day(2026, 10, 4), Day(2026, 10, 4))};
    await pumpApp(tester, b);
    await go(tester, '/rosters/sunday/2026-10-04');
    await myRow(tester, '司琴');
    await tester.tap(find.text('和別週交換'));
    await settle(tester);
    expect(find.text('之後沒有人能和你換'), findsOneWidget);
  });
}
