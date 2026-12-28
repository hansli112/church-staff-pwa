import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/consent.dart';
import '../domain/analytics_gate.dart';

/// Overridden in main() for the web build with ANALYTICS_CONSENT=on.
final cookieConsentProvider = Provider<CookieConsent?>((ref) => null);

/// The height the cookie box covers at the bottom while it first asks.
final consentBoxProvider = NotifierProvider<ConsentBox, double>(ConsentBox.new);

class ConsentBox extends Notifier<double> {
  @override
  double build() {
    // The script says the height at once, while this is still being built.
    var first = 0.0;
    var building = true;
    ref.watch(cookieConsentProvider)?.onBox((height) {
      if (building) {
        first = height;
      } else if (ref.mounted) {
        state = height;
      }
    });
    building = false;
    return first;
  }
}

/// Lets [gate] through as [consent] decides; shut without the script.
void followConsent(CookieConsent? consent, GatedAnalytics gate) {
  if (consent == null) return gate.block();
  consent.listen(
    (state, europe, pressed) =>
        state == ConsentState.allowed ? gate.allow(europe: europe, pressed: pressed) : gate.block(),
  );
}

/// `web_first_open`, once in a browser new to the app. GA4's own
/// `first_visit` may have gone to the website, which the reports leave out.
/// A browser that used the app before this was counted already.
class WebFirstOpen {
  /// Before anything else is saved in [_prefs].
  WebFirstOpen(this._prefs) {
    if (!_prefs.containsKey(_key)) unawaited(_prefs.setString(_key, _prefs.getKeys().isEmpty ? _due : 'done'));
  }

  static const _key = 'web_first_open';
  static const _due = 'due';

  final SharedPreferences _prefs;

  /// Once it may be counted.
  void count(Analytics analytics) {
    if (_prefs.getString(_key) != _due) return;
    unawaited(_prefs.setString(_key, 'done'));
    analytics.logEvent('web_first_open');
  }
}
