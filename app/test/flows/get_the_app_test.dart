import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/features/auth/in_app_browser.dart';
import 'package:martha/state/session.dart';
import 'package:martha/state/web_page.dart';

import '../support/harness.dart';
import '../support/seed.dart';
import '../support/telemetry.dart';
import 'add_to_home_test.dart' show android, iphone, line, mac;

/// Instagram's own browser on an iPhone: no `Safari/`.
const instagram =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) '
    'Mobile/22H31 Instagram 400.0.0.21.89 (iPhone15,2; iOS 18_7; zh_TW; zh-Hant; scale=3.00; 1179x2556)';

/// Facebook's own browser on Android: a WebView.
const facebook =
    'Mozilla/5.0 (Linux; Android 14; SM-A546E Build/UP1A.231005.007; wv) AppleWebKit/537.36 (KHTML, like Gecko) '
    'Version/4.0 Chrome/129.0.6668.100 Mobile Safari/537.36 [FB_IAB/FB4A;FBAV/480.0.0.40.109;]';

/// A built-in browser on an iPhone that does not say whose (Threads, …).
const unnamedIos =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148';

/// No text cut short or out of a 390-wide phone's screen.
void expectNothingCut(WidgetTester tester) {
  for (final e in find.byType(RichText).evaluate()) {
    final p = e.renderObject! as RenderParagraph;
    if (!p.attached || !p.hasSize) continue;
    expect(p.didExceedMaxLines, isFalse, reason: p.text.toPlainText());
    final box = MatrixUtils.transformRect(p.getTransformTo(null), Offset.zero & p.size);
    expect(box.left, greaterThanOrEqualTo(0), reason: p.text.toPlainText());
    expect(box.right, lessThanOrEqualTo(390.5), reason: p.text.toPlainText());
  }
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(findShown(text).last);
  await settle(tester);
}

/// 恩典堂, taking requests to join, with the invite WELCOME26.
MemoryBackend graceInviting() {
  final b = MemoryBackend(clock: testClock)..auth.googleAccount = 'new@gmail.com';
  b.addChurch('恩典堂', id: 'grace');
  b.addMember('grace', const Member(uid: 'admin', name: '牧師', role: Role.admin));
  b.invites['WELCOME26'] = Invite(
    code: 'WELCOME26',
    churchId: 'grace',
    churchName: '恩典堂',
    expiresAt: testNow.add(const Duration(days: 7)),
  );
  return b;
}

/// Opens [location] on [userAgent], signed out.
Future<void> open(
  WidgetTester tester,
  MemoryBackend b,
  String userAgent,
  String location, {
  List<Override> overrides = const [],
}) async {
  await pumpApp(tester, b, overrides: [userAgentProvider.overrideWithValue(userAgent), ...overrides]);
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
  await settle(tester);
}

