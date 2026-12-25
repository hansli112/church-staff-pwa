import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override, ProviderListenable;
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/offering.dart';
import 'package:martha/state/attendance.dart';
import 'package:martha/state/offering.dart';
import 'package:martha/state/providers.dart';

import '../support/harness.dart';
import '../support/seed.dart';

// What the groups 人數統計 and 奉獻 are made of, and whether they are read:
// each provider says it itself (null), and none keeps a second list of what
// the groups are made of. It is Sunday 10/4, 21:30, 人數統計 on since 10/1.

DateTime _evening() => ChurchTimeZone.taipei.instantOf(DateTime.utc(2026, 10, 4, 21, 30));

const _joy = SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday', weekday: DateTime.friday);

MemoryBackend _church({Member as = pastor}) {
  final b = seededChurch(as: as, clock: _evening);
  b.churches['grace'] = b.churches['grace']!.copyWith(attendanceSince: () => Day(2026, 10, 1));
  b.smallGroups['grace'] = {'joy': _joy};
  return b;
}

MemoryBackend _offeringOn({Member as = staffMei}) {
  final b = _church(as: as);
  b.churches['grace'] = b.churches['grace']!.copyWith(offeringSince: () => Day(2026, 10, 1));
  b.offeringSettings['grace'] = const OfferingSettings(categories: [], currency: OfferingCurrency.twd);
  b.offeringFillers['grace'] = {
    'service:sunday': ['mei'],
  };
  return b;
}

/// Each source of the groups, read once [gate] opens.
final Map<String, Override Function(Completer<void> gate)> _held = {
  'services': (gate) => servicesProvider.overrideWith(
    (ref) => gate.future.asStream().asyncExpand((_) => openChurch(ref).services()),
  ),
  'small groups': (gate) => smallGroupsProvider.overrideWith(
    (ref) => gate.future.asStream().asyncExpand((_) => openChurch(ref).smallGroups()),
  ),
  'gatherings': (gate) => gatheringsProvider.overrideWith(
    (ref) => gate.future.asStream().asyncExpand((_) => openChurch(ref).attendance.gatherings()),
  ),
  'ministries': (gate) => ministriesProvider.overrideWith(
    (ref) => gate.future.asStream().asyncExpand((_) => openChurch(ref).ministries()),
  ),
  'rosters': (gate) => attendanceRostersProvider.overrideWith((ref) {
    final from = ref.watch(todayProvider).addDays(-7 * attendanceWeeks);
    return gate.future.asStream().asyncExpand((_) => openChurch(ref).rosters(from: from));
  }),
};

Future<ProviderContainer> _open(MemoryBackend b, {List<Override> overrides = const []}) async {
  final container = ProviderContainer(overrides: [...await testOverrides(b), ...overrides], retry: (_, _) => null);
  addTearDown(container.dispose);
  container.listen(appStageProvider, (_, _) {});
  await pumpEventQueue();
  return container;
}

/// Keeps [provider] alive, and reads it once all that can be has come.
Future<T> _watched<T>(ProviderContainer c, ProviderListenable<T> provider) async {
  c.listen(provider, (_, _) {});
  await pumpEventQueue();
  return c.read(provider);
}

