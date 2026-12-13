import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/offering.dart';
import 'package:martha/features/home/home_rows.dart';
import 'package:martha/state/offering.dart';
import 'package:martha/state/providers.dart';

import '../support/harness.dart';
import '../support/seed.dart';

// 首頁's rows: which, in what order, and whether all are read. It is Sunday
// 10/4, 21:30, and 主日崇拜 met today.

DateTime sundayEvening() => ChurchTimeZone.taipei.instantOf(DateTime.utc(2026, 10, 4, 21, 30));

/// 奉獻統計 on since 10/1, 李美玉 filling in 主日崇拜's.
MemoryBackend offeringOn({Member as = staffMei}) {
  final b = seededChurch(as: as, clock: sundayEvening);
  b.churches['grace'] = b.churches['grace']!.copyWith(offeringSince: () => Day(2026, 10, 1));
  b.offeringSettings['grace'] = const OfferingSettings(categories: [], currency: OfferingCurrency.twd);
  b.offeringFillers['grace'] = {
    'service:sunday': ['mei'],
  };
  return b;
}

/// Every value 首頁's rows had, the first null while they are read.
class Seen {
  final all = <List<HomeRow>?>[];

  List<HomeRow>? get latest => all.last;

  /// The rows once read.
  List<List<HomeRow>> get read => [
    for (final rows in all) ?rows,
  ];
}

Future<(ProviderContainer, Seen)> opened(MemoryBackend b, {List<Override> overrides = const []}) async {
  final container = ProviderContainer(overrides: [...await testOverrides(b), ...overrides], retry: (_, _) => null);
  addTearDown(container.dispose);
  final seen = Seen();
  container.listen(appStageProvider, (_, _) {});
  container.listen(homeRowsProvider, (_, now) => seen.all.add(now), fireImmediately: true);
  await pumpEventQueue();
  return (container, seen);
}

Iterable<Type> kinds(List<HomeRow> rows, Set<Type> among) => rows.map((r) => r.runtimeType).where(among.contains);

void main() {
  test('a church with nothing asked of me: read, with no row of the offering', () async {
    final (_, seen) = await opened(seededChurch(as: staffMei, clock: sundayEvening));
    expect(seen.latest, isNotNull);
    expect(seen.latest!.whereType<OfferingDueRow>(), isEmpty);
  });

  test('who fills in the offering: its row, after my first roster, with the service and the day', () async {
    final (_, seen) = await opened(offeringOn());
    final rows = seen.latest!;
    expect(kinds(rows, {FirstRosterAskRow, OfferingDueRow}), [FirstRosterAskRow, OfferingDueRow]);
    final due = rows.whereType<OfferingDueRow>().single.due;
    expect(due.map((d) => (d.service.id, d.day)), [('sunday', Day(2026, 10, 4))]);
  });

  test('one the offering does not name is read all the same, even though it is refused them', () async {
    // 李美玉 fills in; 郝 is refused who fills in (empty for her), and must
    // not hold 首頁 up for what never comes.
    final (_, seen) = await opened(offeringOn(as: staffHao));
    expect(seen.latest, isNotNull);
    expect(seen.latest!.whereType<OfferingDueRow>(), isEmpty);
  });

  test('who fills in not read yet: no rows at all, then every one at once', () async {
    final gate = Completer<void>();
    final (_, seen) = await opened(
      offeringOn(),
      overrides: [
        offeringFillersProvider.overrideWith(
          (ref, key) => gate.future.asStream().asyncExpand((_) => openChurch(ref).offering.fillers(key)),
        ),
      ],
    );
    expect(seen.latest, isNull, reason: 'the offering is not read, so nothing of 首頁 is');
    expect(seen.read, isEmpty);
    gate.complete();
    await pumpEventQueue();
    // The first rows 首頁 had already have the offering: no frame without it.
    expect(seen.read.first.whereType<OfferingDueRow>(), hasLength(1));
  });

  test('what is filled in not read yet: the same', () async {
    final gate = Completer<void>();
    final (_, seen) = await opened(
      offeringOn(),
      overrides: [
        offeringFilledProvider.overrideWith(
          (ref, a) => gate.future.asStream().asyncExpand((_) => openChurch(ref).offering.filled(a.$1, from: a.$2)),
        ),
      ],
    );
    expect(seen.read, isEmpty);
    gate.complete();
    await pumpEventQueue();
    expect(seen.read.first.whereType<OfferingDueRow>(), hasLength(1));
  });

  test('a day already filled in is not asked, and the rest is still read', () async {
    final b = offeringOn();
    b.offeringDays['grace'] = {
      'service:sunday': {Day(2026, 10, 4): (const OfferingDay.none(), 'mei')},
    };
    final (_, seen) = await opened(b);
    expect(seen.latest, isNotNull);
    expect(seen.latest!.whereType<OfferingDueRow>(), isEmpty);
  });
}
