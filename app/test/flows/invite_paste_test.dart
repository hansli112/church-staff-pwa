import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/models.dart';

import '../support/harness.dart';

// Someone invited, with the link but not from tapping it (the app was opened
// from the store): the welcome page takes the pasted link, and the new-church
// name field notices one pasted there (#76).

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(findShown(text).last);
  await settle(tester);
}

Future<MemoryBackend> signedInWithInvite(WidgetTester tester) async {
  final b = MemoryBackend(clock: testClock)..auth.googleAccount = 'alice@gmail.com';
  b.addChurch('希望堂', id: 'hope');
  b.invites['HOPE2026'] = Invite(
    code: 'HOPE2026',
    churchId: 'hope',
    churchName: '希望堂',
    expiresAt: testNow.add(const Duration(days: 7)),
  );
  await pumpApp(tester, b);
  await tapText(tester, '使用 Google 登入');
  expect(findShown('加入你的教會'), findsOneWidget);
  return b;
}

const link = 'https://marthasit.com/c/hope/join/HOPE2026?openExternalBrowser=1';

void main() {
  testWidgets('the welcome page takes a pasted invite link and opens the join page', (tester) async {
    final b = await signedInWithInvite(tester);
    await tapText(tester, '貼上邀請連結');
    await tester.enterText(find.byType(TextField), link);
    await tester.pump();
    await tapText(tester, '繼續');
    expect(find.text('加入〈希望堂〉'), findsOneWidget);
    await tapText(tester, '加入');
    expect(b.members['hope']!.containsKey(b.auth.currentUser!.uid), isTrue);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('what is no invite link is told so, and nothing opens', (tester) async {
    await signedInWithInvite(tester);
    await tapText(tester, '貼上邀請連結');
    await tester.enterText(find.byType(TextField), '恩典堂');
    await tester.pump();
    await tapText(tester, '繼續');
    expect(findShown('找不到這個邀請，請向管理員要新的邀請'), findsOneWidget);
    expect(find.text('加入〈希望堂〉'), findsNothing);
  });

  testWidgets('a link pasted as the new church name offers joining instead, and creates nothing', (tester) async {
    final b = await signedInWithInvite(tester);
    await tapText(tester, '建立新教會');
    await tester.enterText(find.widgetWithText(TextField, '教會名稱'), link);
    await tester.pump();
    expect(findShown('這是邀請連結，要加入這間教會嗎？'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, '建立')).onPressed, isNull);

    await tapText(tester, '加入');
    expect(find.text('加入〈希望堂〉'), findsOneWidget);
    await tapText(tester, '加入');
    expect(b.churches.length, 1, reason: 'only hope: no church named by the link');
    expect(b.members['hope']!.containsKey(b.auth.currentUser!.uid), isTrue);
  });

  testWidgets('不要 empties the name field to type a name', (tester) async {
    await signedInWithInvite(tester);
    await tapText(tester, '建立新教會');
    await tester.enterText(find.widgetWithText(TextField, '教會名稱'), link);
    await tester.pump();
    await tapText(tester, '不要');
    expect(findShown('這是邀請連結，要加入這間教會嗎？'), findsNothing);
    expect(tester.widget<TextField>(find.widgetWithText(TextField, '教會名稱')).controller!.text, isEmpty);
  });
}
