import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/harness.dart';
import '../support/seed.dart';

void main() {
  GoRouter routerOf(WidgetTester tester) => GoRouter.of(tester.element(find.byType(Scaffold).first));

  for (final link in ['/app', '/zh-TW', '/loading?from=%2Fapp', '/login?from=%2Fzh-TW']) {
    testWidgets('不存在的頁面 $link 回到首頁，不顯示找不到頁面', (tester) async {
      await pumpApp(tester, seededChurch());
      routerOf(tester).go(link);
      await settle(tester);
      expect(find.textContaining('no routes for location'), findsNothing);
      expect(routerOf(tester).state.uri.path, '/home');
    });
  }
}
