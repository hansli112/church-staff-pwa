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

// 奉獻統計's 提醒 (2026-12-25), as 人數統計's. 主日崇拜 met on Sunday 9/27,
// not filled in: on Saturday 10/3 its sixth day back, the last who fills in
// may; on Sunday 10/4 the seventh.

final _met = Day(2026, 9, 27);
final _saturday = Day(2026, 10, 3);
final _sunday = Day(2026, 10, 4);

const _service = Service(id: 'sunday', name: '主日崇拜', weekdays: [7]);
const _key = 'service:sunday';

Future<(MemoryBackend, OfferingActions)> _open(
  List<String> fillers, {
  required Day today,
  List<String> finance = const [],
}) async {
  final b = seededChurch(
    clock: () => ChurchTimeZone.taipei.instantOf(DateTime.utc(today.year, today.month, today.day, 21, 30)),
  );
  b.churches['grace'] = b.churches['grace']!.copyWith(offeringSince: () => Day(2026, 9, 1));
  b.offeringSettings['grace'] = OfferingSettings(
    categories: const [],
    currency: OfferingCurrency.twd,
    access: OfferingAccess(finance: finance),
  );
  for (final day in [Day(2026, 9, 23), _met]) {
    b.rosters['grace']![Roster.idFor('sunday', day)] = Roster(type: 'sunday', day: day, duties: const []);
  }
  b.offeringFillers['grace'] = {_key: fillers};
  final container = ProviderContainer(overrides: await testOverrides(b));
  addTearDown(container.dispose);
  container.listen(appStageProvider, (_, _) {});
  await pumpEventQueue();
  return (b, container.read(offeringActionsProvider));
}

OfferingWeek _week(List<Day> days, {required Day today, bool oversees = true}) => OfferingWeek(
  weekOf(days.first),
  [for (final d in days) (service: _service, day: d, filled: null, oversees: oversees)],
  today: today,
);

void main() {
  test('asks who fills in each service 未填 for its latest day, not for today', () async {
    final (b, actions) = await _open(['mei', 'hao'], today: _saturday);
    final outcome = await actions.remind(_week([Day(2026, 9, 23), _met, _saturday], today: _saturday));
    expect((outcome.sent, outcome.nobody.length, outcome.late.length, outcome.failed.length), (true, 0, 0, 0));
    final asked = b.offeringReminders['grace']![_key]!;
    expect(asked.day, _met);
    expect(asked.told, unorderedEquals(['mei', 'hao']));
  });

  test('the seventh day back, when who fills in no longer may: late, and the day is not used up', () async {
    final (b, actions) = await _open(['mei', 'hao'], today: _sunday);
    final outcome = await actions.remind(_week([_met], today: _sunday));
    expect((outcome.sent, outcome.nobody.length, outcome.failed.length, outcome.setup), (false, 0, 0, null));
    expect(outcome.late.single.name, '主日崇拜');
    expect(b.offeringReminders['grace']?[_key], isNull);
  });

  test('the seventh day back, only who fills in and sees the amounts is told', () async {
    final (b, actions) = await _open(['mei', 'hao'], today: _sunday, finance: ['hao']);
    final outcome = await actions.remind(_week([_met], today: _sunday));
    expect((outcome.sent, outcome.late.length), (true, 0));
    expect(b.offeringReminders['grace']![_key]!.told, ['hao']);
  });

  test('nobody named to ask: said by name, with where to set it', () async {
    final (_, actions) = await _open([], today: _saturday);
    final outcome = await actions.remind(_week([_met], today: _saturday));
    expect((outcome.sent, outcome.late.length), (false, 0));
    expect(outcome.setup, (group: const ServiceGroup('sunday'), name: '主日崇拜'));
  });

  test('a second time the same day is refused, and one I do not oversee is not asked for', () async {
    final (_, actions) = await _open(['mei'], today: _saturday);
    await actions.remind(_week([_met], today: _saturday));
    final again = await actions.remind(_week([_met], today: _saturday));
    expect(again.failed.single, isA<CloudException>().having((e) => e.reason, 'reason', CloudReason.remindedToday));
    final notMine = await actions.remind(_week([_met], today: _saturday, oversees: false));
    expect((notMine.sent, notMine.nobody.length, notMine.failed.length), (false, 0, 0));
  });
}
