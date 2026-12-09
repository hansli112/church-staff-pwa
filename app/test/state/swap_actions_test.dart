import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/staff_order.dart';
import 'package:martha/domain/swap.dart';
import 'package:martha/state/providers.dart';
import 'package:martha/state/session.dart';
import 'package:martha/state/swap_actions.dart';

import '../support/harness.dart';
import '../support/seed.dart';
import '../support/telemetry.dart';

// 找人代／交換 (#104f), without a screen. As in flows/swap_test.dart: Thursday
// 1 October 2026, 李美玉 plays on 10/4, 張雅雨 on 10/18; both are on 司琴's
// list.

const _yu = Member(
  uid: 'yu',
  name: '張雅雨',
  zones: [
    Zone(serviceType: 'sunday', duties: ['司琴']),
  ],
);

MemoryBackend _church({Member as = staffMei}) {
  final b = seededChurch(as: as, extra: const [_yu]);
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

Roster _oct4(MemoryBackend b) => b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 4))]!;

List<SwapRequest> _requests(MemoryBackend b) => [...?b.swapRequests['grace']?.values];

SwapRequest _askedOfYu({Day? day, List<String> passed = const []}) => SwapRequest(
  id: 'r1',
  kind: SwapKind.cover,
  serviceId: 'sunday',
  day: day ?? Day(2026, 10, 4),
  duty: '司琴',
  from: 'mei',
  fromName: '李美玉',
  asked: const ['yu'],
  passed: passed,
);

Future<(ProviderContainer, RecordingTelemetry)> _open(MemoryBackend b) async {
  final telemetry = RecordingTelemetry();
  final c = ProviderContainer(
    overrides: [...await testOverrides(b), telemetryProvider.overrideWithValue(telemetry)],
  );
  addTearDown(c.dispose);
  c.listen(appStageProvider, (_, _) {});
  c.listen(churchProvider, (_, _) {});
  c.listen(myOpenSwapRequestsProvider, (_, _) {});
  c.listen(swapActionsProvider, (_, _) {});
  await pumpEventQueue();
  return (c, telemetry);
}

