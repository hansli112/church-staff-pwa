import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/languages.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/state/providers.dart';

import '../support/harness.dart';

void main() {
  // Crashlytics, iOS 1.0.12+39: just signed up, on 刪除帳號 before the
  // email was verified, the memberships' listener was refused (a token not
  // yet on Firestore) and the app closed with "GoException: Exception
  // during redirect: [cloud_firestore/permission-denied]".
  testWidgets('just signed up, a refused memberships listener does not close the app on 刪除帳號', (tester) async {
    final refused = StreamController<List<Membership>>.broadcast();
    addTearDown(refused.close);
    final b = MemoryBackend(clock: testClock);
    await pumpApp(
      tester,
      b,
      overrides: [
        membershipsProvider.overrideWith(
          (ref) => ref.watch(uidProvider) == null ? Stream.value(const <Membership>[]) : refused.stream,
        ),
      ],
    );

    await b.auth.registerWithEmail('美玉', 'mei@example.com', 'secret123', AppLanguage.zhHant);
    await settle(tester);
    expect(find.text('到信箱點驗證連結'), findsOneWidget);

    await tester.tap(find.byTooltip('帳號'));
    await settle(tester);
    await tester.tap(find.text('刪除帳號').last);
    await settle(tester);

    refused.addError(const CloudException(CloudErrorCode.permissionDenied));
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('刪除帳號'), findsWidgets);
  });
}
