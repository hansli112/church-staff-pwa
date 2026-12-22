import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/offering.dart';
import 'package:martha/state/calendar.dart';
import 'package:martha/state/offering.dart';
import 'package:martha/state/providers.dart';

import '../support/harness.dart';
import '../support/seed.dart';

// 第一次打開還沒讀到資料: nothing for a second, then a spinner in the middle
// of the page, and what is read in its place.

final spinner = find.byType(CircularProgressIndicator);

/// Moves the clock on [by], a frame at a time.
Future<void> wait(WidgetTester tester, Duration by) async {
  for (var t = Duration.zero; t < by; t += const Duration(milliseconds: 50)) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Opens [path], not settled.
Future<void> open(WidgetTester tester, String path) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
  await tester.pump();
}

/// The church's services, read once [gate] opens.
Override servicesHeld(Completer<void> gate) => servicesProvider.overrideWith((ref) {
  final church = openChurch(ref);
  return gate.future.asStream().asyncExpand((_) => church.services());
});

/// The saved rosters, read once [gate] opens.
Override rostersHeld(Completer<void> gate) => savedRostersProvider.overrideWith((ref) {
  final from = ref.watch(todayProvider);
  final church = openChurch(ref);
  return gate.future.asStream().asyncExpand((_) => church.rosters(from: from));
});

/// The calendar's settings, read once [gate] opens.
Override calendarSettingsHeld(Completer<void> gate) => calendarSettingsProvider.overrideWith((ref) {
  final church = openChurch(ref);
  return gate.future.asStream().asyncExpand((_) => church.calendar.settings());
});

/// Who fills in each service's 奉獻, read once [gate] opens.
Override offeringFillersHeld(Completer<void> gate) => offeringFillersProvider.overrideWith(
  (ref, key) => gate.future.asStream().asyncExpand((_) => openChurch(ref).offering.fillers(key)),
);

/// What is filled in of each service's 奉獻, read once [gate] opens.
Override offeringFilledHeld(Completer<void> gate) => offeringFilledProvider.overrideWith(
  (ref, a) => gate.future.asStream().asyncExpand((_) => openChurch(ref).offering.filled(a.$1, from: a.$2)),
);

/// 李美玉 fills in 主日崇拜's 奉獻 (since 10/1), on Sunday 10/4 evening.
MemoryBackend offeringOn() {
  final b = seededChurch(
    as: staffMei,
    clock: () => ChurchTimeZone.taipei.instantOf(DateTime.utc(2026, 10, 4, 21, 30)),
  );
  b.churches['grace'] = b.churches['grace']!.copyWith(offeringSince: () => Day(2026, 10, 1));
  b.offeringSettings['grace'] = const OfferingSettings(categories: [], currency: OfferingCurrency.twd);
  b.offeringFillers['grace'] = {
    'service:sunday': ['mei'],
  };
  return b;
}

Finder agendaEvent(String title) => find.descendant(of: find.byType(ListRow), matching: find.text(title));

