import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/state/session.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../support/harness.dart';
import '../support/seed.dart';
import '../support/telemetry.dart';

class _FailingTelemetry extends RecordingTelemetry {
  @override
  void logEvent(String name, [Map<String, Object>? parameters]) => throw StateError('no analytics');
}

Future<void> go(WidgetTester tester, String location) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
  await settle(tester);
}

String path(WidgetTester tester) => GoRouter.of(tester.element(find.byType(Scaffold).last)).state.uri.path;

void main() {
  testWidgets('an admin manages the church from the top of 我的: members, invites, 聚會與事工, one tap each', (
    tester,
  ) async {
    await pumpApp(tester, seededChurch());
    await go(tester, '/me');
    expect(find.text('管理教會').hitTestable(), findsOneWidget);
    for (final (row, to) in [('同工', '/me/members'), ('邀請', '/me/invites'), ('聚會與事工', '/me/groups')]) {
      expect(find.text(row).hitTestable(), findsOneWidget, reason: '$row without scrolling');
      await tester.tap(find.text(row));
      await settle(tester);
      expect(path(tester), to);
      await go(tester, '/me');
    }
  });

  testWidgets('教會資訊 keeps the rest, without the three already in 我的', (tester) async {
    await pumpApp(tester, seededChurch());
    await go(tester, '/me/church');
    expect(find.text('同工'), findsNothing);
    expect(find.text('邀請'), findsNothing);
    expect(find.text('聚會與事工'), findsNothing);
    expect(find.text('串接其他系統'), findsOneWidget);
  });

  testWidgets('行政 manage the church too: 同工, 聚會與事工 and 人數統計, not 邀請 (2026-12-13)', (tester) async {
    final b = seededChurch(as: office, extra: [office]);
    b.churches['grace'] = b.churches['grace']!.copyWith(attendanceSince: () => Day(2026, 10, 1));
    await pumpApp(tester, b);
    await go(tester, '/me');
    expect(find.text('管理教會').hitTestable(), findsOneWidget);
    expect(find.text('邀請'), findsNothing);
    for (final (row, to) in [('同工', '/me/members'), ('聚會與事工', '/me/groups'), ('人數統計', '/me/attendance')]) {
      expect(find.text(row).hitTestable(), findsOneWidget, reason: '$row without scrolling');
      await tester.tap(find.text(row));
      await settle(tester);
      expect(path(tester), to);
      await go(tester, '/me');
    }
    await go(tester, '/me/church');
    expect(find.text('同工'), findsNothing, reason: 'moved up to 管理教會');
  });

  testWidgets('行政 find no 人數統計 while it is off: only an admin turns it on', (tester) async {
    await pumpApp(tester, seededChurch(as: office, extra: [office]));
    await go(tester, '/me');
    expect(find.text('管理教會'), findsOneWidget);
    expect(find.text('人數統計'), findsNothing);
  });

  testWidgets('staff have no 管理教會', (tester) async {
    await pumpApp(tester, seededChurch(as: staffMei));
    await go(tester, '/me');
    expect(find.text('管理教會'), findsNothing);
    expect(find.text('邀請'), findsNothing);
  });

  testWidgets('everyone finds the LINE community, which opens in LINE', (tester) async {
    final launches = captureLaunches();
    await pumpApp(tester, seededChurch(as: staffMei));
    await go(tester, '/me');
    await tester.scrollUntilVisible(find.text('LINE 社群'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('LINE 社群'));
    await settle(tester);
    expect(launches.opened.single, startsWith('https://line.me/ti/g2/'));
    expect(launches.modes.single, PreferredLaunchMode.externalApplication);
  });

  testWidgets('everyone finds the WhatsApp group next to it', (tester) async {
    final launches = captureLaunches();
    await pumpApp(tester, seededChurch(as: staffMei));
    await go(tester, '/me');
    await tester.scrollUntilVisible(find.text('WhatsApp 群組'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('WhatsApp 群組'));
    await settle(tester);
    expect(launches.opened.single, 'https://chat.whatsapp.com/G0HElUfVXs52OvW2hkMVN6');
    expect(launches.modes.single, PreferredLaunchMode.externalApplication);
  });

  for (final (row, locale, url, network, language) in [
    ('LINE 社群', const Locale('zh', 'TW'), 'https://line.me/ti/g2/', 'line', 'zh-Hant'),
    ('WhatsApp group', const Locale('en'), 'https://chat.whatsapp.com/', 'whatsapp', 'en'),
  ]) {
    testWidgets('opening the $network community counts it, with the language the app is in', (tester) async {
      final launches = captureLaunches();
      final telemetry = RecordingTelemetry();
      await pumpApp(
        tester,
        seededChurch(as: staffMei),
        deviceLocales: [locale],
        overrides: [telemetryProvider.overrideWithValue(telemetry)],
      );
      await go(tester, '/me');
      await tester.scrollUntilVisible(find.text(row), 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text(row));
      await settle(tester);
      expect(launches.opened.single, startsWith(url));
      expect(telemetry.named('community_open'), [
        {'network': network, 'app_language': language},
      ]);
    });
  }

  testWidgets('the language counted is the one chosen in the app, not the device’s', (tester) async {
    final launches = captureLaunches();
    final telemetry = RecordingTelemetry();
    await pumpApp(
      tester,
      seededChurch(as: staffMei),
      deviceLocales: const [Locale('zh', 'TW')],
      overrides: [telemetryProvider.overrideWithValue(telemetry)],
    );
    await go(tester, '/me/language');
    await tester.tap(find.text('日本語'));
    await settle(tester);
    await go(tester, '/me');
    await tester.scrollUntilVisible(find.text('WhatsApp グループ'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('WhatsApp グループ'));
    await settle(tester);
    expect(launches.opened.single, startsWith('https://chat.whatsapp.com/'));
    expect(telemetry.named('community_open'), [
      {'network': 'whatsapp', 'app_language': 'ja'},
    ]);
  });

  testWidgets('the community opens even when counting it fails', (tester) async {
    final launches = captureLaunches();
    await pumpApp(
      tester,
      seededChurch(as: staffMei),
      overrides: [telemetryProvider.overrideWithValue(_FailingTelemetry())],
    );
    await go(tester, '/me');
    await tester.scrollUntilVisible(find.text('LINE 社群'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('LINE 社群'));
    await settle(tester);
    expect(tester.takeException(), isStateError);
    expect(launches.opened.single, startsWith('https://line.me/ti/g2/'));
  });

  Future<void> findRow(WidgetTester tester, String row) async {
    await tester.scrollUntilVisible(find.text(row), 200, scrollable: find.byType(Scrollable).first);
  }

  testWidgets('追蹤我們 sits above 關於 and lists our four accounts in order', (tester) async {
    await pumpApp(tester, seededChurch(as: staffMei));
    await go(tester, '/me');
    await findRow(tester, '關於馬大別忙');
    final follow = tester.getCenter(find.text('追蹤我們')).dy;
    expect(follow, greaterThan(tester.getCenter(find.text('WhatsApp 群組')).dy));
    expect(follow, lessThan(tester.getCenter(find.text('關於馬大別忙')).dy));
    await tester.tap(find.text('追蹤我們'));
    await settle(tester);
    final rows = [
      for (final n in ['Instagram', 'Threads', 'Facebook', 'YouTube']) tester.getCenter(find.text(n)).dy,
    ];
    expect(rows, orderedEquals([...rows]..sort()));
  });

  for (final (network, url, counted) in [
    ('Instagram', 'https://www.instagram.com/marthasitapp/', 'instagram'),
    ('Threads', 'https://www.threads.com/@marthasitapp', 'threads'),
    ('Facebook', 'https://www.facebook.com/marthasitapp', 'facebook'),
    ('YouTube', 'https://www.youtube.com/@marthasitapp', 'youtube'),
  ]) {
    testWidgets('追蹤我們 opens our $network and counts it', (tester) async {
      final launches = captureLaunches();
      final telemetry = RecordingTelemetry();
      await pumpApp(
        tester,
        seededChurch(as: staffMei),
        overrides: [telemetryProvider.overrideWithValue(telemetry)],
      );
      await go(tester, '/me');
      await findRow(tester, '追蹤我們');
      await tester.tap(find.text('追蹤我們'));
      await settle(tester);
      await tester.tap(find.text(network));
      await settle(tester);
      expect(launches.opened.single, url);
      expect(launches.modes.single, PreferredLaunchMode.externalApplication);
      expect(telemetry.named('social_open'), [
        {'network': counted},
      ]);
      expect(find.text(network), findsNothing, reason: 'the sheet closed');
    });
  }

  testWidgets('简体中文 has 关注我们', (tester) async {
    await pumpApp(tester, seededChurch(as: staffMei), deviceLocales: const [Locale('zh', 'CN')]);
    await go(tester, '/me');
    await findRow(tester, '关于马大别忙');
    expect(find.text('关注我们'), findsOneWidget);
  });

  testWidgets('other languages have no 追蹤我們: our posts are in Chinese', (tester) async {
    await pumpApp(tester, seededChurch(as: staffMei), deviceLocales: const [Locale('en')]);
    await go(tester, '/me');
    await findRow(tester, 'About Martha, sit');
    expect(find.text('Follow us'), findsNothing);
  });
}
