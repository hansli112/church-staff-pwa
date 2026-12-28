import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/consent_types.dart';
import '../core/region.dart';
import '../domain/analytics_gate.dart';

/// Overridden in main() for the store apps whose project has a region site
/// (Env.regionSite); null counts without asking, or is the web, which has
/// its page's cookie box (state/consent.dart).
final appConsentProvider = Provider<AppConsent?>((ref) => null);

// As landing/consent.js keeps it.
const _choiceKey = 'analyticsConsent';

/// One more only when what is counted, or why, changes: all asked again.
const _version = 1;
const _holds = Duration(days: 180);

/// The [Region] last known: europe or elsewhere.
const _regionKey = 'analyticsRegion';

/// Whether the SDK was ever turned off, for [countAgain].
const _offKey = 'analyticsOff';

/// What was chosen on this phone, while it holds.
bool? _readChoice(SharedPreferences prefs, DateTime now) {
  try {
    final kept = jsonDecode(prefs.getString(_choiceKey)!) as Map<String, dynamic>;
    if (kept['v'] != _version) return null;
    final ranOut = now.difference(DateTime.parse(kept['at'] as String)) >= _holds;
    return switch (kept['choice']) {
      'granted' when !ranOut => true,
      'denied' when !ranOut || prefs.getString(_regionKey) == Region.elsewhere.name => false,
      _ => null,
    };
  } catch (_) {
    return null;
  }
}

/// Whether a store app may count how it is used (#311), by the rules of the
/// web's landing/consent.js: in Europe only once agreed to, elsewhere as
/// ever. The choice is this phone's, whoever signs in, and holds 180 days;
/// a refusal outside Europe, where nobody would be asked again, for good.
///
/// Until it is known where the phone is, nothing is counted. Known once not
/// to be in Europe, it counts at the next launch without waiting.
class AppConsent extends ChangeNotifier {
  AppConsent({required this._prefs, required this._region, this._clock = DateTime.now}) {
    _choice = _read();
    _settle();
    if (_choice != false) unawaited(_look());
  }

  static const _stale = Duration(days: 1);
  static const _lookAgain = Duration(minutes: 1);

  /// How many look-ups in a row may miss the region site, with a network
  /// there, before it is taken as not to be told. Each counts only
  /// [_lookAgain] or more after the one before, so it takes two minutes at
  /// least, and changing networks, signing in to a Wi-Fi or going back and
  /// forth between apps does not bring the question up. Kept over launches,
  /// as most are shorter.
  static const _misses = 3;
  static const _missedKey = 'analyticsRegionMissed';

  /// When the last one counted, in milliseconds since the epoch.
  static const _missedAtKey = 'analyticsRegionMissedAt';

  final SharedPreferences _prefs;
  final Future<Region> Function() _region;
  final DateTime Function() _clock;

  /// What was chosen, while it holds.
  bool? _choice;

  /// When the region was last told, since the app started.
  DateTime? _told;

  /// Whether it is not to be told, so it is asked as in Europe.
  bool _untold = false;
  bool _looking = false;
  bool _disposed = false;
  Timer? _again;

  /// Null until it is decided.
  ConsentState? get state => _state;
  ConsentState? _state;

  /// The choice was just made, in the change being told.
  bool get pressed => _pressed;
  bool _pressed = false;

  /// What the phone is counted by goes, in the change being told: a refusal
  /// was just pressed, or it was found in Europe before it was known to be
  /// anywhere else. Not on a trip there, nor when only taken to be there: the
  /// same phone would come back as a new one.
  bool get forgets => _forgets;
  bool _forgets = false;

  /// In Europe, or not known to be elsewhere: the church's ID stays out of
  /// what is counted.
  bool get maybeInEurope => _prefs.getString(_regionKey) != Region.elsewhere.name;

  /// Whether 關於 has the switch: in Europe, and wherever a choice was made.
  bool get offered => maybeInEurope || _choice != null;

