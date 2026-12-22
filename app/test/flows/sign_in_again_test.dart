import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/features/rosters/import_screen.dart';

import '../support/harness.dart';
import '../support/seed.dart';

void main() {
  // #231: signing in again brings back the page signed out on, whose build
  // wakes providers paused since the sign-out; Riverpod 3.3.2 then asked for
  // a rebuild in the middle of that build.
  for (final first in [pastor, editor]) {
    testWidgets('signed out on 匯入服事表 as ${first.name}, then signed in as an admin: no error', (tester) async {
      final b = seededChurch(as: first);
      await pumpApp(tester, b);
      void go(String location) => GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
      go('/rosters/import/sunday');
      await settle(tester);
      expect(find.byType(ImportScreen), findsOneWidget);

      await b.auth.signOut();
      await settle(tester);
      expect(find.byType(ImportScreen), findsNothing);
      b.auth.signInAs('pastor@example.com', uid: pastor.uid, name: pastor.name);
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(ImportScreen), findsOneWidget);

      go('/');
      await settle(tester);
      expect(tester.takeException(), isNull);
    });
  }
}
