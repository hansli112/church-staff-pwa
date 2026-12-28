import 'package:flutter_test/flutter_test.dart';
import 'package:martha/state/consent.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/consent.dart';

Future<SharedPreferences> browser(Map<String, Object> saved) async {
  SharedPreferences.setMockInitialValues(saved);
  return SharedPreferences.getInstance();
}

void main() {
  test('a browser new to the app counts web_first_open once, when first allowed', () async {
    final prefs = await browser({});
    final sdk = RecordingAnalytics();
    final first = WebFirstOpen(prefs);
    // Closed before agreeing, opened again after things were saved.
    await prefs.setString('shownLanguage', 'de');
    final again = WebFirstOpen(prefs);
    again.count(sdk);
    again.count(sdk);
    first.count(sdk);
    expect(sdk.calls, ['event web_first_open']);
  });

  test('a browser that used the app before is not new', () async {
    final prefs = await browser({'shownLanguage': 'zh-Hant'});
    final sdk = RecordingAnalytics();
    WebFirstOpen(prefs).count(sdk);
    expect(sdk.calls, isEmpty);
  });
}
