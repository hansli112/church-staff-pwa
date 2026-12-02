import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/roster_news.dart';
import 'package:martha/state/plan_draft.dart';
import 'package:martha/state/providers.dart';

import '../support/harness.dart';
import '../support/seed.dart';

/// A container on [b] with 安排服事 open on 主日崇拜, what 完成 counts
/// from read.
Future<ProviderContainer> opened(MemoryBackend b) async {
  final c = ProviderContainer(overrides: await testOverrides(b));
  addTearDown(c.dispose);
  c.listen(appStageProvider, (_, _) {});
  c.listen(savedRostersProvider, (_, _) {});
  c.listen(membersProvider, (_, _) {});
  c.listen(pendingMembersProvider, (_, _) {});
  c.listen(plannedWaitingProvider('sunday'), (_, _) {});
  c.listen(fillAskProvider('sunday'), (_, _) {});
  await pumpEventQueue();
  draft(c).hold();
  return c;
}

PlanDraft draft(ProviderContainer c) => c.read(planDraftProvider.notifier);

/// October [day] with [name] ([uid]) on 司琴, as a change made in 安排服事.
RosterChange onPiano(MemoryBackend b, int day, String name, String uid) {
  final saved = savedDay(b, day);
  final after = saved.copyWith(
    duties: [
      for (final d in saved.duties)
        if (d.role == '司琴') Duty(role: '司琴', people: [name], uids: {name: uid}) else d,
    ],
  );
  return RosterChange(before: {saved.id: saved}, after: {saved.id: after}, via: RosterVia.plan);
}

