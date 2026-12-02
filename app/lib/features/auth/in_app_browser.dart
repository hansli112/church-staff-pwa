import '../../core/where_it_opens.dart';

/// The app whose built-in browser [userAgent] is: Google's sign-in policy
/// turns such browsers away (403 disallowed_useragent), and on an iPhone
/// they cannot add the page to the home screen. Null for a browser of its
/// own, and for a built-in browser that does not say whose it is.
String? inAppBrowser(String userAgent) {
  if (RegExp(r'\bLine/').hasMatch(userAgent)) return 'LINE';
  if (RegExp(r'FBAN|FBAV|FB_IAB').hasMatch(userAgent)) return 'Facebook';
  if (RegExp(r'\bInstagram\b').hasMatch(userAgent)) return 'Instagram';
  return null;
}

/// [userAgent] is an app's built-in browser, named ([inAppBrowser]) or not:
/// Android's WebView says `; wv`; on an iPhone or iPad, every browser of its
/// own (Safari, Chrome, Firefox, Edge) says `Safari/`, and a WKWebView in
/// another app (Threads, …) does not. Nor does the page opened from the
/// home screen, which is [standalone].
bool isInAppBrowser(String userAgent, {required bool standalone}) {
  if (standalone) return false;
  if (inAppBrowser(userAgent) != null) return true;
  if (isAndroidUserAgent(userAgent)) return isAndroidWebView(userAgent);
  return isIosUserAgent(userAgent) && !userAgent.contains('Safari/');
}

/// The page in Chrome, from an Android app's built-in browser: an intent
/// for Chrome to open it, or [page] itself, where it is, without Chrome
/// (https://developer.chrome.com/docs/android/intents).
Uri openInChrome(Uri page) => Uri.parse(
  'intent://${page.authority}${page.path}${page.hasQuery ? '?${page.query}' : ''}'
  '#Intent;scheme=${page.scheme};package=com.android.chrome;'
  'S.browser_fallback_url=${Uri.encodeComponent(page.toString())};end',
);