  /// 同意 or 不同意, in the sheet or by the switch.
  void choose(bool agreed) {
    _choice = agreed;
    unawaited(
      _prefs.setString(
        _choiceKey,
        jsonEncode({
          'v': _version,
          'choice': agreed ? 'granted' : 'denied',
          'at': _clock().toUtc().toIso8601String(),
        }),
      ),
    );
    _settle(pressed: true, forgets: !agreed);
    if (agreed && _told == null) unawaited(_look());
  }

  /// The app is in front again: a choice may have run out meanwhile, a
  /// region not told before may be now, and one told a day ago be another.
  void resumed() {
    final ranOut = _choice != null && _read() == null;
    if (ranOut) {
      _choice = null;
      _told = null;
      _untold = false;
      _settle();
    }
    final told = _told;
    if (_choice != false && (told == null || _clock().difference(told) >= _stale)) unawaited(_look());
  }

  bool? _read() => _readChoice(_prefs, _clock());

  Future<void> _look() async {
    if (_looking) return;
    _looking = true;
    _again?.cancel();
    final region = await _region();
    _looking = false;
    if (_disposed) return;
    var firstInEurope = false;
    switch (region) {
      case Region.europe || Region.elsewhere:
        _told = _clock();
        firstInEurope = region == Region.europe && _prefs.getString(_regionKey) == null;
        unawaited(_prefs.setString(_regionKey, region.name));
        unawaited(_prefs.remove(_missedKey));
        unawaited(_prefs.remove(_missedAtKey));
        // A refusal that ran out holds on outside Europe.
        _choice ??= _read();
      case Region.unknown:
        _untold = true;
      case Region.unreachable:
        _countMiss() < _misses ? _lookLater() : _untold = true;
      case Region.offline:
        _lookLater();
    }
    _settle(forgets: firstInEurope && _choice == null);
  }

  /// How many misses there are now.
  int _countMiss() {
    final missed = _prefs.getInt(_missedKey) ?? 0;
    final now = _clock().millisecondsSinceEpoch;
    final since = now - (_prefs.getInt(_missedAtKey) ?? 0);
    // Below zero the clock was set back: counted, or none would be until it
    // is that late again.
    if (since >= 0 && since < _lookAgain.inMilliseconds) return missed;
    unawaited(_prefs.setInt(_missedKey, missed + 1));
    unawaited(_prefs.setInt(_missedAtKey, now));
    return missed + 1;
  }

  void _lookLater() {
    if (_choice != false) _again = Timer(_lookAgain, _look);
  }

  void _settle({bool pressed = false, bool forgets = false}) {
    _state = switch (_choice) {
      true => ConsentState.allowed,
      false => ConsentState.denied,
      null when !maybeInEurope => ConsentState.allowed,
      // Kept from before, it may have moved on: looked up first.
      null when _told != null || _untold => ConsentState.ask,
      null => null,
    };
    if (_state != ConsentState.allowed) unawaited(_prefs.setBool(_offKey, true));
    _pressed = pressed;
    _forgets = forgets;
    notifyListeners();
    _pressed = _forgets = false;
  }

  @override
  void dispose() {
    _disposed = true;
    _again?.cancel();
    super.dispose();
  }
}

/// Counting without asking (Env.regionSite null) on a phone a version that
/// asked had turned off: the native SDK keeps that over launches and
/// updates, so [enable] turns it on again. Not over a refusal that holds;
/// and a phone never turned off is left alone.
Future<void> countAgain(
  SharedPreferences prefs,
  Future<void> Function() enable, {
  DateTime Function() clock = DateTime.now,
}) async {
  if (prefs.getBool(_offKey) != true || _readChoice(prefs, clock()) == false) return;
  await enable();
  await prefs.remove(_offKey);
}

/// Lets [gate] through as [consent] decides, now and at each change.
void followAppConsent(AppConsent consent, GatedAnalytics gate) {
  void follow() {
    switch (consent.state) {
      case null:
        gate.hold();
      case ConsentState.allowed:
        gate.allow(europe: consent.maybeInEurope, pressed: consent.pressed);
      case ConsentState.ask || ConsentState.denied:
        gate.block(forget: consent.forgets);
    }
  }

  consent.addListener(follow);
  follow();
}