void main() {
  test('what is changed waits, unsaved, until 完成 saves it and says how many 通知 would tell', () async {
    final b = seededChurch();
    final c = await opened(b);
    draft(c).add(onPiano(b, 11, '李美玉', 'mei'));
    expect(c.read(planDraftProvider).days, hasLength(1));
    expect(peopleOn(b, 11, '司琴'), isEmpty, reason: 'not saved yet');
    await pumpEventQueue();
    expect(
      c.read(savedRostersProvider).value!.firstWhere((r) => r.day == Day(2026, 10, 11)).duties[1].people,
      ['李美玉'],
      reason: 'shown as changed',
    );

    final finish = await draft(c).finish(const {'sunday'});
    expect(finish.people, 1);
    expect(peopleOn(b, 11, '司琴'), ['李美玉']);
    expect(c.read(planDraftProvider).days, isEmpty);
    expect(c.read(planDraftProvider).saving, isFalse);
    expect(b.planned['grace']!.keys, ['${savedDay(b, 11).id}/mei'], reason: 'nobody told until tell');

    final told = await finish.tell();
    expect(told.people, 1);
    expect(b.planned['grace'], isEmpty);
  });

  test('a day saved here before (for a date) still counts once the backend has not read it', () async {
    final b = seededChurch();
    final c = await opened(b);
    draft(c).add(onPiano(b, 11, '李美玉', 'mei'));
    await draft(c).save();
    expect(peopleOn(b, 11, '司琴'), ['李美玉']);
    // The backend has not read the day just saved: nothing waits there.
    b.planned['grace'] = {};
    b.notify();
    await pumpEventQueue();

    final finish = await draft(c).finish(const {'sunday'});
    expect(finish.people, 1, reason: 'counted from what the app has');
  });

  test('wouldTell names whom 通知 would tell, saving nothing; once ⋯ has told them, nobody', () async {
    final b = seededChurch();
    final c = await opened(b);
    expect(draft(c).wouldTell(const {'sunday'}), isEmpty);
    draft(c).add(onPiano(b, 11, '李美玉', 'mei'));
    expect(draft(c).wouldTell(const {'sunday'}), ['李美玉']);
    expect(peopleOn(b, 11, '司琴'), isEmpty, reason: 'nothing saved');

    final finish = await draft(c).finish(const {'sunday'}, told: true);
    await finish.tell();
    await pumpEventQueue();
    expect(draft(c).wouldTell(const {'sunday'}), isEmpty, reason: 'told: not counted again from what was saved here');
  });

  test('saving shows while 完成 saves, and not once it has', () async {
    final b = seededChurch();
    final c = await opened(b);
    draft(c).add(onPiano(b, 11, '李美玉', 'mei'));
    final finishing = draft(c).finish(const {'sunday'});
    expect(c.read(planDraftProvider).saving, isTrue);
    await finishing;
    expect(c.read(planDraftProvider).saving, isFalse);
  });

  test('none of the 同工 to tell: 完成 tells only who oversees the days, and never fails', () async {
    final b = seededChurch();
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
    b.notify();
    final c = await opened(b);
    draft(c).add(onPiano(b, 11, '林小恩', 'kid'));
    final finish = await draft(c).finish(const {'sunday'});
    expect(finish.people, 0);
    expect(peopleOn(b, 11, '司琴'), ['林小恩']);

    b.failNextWrite = const CloudException(CloudErrorCode.unavailable);
    expect(await finish.tell(), (people: 0, later: false), reason: 'quiet, a failure too');
  });

  test('nothing changed here: nothing to save or tell', () async {
    final b = seededChurch();
    final c = await opened(b);
    final finish = await draft(c).finish(const {'sunday'});
    expect(finish.people, 0);
    expect(await finish.tell(), (people: 0, later: false));
  });

  test('not saved: it still waits, and 完成 can be tried again', () async {
    final b = seededChurch();
    final c = await opened(b);
    draft(c).add(onPiano(b, 11, '李美玉', 'mei'));
    b.failNextWrite = const CloudException(CloudErrorCode.unavailable);
    await expectLater(draft(c).finish(const {'sunday'}), throwsA(isA<CloudException>()));
    expect(c.read(planDraftProvider).days, hasLength(1));
    expect(c.read(planDraftProvider).saving, isFalse);
    expect(peopleOn(b, 11, '司琴'), isEmpty);

    final finish = await draft(c).finish(const {'sunday'});
    expect(finish.people, 1);
    expect(peopleOn(b, 11, '司琴'), ['李美玉']);
  });

  test('the page gone, what waited and what was saved there are dropped', () async {
    final b = seededChurch();
    final c = await opened(b);
    draft(c).add(onPiano(b, 11, '李美玉', 'mei'));
    await draft(c).save();
    draft(c).add(onPiano(b, 11, '陳志豪', 'hao'));
    draft(c).release();
    expect(c.read(planDraftProvider).days, isEmpty);
    expect(draft(c).holding, isFalse);

    // Opened again: the day saved last time is no news of this one.
    b.planned['grace'] = {};
    b.notify();
    await pumpEventQueue();
    draft(c).hold();
    final finish = await draft(c).finish(const {'sunday'});
    expect(finish.people, 0);
  });

  test('a save ending after the page went and opened again leaves the new one alone', () async {
    final b = seededChurch();
    final c = await opened(b);
    draft(c).add(onPiano(b, 11, '李美玉', 'mei'));
    final saving = draft(c).save();
    draft(c).release();
    draft(c).hold();
    draft(c).add(onPiano(b, 11, '陳志豪', 'hao'));
    await saving;
    expect(c.read(planDraftProvider).days, hasLength(1), reason: 'the new page’s change still waits');
    b.planned['grace'] = {};
    b.notify();
    await pumpEventQueue();
    draft(c).discard();
    final finish = await draft(c).finish(const {'sunday'});
    expect(finish.people, 0, reason: 'the old page’s day is no news of this one');
  });

  test('通知同工填 asks those on the lists but me, each by how far they sent theirs', () async {
    final b = seededChurch();
    b.unavailableSentThrough['grace'] = {'mei': Day(2026, 11, 1)};
    b.notify();
    final c = await opened(b);
    await pumpEventQueue();
    final ask = c.read(fillAskProvider('sunday'));
    expect(ask.asked.map((m) => m.uid), unorderedEquals(['editor', 'mei', 'hao']));
    final fill = ask.between(Day(2026, 10, 1), Day(2026, 11, 1));
    expect(fill.filled.map((m) => m.uid), ['mei']);
    expect(fill.waiting.map((m) => m.uid), unorderedEquals(['editor', 'hao']));
  });
}
