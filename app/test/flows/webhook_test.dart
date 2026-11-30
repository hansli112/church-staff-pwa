import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/domain/models.dart';

import '../support/harness.dart';
import '../support/seed.dart';

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(findShown(text).last);
  await settle(tester);
}

Future<void> go(WidgetTester tester, String location) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
  await settle(tester);
}

Finder field(String label) => find.widgetWithText(TextField, label);

const hook = 'https://n8n.example/webhook/abc';

void main() {
  testWidgets('an admin sets up a webhook with only its URL; the secret is made on saving', (tester) async {
    final b = seededChurch();
    final launches = captureLaunches();
    await pumpApp(tester, b);
    await go(tester, '/me/church');
    await tapText(tester, '串接其他系統');
    expect(find.text('Webhook'), findsOneWidget, reason: 'under the title');
    expect(find.textContaining('密鑰'), findsNothing, reason: 'nothing asked about a secret');

    await tapText(tester, '設定教學');
    expect(launches.opened.single.toString(), contains('/blog/webhook/?'));

    await tester.enterText(field('Webhook 網址'), 'http://n8n.example');
    await tapText(tester, '儲存');
    expect(find.text('請輸入 https:// 開頭的網址'), findsOneWidget);

    await tester.enterText(field('Webhook 網址'), hook);
    await tapText(tester, '服事表異動');
    await tapText(tester, '儲存');
    expect(b.webhooks['grace'], const WebhookSettings(url: hook, calendar: true, roster: false));
    final secret = b.webhookSecrets['grace']!;
    expect(secret, startsWith('whsec_'));
    expect(find.byType(AlertDialog), findsNothing, reason: 'no dialog');
    expect(find.text('n8n.example/webhook/abc'), findsOneWidget);
    expect(find.text('簽章密鑰'), findsOneWidget);
    expect(find.text('••••••••••••'), findsOneWidget);
    expect(find.text(secret), findsNothing, reason: 'hidden until 顯示');
  });

  testWidgets('admins show and copy the secret whenever they need it, a typed one as it was', (tester) async {
    final b = seededChurch()
      ..webhooks['grace'] = const WebhookSettings(url: hook, calendar: true)
      ..webhookSecrets['grace'] = 'our-shared-secret-2026';
    final out = captureOutbox(tester);
    await pumpApp(tester, b);
    await go(tester, '/me/webhook');

    await tapText(tester, '顯示');
    expect(find.text('our-shared-secret-2026'), findsOneWidget);
    await tapText(tester, '隱藏');
    expect(find.text('our-shared-secret-2026'), findsNothing);
    expect(find.text('••••••••••••'), findsOneWidget);

    await tapText(tester, '複製');
    expect(out.copied, ['our-shared-secret-2026']);
  });

  testWidgets('switches, a test, and the last delivery', (tester) async {
    final b = seededChurch()
      ..webhooks['grace'] = const WebhookSettings(url: hook, calendar: true)
      ..webhookSecrets['grace'] = 'whsec_existing';
    await pumpApp(tester, b);
    await go(tester, '/me/webhook');

    await tapText(tester, '服事表異動');
    expect(b.webhooks['grace']!.roster, isTrue);
    await tapText(tester, '行事曆異動');
    expect(b.webhooks['grace']!.calendar, isFalse);

    await tapText(tester, '傳送測試');
    expect(b.webhookSent, [('grace', 'ping')]);
    expect(find.text('成功'), findsOneWidget);
    expect(find.textContaining('上次送出：'), findsOneWidget);
    expect(find.textContaining('10/1 09:00'), findsOneWidget);
    expect(find.textContaining(' · 成功'), findsOneWidget);

    b.webhookAnswer = const WebhookDelivery(ok: false, status: 500, error: WebhookDeliveryError.http);
    await tapText(tester, '傳送測試');
    expect(findShownContaining(' · 對方回應 500'), findsOneWidget);
    b.webhookAnswer = const WebhookDelivery(ok: false, error: WebhookDeliveryError.timeout);
    await tapText(tester, '傳送測試');
    expect(findShownContaining(' · 逾時'), findsOneWidget);
  });

  testWidgets('a new secret replaces the old one at once, asked first', (tester) async {
    final b = seededChurch()
      ..webhooks['grace'] = const WebhookSettings(url: hook, calendar: true)
      ..webhookSecrets['grace'] = 'whsec_existing';
    await pumpApp(tester, b);
    await go(tester, '/me/webhook');
    await tapText(tester, '顯示');

    await tapText(tester, '換新的密鑰');
    expect(find.text('換新的密鑰？'), findsOneWidget);
    expect(findShown('舊的密鑰會立刻失效，接收端要改用新的'), findsOneWidget);
    await tapText(tester, '取消');
    expect(b.webhookSecrets['grace'], 'whsec_existing');

    await tapText(tester, '換新的密鑰');
    await tapText(tester, '換新的');
    final secret = b.webhookSecrets['grace']!;
    expect(secret, allOf(startsWith('whsec_'), isNot('whsec_existing')));
    expect(find.text(secret), findsOneWidget, reason: 'the new one shown');
    expect(find.text('whsec_existing'), findsNothing);
    expect(find.text('已換成新的密鑰'), findsOneWidget);
  });

  testWidgets('turning it off asks first', (tester) async {
    final b = seededChurch()
      ..webhooks['grace'] = const WebhookSettings(url: hook)
      ..webhookSecrets['grace'] = 'whsec_existing';
    await pumpApp(tester, b);
    await go(tester, '/me/webhook');
    await tapText(tester, '停止串接');
    await tapText(tester, '取消');
    expect(b.webhooks['grace'], isNotNull);
    await tapText(tester, '停止串接');
    await tapText(tester, '停止');
    expect(b.webhooks['grace'], isNull);
    expect(b.webhookSecrets['grace'], isNull);
  });

  testWidgets('only admins see it', (tester) async {
    await pumpApp(tester, seededChurch(as: editor));
    await go(tester, '/me/church');
    expect(find.text('串接其他系統'), findsNothing);
  });

  testWidgets('停止 goes back at once, the webhook off while the backend has it', (tester) async {
    final b = seededChurch()
      ..webhooks['grace'] = const WebhookSettings(url: hook)
      ..webhookSecrets['grace'] = 'whsec_existing';
    await pumpApp(tester, b);
    await go(tester, '/me/church');
    await tapText(tester, '串接其他系統');
    b.writeHeld = Completer();
    await tapText(tester, '停止串接');
    await tapText(tester, '停止');
    expect(find.text('停止串接'), findsNothing, reason: 'back at once');
    expect(b.webhooks['grace'], isNotNull, reason: 'not written yet');
    b.writeHeld!.complete();
    await settle(tester);
    expect(b.webhooks['grace'], isNull);
  });
}
