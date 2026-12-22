import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/harness.dart';
import '../support/seed.dart';

void main() {
  // #231
  for (final first in [pastor, editor]) {
    testWidgets('signed out on 匯入服事表 as ${first.name}, then signed in as an admin: no error', (tester) async {
      final b = seededChurch(as: first);
      await pumpApp(tester, b);
      void go(String location) => GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
      go('/rosters/import/sunday');
      await settle(tester);

      await b.auth.signOut();
      await settle(tester);
      b.auth.signInAs('pastor@example.com', uid: pastor.uid, name: pastor.name);
      await settle(tester);
      expect(tester.takeException(), isNull);

      go('/');
      await settle(tester);
      expect(tester.takeException(), isNull);
    });
  }
}