void main() {
  test('請人代 asks those free on the list and says how many', () async {
    final b = _church();
    final (c, telemetry) = await _open(b);
    final asked = await c.read(swapActionsProvider.notifier).askCover(_oct4(b), '司琴');
    expect(asked, 1);
    final r = _requests(b).single;
    expect((r.kind, r.from, r.duty), (SwapKind.cover, 'mei', '司琴'));
    expect(r.asked, ['yu']);
    expect(telemetry.named('swap_ask'), [
      {'kind': 'cover'},
    ]);
  });

  test('請人代 with nobody free: 0, the leads are told', () async {
    final b = _church();
    b.unavailable['grace'] = {'yu': const UnavailableDays().add(Day(2026, 10, 4), Day(2026, 10, 4))};
    final (c, _) = await _open(b);
    expect(await c.read(swapActionsProvider.notifier).askCover(_oct4(b), '司琴'), 0);
  });

  test('while an ask is on its way, the same duty is not asked again', () async {
    final b = _church();
    final (c, telemetry) = await _open(b);
    final actions = c.read(swapActionsProvider.notifier);
    final roster = _oct4(b);
    b.writeHeld = Completer<void>();
    final first = actions.askCover(roster, '司琴');
    expect(c.read(swapActionsProvider), {swapAskKey(roster, '司琴')});
    expect(await actions.askCover(roster, '司琴'), isNull);
    expect(await actions.askSwap(roster, '司琴', (uid: 'yu', name: '張雅雨', day: Day(2026, 10, 18))), isFalse);
    expect(await actions.coverPicks(roster, '司琴'), isNull);
    b.writeHeld!.complete();
    b.writeHeld = null;
    expect(await first, 1);
    expect(c.read(swapActionsProvider), isEmpty);
    expect(_requests(b), hasLength(1));
    expect(telemetry.named('swap_ask'), hasLength(1));
  });

  test('a failed ask is thrown, nothing is sent, and the duty can be asked again', () async {
    final b = _church();
    final (c, telemetry) = await _open(b);
    final actions = c.read(swapActionsProvider.notifier);
    final roster = _oct4(b);
    final yuOn18 = (uid: 'yu', name: '張雅雨', day: Day(2026, 10, 18));
    b.unavailable['grace'] = {'yu': const UnavailableDays().add(Day(2026, 10, 4), Day(2026, 10, 4))};
    await expectLater(actions.askSwap(roster, '司琴', yuOn18), throwsA(anything));
    expect(_requests(b), isEmpty);
    expect(telemetry.named('swap_ask'), isEmpty);
    expect(c.read(swapActionsProvider), isEmpty);
    b.unavailable['grace'] = {};
    expect(await actions.askSwap(roster, '司琴', yuOn18), isTrue);
    final r = _requests(b).single;
    expect((r.kind, r.to, r.toDay), (SwapKind.swap, 'yu', Day(2026, 10, 18)));
    expect(telemetry.named('swap_ask'), [
      {'kind': 'swap'},
    ]);
  });

  test('找一位同工代 lists them by 同工排序, the rest by name, those on another duty that day last', () async {
    final b = _church();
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
    final (c, _) = await _open(b);
    final picks = await c.read(swapActionsProvider.notifier).coverPicks(_oct4(b), '司琴');
    expect([for (final p in picks!.people) p.name], ['吳美玲', '張雅雨', '陳以婷']);
  });

  test('找一位同工代 asks the one picked alone', () async {
    final b = _church();
    final (c, telemetry) = await _open(b);
    final sent = await c.read(swapActionsProvider.notifier).askOne(_oct4(b), '司琴', (uid: 'yu', name: '張雅雨'));
    expect(sent, isTrue);
    expect(_requests(b).single.asked, ['yu']);
    expect(telemetry.named('swap_ask'), [
      {'kind': 'one'},
    ]);
  });

  test('收回 closes my open request, which then is no longer open on the roster', () async {
    final b = _church();
    final (c, _) = await _open(b);
    final roster = _oct4(b);
    await c.read(swapActionsProvider.notifier).askCover(roster, '司琴');
    await pumpEventQueue();
    final open = openAsksOn(c.read(myOpenSwapRequestsProvider).value!, roster.id);
    expect(open.keys, ['司琴']);
    expect(await c.read(swapActionsProvider.notifier).withdraw(open['司琴']!), isTrue);
    await pumpEventQueue();
    expect(_requests(b).single.status, SwapStatus.withdrawn);
    expect(openAsksOn(c.read(myOpenSwapRequestsProvider).value!, roster.id), isEmpty);
  });

  test('我來 takes the duty and gives back what undoes it', () async {
    final b = _church(as: _yu);
    b.swapRequests['grace'] = {'r1': _askedOfYu()};
    final (c, telemetry) = await _open(b);
    final answered = await c.read(swapActionsProvider.notifier).answer(_askedOfYu(), yes: true);
    expect(peopleOn(b, 4, '司琴'), ['張雅雨']);
    expect(telemetry.named('swap_answer'), [
      {'kind': 'cover', 'result': 'yes'},
    ]);
    await answered!.undo!();
    expect(peopleOn(b, 4, '司琴'), ['李美玉']);
    expect(_requests(b).single.isOpen, isTrue);
  });

  test('while an answer is on its way, the same request is not answered again', () async {
    final b = _church(as: _yu);
    b.swapRequests['grace'] = {'r1': _askedOfYu()};
    final (c, telemetry) = await _open(b);
    final actions = c.read(swapActionsProvider.notifier);
    b.writeHeld = Completer<void>();
    final first = actions.answer(_askedOfYu(), yes: true);
    expect(c.read(swapActionsProvider), {swapAnswerKey(_askedOfYu())});
    expect(await actions.answer(_askedOfYu(), yes: true), isNull);
    expect(await actions.answer(_askedOfYu(), yes: false), isNull);
    b.writeHeld!.complete();
    b.writeHeld = null;
    expect((await first)!.undo, isNotNull);
    expect(c.read(swapActionsProvider), isEmpty);
    expect(telemetry.named('swap_answer'), hasLength(1));
  });

  test('a failed answer is thrown, and the request can be answered again', () async {
    final b = _church(as: _yu);
    final (c, telemetry) = await _open(b);
    final actions = c.read(swapActionsProvider.notifier);
    await expectLater(actions.answer(_askedOfYu(), yes: true), throwsA(anything));
    expect(c.read(swapActionsProvider), isEmpty);
    expect(telemetry.named('swap_answer'), isEmpty);
    b.swapRequests['grace'] = {'r1': _askedOfYu()};
    b.notify();
    expect((await actions.answer(_askedOfYu(), yes: true))!.undo, isNotNull);
  });

  test('不方便 leaves the duty, with nothing to undo', () async {
    final b = _church(as: _yu);
    b.swapRequests['grace'] = {'r1': _askedOfYu()};
    final (c, telemetry) = await _open(b);
    expect((await c.read(swapActionsProvider.notifier).answer(_askedOfYu(), yes: false))!.undo, isNull);
    expect(peopleOn(b, 4, '司琴'), ['李美玉']);
    expect(telemetry.named('swap_answer'), [
      {'kind': 'cover', 'result': 'no'},
    ]);
  });
}
