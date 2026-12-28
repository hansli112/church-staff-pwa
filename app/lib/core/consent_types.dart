/// What the page's cookie consent script decided (landing/consent.js):
/// count, ask first, or do not count.
enum ConsentState { allowed, ask, denied }

/// The script, as the web app talks to it (#306). Null where there is none:
/// the store apps, and a build without ANALYTICS_CONSENT=on.
abstract interface class CookieConsent {
  /// Calls [changed] with what is decided, now if it is, and at each change.
  /// [europe]: the church ID stays out of what is counted. [pressed]: the
  /// choice was just made.
  void listen(void Function(ConsentState state, bool europe, bool pressed) changed);

  /// Calls [changed] with the height the first ask covers at the bottom of
  /// the page; 0 when it is not up.
  void onBox(void Function(double height) changed);

  /// Shows the box in the language of [tag] (`zh-Hant`, `de`, …).
  void speak(String tag);

  /// Lifts the box [px] above the bottom, over the tab bar.
  void place(double px);

  /// The box again, with what is chosen ticked: 「Cookie 設定」.
  void open();
}
