import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/backend.dart' show CloudErrorCode, CloudException, CloudReason;
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/roster_import.dart';
import 'package:martha/state/providers.dart';
import 'package:martha/state/roster_actions.dart';

import '../support/harness.dart';
import '../support/seed.dart';

void main() {
  Future<(ProviderContainer, RosterActions)> open(MemoryBackend backend, {bool load = true}) async {
    final container = ProviderContainer(overrides: await testOverrides(backend));
    addTearDown(container.dispose);
    container.listen(appStageProvider, (_, _) {});
    if (load) container.listen(rosterEditingProvider('sunday'), (_, _) {});
    await pumpEventQueue();
    return (container, container.read(rosterActionsProvider));
  }

  test('says when everything editing reads is loaded, and only then writes', () async {
    final b = seededChurch();
    final (container, actions) = await open(b, load: false);
    final day = savedDay(b, 11);
    expect(() => actions.setPeople(day, '司琴', ['李美玉']), throwsStateError, reason: 'not guessing at members');

    container.listen(rosterEditingProvider('sunday'), (_, _) {});
    await pumpEventQueue();
    expect(container.read(rosterEditingProvider('sunday')), isTrue);
    await actions.setPeople(day, '司琴', ['李美玉']).done;
    expect(savedDay(b, 11).duties.firstWhere((d) => d.role == '司琴').uids, {'李美玉': 'mei'});
  });

  test('an import is applied in full and undone in full, staff order included', () async {
    final b = seededChurch();
    final (_, actions) = await open(b);
    final before11 = savedDay(b, 11);
    final orderBefore = b.staffOrders['grace']!['sunday'];
    final rows = [
      {
        'date': '2026-10-11',
        'duties': [
          {
            'role': '招待',
            'people': ['王牧師'],
          },
        ],
      },
      {
        'date': '2026-10-18',
        'duties': [
          {
            'role': '司琴',
            'people': ['李美玉'],
          },
        ],
      },
    ];
    final plan = actions.previewImport('sunday', ImportRows.parse(rows));
    expect(plan.rosters.map((r) => r.day), [Day(2026, 10, 11), Day(2026, 10, 18)]);

    final write = actions.applyImport('sunday', ImportRows.parse(rows));
    await write.done;
    await pumpEventQueue();
    expect(savedDay(b, 11).duties.firstWhere((d) => d.role == '招待').people, ['王牧師']);
    expect(b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 18))], isNotNull);

    await write.undo();
    expect(savedDay(b, 11), before11);
    expect(b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 18))], isNull);
    expect(b.staffOrders['grace']!['sunday'], orderBefore);
  });
  group("a 事工's 負責人 adds a duty to a day", () {
    final lead = staffHao.withIdentities(const [MinistryLead('worship')]);
    const worship = Ministry(id: 'worship', name: '敬拜團');

    test('and leads it from then on, the day alone getting it', () async {
      final b = seededChurch(extra: [lead], as: lead);
      b.ministries['grace'] = const MinistrySettings(ministries: [worship], ids: ['worship']);
      final (container, actions) = await open(b);
      final day = savedDay(b, 11);
      await actions.addDuty(day, '攝影').done;
      await pumpEventQueue();
      expect(savedDay(b, 11).duties.map((d) => d.role), [...day.duties.map((d) => d.role), '攝影']);
      expect(b.members['grace']!['hao']!.ledDuties('sunday'), {'攝影'});
      expect(b.services['grace']!.byId('sunday')!.duties, sundayService.duties);
      expect(container.read(arrangesProvider('sunday')).has('攝影'), isTrue);
      expect(container.read(arrangesProvider('sunday')).has('司會'), isFalse);
    });

    test('not a duty the service has, nor by someone who leads no 事工', () async {
      final b = seededChurch(extra: [lead], as: lead);
      b.ministries['grace'] = const MinistrySettings(ministries: [worship], ids: ['worship']);
      final (_, actions) = await open(b);
      final day = savedDay(b, 11);
      await expectLater(actions.addDuty(day, '招待').done, throwsA(isA<CloudException>()));
      expect(savedDay(b, 11), day);

      final b2 = seededChurch(as: staffMei);
      final (_, actions2) = await open(b2);
      await expectLater(actions2.addDuty(savedDay(b2, 11), '攝影').done, throwsA(isA<CloudException>()));
    });
    test('not with a new line or control character in the name', () async {
      final b = seededChurch(extra: [lead], as: lead);
      b.ministries['grace'] = const MinistrySettings(ministries: [worship], ids: ['worship']);
      final (_, actions) = await open(b);
      final day = savedDay(b, 11);
      for (final name in ['x\nyouth/y', '攝\n影', '攝\t影', '攝\u0085影']) {
        await expectLater(actions.addDuty(day, name).done, throwsA(isA<CloudException>()), reason: name);
      }
      expect(savedDay(b, 11), day);
    });

    test('not one someone else leads in the service, on any day', () async {
      final other = staffMei.withIdentities(const [DutyLead('sunday', '攝影')]);
      final b = seededChurch(extra: [lead, other], as: lead);
      b.ministries['grace'] = const MinistrySettings(ministries: [worship], ids: ['worship']);
      final (_, actions) = await open(b);
      final day = savedDay(b, 11);
      await expectLater(
        actions.addDuty(day, '攝影').done,
        throwsA(isA<CloudException>().having((e) => e.reason, 'reason', CloudReason.dutyHasLead)),
      );
      expect(savedDay(b, 11), day);
      expect(b.members['grace']!['hao']!.ledDuties('sunday'), isEmpty);
    });

    test('not past the 20 身分 firestore.rules keeps, and says so', () async {
      final full = staffHao.withIdentities([
        const MinistryLead('worship'),
        for (var i = 0; i < 19; i++) DutyLead('youth', '項目$i'),
      ]);
      final b = seededChurch(extra: [full], as: full);
      b.ministries['grace'] = const MinistrySettings(ministries: [worship], ids: ['worship']);
      final (_, actions) = await open(b);
      final day = savedDay(b, 11);
      await expectLater(
        actions.addDuty(day, '攝影').done,
        throwsA(isA<CloudException>().having((e) => e.code, 'code', CloudErrorCode.quotaExceeded)),
      );
      expect(savedDay(b, 11), day);
    });

    test("takes their own duty off with the day's order as it was, as the backend leaves it", () async {
      final b = seededChurch(extra: [lead], as: lead);
      b.ministries['grace'] = const MinistrySettings(ministries: [worship], ids: ['worship']);
      final (_, actions) = await open(b);
      final day = savedDay(b, 11);
      await actions.addDuty(day, '攝影').done;
      await pumpEventQueue();
      final order = [...day.duties.map((d) => d.role), '攝影'].reversed.toList();
      b.rosters['grace']![day.id] = savedDay(b, 11).copyWith(dutyOrder: order);
      await actions.removeDuty(savedDay(b, 11), '攝影').done;
      await pumpEventQueue();
      expect(savedDay(b, 11).duties.map((d) => d.role), day.duties.map((d) => d.role));
      expect(savedDay(b, 11).dutyOrder, order, reason: 'only the duties are written');
    });
  });
}
