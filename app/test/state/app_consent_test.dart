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

  /// Answers every look-up as [region], a minute apart.
  void looks(FakeAsync async, Region region, int times) {
    for (var i = 0; i < times; i++) {
      site.answer(region);
      async.flushMicrotasks();
      now = now.add(const Duration(minutes: 1));
      async.elapse(const Duration(minutes: 1));
    }
  }

  test('a network, but no way to the region site: asked as in Europe at the third miss', () {
    fakeAsync((async) {
      late AppConsent consent;
      open().then((c) => consent = c);
      async.flushMicrotasks();
      looks(async, Region.unreachable, 2);
      expect(consent.state, isNull);
      site.answer(Region.unreachable);
      async.elapse(const Duration(seconds: 1));
      expect(consent.state, ConsentState.ask);
      expect(sdk.calls, ['enabled false']);
      expect(async.pendingTimers, isEmpty);
    });
  });

  test('brought back to the front again and again within a minute, one miss', () async {
    final consent = await open();
    await site.answer(Region.unreachable);
    for (var i = 0; i < 5; i++) {
      now = now.add(const Duration(seconds: 5));
      consent.resumed();
      await site.answer(Region.unreachable);
      expect(consent.state, isNull);
    }
    // The next two count, each a minute after the one before.
    for (final state in [null, ConsentState.ask]) {
      now = now.add(const Duration(minutes: 1));
      consent.resumed();
      await site.answer(Region.unreachable);
      expect(consent.state, state);
    }
  });

  test('opened again and again within a minute, one miss', () async {
    for (var i = 0; i < 5; i++) {
      final consent = await open();
      await site.answer(Region.unreachable);
      expect(consent.state, isNull);
      now = now.add(const Duration(seconds: 5));
      quit();
    }
  });

  test('the clock set back does not stop the misses adding up', () async {
    var consent = await open();
    await site.answer(Region.unreachable);
    now = now.subtract(const Duration(days: 365));
    for (final state in [null, ConsentState.ask]) {
      quit();
      consent = await open();
      await site.answer(Region.unreachable);
      expect(consent.state, state);
      now = now.add(const Duration(minutes: 1));
    }
  });

  test('misses add up over launches too short for three', () async {
    for (var i = 0; i < 2; i++) {
      final consent = await open();
      await site.answer(Region.unreachable);
      expect(consent.state, isNull);
      now = now.add(const Duration(minutes: 1));
      quit();
    }
    final consent = await open();
    await site.answer(Region.unreachable);
    expect(consent.state, ConsentState.ask);
  });

  test('without a network it is never asked, however long', () {
    fakeAsync((async) {
      late AppConsent consent;
      open().then((c) => consent = c);
      async.flushMicrotasks();
      looks(async, Region.offline, 20);
      expect(consent.state, isNull);
      expect(sdk.calls, ['enabled false']);
      consent.choose(false);
      site.answer(Region.offline);
      // Refused, there is nothing left to look up.
      async.elapse(const Duration(minutes: 2));
      expect(async.pendingTimers, isEmpty);
    });
  });

  test('an answer starts the misses over', () async {
    for (final region in [Region.unreachable, Region.unreachable, Region.europe, Region.unreachable]) {
      final consent = await open();
      await site.answer(region);
      expect(consent.state, region == Region.europe ? ConsentState.ask : null);
      quit();
    }
  });

  // The native SDK keeps "off" over launches, and through a build or patch
  // that no longer asks (Env.regionSite null).
  group('back to counting without asking', () {
    late List<String> native;
    setUp(() => native = []);
    Future<void> back() async =>
        countAgain(await SharedPreferences.getInstance(), () async => native.add('on'), clock: () => now);

    test('a phone never turned off is left alone', () async {
      await back();
      expect(native, isEmpty);
    });

    test('one that always counted is left alone', () async {
      SharedPreferences.setMockInitialValues({'analyticsRegion': 'elsewhere'});
      await open();
      await site.answer(Region.elsewhere);
      await back();
      expect(native, isEmpty);
    });

    test('one turned off while nobody had answered is turned on, once', () async {
      await open();
      await site.answer(Region.europe);
      await back();
      await back();
      expect(native, ['on']);
    });

    test('one refused stays off, until the refusal runs out', () async {
      final consent = await open();
      await site.answer(Region.europe);
      consent.choose(false);
      await back();
      expect(native, isEmpty);
      now = now.add(const Duration(days: 180));
      await back();
      expect(native, ['on']);
    });

    test('turning on that fails is tried again at the next launch', () async {
      await open();
      final prefs = await SharedPreferences.getInstance();
      await expectLater(countAgain(prefs, () => Future.error('no'), clock: () => now), throwsA('no'));
      await back();
      expect(native, ['on']);
    });
  });

  test('turned off outside Europe: it stays off after 180 days', () async {
    var consent = await open();
    await site.answer(Region.elsewhere);
    consent.choose(false);
    now = now.add(const Duration(days: 400));
    consent.resumed();
    expect(consent.state, ConsentState.denied);
    quit();
    consent = await open();
    expect(consent.state, ConsentState.denied);
    expect(sdk.calls, ['enabled false']);
  });

  test('refused before the region was ever told: outside Europe it stays off too', () async {
    var consent = await open();
    await site.answer(Region.unknown);
    consent.choose(false);
    now = now.add(const Duration(days: 180));
    quit();
    consent = await open();
    await site.answer(Region.elsewhere);
    expect(consent.state, ConsentState.denied);
    expect(sdk.calls, ['enabled false']);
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
    expect(sdk.calls.last, 'enabled false');
  });

  test('a trip to Europe and back: the phone is counted as the same one', () async {
    await open();
    await site.answer(Region.elsewhere);
    // Two launches there, neither answered.
    for (var i = 0; i < 2; i++) {
      quit();
      final consent = await open();
      await site.answer(Region.europe);
      expect(consent.state, ConsentState.ask);
      expect(sdk.calls, isNot(contains('forget')));
    }
    quit();
    final consent = await open();
    await site.answer(Region.elsewhere);
    expect(consent.state, ConsentState.allowed);
    expect(sdk.calls, contains('church_id grace'));
    expect(sdk.calls, isNot(contains('forget')));
  });

  test('refused on a trip to Europe: forgotten', () async {
    await open();
    await site.answer(Region.elsewhere);
    quit();
    final consent = await open();
    await site.answer(Region.europe);
    consent.choose(false);
    expect(sdk.calls.last, 'forget');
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
