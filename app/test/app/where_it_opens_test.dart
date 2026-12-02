import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/where_it_opens.dart';
import 'package:martha/features/auth/in_app_browser.dart';
import 'package:martha/features/church/home_browser.dart';

void main() {
  const iphoneSafari =
      'Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.7 Mobile/15E148 Safari/604.1';
  const iphoneThreads =
      'Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148';
  const ipad =
      'Mozilla/5.0 (iPad; CPU OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.7 Mobile/15E148 Safari/604.1';
  const androidChrome =
      'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/129.0 Mobile Safari/537.36';
  const androidWebView =
      'Mozilla/5.0 (Linux; Android 14; Pixel 8 Build/AP2A; wv) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/129.0 Mobile Safari/537.36';
  const mac =
      'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.7 Safari/605.1.15';

  test('every question about a user agent is answered by one table', () {
    // (user agent, iOS, Android, Android WebView, a built-in browser, add-to-home platform)
    final rows = <(String, bool, bool, bool, bool, AddToHome?)>[
      (iphoneSafari, true, false, false, false, AddToHome.ios),
      (iphoneThreads, true, false, false, true, AddToHome.ios),
      (ipad, true, false, false, false, AddToHome.ios),
      (androidChrome, false, true, false, false, AddToHome.android),
      (androidWebView, false, true, true, true, AddToHome.android),
      (mac, false, false, false, false, null),
      ('', false, false, false, false, null),
    ];
    for (final (ua, ios, android, webView, builtIn, home) in rows) {
      expect(isIosUserAgent(ua), ios, reason: ua);
      expect(isAndroidUserAgent(ua), android, reason: ua);
      expect(isAndroidWebView(ua), webView, reason: ua);
      expect(isInAppBrowser(ua, standalone: false), builtIn, reason: ua);
      expect(addToHomeFor(ua, standalone: false, touchPoints: 0), home, reason: ua);
      expect(isInAppBrowser(ua, standalone: true), isFalse, reason: 'the page on the home screen: $ua');
      if (webView) expect(homeBrowserFor(ua, home!), HomeBrowser.inApp, reason: ua);
    }
  });

  test('the platform asks: the store app on iOS, macOS or Android; never the web', () {
    for (final p in TargetPlatform.values) {
      final apple = p == TargetPlatform.iOS || p == TargetPlatform.macOS;
      expect(isApplePlatform(p, web: false), apple, reason: '$p');
      expect(isApplePlatform(p, web: true), isFalse, reason: '$p on the web');
      expect(isAndroidApp(p, web: false), p == TargetPlatform.android, reason: '$p');
      expect(isAndroidApp(p, web: true), isFalse, reason: '$p on the web');
    }
  });

  test('the running platform is the one the test runs as', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(runsOnApple, isTrue);
    expect(runsOnAndroidApp, isFalse);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(runsOnApple, isFalse);
    expect(runsOnAndroidApp, isTrue);
    debugDefaultTargetPlatformOverride = null;
  });
}
