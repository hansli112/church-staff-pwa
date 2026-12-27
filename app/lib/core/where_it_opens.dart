import 'package:flutter/foundation.dart';

/// Where this page opens, asked in one place: from the user agent (the web
/// version in a browser) or from the platform (the store app). The login
/// page, the way out of a built-in browser and the add-to-home-screen guide
/// all ask here, so a browser or platform they must tell apart changes one
/// file.

/// [userAgent] is an iPhone, iPad or iPod (an iPad asking for the desktop
/// site says `Macintosh`: see `isHomeIpad`).
bool isIosUserAgent(String userAgent) => RegExp('iPhone|iPad|iPod').hasMatch(userAgent);

/// [userAgent] is an Android phone or tablet.
bool isAndroidUserAgent(String userAgent) => userAgent.contains('Android');

/// [userAgent] says it is an Android WebView (`; wv`): another app's page.
bool isAndroidWebView(String userAgent) => RegExp(r';\s*wv\b').hasMatch(userAgent);

/// Whether the app runs on iOS or macOS ([web]: in a browser, on neither).
bool isApplePlatform(TargetPlatform platform, {required bool web}) =>
    !web && (platform == TargetPlatform.iOS || platform == TargetPlatform.macOS);

/// Whether the app runs as the Android app, not in a browser.
bool isAndroidApp(TargetPlatform platform, {required bool web}) => !web && platform == TargetPlatform.android;

/// Whether this is a phone's or tablet's browser, where a picture goes to the
/// share sheet. Safari only opens it right after a tap, so the picture is
/// drawn before.
bool isPhoneBrowser(TargetPlatform platform, {required bool web}) =>
    web && (platform == TargetPlatform.iOS || platform == TargetPlatform.android);

/// This app is the iOS or macOS app, which signs in with Apple natively.
bool get runsOnApple => isApplePlatform(defaultTargetPlatform, web: kIsWeb);

/// This app is the Android app, whose sign-in pages open in a browser tab.
bool get runsOnAndroidApp => isAndroidApp(defaultTargetPlatform, web: kIsWeb);
