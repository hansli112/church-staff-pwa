import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/core/languages.dart';
import 'package:martha/data/memory/memory_backend.dart';

import '../support/harness.dart';

const _relay = 'q7x2mbd9kz@privaterelay.appleid.com';

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(findShown(text).last);
  await settle(tester);
}

Future<void> go(WidgetTester tester, String location) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
  await settle(tester);
}

Finder rowWith(String text) => find.ancestor(of: find.text(text), matching: find.byType(ListRow)).first;

/// Signed up with a password under [email], Apple linked under [apple].
Future<MemoryBackend> linkedApple(String email, String apple) async {
  final b = MemoryBackend(clock: testClock)..auth.offersApple = true;
  await b.auth.registerWithEmail('美玉', email, 'secret123', AppLanguage.zhHant);
  b.auth.verify(email);
  await b.auth.reload();
  b.auth.appleAccount = apple;
  await b.auth.linkApple();
  return b;
}

void main() {
  group('登入方式', () {
    testWidgets('an Apple row of a relay address says only Apple, and unlinking asks only by its title', (
      tester,
    ) async {
      final b = await linkedApple('mei.old@yahoo.com', _relay);
      await pumpApp(tester, b);
      await go(tester, '/account/sign-in');

      expect(find.text('Apple'), findsOneWidget);
      expect(find.textContaining('privaterelay'), findsNothing);

      await tester.tap(find.descendant(of: rowWith('Apple'), matching: find.text('解除連結')));
      await settle(tester);
      expect(findShown('解除連結 Apple？'), findsOneWidget);
      expect(findShownContaining('之後就不能用'), findsNothing);
      await tapText(tester, '解除連結');
      expect(find.text('Apple'), findsNothing);
    });

    testWidgets('private.icloud.com is hidden the same', (tester) async {
      final b = await linkedApple('mei.old@yahoo.com', 'q7x2@private.icloud.com');
      await pumpApp(tester, b);
      await go(tester, '/account/sign-in');
      expect(find.text('Apple'), findsOneWidget);
      expect(find.textContaining('private.icloud.com'), findsNothing);
    });

    testWidgets('an Apple row of a real email still shows it, and the dialog says what unlinking costs', (
      tester,
    ) async {
      final b = await linkedApple('mei.old@yahoo.com', 'mei@icloud.com');
      await pumpApp(tester, b);
      await go(tester, '/account/sign-in');
      expect(find.text('mei@icloud.com'), findsOneWidget);

      await tester.tap(find.descendant(of: rowWith('Apple'), matching: find.text('解除連結')));
      await settle(tester);
      expect(findShown('之後就不能用 mei@icloud.com 登入這個帳號'), findsOneWidget);
    });
  });

  group('an account Apple opened with a hidden email', () {
    Future<MemoryBackend> signedIn(WidgetTester tester, {String? name}) async {
      final b = MemoryBackend(clock: testClock)
        ..auth.offersApple = true
        ..auth.appleAccount = _relay
        ..auth.appleName = name;
      await pumpApp(tester, b);
      await tapText(tester, '透過 Apple 登入');
      return b;
    }

    testWidgets('the account menu before joining a church leaves the address out', (tester) async {
      await signedIn(tester, name: '王小明');
      await tester.tap(find.byTooltip('帳號'));
      await settle(tester);
      expect(find.text('登出'), findsOneWidget);
      expect(find.textContaining('privaterelay'), findsNothing);
    });

    testWidgets('your name is left empty when Apple gives none, not the address’s first part', (tester) async {
      final b = await signedIn(tester);
      await tapText(tester, '建立新教會');
      final name = find.widgetWithText(TextField, '你的名字');
      expect(tester.widget<TextField>(name).controller!.text, isEmpty);
      expect(b.auth.currentUser!.displayName, anyOf(isNull, isEmpty));
    });

    testWidgets('your name is the name Apple gives, when it does', (tester) async {
      await signedIn(tester, name: '王小明');
      await tapText(tester, '建立新教會');
      final name = find.widgetWithText(TextField, '你的名字');
      expect(tester.widget<TextField>(name).controller!.text, '王小明');
    });

    testWidgets('設定 and 帳號 leave the address out, and 帳號 has no Email row', (tester) async {
      final b = await signedIn(tester, name: '王小明');
      await tapText(tester, '建立新教會');
      await tester.enterText(find.byType(TextField).first, '恩典堂');
      await tester.pump();
      await tapText(tester, '建立');
      expect(b.users.values.single.email, _relay, reason: 'kept, only not shown');

      await go(tester, '/me');
      expect(find.text('王小明'), findsWidgets);
      expect(find.textContaining('privaterelay'), findsNothing);

      await tapText(tester, '王小明');
      expect(find.text('登出'), findsOneWidget);
      expect(find.text('Email'), findsNothing);
      expect(find.textContaining('privaterelay'), findsNothing);

      await tapText(tester, '王小明');
      expect(find.textContaining('privaterelay'), findsNothing);
    });
  });
}
