import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/domain/models.dart';

import '../support/harness.dart';
import '../support/seed.dart';

Future<void> openSettings(WidgetTester tester) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me');
  await settle(tester);
}

void main() {
  testWidgets('settings: a 身分 is one line under the name', (tester) async {
    final b = seededChurch(
      extra: [
        staffMei.withIdentities(const [AdminIdentity(), ServiceLead('sunday')]),
      ],
      as: staffMei,
    );
    await pumpApp(tester, b);
    await openSettings(tester);

    expect(findShownContaining('管理員、主日崇拜 負責人'), findsOneWidget);
  });

  testWidgets('settings: a plain 同工 gets no such line', (tester) async {
    final b = seededChurch(as: staffMei);
    await pumpApp(tester, b);
    await openSettings(tester);

    expect(find.textContaining('負責人'), findsNothing);
    expect(find.text('管理員'), findsNothing);
  });

  testWidgets('settings: many 身分 wrap under the name, the email stays below', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final b = seededChurch(
      extra: [
        staffMei.withIdentities(const [
          AdminIdentity(),
          PastorIdentity(null),
          ServiceLead('sunday'),
          ServiceLead('youth'),
          OfficeIdentity(),
        ]),
      ],
      as: staffMei,
    );
    await pumpApp(tester, b);
    await openSettings(tester);

    final line = findShownContaining('管理員、全教會 牧者、主日崇拜 負責人、青年崇拜 負責人、行政');
    expect(line, findsOneWidget);
    expect(find.text('李美玉'), findsOneWidget);
    expect(find.textContaining('mei@example.com'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
