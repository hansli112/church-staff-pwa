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

/// Whether a store app may count how it is used (#311), by the rules of the
/// web's landing/consent.js: in Europe only once agreed to, elsewhere as
/// ever. The choice is this phone's, whoever signs in, and holds 180 days.
///
/// Until it is known where the phone is, nothing is counted. Known once not
/// to be in Europe, it counts at the next launch without waiting.
class AppConsent extends ChangeNotifier {
  AppConsent({required this._prefs, required this._region, this._clock = DateTime.now}) {
    _choice = _read();
    _settle();
    if (_choice != false) unawaited(_look());
  }

  // As landing/consent.js keeps it.
  static const _choiceKey = 'analyticsConsent';

  /// One more only when what is counted, or why, changes: all asked again.
  static const _version = 1;
  static const _holds = Duration(days: 180);

  /// The [Region] last known: europe or elsewhere.
  static const _regionKey = 'analyticsRegion';

  static const _stale = Duration(days: 1);
  static const _lookAgain = Duration(minutes: 1);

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

  /// In Europe, or not known to be elsewhere: the church's ID stays out of
  /// what is counted.
  bool get europe => _prefs.getString(_regionKey) != Region.elsewhere.name;

  /// Known to be in Europe, not only taken to be.
  bool get inEurope => _prefs.getString(_regionKey) == Region.europe.name;

  /// Whether 關於 has the switch: in Europe, and wherever a choice was made.
  bool get offered => europe || _choice != null;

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
    _settle(pressed: true);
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

  bool? _read() {
    try {
      final kept = jsonDecode(_prefs.getString(_choiceKey)!) as Map<String, dynamic>;
      if (kept['v'] != _version || _clock().difference(DateTime.parse(kept['at'] as String)) >= _holds) return null;
      return switch (kept['choice']) {
        'granted' => true,
        'denied' => false,
        _ => null,
      };
    } catch (_) {
      return null;
    }
  }

  Future<void> _look() async {
    if (_looking) return;
    _looking = true;
    _again?.cancel();
    final region = await _region();
    _looking = false;
    if (_disposed) return;
    switch (region) {
      case Region.europe || Region.elsewhere:
        _told = _clock();
        unawaited(_prefs.setString(_regionKey, region.name));
      case Region.unknown:
        _untold = true;
      case Region.offline:
        _again = Timer(_lookAgain, _look);
    }
    _settle();
  }

  void _settle({bool pressed = false}) {
    _state = switch (_choice) {
      true => ConsentState.allowed,
      false => ConsentState.denied,
      null when !europe => ConsentState.allowed,
      // Kept from before, it may have moved on: looked up first.
      null when _told != null || _untold => ConsentState.ask,
      null => null,
    };
    _pressed = pressed;
    notifyListeners();
    _pressed = false;
  }

  @override
  void dispose() {
    _disposed = true;
    _again?.cancel();
    super.dispose();
  }
}

/// Lets [gate] through as [consent] decides, now and at each change.
void followAppConsent(AppConsent consent, GatedAnalytics gate) {
  void follow() {
    switch (consent.state) {
      case null:
        gate.hold();
      case ConsentState.allowed:
        gate.allow(europe: consent.europe, pressed: consent.pressed);
      // Taken to be Europe only for want of an answer, the phone may be
      // anywhere: what it was counted by stays.
      case ConsentState.ask:
        gate.block(forget: consent.inEurope);
      case ConsentState.denied:
        gate.block(forget: consent.pressed);
    }
  }

  consent.addListener(follow);
  follow();
}
