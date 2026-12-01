import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/state/calendar.dart';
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