void main() {
  group('首頁', () {
    testWidgets('blank for a second, then a spinner; what is read replaces it', (tester) async {
      final gate = Completer<void>();
      await pumpApp(tester, seededChurch(as: staffMei), overrides: [servicesHeld(gate)], settled: false);
      await wait(tester, const Duration(milliseconds: 500));
      expect(spinner, findsNothing);
      expect(findDay('10月4日'), findsNothing);

      await wait(tester, const Duration(seconds: 1));
      expect(spinner, findsOneWidget);
      final body = tester.getRect(find.byType(Scaffold).first);
      final at = tester.getCenter(spinner);
      expect(at.dx, closeTo(body.center.dx, 1));
      expect(at.dy, greaterThan(kToolbarHeight), reason: 'below the app bar');

      gate.complete();
      await settle(tester);
      expect(spinner, findsNothing);
      expect(findDay('10月4日'), findsOneWidget);
    });

    testWidgets('read within the second: no spinner ever', (tester) async {
      final gate = Completer<void>();
      await pumpApp(tester, seededChurch(as: staffMei), overrides: [servicesHeld(gate)], settled: false);
      await wait(tester, const Duration(milliseconds: 500));
      expect(spinner, findsNothing);
      gate.complete();
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(spinner, findsNothing);
      }
      expect(findDay('10月4日'), findsOneWidget);
    });

    testWidgets('the rosters not read: the same', (tester) async {
      final gate = Completer<void>();
      await pumpApp(tester, seededChurch(as: staffMei), overrides: [rostersHeld(gate)], settled: false);
      await wait(tester, const Duration(milliseconds: 500));
      expect(spinner, findsNothing);
      await wait(tester, const Duration(seconds: 1));
      expect(spinner, findsOneWidget);
      gate.complete();
      await settle(tester);
      expect(spinner, findsNothing);
      expect(findDay('10月4日'), findsOneWidget);
    });
  });

  group('首頁的奉獻', () {
    // 填寫奉獻 comes with 我的服事, not a moment after it (pushing it down).
    for (final (name, held) in <(String, Override Function(Completer<void>))>[
      ('who fills in', offeringFillersHeld),
      ('what is filled in', offeringFilledHeld),
    ]) {
      testWidgets('$name not read: neither it nor my days yet; then both together', (tester) async {
        final gate = Completer<void>();
        await pumpApp(tester, offeringOn(), overrides: [held(gate)], settled: false);
        await wait(tester, const Duration(milliseconds: 500));
        expect(findDay('10月4日'), findsNothing);
        expect(find.text('填寫奉獻'), findsNothing);
        gate.complete();
        // The first frame with my days has 填寫奉獻 too.
        for (var i = 0; i < 40 && findDay('10月4日').evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(findDay('10月4日'), findsOneWidget);
        expect(find.text('填寫奉獻'), findsOneWidget);
      });
    }

    testWidgets('nothing held: 填寫奉獻 is there with my days', (tester) async {
      await pumpApp(tester, offeringOn());
      expect(findDay('10月4日'), findsOneWidget);
      expect(find.text('填寫奉獻'), findsOneWidget);
    });
  });

  group('人數總覽', () {
    // Opened cold (a page refreshed on its address): no week of its own
    // before the groups it lists are read, then the week they say.
    final previous = find.byTooltip('上一週');

    testWidgets('the groups not read: no week yet; then the week, which stays', (tester) async {
      final gate = Completer<void>();
      final b = seededChurch(
        as: pastor,
        clock: () => ChurchTimeZone.taipei.instantOf(DateTime.utc(2026, 10, 4, 21, 30)),
      );
      b.churches['grace'] = b.churches['grace']!.copyWith(attendanceSince: () => Day(2026, 10, 1));
      b.smallGroups['grace'] = {
        'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday', weekday: DateTime.friday),
      };
      await pumpApp(
        tester,
        b,
        overrides: [
          smallGroupsProvider.overrideWith(
            (ref) => gate.future.asStream().asyncExpand((_) => openChurch(ref).smallGroups()),
          ),
        ],
      );
      await open(tester, '/me/attendance');
      await wait(tester, const Duration(milliseconds: 500));
      expect(previous, findsNothing, reason: 'which week it opens on depends on the groups');
      gate.complete();
      await settle(tester);
      expect(previous, findsOneWidget);
    });
  });

  group('服事表', () {
    testWidgets('services not read: blank for a second, then a spinner; then the days', (tester) async {
      final gate = Completer<void>();
      await pumpApp(tester, seededChurch(as: staffMei), overrides: [servicesHeld(gate)]);
      await open(tester, '/rosters');
      await wait(tester, const Duration(milliseconds: 500));
      expect(spinner, findsNothing);
      await wait(tester, const Duration(seconds: 1));
      expect(spinner, findsOneWidget);
      gate.complete();
      await settle(tester);
      expect(spinner, findsNothing);
      expect(findDay('10月4日'), findsOneWidget);
    });

    testWidgets('rosters not read: blank for a second, then a spinner; then the days', (tester) async {
      final gate = Completer<void>();
      await pumpApp(tester, seededChurch(as: staffMei), overrides: [rostersHeld(gate)]);
      await open(tester, '/rosters');
      await wait(tester, const Duration(milliseconds: 500));
      expect(spinner, findsNothing);
      await wait(tester, const Duration(seconds: 1));
      expect(spinner, findsOneWidget);
      gate.complete();
      await settle(tester);
      expect(spinner, findsNothing);
      expect(findDay('10月4日'), findsOneWidget);
    });

    testWidgets('services read, the days not yet: still the one second from opening', (tester) async {
      final services = Completer<void>();
      final rosters = Completer<void>();
      await pumpApp(tester, seededChurch(as: staffMei), overrides: [servicesHeld(services), rostersHeld(rosters)]);
      await open(tester, '/rosters');
      await wait(tester, const Duration(milliseconds: 600));
      services.complete();
      await wait(tester, const Duration(milliseconds: 300));
      expect(spinner, findsNothing);
      await wait(tester, const Duration(milliseconds: 250));
      expect(spinner, findsOneWidget, reason: 'at 1.15s: a second from opening, not from the services');
      rosters.complete();
      await settle(tester);
      expect(spinner, findsNothing);
      expect(findDay('10月4日'), findsOneWidget);
    });

    testWidgets('read within the second: no spinner ever', (tester) async {
      final gate = Completer<void>();
      await pumpApp(tester, seededChurch(as: staffMei), overrides: [rostersHeld(gate)]);
      await open(tester, '/rosters');
      await wait(tester, const Duration(milliseconds: 500));
      expect(spinner, findsNothing);
      gate.complete();
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(spinner, findsNothing);
      }
      expect(findDay('10月4日'), findsOneWidget);
    });
  });

  group('行事曆', () {
    MemoryBackend connected() {
      final b = seededChurch(as: staffMei)..connectCalendar('grace', calendarName: '教會行事曆');
      b.calendarEvents['grace'] = [
        CalendarEvent(id: '1', title: '同工會', start: DateTime(2026, 10, 1, 19), end: DateTime(2026, 10, 1, 20)),
      ];
      return b;
    }

    testWidgets('settings not read: blank for a second, then a spinner; then the month', (tester) async {
      final gate = Completer<void>();
      await pumpApp(tester, connected(), overrides: [calendarSettingsHeld(gate)]);
      await open(tester, '/calendar');
      await wait(tester, const Duration(milliseconds: 500));
      expect(spinner, findsNothing);
      await wait(tester, const Duration(seconds: 1));
      expect(spinner, findsOneWidget);
      gate.complete();
      await settle(tester);
      expect(spinner, findsNothing);
      expect(agendaEvent('同工會'), findsOneWidget);
    });

    testWidgets('settings not read: an admin is not asked to connect a calendar that is', (tester) async {
      final gate = Completer<void>();
      final b = seededChurch()..connectCalendar('grace', calendarName: '教會行事曆');
      await pumpApp(
        tester,
        b,
        overrides: [
          // As the app reads them: nothing connected until the church is open.
          calendarSettingsProvider.overrideWith((ref) {
            if (!ref.watch(churchOpenProvider)) return Stream.value(const CalendarSettings());
            final church = openChurch(ref);
            return gate.future.asStream().asyncExpand((_) => church.calendar.settings());
          }),
        ],
      );
      await open(tester, '/calendar');
      await wait(tester, const Duration(milliseconds: 500));
      expect(findShown('連接 Google 日曆'), findsNothing);
      gate.complete();
      await settle(tester);
      expect(findShown('連接 Google 日曆'), findsNothing);
    });

    testWidgets("the month's events not read: blank for a second, then a spinner; then the events", (tester) async {
      final b = connected()..calendarEventsHeld = Completer();
      await pumpApp(tester, b);
      await open(tester, '/calendar');
      await wait(tester, const Duration(milliseconds: 500));
      expect(spinner, findsNothing);
      await wait(tester, const Duration(seconds: 1));
      expect(spinner, findsOneWidget);
      b.calendarEventsHeld!.complete();
      b.calendarEventsHeld = null;
      await settle(tester);
      expect(spinner, findsNothing);
      expect(agendaEvent('同工會'), findsOneWidget);
    });

    testWidgets('read within the second: no spinner ever', (tester) async {
      final b = connected()..calendarEventsHeld = Completer();
      await pumpApp(tester, b);
      await open(tester, '/calendar');
      await wait(tester, const Duration(milliseconds: 500));
      expect(spinner, findsNothing);
      b.calendarEventsHeld!.complete();
      b.calendarEventsHeld = null;
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(spinner, findsNothing);
      }
      expect(agendaEvent('同工會'), findsOneWidget);
    });
  });
  group('平台後台', () {
    testWidgets('never read: blank for a second, then a spinner; then the costs', (tester) async {
      final b = seededChurch()
        ..fundingCosts = const [
          CostItem(name: '雲端', amount: 300, currency: Currency.twd, per: CostPeriod.month),
        ];
      b.auth.operators.add('pastor');
      await pumpApp(tester, b);
      final held = b.backOfficeReadsHeld = Completer();
      await open(tester, '/admin/funding');
      await wait(tester, const Duration(milliseconds: 500));
      expect(spinner, findsNothing);
      await wait(tester, const Duration(seconds: 1));
      expect(spinner, findsOneWidget);
      held.complete();
      await settle(tester);
      expect(spinner, findsNothing);
      expect(find.text('雲端'), findsOneWidget);
    });
  });
}
