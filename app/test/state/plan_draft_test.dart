import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/roster_news.dart';
import 'package:martha/domain/staff_order.dart';
import 'package:martha/state/church_writes.dart';
import 'package:martha/state/plan_draft.dart';
import 'package:martha/state/providers.dart';
import 'package:martha/state/roster_actions.dart';

import '../support/harness.dart';
import '../support/seed.dart';

class _Pick extends Notifier<String?> {
  @override
  String? build() => 'a';

  void pick(String? id) => state = id;
}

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
    expect(finish.people.length, 1);
    expect(peopleOn(b, 11, '司琴'), ['李美玉']);
    expect(c.read(planDraftProvider).days, isEmpty);
    expect(c.read(planDraftProvider).saving, isFalse);
    expect(b.planned['grace']!.keys, ['${savedDay(b, 11).id}/mei'], reason: 'nobody told until tell');

    final told = await finish.tell();
    expect(told.people, 1);
    expect(b.planned['grace'], isEmpty);
  });

  test('復原 takes back one step at a time, down to when the page opened', () async {
    final b = seededChurch();
    final c = await opened(b);
    expect(c.read(planDraftProvider).canUndo, isFalse);
    draft(c).add(onPiano(b, 11, '李美玉', 'mei'));
    draft(c).add(onPiano(b, 4, '王小明', 'ming'));
    draft(c).add(onPiano(b, 11, '陳志豪', 'hao'));
    expect(c.read(planDraftProvider).days, hasLength(2));
    expect(c.read(planDraftProvider).canUndo, isTrue);

    final back = await draft(c).undoStep();
    expect(back!.after.keys, [savedDay(b, 11).id], reason: 'what was taken back, for the page to show');
    expect(c.read(planDraftProvider).days[savedDay(b, 11).id]!.after!.duties[1].people, ['李美玉']);
    await draft(c).undoStep();
    expect(c.read(planDraftProvider).days.keys, [savedDay(b, 11).id]);
    await draft(c).undoStep();
    expect(c.read(planDraftProvider).days, isEmpty, reason: 'all the way');
    expect(c.read(planDraftProvider).canUndo, isFalse);
    expect(await draft(c).undoStep(), isNull, reason: 'nothing left to take back');
  });

  test('saved, the steps are gone; dropped or the page gone, too', () async {
    final b = seededChurch();
    final c = await opened(b);
    draft(c).add(onPiano(b, 11, '李美玉', 'mei'));
    draft(c).add(onPiano(b, 4, '王小明', 'ming'));
    await draft(c).save();
    expect(c.read(planDraftProvider).canUndo, isFalse);
    expect(await draft(c).undoStep(), isNull);
    expect(peopleOn(b, 11, '司琴'), ['李美玉'], reason: 'what was saved stays');

    draft(c).add(onPiano(b, 4, '陳志豪', 'hao'));
    expect(c.read(planDraftProvider).canUndo, isTrue);
    draft(c).discard();
    expect(c.read(planDraftProvider).canUndo, isFalse);

    draft(c).add(onPiano(b, 4, '陳志豪', 'hao'));
    draft(c).release();
    expect(c.read(planDraftProvider).canUndo, isFalse);
  });

  test('a day changed back to as saved leaves the draft, and a step back brings it again', () async {
    final b = seededChurch();
    final c = await opened(b);
    final there = onPiano(b, 11, '李美玉', 'mei');
    draft(c).add(there);
    draft(c).add(there.reversed);
    expect(c.read(planDraftProvider).days, isEmpty, reason: 'same as saved: no change');
    expect(c.read(planDraftProvider).canUndo, isTrue);

    await draft(c).undoStep();
    expect(c.read(planDraftProvider).days[savedDay(b, 11).id]!.after!.duties[1].people, ['李美玉']);
    await draft(c).undoStep();
    expect(c.read(planDraftProvider).days, isEmpty);
  });

  test('a toast’s 復原 takes back its step only while it is the last, and only once', () async {
    final b = seededChurch();
    final c = await opened(b);
    final first = draft(c).add(onPiano(b, 11, '李美玉', 'mei'))!;
    final second = draft(c).add(onPiano(b, 4, '王小明', 'ming'))!;
    await expectLater(draft(c).undoById(first), throwsA(isA<CloudException>()), reason: 'a newer one is on top');
    await draft(c).undoStep();
    await draft(c).undoById(second);
    expect(c.read(planDraftProvider).days, hasLength(1), reason: 'the button had taken it back: not twice');
    await draft(c).undoById(first);
    expect(c.read(planDraftProvider).days, isEmpty);
  });

  test('a toast’s 復原 while 完成 saves is refused: the change is saved all the same', () async {
    final b = seededChurch();
    final c = await opened(b);
    final step = draft(c).add(onPiano(b, 11, '李美玉', 'mei'))!;
    final saving = draft(c).save();
    await expectLater(
      draft(c).undoById(step),
      throwsA(isA<CloudException>().having((e) => e.code, 'code', CloudErrorCode.conflict)),
    );
    await saving;
    expect(peopleOn(b, 11, '司琴'), ['李美玉']);
  });

  test('people picked with a new order that did not save, then did: 復原 takes back both', () async {
    final b = seededChurch();
    final c = await opened(b);
    c.listen(rosterEditingProvider('sunday'), (_, _) {});
    await pumpEventQueue();
    final day = savedDay(b, 11);
    final order = b.staffOrders['grace']?['sunday'] ?? StaffOrder();
    ChurchWrite write() => c
        .read(rosterActionsProvider)
        .setPeople(day, '招待', const ['李美玉'], ranking: const ['李美玉', '陳志豪'], via: RosterVia.plan);

    b.failNextWrite = const CloudException(CloudErrorCode.unavailable);
    await expectLater(write().done, throwsA(isA<CloudException>()));
    await pumpEventQueue();
    final again = write();
    await again.done;
    await pumpEventQueue();
    expect(b.staffOrders['grace']!['sunday']!.rankingOf('招待'), ['李美玉', '陳志豪']);
    expect(c.read(planDraftProvider).days, isNotEmpty);

    await again.undo();
    await pumpEventQueue();
    expect(b.staffOrders['grace']!['sunday'] ?? StaffOrder(), order);
    expect(c.read(planDraftProvider).days, isEmpty, reason: 'the people too, not only the order');
    expect(c.read(planDraftProvider).canUndo, isFalse);
  });

  test('people picked with a new order whose answer was lost, then tried again: 復原 takes back both', () async {
    final b = seededChurch();
    final c = await opened(b);
    c.listen(rosterEditingProvider('sunday'), (_, _) {});
    await pumpEventQueue();
    final day = savedDay(b, 11);
    final order = b.staffOrders['grace']?['sunday'] ?? StaffOrder();
    ChurchWrite write() => c
        .read(rosterActionsProvider)
        .setPeople(day, '招待', const ['李美玉'], ranking: const ['李美玉', '陳志豪'], via: RosterVia.plan);

    b.failNextWrite = const CloudException(CloudErrorCode.unavailable);
    await expectLater(write().done, throwsA(isA<CloudException>()));
    (b.staffOrders['grace'] ??= {})['sunday'] = order.withRanking('招待', const ['李美玉', '陳志豪']);
    b.notify();
    await pumpEventQueue();
    final again = write();
    await again.done;
    await pumpEventQueue();

    await again.undo();
    await pumpEventQueue();
    expect(b.staffOrders['grace']!['sunday'] ?? StaffOrder(), order);
    expect(c.read(planDraftProvider).days, isEmpty);
    expect(c.read(planDraftProvider).canUndo, isFalse);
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
    expect(finish.people.length, 1, reason: 'counted from what the app has');
  });

  test('wouldTell names whom 通知 would tell, saving nothing; once ⋯ has told them, nobody', () async {
    final b = seededChurch();
    final c = await opened(b);
    expect(draft(c).wouldTell(const {'sunday'}), isEmpty);
    draft(c).add(onPiano(b, 11, '李美玉', 'mei'));
    expect(draft(c).wouldTell(const {'sunday'}), [(id: 'mei', name: '李美玉')]);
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
    expect(finish.people.length, 0);
    expect(peopleOn(b, 11, '司琴'), ['林小恩']);

    b.failNextWrite = const CloudException(CloudErrorCode.unavailable);
    expect(await finish.tell(), (people: 0, later: false), reason: 'quiet, a failure too');
  });

  test('nothing changed here: nothing to save or tell', () async {
    final b = seededChurch();
    final c = await opened(b);
    final finish = await draft(c).finish(const {'sunday'});
    expect(finish.people.length, 0);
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
    expect(finish.people.length, 1);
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
    expect(finish.people.length, 0);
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
    expect(finish.people.length, 0, reason: 'the old page’s day is no news of this one');
  });

  test('the page going while it saves: what waits stays until the save ends, then goes with it (#189b)', () async {
    final b = seededChurch();
    final c = await opened(b);
    draft(c).add(onPiano(b, 11, '李美玉', 'mei'));
    final saving = draft(c).save();
    draft(c).release();
    expect(c.read(planDraftProvider).days, hasLength(1), reason: 'not dropped under the save');
    expect(c.read(planDraftProvider).saving, isTrue);
    await saving;
    expect(peopleOn(b, 11, '司琴'), ['李美玉']);
    expect(c.read(planDraftProvider).days, isEmpty);
    expect(c.read(planDraftProvider).saving, isFalse);
    expect(draft(c).holding, isFalse);
  });

  test(
    'a save failing after the page went keeps what waited, to be saved from the page opened again (#189b)',
    () async {
      final b = seededChurch();
      final c = await opened(b);
      draft(c).add(onPiano(b, 11, '李美玉', 'mei'));
      b.failNextWrite = const CloudException(CloudErrorCode.unavailable);
      final saving = draft(c).save();
      final failed = expectLater(saving, throwsA(isA<CloudException>()));
      draft(c).release();
      await failed;
      expect(c.read(planDraftProvider).days, hasLength(1), reason: 'not lost');
      expect(c.read(planDraftProvider).saving, isFalse);
      expect(draft(c).holding, isFalse);
      expect(peopleOn(b, 11, '司琴'), isEmpty);
      expect(c.read(planDraftProvider).shown, isEmpty, reason: 'kept, but not laid over the pages');

      draft(c).hold();
      await Future<void>.delayed(Duration.zero);
      expect(c.read(planDraftProvider).days, hasLength(1), reason: 'opened again: still there');
      expect(c.read(planDraftProvider).shown, hasLength(1), reason: 'and shown on the page again');
      await draft(c).save();
      expect(peopleOn(b, 11, '司琴'), ['李美玉']);
      expect(c.read(planDraftProvider).days, isEmpty);
    },
  );

  test('a save refused before the page went keeps what waited through the release (#189b)', () async {
    final b = seededChurch();
    final c = await opened(b);
    draft(c).add(onPiano(b, 11, '李美玉', 'mei'));
    b.failNextWrite = const CloudException(CloudErrorCode.unavailable);
    await expectLater(draft(c).save(), throwsA(isA<CloudException>()));
    draft(c).release();
    expect(c.read(planDraftProvider).days, hasLength(1), reason: 'not lost');
    expect(c.read(planDraftProvider).shown, isEmpty, reason: 'kept, but not laid over the pages');
    draft(c).hold();
    await draft(c).save();
    expect(peopleOn(b, 11, '司琴'), ['李美玉']);
  });

  test(
    'opened again while the page before saves: its day is saved, the new change stays on top of it (#189b)',
    () async {
      final b = seededChurch();
      final c = await opened(b);
      draft(c).add(onPiano(b, 11, '李美玉', 'mei'));
      final saving = draft(c).save();
      draft(c).release();
      draft(c).hold();
      expect(c.read(planDraftProvider).days, hasLength(1), reason: 'not wiped by opening');
      await saving;
      expect(c.read(planDraftProvider).days, isEmpty, reason: 'saved: no change left');
      expect(c.read(planDraftProvider).saving, isFalse);
      expect(draft(c).holding, isTrue, reason: 'the page is open');
      draft(c).add(onPiano(b, 11, '陳志豪', 'hao'));
      await draft(c).save();
      expect(peopleOn(b, 11, '司琴'), ['陳志豪'], reason: 'no conflict with what was saved before');
    },
  );

  test('a refused draft kept for the page opened next is not carried into another church (#189b)', () async {
    final b = seededChurch();
    final church = NotifierProvider<_Pick, String?>(_Pick.new);
    final c = ProviderContainer(
      overrides: [
        ...await testOverrides(b),
        currentChurchIdProvider.overrideWith((ref) => ref.watch(church)),
      ],
    );
    addTearDown(c.dispose);
    c.listen(appStageProvider, (_, _) {});
    c.listen(savedRostersProvider, (_, _) {});
    await pumpEventQueue();
    draft(c).hold();
    draft(c).add(onPiano(b, 11, '李美玉', 'mei'));
    b.failNextWrite = const CloudException(CloudErrorCode.unavailable);
    await expectLater(draft(c).save(), throwsA(isA<CloudException>()));
    draft(c).release();
    expect(c.read(planDraftProvider).days, hasLength(1), reason: 'kept for this church');

    c.read(church.notifier).pick('b');
    await pumpEventQueue();
    draft(c).hold();
    await pumpEventQueue();
    expect(c.read(planDraftProvider).days, isEmpty, reason: 'the other church has none of it');
    expect(c.read(planDraftProvider).shown, isEmpty);
  });

  test('opened again while the page before saves, then gone: a save refused still parks what waits (#189b)', () async {
    final b = seededChurch();
    final c = await opened(b);
    draft(c).add(onPiano(b, 11, '李美玉', 'mei'));
    b.failNextWrite = const CloudException(CloudErrorCode.unavailable);
    final saving = draft(c).save();
    final failed = expectLater(saving, throwsA(isA<CloudException>()));
    draft(c).release();
    draft(c).hold();
    draft(c).release();
    await failed;
    expect(draft(c).holding, isFalse, reason: 'nobody holds it');
    expect(c.read(planDraftProvider).days, hasLength(1), reason: 'kept');
    expect(c.read(planDraftProvider).shown, isEmpty, reason: 'parked, not laid over the pages');
  });

  test('opened again while the page before saves, then gone: the save ends the release (#189b)', () async {
    final b = seededChurch();
    final c = await opened(b);
    draft(c).add(onPiano(b, 11, '李美玉', 'mei'));
    final saving = draft(c).save();
    draft(c).release();
    draft(c).hold();
    draft(c).release();
    await saving;
    expect(draft(c).holding, isFalse, reason: 'not stuck holding');
    expect(c.read(planDraftProvider).days, isEmpty);
    expect(c.read(planDraftProvider).saving, isFalse);
  });

  test('通知同工填 asks those on the lists but me, each by how far they sent theirs', () async {
    final b = seededChurch();
    b.unavailableSent['grace'] = {'mei': SentMonths.through(Day(2026, 11, 1))};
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
