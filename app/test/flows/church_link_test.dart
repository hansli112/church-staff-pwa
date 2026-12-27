import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/state/providers.dart';

import '../support/harness.dart';
import '../support/seed.dart';

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(findShown(text).last);
  await tester.pump();
  await tester.tap(findShown(text).last);
  await settle(tester);
}

Future<void> go(WidgetTester tester, String location) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
  await settle(tester);
}

Finder field(String label) => find.widgetWithText(TextField, label);

void main() {
  const link = ChurchLink(title: '主日奉獻', body: '線上奉獻與收據', url: 'https://grace.example/give');

  testWidgets('the church link sits above my services and opens in the browser', (tester) async {
    final b = seededChurch(as: staffMei)..churchLinks['grace'] = link;
    await pumpApp(tester, b);
    expect(find.text('主日奉獻'), findsOneWidget);
    expect(find.text('線上奉獻與收據'), findsOneWidget);
    final linkTop = tester.getTopLeft(find.text('主日奉獻')).dy;
    final servicesTop = tester.getTopLeft(find.text('我接下來的服事')).dy;
    expect(linkTop, lessThan(servicesTop));

    final launcher = captureLaunches();
    await tapText(tester, '主日奉獻');
    expect(launcher.opened, ['https://grace.example/give']);
  });

  testWidgets('without a church link the home page has no extra space', (tester) async {
    await pumpApp(tester, seededChurch(as: staffMei));
    expect(find.byIcon(Symbols.open_in_new_rounded), findsNothing);
    final firstSection = tester.getTopLeft(find.text('我接下來的服事')).dy;
    await pumpApp(tester, seededChurch(as: staffMei)..churchLinks['grace'] = link);
    expect(tester.getTopLeft(find.text('我接下來的服事')).dy, greaterThan(firstSection));
  });

  testWidgets('a church link shows even with no upcoming services', (tester) async {
    await pumpApp(tester, seededChurch(as: johnOnSunday, extra: const [johnOnSunday])..churchLinks['grace'] = link);
    expect(find.text('主日奉獻'), findsOneWidget);
    expect(find.text('看服事表'), findsOneWidget);
  });

  testWidgets('an admin sets, edits and removes the church link', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/me/church');
    expect(find.text('未設定'), findsOneWidget);
    await tapText(tester, '首頁連結');

    await tester.enterText(field('連結'), 'http://grace.example');
    await tapText(tester, '儲存');
    expect(find.text('請輸入標題'), findsOneWidget);
    expect(find.text('請輸入 https:// 開頭的連結'), findsOneWidget);
    expect(b.churchLinks['grace'], isNull);

    await tester.enterText(field('標題'), '主日奉獻');
    await tester.enterText(field('敘述（選填）'), '線上奉獻與收據');
    await tester.pump();
    await tester.enterText(field('連結'), 'https://grace.example/give');
    await tapText(tester, '儲存');
    expect(b.churchLinks['grace'], link);
    expect(find.text('主日奉獻'), findsOneWidget, reason: 'on its row in 教會資訊');

    await tapText(tester, '首頁連結');
    expect(tester.widget<TextField>(field('標題')).controller!.text, '主日奉獻', reason: 'filled from the saved link');
    await tester.enterText(field('標題'), '奉獻');
    await tapText(tester, '儲存');
    expect(b.churchLinks['grace']!.title, '奉獻');

    await tapText(tester, '首頁連結');
    await tapText(tester, '移除首頁連結');
    expect(b.churchLinks['grace'], isNull);
    expect(find.text('已移除首頁連結'), findsOneWidget);
    await tapText(tester, '復原');
    expect(b.churchLinks['grace']!.title, '奉獻');
  });

  testWidgets('only admins can change the church link', (tester) async {
    final b = seededChurch(as: editor);
    await pumpApp(tester, b);
    await go(tester, '/me/church');
    expect(find.text('首頁連結'), findsNothing);
    await expectLater(b.church('grace').churchLink.save(link), throwsA(anything));
  });

  testWidgets('the link that cannot be read says so on its page, and is read again', (tester) async {
    var reads = 0;
    await pumpApp(
      tester,
      seededChurch(),
      overrides: [
        churchLinkProvider.overrideWith(
          (ref) => reads++ == 0
              ? Stream.error(StateError('offline'))
              : Stream.value(const ChurchLink(title: '教會官網', url: 'https://grace.example')),
        ),
      ],
    );
    await go(tester, '/me/link');
    expect(find.text('載入失敗，請檢查網路後再試一次'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, '再試一次'));
    await settle(tester);
    expect(find.text('載入失敗，請檢查網路後再試一次'), findsNothing);
    expect(find.text('教會官網'), findsWidgets);
  });

  group('daily content source', () {
    const src = 'https://feed.example/today.json';
    const sourced = ChurchLink(title: '教會官網', url: 'https://grace.example', source: src);
    const withBody = ChurchLink(title: '教會官網', body: '願神的話成為你每日的力量', url: 'https://grace.example', source: src);

    LinkContent today({String title = '今日經文', DateTime? at}) => LinkContent(
      source: src,
      date: ChurchTimeZone.taipei.today(at ?? testNow).key,
      title: title,
      body: '耶和華是我的牧者',
      link: 'https://feed.example/today',
      fetchedAt: at ?? testNow.subtract(const Duration(hours: 3)),
    );

    testWidgets('the home page shows today’s content; a failed fetch shows the fixed link, no error', (tester) async {
      final b = seededChurch(as: staffMei)
        ..churchLinks['grace'] = withBody
        ..linkContents['grace'] = today();
      await pumpApp(tester, b);
      expect(find.text('今日經文'), findsOneWidget);
      expect(find.text('教會官網'), findsNothing);

      b.linkContents['grace'] = const LinkContent(source: src, error: LinkFetchError.http, errorStatus: 503);
      b.notify();
      await settle(tester);
      expect(find.text('今日經文'), findsNothing, reason: 'a failed fetch keeps no old content');
      expect(find.text('教會官網'), findsOneWidget);
      expect(find.text('願神的話成為你每日的力量'), findsOneWidget);
      expect(findShownContaining('對方網站'), findsNothing);
      expect(findShownContaining('沒有更新'), findsNothing);
      expect(find.widgetWithText(TextButton, '再試一次'), findsNothing);
    });

    testWidgets('until the content comes, the link as the admin set it shows, then today’s content replaces it', (
      tester,
    ) async {
      final held = Completer<void>();
      final b = seededChurch(as: staffMei)
        ..churchLinks['grace'] = withBody
        ..linkContents['grace'] = today()
        ..linkContentHeld = held;
      await pumpApp(tester, b);
      expect(find.text('我接下來的服事'), findsOneWidget, reason: 'the rest of the page is up');
      expect(find.text('教會官網'), findsOneWidget, reason: 'the card is there from the start, so nothing below it jumps');
      expect(find.text('願神的話成為你每日的力量'), findsOneWidget);
      expect(find.text('今日經文'), findsNothing);
      final servicesTop = tester.getTopLeft(find.text('我接下來的服事')).dy;

      held.complete();
      await settle(tester);
      expect(find.text('今日經文'), findsOneWidget);
      expect(find.text('教會官網'), findsNothing);
      expect(tester.getTopLeft(find.text('我接下來的服事')).dy, servicesTop);
    });

    testWidgets('if the content cannot be read, the fixed link shows without an error', (tester) async {
      final held = Completer<void>();
      final b = seededChurch(as: staffMei)
        ..churchLinks['grace'] = withBody
        ..linkContentHeld = held;
      await pumpApp(tester, b);
      held.completeError(StateError('offline'));
      await settle(tester);
      expect(find.text('願神的話成為你每日的力量'), findsOneWidget);
      expect(find.text('載入失敗，請檢查網路後再試一次'), findsNothing);
      expect(find.widgetWithText(TextButton, '再試一次'), findsNothing);
    });

    testWidgets('today’s content gives way at the church’s midnight', (tester) async {
      var now = testNow;
      final b = seededChurch(as: staffMei, clock: () => now)
        ..churchLinks['grace'] = sourced
        ..linkContents['grace'] = today();
      await pumpApp(tester, b);
      expect(find.text('今日經文'), findsOneWidget);

      // No new content arrives; only the day turns over in the church.
      now = testNow.add(const Duration(hours: 16));
      await tester.pump(const Duration(hours: 16));
      await settle(tester);
      expect(find.text('今日經文'), findsNothing);
      expect(find.text('教會官網'), findsOneWidget);
      expect(findShownContaining('來源還沒有今天的內容'), findsNothing);
    });

    testWidgets('an admin adds a source and a time; it is fetched at once', (tester) async {
      final b = seededChurch()
        ..churchLinks['grace'] = const ChurchLink(title: '教會官網', url: 'https://grace.example')
        ..linkSourceAnswers[src] = const LinkContent(source: src, title: '今日經文', body: '詩篇 23');
      await pumpApp(tester, b);
      await go(tester, '/me/link');
      expect(find.text('每天更新時間'), findsNothing, reason: 'only with a source');
      await tester.enterText(field('內容網址（JSON）'), src);
      await tester.pump();
      expect(find.text('04:30'), findsOneWidget, reason: 'the default');
      await tapText(tester, '每天更新時間');
      await tapText(tester, '05:00');
      expect(find.text('05:00'), findsOneWidget);
      await tester.ensureVisible(find.text('儲存').last);
      await tapText(tester, '儲存');
      expect(find.text('已儲存，抓到「今日經文」'), findsOneWidget);
      expect(b.churchLinks['grace']!.source, src);
      expect(b.churchLinks['grace']!.fetchMinute, 300);
      expect(b.linkSourceFetches, [src]);
      expect(find.text('內容網址（JSON）'), findsNothing, reason: 'the page closed');

      await go(tester, '/me/link');
      expect(find.textContaining('上次更新：'), findsOneWidget);
      expect(find.textContaining('10/1 09:00'), findsOneWidget);
    });

    testWidgets('undoing a removal brings the source back with the link', (tester) async {
      final b = seededChurch()
        ..churchLinks['grace'] = const ChurchLink(
          title: '教會官網',
          url: 'https://grace.example',
          source: src,
          fetchMinute: 300,
        )
        ..linkSourceAnswers[src] = const LinkContent(source: src, title: '今日經文');
      await pumpApp(tester, b);
      await go(tester, '/me/link');
      await tapText(tester, '移除首頁連結');
      expect(b.churchLinks['grace'], isNull);
      await tapText(tester, '復原');
      final back = b.churchLinks['grace']!;
      expect((back.title, back.source, back.fetchMinute), ('教會官網', src, 300));
    });

    testWidgets('a source that fails says why and stays on the page', (tester) async {
      final b = seededChurch()
        ..churchLinks['grace'] = const ChurchLink(title: '教會官網', url: 'https://grace.example')
        ..linkSourceAnswers[src] = LinkFetchError.timeout;
      await pumpApp(tester, b);
      await go(tester, '/me/link');
      await tester.enterText(field('內容網址（JSON）'), src);
      await tapText(tester, '儲存');
      expect(find.text('上次沒有抓到：對方網站 30 秒內沒有回應'), findsOneWidget);
      expect(find.text('內容網址（JSON）'), findsOneWidget);
      expect(b.churchLinks['grace']!.source, src, reason: 'saved anyway; it runs again tomorrow');
    });

    testWidgets('a source must be https', (tester) async {
      final b = seededChurch()..churchLinks['grace'] = const ChurchLink(title: '教會官網', url: 'https://grace.example');
      await pumpApp(tester, b);
      await go(tester, '/me/link');
      await tester.enterText(field('內容網址（JSON）'), 'http://feed.example');
      await tapText(tester, '儲存');
      expect(find.text('請輸入 https:// 開頭的連結'), findsOneWidget);
      expect(b.linkSourceFetches, isEmpty);
    });
  });
}
