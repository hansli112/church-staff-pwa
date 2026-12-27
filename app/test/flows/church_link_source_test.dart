import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/domain/models.dart';

import '../support/harness.dart';
import '../support/seed.dart';

void main() {
  const source = 'https://feed.example/today.json';
  const link = ChurchLink(title: '固定標題', url: 'https://grace.example', source: source);
  const failed = LinkContent(source: source, error: LinkFetchError.notToday);

  testWidgets('來源沒有今天的內容時首頁照管理員設定顯示，不出現原因和再試一次，抓到後換上', (tester) async {
    final b = seededChurch()
      ..churchLinks['grace'] = const ChurchLink(
        title: '固定標題',
        body: '願神的話成為你每日的力量',
        url: 'https://grace.example',
        source: source,
      )
      ..linkContents['grace'] = failed;
    await pumpApp(tester, b);
    expect(find.text('固定標題'), findsOneWidget);
    expect(find.text('願神的話成為你每日的力量'), findsOneWidget);
    expect(findShownContaining('來源還沒有今天的內容'), findsNothing);
    expect(find.widgetWithText(TextButton, '再試一次'), findsNothing);

    b.linkContents['grace'] = LinkContent(
      source: source,
      date: ChurchTimeZone.taipei.today(testNow).key,
      title: '今日經文',
      body: '詩篇 23',
      link: 'https://feed.example/1001',
      fetchedAt: testNow,
    );
    b.notify();
    await settle(tester);
    expect(find.text('今日經文'), findsOneWidget);
    expect(find.text('固定標題'), findsNothing);
  });

  testWidgets('管理員在設定頁立即更新已儲存的來源，不覆寫尚未儲存的欄位', (tester) async {
    final b = seededChurch()
      ..churchLinks['grace'] = link
      ..linkContents['grace'] = failed;
    await pumpApp(tester, b);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me/link');
    await settle(tester);
    expect(find.textContaining('來源還沒有今天的內容'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, '標題'), '還沒儲存的標題');
    b.linkSourceAnswers[source] = const LinkContent(
      source: source,
      title: '今日經文',
      body: '',
      link: 'https://feed.example/1001',
    );
    await tester.tap(find.text('立即更新'));
    await settle(tester);
    expect(find.textContaining('上次更新'), findsOneWidget);
    expect(b.churchLinks['grace'], link, reason: 'retry fetches; it saves nothing typed here');
    expect(find.widgetWithText(TextField, '還沒儲存的標題'), findsOneWidget);
  });

  testWidgets('一般同工沒有今天的內容時也只看到管理員設定的連結', (tester) async {
    final b = seededChurch(as: staffMei)
      ..churchLinks['grace'] = link
      ..linkContents['grace'] = failed;
    await pumpApp(tester, b);
    expect(find.text('固定標題'), findsOneWidget);
    expect(findShownContaining('來源還沒有今天的內容'), findsNothing);
    expect(find.widgetWithText(TextButton, '再試一次'), findsNothing);
  });
}