void main() {
  testWidgets('an invite link on an iPhone’s browser offers the app first', (tester) async {
    final launches = captureLaunches();
    await open(tester, graceInviting(), iphone, '/c/grace/join/WELCOME26?openExternalBrowser=1');
    expect(findShown('邀請你加入〈恩典堂〉'), findsOneWidget);
    expect(findShown('裝好後，再點一次邀請連結'), findsOneWidget);
    expect(find.text('使用 Google 登入'), findsNothing, reason: 'the app first');

    await tapText(tester, '從 App Store 下載');
    expect(launches.opened.single, 'https://apps.apple.com/app/id6823826952');
  });

  testWidgets('用網頁版 goes on to join here, and is not asked again', (tester) async {
    final b = graceInviting();
    await open(tester, b, iphone, '/c/grace/join/WELCOME26');
    await tapText(tester, '用網頁版');
    expect(findShown('受邀加入〈恩典堂〉'), findsOneWidget);
    await tapText(tester, '使用 Google 登入');
    expect(find.text('從 App Store 下載'), findsNothing, reason: 'chosen already, on this phone');
    expect(findShown('加入'), findsWidgets);
  });

  testWidgets('a church URL on an Android phone offers Google Play', (tester) async {
    final launches = captureLaunches();
    await open(tester, graceInviting(), android, '/c/grace');
    expect(findShown('恩典堂'), findsOneWidget);
    expect(findShown('裝好後，再點一次教會網址'), findsOneWidget);
    await tapText(tester, '從 Google Play 下載');
    expect(launches.opened.single, 'https://play.google.com/store/apps/details?id=app.marthasit');
  });

  for (final (where, ua, overrides) in [
    ('a computer', mac, <Override>[]),
    ('the app itself', '', <Override>[]),
    ('the page on the home screen', iphone, [standaloneProvider.overrideWithValue(true)]),
  ]) {
    testWidgets('on $where, an invite link goes straight to signing in', (tester) async {
      await open(tester, graceInviting(), ua, '/c/grace/join/WELCOME26', overrides: overrides);
      expect(find.text('使用 Google 登入'), findsOneWidget);
    });
  }

  testWidgets('signed in on a phone’s browser, an invite to another church still offers the app', (tester) async {
    final b = seededChurch();
    b.addChurch('希望堂', id: 'hope');
    b.invites['HOPE2026'] = Invite(
      code: 'HOPE2026',
      churchId: 'hope',
      churchName: '希望堂',
      expiresAt: testNow.add(const Duration(days: 7)),
    );
    await open(tester, b, android, '/c/hope/join/HOPE2026');
    expect(findShown('邀請你加入〈希望堂〉'), findsOneWidget);
    await tapText(tester, '用網頁版');
    expect(findShown('加入'), findsWidgets);
    expect(find.text('從 Google Play 下載'), findsNothing);
  });

  group('GA4', () {
    testWidgets('the page offering the app is /get-app, not /login; its buttons are counted', (tester) async {
      captureLaunches();
      final telemetry = RecordingTelemetry();
      await pumpApp(
        tester,
        graceInviting(),
        overrides: [userAgentProvider.overrideWithValue(iphone), telemetryProvider.overrideWithValue(telemetry)],
      );
      telemetry.screens.clear(); // the app's own start
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/c/grace/join/WELCOME26');
      await settle(tester);
      expect(telemetry.screens, ['/get-app'], reason: 'not /login, where it used to be');

      await tapText(tester, '從 App Store 下載');
      expect(telemetry.named('get_app'), [
        {'store': 'appStore', 'page': 'get_app'},
      ]);

      await tapText(tester, '用網頁版');
      expect(telemetry.named('use_web'), [
        {'via': 'button'},
      ]);
      expect(telemetry.screens.last, '/login');
      expect(telemetry.named('in_app_browser'), isEmpty, reason: 'Safari is a browser of its own');
    });
  });

  group('in an app’s built-in browser', () {
    test('which ones: named, an Android WebView, an iPhone page with no Safari', () {
      for (final ua in [instagram, facebook, unnamedIos, line]) {
        expect(isInAppBrowser(ua, standalone: false), isTrue, reason: ua);
      }
      for (final ua in [iphone, android, mac, '']) {
        expect(isInAppBrowser(ua, standalone: false), isFalse, reason: ua);
      }
      expect(isInAppBrowser(unnamedIos, standalone: true), isFalse, reason: 'the page on the home screen');
    });

    testWidgets('on an iPhone, an invite shows how to open it in Safari, not 用網頁版 or Google', (tester) async {
      final telemetry = RecordingTelemetry();
      final b = graceInviting();
      await open(
        tester,
        b,
        instagram,
        '/c/grace/join/WELCOME26?openExternalBrowser=1',
        overrides: [telemetryProvider.overrideWithValue(telemetry)],
      );
      expect(findShown('邀請你加入〈恩典堂〉'), findsOneWidget);
      expect(findShown('從 App Store 下載'), findsOneWidget);
      expect(findShown('要用網頁版，請改用 Safari 打開'), findsOneWidget);
      expect(findShown('點右上角「⋯」'), findsOneWidget);
      expect(findShown('選「在外部瀏覽器開啟」'), findsOneWidget);
      expect(find.text('用網頁版'), findsNothing);
      expect(find.text('使用 Google 登入'), findsNothing);
      expect(find.text('用 Chrome 打開'), findsNothing, reason: 'an iPhone');
      expect(telemetry.named('in_app_browser'), [
        {'app': 'Instagram', 'os': 'ios'},
      ]);

      final out = captureOutbox(tester);
      await tapText(tester, '複製連結');
      expect(out.copied.single, endsWith('/c/grace/join/WELCOME26?openExternalBrowser=1'));
      expect(telemetry.named('open_outside'), [
        {'method': 'copy'},
      ]);

      await tapText(tester, '在這裡用 email 登入');
      expect(find.byType(TextFormField), findsNWidgets(2), reason: 'straight to the email form');
      expect(telemetry.named('use_web'), [
        {'via': 'email'},
      ]);
      expect(telemetry.screens.last, '/login');

      await tester.tap(find.byType(BackButton));
      await settle(tester);
      expect(find.text('使用 Google 登入'), findsNothing, reason: 'still in Instagram');
      expect(findShown('要用網頁版，請改用 Safari 打開'), findsOneWidget);
      expect(telemetry.named('in_app_browser'), hasLength(1), reason: 'once a page load');
    });

    testWidgets('on Android, 用 Chrome 打開 opens the invite in Chrome', (tester) async {
      final launches = captureLaunches();
      await open(tester, graceInviting(), facebook, '/c/grace/join/WELCOME26?openExternalBrowser=1');
      expect(findShown('從 Google Play 下載'), findsOneWidget);
      expect(findShown('要用網頁版，請改用 Chrome 打開'), findsOneWidget);
      expect(find.text('點右上角「⋯」'), findsNothing);
      await tapText(tester, '用 Chrome 打開');
      final opened = Uri.parse(launches.opened.single);
      expect(opened.scheme, 'intent');
      expect(launches.opened.single, contains('/c/grace/join/WELCOME26?openExternalBrowser=1#Intent;scheme=https;'));
      expect(launches.opened.single, contains('package=com.android.chrome;'));
      expect(
        launches.opened.single,
        contains('S.browser_fallback_url=${Uri.encodeComponent('https://')}'),
        reason: 'without Chrome, the page itself',
      );
      expect(launches.windows.single, '_self', reason: 'a new window would not reach Chrome');
    });

    testWidgets('the sign-in page offers the app and the way out, and email; not Google', (tester) async {
      await open(tester, MemoryBackend(clock: testClock), unnamedIos, '/home');
      expect(findShown('從 App Store 下載'), findsOneWidget);
      expect(findShown('要用網頁版，請改用 Safari 打開'), findsOneWidget);
      expect(find.text('使用 Google 登入'), findsNothing);
      expect(findShown('用 email 登入'), findsOneWidget);
    });

    testWidgets('a 390-wide phone shows every word of it', (tester) async {
      final b = graceInviting();
      b.invites['LONG2026'] = Invite(
        code: 'LONG2026',
        churchId: 'grace',
        churchName: '台北復興崗浸信會恩典堂',
        expiresAt: testNow.add(const Duration(days: 7)),
      );
      for (final (ua, link) in [
        (instagram, '/c/grace/join/LONG2026'),
        (facebook, '/c/grace/join/LONG2026'),
        (instagram, '/home'),
        (facebook, '/home'),
        (iphone, '/home'),
      ]) {
        await open(tester, b, ua, link);
        tester.view.physicalSize = const Size(390 * 3, 852 * 3);
        await settle(tester);
        expectNothingCut(tester);
      }
    });
  });

  group('the sign-in page on a phone’s browser', () {
    testWidgets('offers the app first, the web’s sign-in under it', (tester) async {
      captureLaunches();
      final telemetry = RecordingTelemetry();
      await open(
        tester,
        MemoryBackend(clock: testClock),
        iphone,
        '/home',
        overrides: [telemetryProvider.overrideWithValue(telemetry)],
      );
      expect(telemetry.screens.last, '/login');
      final download = findShown('從 App Store 下載');
      expect(download, findsOneWidget);
      expect(findShown('手機上請用 App'), findsOneWidget);
      expect(findShown('或在網頁登入'), findsOneWidget);
      expect(
        tester.getTopLeft(download).dy,
        lessThan(tester.getTopLeft(find.text('使用 Google 登入')).dy),
        reason: 'the app above',
      );
      expect(find.text('複製連結'), findsNothing, reason: 'Safari, not a built-in browser');
      await tapText(tester, '從 App Store 下載');
      expect(telemetry.named('get_app'), [
        {'store': 'appStore', 'page': 'login'},
      ]);
    });

    testWidgets('on a computer, only signing in', (tester) async {
      await open(tester, MemoryBackend(clock: testClock), mac, '/home');
      expect(find.text('從 App Store 下載'), findsNothing);
      expect(find.text('從 Google Play 下載'), findsNothing);
      expect(find.text('或在網頁登入'), findsNothing);
      expect(find.text('使用 Google 登入'), findsOneWidget);
    });
  });
}
