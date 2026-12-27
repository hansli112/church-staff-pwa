import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/demo_data.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/swap.dart';
import 'package:martha/features/rosters/people_picker.dart';

import '../support/harness.dart';
import '../support/seed.dart';

// 首頁's 還沒有人接手 (#267). The tests start on Thursday 1 October 2026:
// 李美玉 plays on 10/4 and asks for a cover; 張雅雨 is on 司琴's list;
// 林同工 leads 主日崇拜.

const yu = Member(
  uid: 'yu',
  name: '張雅雨',
  zones: [
    Zone(serviceType: 'sunday', duties: ['司琴']),
  ],
);

SwapRequest asking(
  String id, {
  int day = 4,
  String duty = '司琴',
  String from = 'mei',
  String fromName = '李美玉',
  List<String> asked = const ['yu'],
  List<String> passed = const [],
  String? to,
}) => SwapRequest(
  id: id,
  kind: SwapKind.cover,
  serviceId: 'sunday',
  day: Day(2026, 10, day),
  duty: duty,
  from: from,
  fromName: fromName,
  asked: asked,
  passed: passed,
  to: to,
);

MemoryBackend church({Member as = editor, List<SwapRequest>? requests}) {
  final b = seededChurch(as: as, extra: const [yu]);
  b.swapRequests['grace'] = {
    for (final r in requests ?? [asking('r1')]) r.id: r,
  };
  b.notify();
  return b;
}

/// [count] 主日崇拜 days, 10/4 and weekly after, each with one asking.
MemoryBackend many(int count) {
  final names = [('mei', '李美玉'), ('hao', '陳志豪'), ('john', '王約翰'), ('yu', '張雅雨'), ('pastor', '王牧師')];
  final days = [Day(2026, 10, 4), Day(2026, 10, 11), Day(2026, 10, 18), Day(2026, 10, 25), Day(2026, 11, 1)];
  final b = seededChurch(as: editor, extra: const [yu]);
  b.swapRequests['grace'] = {};
  for (var i = 0; i < count; i++) {
    final (uid, name) = names[i];
    final id = Roster.idFor('sunday', days[i]);
    b.rosters['grace']![id] = Roster(
      type: 'sunday',
      day: days[i],
      duties: [
        Duty(role: '司琴', people: [name], uids: {name: uid}),
      ],
    );
    b.swapRequests['grace']!['r$i'] = SwapRequest(
      id: 'r$i',
      kind: SwapKind.cover,
      serviceId: 'sunday',
      day: days[i],
      duty: '司琴',
      from: uid,
      fromName: name,
    );
  }
  b.notify();
  return b;
}

const title = '還沒有人接手';
const row = '「李美玉」在找人代';

