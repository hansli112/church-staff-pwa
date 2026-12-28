import 'package:flutter_test/flutter_test.dart';
import 'package:martha/state/app_build.dart';

void main() {
  test('a Google Play link from the web app names itself in the referrer', () {
    final link = AppStore.googlePlay.fromWeb('banner');
    expect(link.host, 'play.google.com');
    expect(link.queryParameters['id'], 'app.marthasit');
    expect(Uri.splitQueryString(link.queryParameters['referrer']!), {
      'utm_source': 'marthasit.com',
      'utm_medium': 'web_app',
      'utm_campaign': 'banner',
    });
  });

  test('an App Store link from the web app names its campaign', () {
    final link = AppStore.appStore.fromWeb('banner');
    expect(link.host, 'apps.apple.com');
    expect(link.path, endsWith('/id6823826952'));
    expect(link.queryParameters['ct'], 'web_app');
  });
}
