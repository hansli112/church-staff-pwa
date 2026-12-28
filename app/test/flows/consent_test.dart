import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/core/consent.dart';
import 'package:martha/core/telemetry.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/analytics_gate.dart';
import 'package:martha/state/consent.dart';
import 'package:martha/state/session.dart';
import 'package:martha/state/web_page.dart';

import '../support/consent.dart';
import '../support/harness.dart';
import '../support/seed.dart';
import 'add_to_home_test.dart' show iphone;
import 'heard_from_test.dart' show create, question, tapText;

/// The web app as main() wires it with ANALYTICS_CONSENT=on.
({MemoryBackend backend, FakeConsent consent, RecordingAnalytics sdk}) web({Member? as}) {
  final backend = seededChurch(as: as ?? staffMei);
  return (backend: backend, consent: FakeConsent(), sdk: RecordingAnalytics());
}

Future<void> open(WidgetTester tester, MemoryBackend backend, FakeConsent consent, RecordingAnalytics sdk) {
  final gate = GatedAnalytics(() => sdk);
  followConsent(consent, gate);
  return pumpApp(
    tester,
    backend,
    overrides: [
      telemetryProvider.overrideWithValue(FirebaseTelemetry(cloud: backend.cloud, gated: gate, web: true)),
      cookieConsentProvider.overrideWithValue(consent),
    ],
  );
}

Future<void> go(WidgetTester tester, String location) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
  await settle(tester);
}

double bottomOf(WidgetTester tester, Finder f) => tester.getRect(f).bottom;

