import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/domain/day.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../support/harness.dart';
import '../support/seed.dart';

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

  testWidgets('行政 manage the church too: 同工, 聚會與事工 and 回報人數, not 邀請 (2026-12-13)', (tester) async {
    final b = seededChurch(as: office, extra: [office]);
    b.churches['grace'] = b.churches['grace']!.copyWith(attendanceSince: () => Day(2026, 10, 1));
    await pumpApp(tester, b);
    await go(tester, '/me');
    expect(find.text('管理教會').hitTestable(), findsOneWidget);
    expect(find.text('邀請'), findsNothing);
    for (final (row, to) in [('同工', '/me/members'), ('聚會與事工', '/me/groups'), ('回報人數', '/me/attendance')]) {
      expect(find.text(row).hitTestable(), findsOneWidget, reason: '$row without scrolling');
      await tester.tap(find.text(row));
      await settle(tester);
      expect(path(tester), to);
      await go(tester, '/me');
    }
    await go(tester, '/me/church');
    expect(find.text('同工'), findsNothing, reason: 'moved up to 管理教會');
  });

  testWidgets('行政 find no 回報人數 while it is off: only an admin turns it on', (tester) async {
    await pumpApp(tester, seededChurch(as: office, extra: [office]));
    await go(tester, '/me');
    expect(find.text('管理教會'), findsOneWidget);
    expect(find.text('回報人數'), findsNothing);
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
}