void main() {
  group('the groups', () {
    for (final MapEntry(key: name, value: held) in _held.entries) {
      test('$name not read: no groups yet, not none; then all of them', () async {
        final gate = Completer<void>();
        final c = await _open(_church(), overrides: [held(gate)]);
        expect(await _watched(c, attendanceGroupsProvider), isNull);
        gate.complete();
        await pumpEventQueue();
        expect(c.read(attendanceGroupsProvider)!.map((g) => g.group.key), contains('small:joy'));
      });
    }
  });

  group('who is on a 服事項目 that names who fills in', () {
    test('the rosters not read: not read, then read', () async {
      final gate = Completer<void>();
      final c = await _open(_church(as: staffMei), overrides: [_held['rosters']!(gate)]);
      expect(await _watched(c, myDutyFillsProvider), isNull);
      gate.complete();
      await pumpEventQueue();
      expect(c.read(myDutyFillsProvider), isEmpty);
    });
  });

  group('what 首頁 asks for the 人數', () {
    test('one who is asked nothing does not wait for the groups', () async {
      // 陳志豪 is neither reminded of a group nor named to fill one in.
      final gate = Completer<void>();
      final c = await _open(_church(as: staffHao), overrides: [_held['small groups']!(gate)]);
      expect(await _watched(c, attendanceDueProvider), isEmpty);
    });

    test('one who is asked waits for the groups: not read, then what is due', () async {
      final gate = Completer<void>();
      final b = _church(as: staffHao);
      b.members['grace']!['hao'] = staffHao.withIdentities([const ServiceLead('sunday')]);
      final c = await _open(b, overrides: [_held['small groups']!(gate)]);
      expect(await _watched(c, attendanceDueProvider), isNull);
      gate.complete();
      await pumpEventQueue();
      expect(c.read(attendanceDueProvider)!.map((d) => (d.group.group.key, d.day)), [
        ('service:sunday', Day(2026, 10, 4)),
      ]);
    });
  });

  group('人數總覽', () {
    test('the groups not read: no weeks yet, then the weeks; the home week waits too', () async {
      final gate = Completer<void>();
      final c = await _open(_church(), overrides: [_held['small groups']!(gate)]);
      expect(await _watched(c, attendanceOverviewWeeksProvider), isNull);
      expect((await _watched(c, attendanceHomeWeekProvider)).isLoading, isTrue);
      gate.complete();
      await pumpEventQueue();
      expect(c.read(attendanceOverviewWeeksProvider), isNotNull);
      expect(c.read(attendanceHomeWeekProvider).hasValue, isTrue);
    });

    test('a group whose 人數 cannot be read does not hold it up', () async {
      final c = await _open(
        _church(),
        overrides: [
          attendanceProvider.overrideWith((ref, key) {
            if (key == 'small:joy') return Stream.error(StateError('refused'));
            return openChurch(ref).attendance.watch(key, from: ref.watch(todayProvider.select(attendanceFrom)));
          }),
        ],
      );
      expect(await _watched(c, attendanceOverviewWeeksProvider), isNotNull);
      expect((await _watched(c, attendanceHomeWeekProvider)).hasValue, isTrue);
    });
  });

  group('奉獻', () {
    test('the settings not read: neither the meetings nor what is due, then both', () async {
      final gate = Completer<void>();
      final c = await _open(
        _offeringOn(),
        overrides: [
          offeringSettingsProvider.overrideWith(
            (ref) => gate.future.asStream().asyncExpand((_) => openChurch(ref).offering.settings()),
          ),
        ],
      );
      expect(await _watched(c, offeringMeetingsProvider('sunday')), isNull);
      expect(await _watched(c, offeringDueProvider), isNull);
      gate.complete();
      await pumpEventQueue();
      expect(c.read(offeringMeetingsProvider('sunday')), [Day(2026, 10, 4)]);
      expect(c.read(offeringDueProvider)!.map((d) => (d.service.id, d.day)), [('sunday', Day(2026, 10, 4))]);
    });

    test('the groups not read: the meetings are not read either', () async {
      final gate = Completer<void>();
      final c = await _open(_offeringOn(), overrides: [_held['small groups']!(gate)]);
      expect(await _watched(c, offeringMeetingsProvider('sunday')), isNull);
      expect(await _watched(c, offeringDueProvider), isNull);
    });

    group('the week for 首頁', () {
      MemoryBackend overseen() {
        final b = _offeringOn(as: pastor);
        b.churches['grace'] = b.churches['grace']!.copyWith(offeringSince: () => Day(2026, 9, 1));
        b.rosters['grace']![Roster.idFor('sunday', Day(2026, 9, 27))] = Roster(
          type: 'sunday',
          day: Day(2026, 9, 27),
          duties: const [],
        );
        return b;
      }

      test('an admin: the last week with something 未填; loading till the groups are read', () async {
        final gate = Completer<void>();
        final c = await _open(overseen(), overrides: [_held['small groups']!(gate)]);
        expect((await _watched(c, offeringHomeWeekProvider)).isLoading, isTrue);
        gate.complete();
        await pumpEventQueue();
        final week = c.read(offeringHomeWeekProvider).value!;
        expect((week.sunday, week.missing), (Day(2026, 9, 27), 1));
      });

      test('who only fills in has none, nor a church with it off', () async {
        final filler = await _watched(await _open(_offeringOn()), offeringHomeWeekProvider);
        expect((filler.hasValue, filler.value), (true, null));
        final off = await _watched(await _open(_church(as: pastor)), offeringHomeWeekProvider);
        expect((off.hasValue, off.value), (true, null));
      });

      test('what is filled in cannot be read: 首頁 is not held up, and nothing is said to be 未填', () async {
        final c = await _open(
          overseen(),
          overrides: [offeringFilledProvider.overrideWith((ref, _) => Stream.error(StateError('refused')))],
        );
        final week = await _watched(c, offeringHomeWeekProvider);
        expect(week.hasValue, isTrue);
        expect(week.value?.rows ?? const [], isEmpty);
      });
    });

    test('off: no meetings, and that is read', () async {
      final c = await _open(_church(as: staffMei));
      expect(await _watched(c, offeringMeetingsProvider('sunday')), isEmpty);
    });
  });
}