void main() {
  testWidgets('a lead sees the row, picks someone there, and 復原 brings it back', (tester) async {
    final b = church();
    await pumpApp(tester, b);
    expect(find.text(title), findsOneWidget);
    expect(find.text('週日 · 主日崇拜 司琴'), findsOneWidget);
    await tester.tap(find.text(row));
    await settle(tester);
    expect(find.byType(PeoplePicker), findsOneWidget);
    await tester.tap(findShown('張雅雨'));
    await settle(tester);
    expect(peopleOn(b, 4, '司琴'), ['張雅雨']);
    expect(find.text('已更新司琴'), findsOneWidget);
    expect(find.text(title), findsNothing);
    await tester.tap(find.text('復原'));
    await settle(tester);
    expect(peopleOn(b, 4, '司琴'), ['李美玉']);
    expect(find.text(row), findsOneWidget);
  });

  testWidgets('the row goes at once, and comes back when the write fails', (tester) async {
    final b = church();
    await pumpApp(tester, b);
    await tester.tap(find.text(row));
    await settle(tester);
    b.writeHeld = Completer();
    await tester.tap(findShown('張雅雨'));
    await settle(tester);
    expect(find.text(row), findsNothing);
    expect(peopleOn(b, 4, '司琴'), ['李美玉'], reason: 'still on its way');
    b.writeHeld!.completeError(const CloudException(CloudErrorCode.unknown));
    await settle(tester);
    expect(find.text(row), findsOneWidget);
  });

  testWidgets("a duty's 負責人 alone sees it and picks, and 復原 brings it back", (tester) async {
    const piano = Member(
      uid: 'piano',
      name: '鍾司琴',
      identities: [DutyLead('sunday', '司琴')],
      zones: [
        Zone(serviceType: 'sunday', duties: ['司琴']),
      ],
    );
    final b = seededChurch(as: piano, extra: const [yu, piano]);
    b.members['grace']!.remove('editor');
    b.swapRequests['grace'] = {'r1': asking('r1')};
    b.notify();
    await pumpApp(tester, b);
    await tester.tap(find.text(row));
    await settle(tester);
    await tester.tap(findShown('張雅雨'));
    await settle(tester);
    expect(peopleOn(b, 4, '司琴'), ['張雅雨']);
    expect(find.text(title), findsNothing);
    await tester.tap(find.text('復原'));
    await settle(tester);
    expect(find.text(row), findsOneWidget);
  });

  testWidgets('the demo church has one to show', (tester) async {
    await pumpApp(tester, demoBackend(clock: testClock));
    expect(find.text(title), findsOneWidget);
    expect(find.textContaining('在找人代'), findsOneWidget);
  });

  testWidgets('not one who leads nothing here, an admin while the service has a lead, nor who asked', (tester) async {
    for (final who in [staffHao, pastor, staffMei]) {
      final b = church(as: who);
      await pumpApp(tester, b);
      expect(find.text(title), findsNothing, reason: who.name);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('with no lead, the admin; a lead asked has it under 等你回覆 until 不方便', (tester) async {
    final b = church(
      as: pastor,
      requests: [asking('r1')],
    );
    b.members['grace']!.remove('editor');
    b.notify();
    await pumpApp(tester, b);
    expect(find.text(row), findsOneWidget);
    await tester.pumpWidget(const SizedBox());

    final asked = church(
      requests: [
        asking('r1', asked: ['yu', 'editor']),
      ],
    );
    await pumpApp(tester, asked);
    expect(find.text('「李美玉」想請你代'), findsOneWidget);
    expect(find.text(title), findsNothing);
    await asked.church('grace').answerSwap('r1', yes: false);
    await settle(tester);
    expect(find.text('等你回覆'), findsNothing);
    expect(find.text(row), findsOneWidget);
  });

  testWidgets('gone once taken, taken back, void or its day has no 聚會; 交換 never', (tester) async {
    final b = church(
      requests: [
        SwapRequest(
          id: 's1',
          kind: SwapKind.swap,
          serviceId: 'sunday',
          day: Day(2026, 10, 4),
          duty: '司琴',
          from: 'mei',
          fromName: '李美玉',
          to: 'yu',
          toName: '張雅雨',
          toDay: Day(2026, 10, 11),
        ),
      ],
    );
    await pumpApp(tester, b);
    expect(find.text(title), findsNothing);
    for (final status in [SwapStatus.taken, SwapStatus.withdrawn, SwapStatus.declined, SwapStatus.voided]) {
      b.swapRequests['grace'] = {'r1': asking('r1')};
      b.notify();
      await settle(tester);
      expect(find.text(row), findsOneWidget);
      b.swapRequests['grace'] = {'r1': asking('r1').copyWith(status: status)};
      b.notify();
      await settle(tester);
      expect(find.text(title), findsNothing, reason: status.name);
    }
    b.swapRequests['grace'] = {'r1': asking('r1')};
    b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 4))] = savedDay(b, 4).copyWith(noService: true);
    b.notify();
    await settle(tester);
    expect(find.text(title), findsNothing, reason: '沒有聚會');
  });

  testWidgets('three, the soonest first, and 查看全部 lists all by month', (tester) async {
    final b = many(3);
    await pumpApp(tester, b);
    expect(find.text('查看全部'), findsNothing);
    await tester.pumpWidget(const SizedBox());

    await pumpApp(tester, many(5));
    final looking = find.textContaining('在找人代');
    expect(looking, findsNWidgets(3));
    expect(
      [for (var i = 0; i < 3; i++) tester.widget<Text>(looking.at(i)).data],
      [
        '「李美玉」在找人代',
        '「陳志豪」在找人代',
        '「王約翰」在找人代',
      ],
    );
    await tester.tap(find.text('查看全部'));
    await settle(tester);
    expect(find.widgetWithText(AppBar, title), findsOneWidget);
    expect(find.text('2026年10月'), findsOneWidget);
    expect(find.textContaining('在找人代'), findsNWidgets(5));
    await tester.scrollUntilVisible(find.text('「王牧師」在找人代'), 200, scrollable: find.byType(Scrollable).last);
    expect(find.text('2026年11月'), findsOneWidget);
    // Picked from there, it goes from the list.
    await tester.tap(find.text('「王牧師」在找人代'));
    await settle(tester);
    expect(find.byType(PeoplePicker), findsOneWidget);
  });

  testWidgets('the picker does not open before who cannot serve is read', (tester) async {
    final b = church();
    b.unavailableReadHeld = Completer();
    await pumpApp(tester, b);
    await tester.tap(find.text(row));
    await settle(tester);
    expect(find.byType(PeoplePicker), findsNothing);
    b.unavailableReadHeld!.complete();
    await settle(tester);
    await tester.tap(find.text(row));
    await settle(tester);
    expect(find.byType(PeoplePicker), findsOneWidget);
  });

  testWidgets('who cannot serve not read for an error: 再試一次, then picking', (tester) async {
    final b = church();
    b.unavailableReadHeld = Completer();
    await pumpApp(tester, b);
    b.unavailableReadHeld!.completeError(const CloudException(CloudErrorCode.unknown));
    await settle(tester);
    await tester.tap(find.text(row));
    await settle(tester);
    expect(find.byType(PeoplePicker), findsNothing);
    b.unavailableReadHeld = null;
    await tester.tap(find.text('再試一次'));
    await settle(tester);
    expect(find.text('再試一次'), findsNothing);
    await tester.tap(find.text(row));
    await settle(tester);
    expect(find.byType(PeoplePicker), findsOneWidget);
  });

  // As functions/src/swaps.ts reopenUndone: within 復原's time only.
  for (final (minutes, status) in [(10, SwapStatus.open), (11, SwapStatus.voided)]) {
    test('who asked put back $minutes minutes after the change that voided it', () async {
      var now = testClock();
      final b = seededChurch(as: staffMei, extra: const [yu], clock: () => now);
      b.swapRequests['grace'] = {'r1': asking('r1')};
      final id = Roster.idFor('sunday', Day(2026, 10, 4));
      final was = b.rosters['grace']![id]!;
      await b.write(() => b.rosters['grace']![id] = was.copyWith(duties: const []));
      now = now.add(Duration(minutes: minutes));
      await b.write(() => b.rosters['grace']![id] = was);
      final mine = await b.church('grace').swaps.request('r1').first;
      expect(mine!.status, status);
    });
  }

  testWidgets('rules not deployed yet (the read refused): 首頁 as before', (tester) async {
    final b = church()..openCoversRefused = true;
    await pumpApp(tester, b);
    expect(find.text(title), findsNothing);
    expect(find.text('我接下來的服事'), findsOneWidget);
    expect(find.text('再試一次'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final (width, scale) in [(390.0, 1.0), (390.0, 2.0), (320.0, 3.0)]) {
    testWidgets('three-character names whole on a $width phone at $scale times', (tester) async {
      await pumpApp(tester, church(), textScale: scale);
      // After pumpApp, which sets its own size.
      tester.view.physicalSize = Size(width * 3, 844 * 3);
      await settle(tester);
      expect(tester.takeException(), isNull);
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: findShown(row), matching: find.byType(RichText)).first,
      );
      expect(paragraph.didExceedMaxLines, isFalse);
      expect(tester.takeException(), isNull);
    });
  }
}
