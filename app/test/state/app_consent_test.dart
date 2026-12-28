import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/consent_types.dart';
import 'package:martha/core/region.dart';
import 'package:martha/domain/analytics_gate.dart';
import 'package:martha/state/app_consent.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/consent.dart';

void main() {
  late RecordingAnalytics sdk;
  late GatedAnalytics gate;
  late RegionSite site;
  late DateTime now;

  setUp(() {
    now = DateTime.utc(2027, 1, 12, 3);
    sdk = RecordingAnalytics();
    gate = GatedAnalytics(() => sdk, running: true);
    site = RegionSite();
    SharedPreferences.setMockInitialValues({});
  });

  /// The app opened on this phone, with what it kept. The session says who
  /// is here before the region site answers.
  Future<AppConsent> open() async {
    final consent = AppConsent(prefs: await SharedPreferences.getInstance(), region: site.call, clock: () => now);
    addTearDown(consent.dispose);
    followAppConsent(consent, gate);
    gate.setUserId('u1');
    gate.setUserProperty('church_id', 'grace');
    gate.logScreenView('/home');
    return consent;
  }

  /// Another launch: a new gate over a new SDK, the phone's memory kept.
  void quit() {
    sdk = RecordingAnalytics();
    gate = GatedAnalytics(() => sdk, running: true);
    site = RegionSite();
  }

  test('the first launch outside Europe: held until the region is known, then all of it is counted', () async {
    final consent = await open();
    expect(consent.state, isNull);
    expect(sdk.calls, ['enabled false']);
    await site.answer(Region.elsewhere);
    expect(consent.state, ConsentState.allowed);
    expect(sdk.calls, ['enabled false', 'enabled true', 'uid u1', 'church_id grace', 'role null', 'screen /home']);
    // No question, and no switch.
    expect(consent.offered, isFalse);
  });

  test('outside Europe the next launch counts at once, whatever becomes of the region site', () async {
    await open();
    await site.answer(Region.elsewhere);
    for (final lost in [Region.unknown, Region.offline]) {
      quit();
      final consent = await open();
      expect(consent.state, ConsentState.allowed);
      expect(sdk.calls, containsAllInOrder(['uid u1', 'church_id grace', 'screen /home']));
      expect(sdk.calls, isNot(contains('enabled false')));
      await site.answer(lost);
      expect(consent.state, ConsentState.allowed);
      expect(sdk.calls, isNot(contains('enabled false')));
    }
  });

  test('in Europe: asked, nothing counted, and what the phone had is forgotten', () async {
    final consent = await open();
    await site.answer(Region.europe);
    expect(consent.state, ConsentState.ask);
    expect(consent.offered, isTrue);
    gate.logEvent('share');
    expect(sdk.calls, everyElement(anyOf('enabled false', 'forget')));
    expect(sdk.calls, contains('forget'));
  });

  test('agreed: counted from then on with the account, without the church, and not asked again', () async {
    var consent = await open();
    await site.answer(Region.europe);
    sdk.calls.clear();
    consent.choose(true);
    expect(sdk.calls, ['enabled true', 'uid u1', 'church_id null', 'role null', 'screen /home']);
    quit();
    consent = await open();
    expect(consent.state, ConsentState.allowed);
    expect(sdk.calls, contains('uid u1'));
    await site.answer(Region.europe);
    expect(consent.state, ConsentState.allowed);
    expect(sdk.calls, isNot(contains('church_id grace')));
  });

  test('refused: not counted, not asked again, and the region site is left alone', () async {
    var consent = await open();
    await site.answer(Region.europe);
    consent.choose(false);
    expect(consent.state, ConsentState.denied);
    quit();
    consent = await open();
    expect(consent.state, ConsentState.denied);
    expect(consent.offered, isTrue);
    expect(site.asked, 0);
    expect(sdk.calls, ['enabled false']);
  });

  test('taken back: stopped at once and forgotten', () async {
    final consent = await open();
    await site.answer(Region.europe);
    consent.choose(true);
    sdk.calls.clear();
    consent.choose(false);
    gate.logEvent('after');
    expect(sdk.calls, ['enabled false', 'forget']);
  });

  test('closed without choosing: asked at the next launch', () async {
    await open();
    await site.answer(Region.europe);
    quit();
    final consent = await open();
    expect(consent.state, isNull);
    await site.answer(Region.europe);
    expect(consent.state, ConsentState.ask);
  });

  for (final agreed in [true, false]) {
    test('${agreed ? 'an agreement' : 'a refusal'} holds 180 days, then it is asked again', () async {
      var consent = await open();
      await site.answer(Region.europe);
      consent.choose(agreed);
      now = now.add(const Duration(days: 179));
      quit();
      consent = await open();
      expect(consent.state, agreed ? ConsentState.allowed : ConsentState.denied);
      now = now.add(const Duration(days: 1));
      quit();
      consent = await open();
      expect(consent.state, isNull);
      expect(sdk.calls, ['enabled false']);
      await site.answer(Region.europe);
      expect(consent.state, ConsentState.ask);
    });
  }

  test('running out while the app stays open: back in front, it stops and is judged again', () async {
    final consent = await open();
    await site.answer(Region.europe);
    consent.choose(true);
    sdk.calls.clear();
    now = now.add(const Duration(days: 180));
    consent.resumed();
    expect(sdk.calls, ['enabled false']);
    await site.answer(Region.europe);
    expect(consent.state, ConsentState.ask);
  });

  test('the region cannot be told, and never was: as in Europe, asked, but nothing on the phone is lost', () async {
    final consent = await open();
    await site.answer(Region.unknown);
    expect(consent.state, ConsentState.ask);
    expect(consent.offered, isTrue);
    expect(sdk.calls, everyElement('enabled false'));
    // Told later, it is not Europe.
    consent.resumed();
    await site.answer(Region.elsewhere);
    expect(consent.state, ConsentState.allowed);
    expect(sdk.calls, contains('church_id grace'));
  });

  test('offline at the first launch: not counted, not asked, and looked up again by itself', () {
    fakeAsync((async) {
      late AppConsent consent;
      open().then((c) => consent = c);
      async.flushMicrotasks();
      site.answer(Region.offline);
      async.elapse(const Duration(seconds: 1));
      expect(consent.state, isNull);
      expect(sdk.calls, ['enabled false']);
      // Whoever wants to can already say yes.
      expect(consent.offered, isTrue);
      async.elapse(const Duration(minutes: 1));
      expect(site.asked, 2);
      site.answer(Region.elsewhere);
      async.elapse(const Duration(seconds: 1));
      expect(consent.state, ConsentState.allowed);
      expect(async.pendingTimers, isEmpty);
    });
  });

  test('agreed before the region answers: never the church until it is known not to be Europe', () async {
    final consent = await open();
    consent.choose(true);
    expect(sdk.calls, contains('church_id null'));
    expect(sdk.calls, isNot(contains('church_id grace')));
    await site.answer(Region.elsewhere);
    expect(sdk.calls.last, 'church_id grace');
  });

  test('refused while the region is being looked up: its answer changes nothing', () async {
    final consent = await open();
    consent.choose(false);
    await site.answer(Region.elsewhere);
    expect(consent.state, ConsentState.denied);
    expect(sdk.calls, isNot(contains('enabled true')));
  });

  test('gone to Europe: stopped and asked, though it was counted elsewhere before', () async {
    await open();
    await site.answer(Region.elsewhere);
    quit();
    final consent = await open();
    await site.answer(Region.europe);
    expect(consent.state, ConsentState.ask);
    expect(sdk.calls, containsAllInOrder(['enabled false', 'forget']));
  });

  test('left open into another day and brought back in Europe: asked', () async {
    final consent = await open();
    await site.answer(Region.elsewhere);
    consent.resumed();
    expect(site.asked, 1);
    now = now.add(const Duration(days: 1));
    consent.resumed();
    await site.answer(Region.europe);
    expect(consent.state, ConsentState.ask);
  });

  test('what the phone kept cannot be read: as never chosen', () async {
    SharedPreferences.setMockInitialValues({'analyticsConsent': '{"v":1,"choice":'});
    expect((await open()).state, isNull);
  });

  test('a choice made about something else (an older version) does not count', () async {
    SharedPreferences.setMockInitialValues({
      'analyticsConsent': jsonEncode({'v': 0, 'choice': 'granted', 'at': now.toIso8601String()}),
    });
    expect((await open()).state, isNull);
  });
}
