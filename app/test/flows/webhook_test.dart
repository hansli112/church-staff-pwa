import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/state/providers.dart';

import '../support/harness.dart';
import '../support/seed.dart';

Future<void> tapText(WidgetTester tester, String text) async {
  if (findShown(text).evaluate().isEmpty) {
    await tester.scrollUntilVisible(findShown(text), 300, scrollable: find.byType(Scrollable).first);
  }
  await tester.ensureVisible(findShown(text).last);
  await tester.pump();
  await tester.tap(findShown(text).last);
  await settle(tester);
}

Future<void> go(WidgetTester tester, String location) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
  await settle(tester);
}

/// Whether the choice row with [title] has its check mark.
bool checked(WidgetTester tester, String title) => find
    .descendant(
      of: find.ancestor(of: find.text(title), matching: find.byType(InkWell)).first,
      matching: find.byIcon(Symbols.check_rounded),
    )
    .evaluate()
    .isNotEmpty;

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

  testWidgets('哪些活動: all by default, a checklist of 全教會, 聚會 and 事工 narrows it', (tester) async {
    final b = seededChurch()
      ..ministries['grace'] = const MinistrySettings(
        ministries: [Ministry(id: 'worship', name: '敬拜團')],
        ids: ['worship'],
      )
      ..webhooks['grace'] = const WebhookSettings(url: hook, calendar: true)
      ..webhookSecrets['grace'] = 'whsec_existing';
    await pumpApp(tester, b);
    await go(tester, '/me/webhook');
    expect(find.text('哪些活動'), findsOneWidget);
    expect(find.text('全部'), findsOneWidget);

    await tapText(tester, '哪些活動');
    expect(find.text('全部活動'), findsOneWidget);
    expect(find.text('全教會'), findsOneWidget);
    expect(find.text('聚會'), findsOneWidget);
    expect(find.text('事工'), findsOneWidget);
    expect(
      [
        for (final t in ['全部活動', '全教會', '主日崇拜', '青年崇拜', '敬拜團']) checked(tester, t),
      ],
      [true, true, true, true, true],
    );

    await tapText(tester, '青年崇拜');
    expect(b.webhooks['grace']!.calendarGroups, ['church', 'service:sunday', 'ministry:worship']);
    expect(checked(tester, '青年崇拜'), isFalse);
    expect(checked(tester, '全部活動'), isFalse);
    expect(checked(tester, '敬拜團'), isTrue);

    await go(tester, '/me/webhook');
    expect(find.text('3 項'), findsOneWidget);

    await tapText(tester, '哪些活動');
    await tapText(tester, '全部活動');
    expect(b.webhooks['grace']!.calendarGroups, isNull);
    expect(checked(tester, '青年崇拜'), isTrue);
  });

  testWidgets('哪些活動: not operable while 聚會 and 事工 are not loaded', (tester) async {
    final b = seededChurch()
      ..webhooks['grace'] = const WebhookSettings(url: hook, calendar: true)
      ..webhookSecrets['grace'] = 'whsec_existing';
    final services = StreamController<ServiceSettings>();
    final ministries = StreamController<MinistrySettings>();
    addTearDown(services.close);
    addTearDown(ministries.close);
    await pumpApp(
      tester,
      b,
      overrides: [
        servicesProvider.overrideWith((ref) => services.stream),
        ministriesProvider.overrideWith((ref) => ministries.stream),
      ],
    );
    await go(tester, '/me/webhook');
    await tapText(tester, '哪些活動');
    expect(find.text('全教會'), findsNothing);
    expect(b.webhooks['grace']!.calendarGroups, isNull);

    services.add(b.services['grace']!);
    ministries.add(
      const MinistrySettings(
        ministries: [Ministry(id: 'worship', name: '敬拜團')],
        ids: ['worship'],
      ),
    );
    await settle(tester);
    await tapText(tester, '全教會');
    expect(b.webhooks['grace']!.calendarGroups, ['service:sunday', 'service:youth', 'ministry:worship']);
  });

  testWidgets('每週服事表: a row under the two switches, set on its own page', (tester) async {
    final b = seededChurch()
      ..webhooks['grace'] = const WebhookSettings(url: hook, calendar: true, roster: true)
      ..webhookSecrets['grace'] = 'whsec_existing';
    await pumpApp(tester, b);
    await go(tester, '/me/webhook');
    expect(findShownContaining('也可以每週送一次服事表'), findsOneWidget);
    expect(find.text('每週服事表'), findsOneWidget);
    expect(find.text('未開啟'), findsOneWidget, reason: 'off until turned on');

    await tapText(tester, '每週服事表');
    expect(findShown('每週把接下來 7 天的服事表送到 Webhook 網址'), findsOneWidget);
    expect(find.text('哪一天'), findsNothing, reason: 'only once it is on');
    await tester.tap(find.byType(Switch));
    await settle(tester);
    expect(b.webhooks['grace']!.weekly, const WeeklyRoster(on: true));
    expect(b.webhooks['grace']!.roster, isTrue, reason: 'the other switches stay');
    expect(find.text('週一'), findsOneWidget);
    expect(find.text('晚上 7 點'), findsOneWidget);
    expect(find.text('哪幾個聚會'), findsOneWidget);
    expect(
      [checked(tester, '主日崇拜'), checked(tester, '青年崇拜')],
      [true, true],
      reason: 'every service, until one is left out',
    );

    await tapText(tester, '哪一天');
    for (final day in ['週一', '週二', '週三', '週四', '週五', '週六', '週日']) {
      expect(find.text(day), findsWidgets);
    }
    await tapText(tester, '週五');
    expect(b.webhooks['grace']!.weekly.weekday, DateTime.friday);

    await tapText(tester, '時間');
    expect(find.text('早上 6 點'), findsOneWidget, reason: 'the hours the duty reminders come at');
    await tapText(tester, '早上 8 點');
    expect(b.webhooks['grace']!.weekly.hour, 8);

    await tapText(tester, '青年崇拜');
    expect(b.webhooks['grace']!.weekly.skip, ['youth']);
    expect(checked(tester, '青年崇拜'), isFalse);
    await tapText(tester, '青年崇拜');
    expect(b.webhooks['grace']!.weekly.skip, isEmpty);
    await tapText(tester, '青年崇拜');

    await go(tester, '/me/webhook');
    expect(find.text('週五 早上 8 點'), findsOneWidget);
    expect(
      b.webhooks['grace']!.weekly,
      const WeeklyRoster(on: true, weekday: DateTime.friday, hour: 8, skip: ['youth']),
    );
  });

  testWidgets('立即發送: once while it is on its way, the result as 傳送測試 says it; only with 每週服事表 on', (tester) async {
    final b = seededChurch()
      ..webhooks['grace'] = const WebhookSettings(url: hook, weekly: WeeklyRoster(on: true))
      ..webhookSecrets['grace'] = 'whsec_existing';
    await pumpApp(tester, b);
    await go(tester, '/me/webhook/weekly');
    expect(findShown('現在送一次接下來 7 天的服事表，每週的照常送'), findsOneWidget);

    b.webhookSendHeld = Completer();
    await tapText(tester, '立即發送');
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(findShown('立即發送').last);
    await tester.pump();
    b.webhookSendHeld!.complete();
    b.webhookSendHeld = null;
    await settle(tester);
    expect(b.webhookSent, [('grace', 'roster.weekly')], reason: 'pressed twice, sent once');
    expect(find.text('成功'), findsOneWidget);
    expect(b.webhooks['grace']!.weekly, const WeeklyRoster(on: true), reason: 'the weekly one as it was');

    b.webhookAnswer = const WebhookDelivery(ok: false, status: 302, error: WebhookDeliveryError.http);
    await tapText(tester, '立即發送');
    expect(findShown('對方回應 302'), findsOneWidget);
    b.webhookAnswer = const WebhookDelivery(ok: false, error: WebhookDeliveryError.timeout);
    await tapText(tester, '立即發送');
    expect(findShown('逾時'), findsOneWidget);

    final busy = b.webhookSendHeld = Completer();
    await tapText(tester, '立即發送');
    busy.completeError(const CloudException(CloudErrorCode.conflict));
    await settle(tester);
    expect(findShown('已經在送了，等一下再按'), findsOneWidget, reason: 'another admin pressed it');
    b.webhookSendHeld = null;

    await tester.tap(find.byType(Switch));
    await settle(tester);
    expect(find.text('立即發送'), findsNothing, reason: 'off');
  });

  testWidgets('saving the URL or a switch keeps 每週服事表 as it was', (tester) async {
    const weekly = WeeklyRoster(on: true, weekday: DateTime.sunday, hour: 21, skip: ['youth']);
    final b = seededChurch()
      ..webhooks['grace'] = const WebhookSettings(url: hook, calendar: true, weekly: weekly)
      ..webhookSecrets['grace'] = 'whsec_existing';
    await pumpApp(tester, b);
    await go(tester, '/me/webhook');
    expect(find.text('週日 晚上 9 點'), findsOneWidget);
    await tapText(tester, '服事表異動');
    expect(b.webhooks['grace']!.weekly, weekly);
  });

  testWidgets('什麼時候送通知: 立即 until a daily hour is picked; picking 立即 again takes it off', (tester) async {
    final b = seededChurch()
      ..webhooks['grace'] = const WebhookSettings(url: hook, calendar: true, roster: true)
      ..webhookSecrets['grace'] = 'whsec_existing';
    await pumpApp(tester, b);
    await go(tester, '/me/webhook');
    expect(find.text('什麼時候送通知'), findsOneWidget);
    expect(find.text('立即'), findsOneWidget);
    expect(find.text('有異動幾分鐘內就送'), findsOneWidget);

    await tapText(tester, '什麼時候送通知');
    expect(find.byIcon(Symbols.check_rounded), findsOneWidget, reason: '立即 ticked');
    expect(findShown('每天 凌晨 12 點'), findsOneWidget);
    expect(findShown('每天 凌晨 5 點'), findsOneWidget);
    expect(findShown('每天 早上 6 點'), findsOneWidget);
    await tapText(tester, '每天 晚上 9 點');
    expect(b.webhooks['grace']!.digestHour, 21);
    expect(find.text('一天的異動合成一則，在這個時間送'), findsOneWidget);
    expect(find.text('每天 晚上 9 點'), findsOneWidget);

    await tapText(tester, '服事表異動');
    expect(b.webhooks['grace']!.digestHour, 21, reason: 'a switch keeps it');

    await tapText(tester, '什麼時候送通知');
    expect(find.byIcon(Symbols.check_rounded), findsOneWidget, reason: '9 點 ticked');
    final screen = tester.view.physicalSize.height / tester.view.devicePixelRatio;
    expect(
      tester.getCenter(find.byIcon(Symbols.check_rounded)).dy,
      inInclusiveRange(0, screen),
      reason: 'opens scrolled to the ticked row',
    );
    await tapText(tester, '立即');
    expect(b.webhooks['grace']!.digestHour, isNull);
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