void main() {
  testWidgets('asked in Europe: the app works with nothing counted; refused, it still does', (tester) async {
    final (:backend, :consent, :sdk) = web();
    await open(tester, backend, consent, sdk);
    consent.decide(ConsentState.ask, europe: true);
    await go(tester, '/me');
    consent.decide(ConsentState.denied, europe: true);
    await go(tester, '/rosters');
    await go(tester, '/me');
    expect(sdk.calls, isEmpty);
    expect(find.text('設定'), findsWidgets);
  });

  testWidgets('agreed in Europe: counted from then on, without the church', (tester) async {
    final (:backend, :consent, :sdk) = web();
    await open(tester, backend, consent, sdk);
    consent.decide(ConsentState.ask, europe: true);
    await go(tester, '/me');
    consent.decide(ConsentState.allowed, europe: true);
    await settle(tester);
    expect(sdk.calls, containsAll(['uid ${staffMei.uid}', 'church_id null', 'role staff', 'screen /me']));
    expect(sdk.calls.where((c) => c.startsWith('church_id ')), everyElement('church_id null'));
  });

  testWidgets('同意 pressed before the region is known: the pages seen before it are not sent', (tester) async {
    final (:backend, :consent, :sdk) = web();
    await open(tester, backend, consent, sdk);
    await go(tester, '/rosters');
    await go(tester, '/me');
    consent.decide(ConsentState.allowed, europe: true, pressed: true);
    await settle(tester);
    expect(sdk.calls.where((c) => c.startsWith('screen ')), ['screen /me']);
  });

  testWidgets('outside Europe the church is sent as before', (tester) async {
    final (:backend, :consent, :sdk) = web();
    await open(tester, backend, consent, sdk);
    consent.decide(ConsentState.allowed, europe: false);
    await settle(tester);
    expect(sdk.calls, contains('church_id grace'));
  });

  testWidgets('Cookie 設定 in 關於, between the policy and the terms, opens the box again', (tester) async {
    final (:backend, :consent, :sdk) = web();
    await open(tester, backend, consent, sdk);
    await go(tester, '/me');
    await tester.scrollUntilVisible(find.text('關於馬大別忙'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('關於馬大別忙'));
    await settle(tester);
    final row = tester.getCenter(find.text('Cookie 設定')).dy;
    expect(row, greaterThan(tester.getCenter(find.text('隱私權政策')).dy));
    expect(row, lessThan(tester.getCenter(find.text('服務條款')).dy));
    await tester.tap(find.text('Cookie 設定'));
    expect(consent.opened, 1);
  });

  testWidgets('without consent (the apps, or the build flag off) there is no such row', (tester) async {
    await pumpApp(tester, seededChurch(as: staffMei));
    await go(tester, '/me');
    await tester.scrollUntilVisible(find.text('關於馬大別忙'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('關於馬大別忙'));
    await settle(tester);
    expect(find.text('隱私權政策'), findsOneWidget);
    expect(find.text('Cookie 設定'), findsNothing);
  });

  testWidgets('the box sits above the tab bar, and pages leave it room', (tester) async {
    final (:backend, :consent, :sdk) = web();
    await open(tester, backend, consent, sdk);
    final bar = bottomOf(tester, find.byType(NavigationBar));
    final barHeight = tester.getSize(find.byType(NavigationBar)).height;
    expect(consent.bottom, barHeight);
    await go(tester, '/me');
    final page = bottomOf(tester, find.byType(Scrollable).first);
    consent.takes(200);
    await settle(tester);
    expect(bottomOf(tester, find.byType(Scrollable).first), page - 200);
    expect(bottomOf(tester, find.byType(NavigationBar)), bar);
    expect(tester.getSize(find.byType(NavigationBar)).height, barHeight);
    consent.takes(0);
    await settle(tester);
    expect(bottomOf(tester, find.byType(Scrollable).first), page);
  });

  // A phone with a status bar and a home indicator, as an iPhone.
  for (final asks in [false, true]) {
    testWidgets('the tab bar is as tall as ever ${asks ? 'with the box up' : 'without consent'}', (tester) async {
      tester.view.padding = FakeViewPadding(
        top: 59 * tester.view.devicePixelRatio,
        bottom: 34 * tester.view.devicePixelRatio,
      );
      tester.view.viewPadding = tester.view.padding;
      addTearDown(tester.view.reset);
      final (:backend, :consent, :sdk) = web();
      if (asks) {
        await open(tester, backend, consent, sdk);
        consent.takes(200);
        await settle(tester);
      } else {
        await pumpApp(tester, backend);
      }
      // The bar's own 64 and the home indicator.
      expect(tester.getSize(find.byType(NavigationBar)).height, 64 + 34);
    });
  }

  // 從哪裡知道我們 (#307): its page and its answer are behind the consent too.
  for (final (why, decided, sent) in [
    ('asked and not answered', ConsentState.ask, false),
    ('refused', ConsentState.denied, false),
    ('agreed', ConsentState.allowed, true),
  ]) {
    testWidgets('the answer to 從哪裡知道 is ${sent ? '' : 'not '}counted when $why', (tester) async {
      final consent = FakeConsent();
      final sdk = RecordingAnalytics();
      final gate = GatedAnalytics(() => sdk);
      followConsent(consent, gate);
      consent.decide(decided, europe: true);
      await create(
        tester,
        overrides: [
          telemetryProvider.overrideWithValue(
            FirebaseTelemetry(
              cloud: MemoryBackend(clock: testClock).cloud,
              gated: gate,
              web: true,
            ),
          ),
          cookieConsentProvider.overrideWithValue(null),
        ],
      );
      expect(find.text(question), findsOneWidget);
      await tapText(tester, '朋友或其他教會介紹');
      // And pressing 同意 afterwards brings none of it along.
      if (!sent) consent.decide(ConsentState.allowed, europe: true, pressed: true);
      expect(sdk.calls.where((c) => c == 'event heard_from'), sent ? hasLength(1) : isEmpty);
      if (sent) expect(sdk.calls, contains('screen /heard-from'));
    });
  }

  testWidgets("the box speaks the app's language", (tester) async {
    final (:backend, :consent, :sdk) = web();
    await open(tester, backend, consent, sdk);
    expect(consent.language, 'zh-Hant');
  });

  for (final (asks, host) in [(true, 'ct=web_app'), (false, 'app/id6823826952')]) {
    testWidgets('the store link ${asks ? 'says it came from the web app' : 'is as before without consent'}', (
      tester,
    ) async {
      final launches = captureLaunches();
      await pumpApp(
        tester,
        MemoryBackend(clock: testClock),
        overrides: [
          userAgentProvider.overrideWithValue(iphone),
          if (asks) cookieConsentProvider.overrideWithValue(FakeConsent()),
        ],
      );
      await tester.tap(find.textContaining('App Store').first);
      await settle(tester);
      expect(launches.opened.single, contains(host));
    });
  }
}
