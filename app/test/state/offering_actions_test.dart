import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/offering.dart';
import 'package:martha/state/offering_actions.dart';
import 'package:martha/state/providers.dart';

import '../support/harness.dart';
import '../support/seed.dart';

// 奉獻統計's 提醒 (2026-12-25), as 人數統計's. It is Sunday 10/4 evening.

DateTime _evening() => ChurchTimeZone.taipei.instantOf(DateTime.utc(2026, 10, 4, 21, 30));

Future<(MemoryBackend, OfferingActions)> _open(Map<String, List<String>> fillers) async {
  final b = seededChurch(clock: _evening);
  b.churches['grace'] = b.churches['grace']!.copyWith(offeringSince: () => Day(2026, 9, 1));
  b.offeringSettings['grace'] = const OfferingSettings(categories: [], currency: OfferingCurrency.twd);
  for (final day in [Day(2026, 9, 23), Day(2026, 9, 27)]) {
    b.rosters['grace']![Roster.idFor('sunday', day)] = Roster(type: 'sunday', day: day, duties: const []);
  }
  b.offeringFillers['grace'] = fillers;
  final container = ProviderContainer(overrides: await testOverrides(b));
  addTearDown(container.dispose);
  container.listen(appStageProvider, (_, _) {});
  await pumpEventQueue();
  return (b, container.read(offeringActionsProvider));
}

OfferingWeek _week(Service service, List<Day> days, {bool oversees = true, Day? today}) => OfferingWeek(
  weekOf(days.first),
  [for (final d in days) (service: service, day: d, filled: null, oversees: oversees)],
  today: today ?? Day(2026, 10, 4),
);

void main() {
  const sunday = Service(id: 'sunday', name: '主日崇拜', weekdays: [7]);

  test('asks who fills in each service 未填 for its latest day, not for today', () async {
    final (b, actions) = await _open({
      'service:sunday': ['mei', 'hao'],
    });
    final outcome = await actions.remind(_week(sunday, [Day(2026, 9, 23), Day(2026, 9, 27), Day(2026, 10, 4)]));
    expect((outcome.sent, outcome.nobody.length, outcome.failed.length), (true, 0, 0));
    final asked = b.offeringReminders['grace']!['service:sunday']!;
    expect(asked.day, Day(2026, 9, 27));
    expect(asked.told, unorderedEquals(['mei', 'hao']));
  });

  test('nobody named to ask: said by name, with where to set it', () async {
    final (_, actions) = await _open({});
    final outcome = await actions.remind(_week(sunday, [Day(2026, 9, 27)]));
    expect(outcome.sent, isFalse);
    expect(outcome.setup, (group: const ServiceGroup('sunday'), name: '主日崇拜'));
  });

  test('a second time the same day is refused, and one I do not oversee is not asked for', () async {
    final (_, actions) = await _open({
      'service:sunday': ['mei'],
    });
    await actions.remind(_week(sunday, [Day(2026, 9, 27)]));
    final again = await actions.remind(_week(sunday, [Day(2026, 9, 27)]));
    expect(again.failed.single, isA<CloudException>().having((e) => e.reason, 'reason', CloudReason.remindedToday));
    final notMine = await actions.remind(_week(sunday, [Day(2026, 9, 27)], oversees: false));
    expect((notMine.sent, notMine.nobody.length, notMine.failed.length), (false, 0, 0));
  });
}
