import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/core/languages.dart';
import 'package:martha/data/backend.dart' show WarmUp;
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/state/session.dart';

import '../support/harness.dart';
import '../support/seed.dart';
import '../support/telemetry.dart';

/// 申請加入 (#88): someone with a church URL but no invite asks to join,
/// and an admin lets them in or not.
void main() {
  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(findShown(text).last);
    await settle(tester);
  }

  Future<void> go(WidgetTester tester, String location) async {
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
    await settle(tester);
  }

  /// Someone new, in no church, signed in.
  MemoryBackend newcomer() {
    final b = MemoryBackend(clock: testClock);
    b.addChurch('希望堂', id: 'hope');
    b.addMember('hope', pastor);
    b.auth.signInAs('new@example.com', uid: 'new', name: '新朋友');
    b.users['new'] = const UserProfile(uid: 'new', name: '新朋友', email: 'new@example.com');
    return b;
  }

  /// The app closed and opened again on this phone.
  Future<void> reopen(WidgetTester tester, MemoryBackend b) async {
    final saved = await phonePrefs();
    await tester.pumpWidget(const SizedBox());
    await pumpApp(tester, b, savedPrefs: saved);
  }

  JoinRequest request({String uid = 'new', String name = '新朋友', String note = '', DateTime? rejectedAt}) => JoinRequest(
    uid: uid,
    name: name,
    email: '$uid@example.com',
    note: note,
    createdAt: testNow,
    rejectedAt: rejectedAt,
  );

  testWidgets('from the church URL, someone asks to join with a note, and can take it back', (tester) async {
    final b = newcomer();
    final telemetry = RecordingTelemetry();
    await pumpApp(tester, b, overrides: [telemetryProvider.overrideWithValue(telemetry)]);
    await go(tester, '/c/hope');
    expect(findShown('申請後，管理員允許就會加入'), findsOneWidget);
    expect(find.text('輸入邀請碼'), findsNothing);
    expect(b.warmedUp, contains(WarmUp.askToJoin));

    // The admin knows them by the name they put, the account's to begin with.
    final name = find.widgetWithText(TextField, '你的名字');
    expect(tester.widget<TextField>(name).controller!.text, '新朋友');
    await tester.enterText(name, ' ');
    await tester.pump();
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, '申請加入')).onPressed, isNull);
    await tester.enterText(name, '王小明');
    await tester.pump();
    await tapText(tester, '申請加入');
    expect(find.text('申請加入〈希望堂〉'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '  我是敬拜團的小明 ');
    await tapText(tester, '申請加入');
    final sent = b.joinRequests['hope']!['new']!;
    expect(sent.note, '我是敬拜團的小明');
    expect(telemetry.named('join_request'), [null]);
    expect(sent.name, '王小明');
    expect(b.users['new']!.name, '王小明');
    expect(findShown('已送出申請，管理員允許後就會加入'), findsOneWidget);
    expect(findShown('申請加入'), findsNothing);

    await tapText(tester, '取消申請');
    expect(b.joinRequests['hope']!.containsKey('new'), isFalse);
    expect(findShown('申請加入'), findsOneWidget);
  });

  testWidgets('a request sent shows on the welcome page, after the app is opened again, until taken back', (
    tester,
  ) async {
    final b = newcomer();
    await pumpApp(tester, b);
    await go(tester, '/c/hope');
    await tapText(tester, '申請加入');
    await tapText(tester, '申請加入');

    // Opened again later: on the welcome page, not the church URL.
    await reopen(tester, b);
    expect(findShown('加入你的教會'), findsOneWidget);
    expect(findShown('已申請加入〈希望堂〉，等管理員允許'), findsOneWidget);
    await tapText(tester, '已申請加入〈希望堂〉，等管理員允許');
    expect(findShown('已送出申請，管理員允許後就會加入'), findsOneWidget);
    await tapText(tester, '取消申請');

    await go(tester, '/welcome');
    expect(findShown('加入你的教會'), findsOneWidget);
    expect(find.textContaining('已申請加入'), findsNothing);
  });

  testWidgets('a request sent elsewhere is shown on the welcome page once its church URL is opened here', (
    tester,
  ) async {
    final b = newcomer();
    b.joinRequests['hope'] = {'new': request()};
    await pumpApp(tester, b);
    expect(find.textContaining('已申請加入'), findsNothing, reason: 'not known on this device yet');
    await go(tester, '/c/hope');
    expect(findShown('已送出申請，管理員允許後就會加入'), findsOneWidget);

    await reopen(tester, b);
    expect(findShown('已申請加入〈希望堂〉，等管理員允許'), findsOneWidget);
  });

  testWidgets('a request turned down meanwhile is not shown as waiting', (tester) async {
    final b = newcomer();
    await pumpApp(tester, b);
    await go(tester, '/c/hope');
    await tapText(tester, '申請加入');
    await tapText(tester, '申請加入');
    b.joinRequests['hope'] = {'new': request(rejectedAt: testNow)};

    await reopen(tester, b);
    expect(findShown('加入你的教會'), findsOneWidget);
    expect(find.textContaining('已申請加入'), findsNothing);
  });

  testWidgets('let in while waiting on the church URL, they are taken into the church', (tester) async {
    final b = newcomer();
    b.joinRequests['hope'] = {'new': request()};
    await pumpApp(tester, b);
    await go(tester, '/c/hope');
    expect(findShown('已送出申請，管理員允許後就會加入'), findsOneWidget);

    b.addMember('hope', const Member(uid: 'new', name: '新朋友'));
    await settle(tester);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(findShown('希望堂'), findsWidgets);
  });

  testWidgets('someone in another church, let in, goes into this one', (tester) async {
    final b = seededChurch(as: staffMei);
    b.addChurch('希望堂', id: 'hope');
    b.addMember('hope', pastor);
    b.joinRequests['hope'] = {'mei': request(uid: 'mei', name: '李美玉')};
    await pumpApp(tester, b);
    await go(tester, '/c/hope');
    expect(findShown('已送出申請，管理員允許後就會加入'), findsOneWidget);
    expect(findShown('回首頁'), findsOneWidget);

    b.addMember('hope', staffMei);
    await settle(tester);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(findShown('希望堂'), findsWidgets);
  });

  testWidgets('already in the church, the phone behind on it: asking takes them in, nothing asked', (tester) async {
    final b = seededChurch(as: staffMei);
    b.addChurch('希望堂', id: 'hope');
    b.addMember('hope', pastor);
    await pumpApp(tester, b);
    // In it on the backend; this phone's list of churches has not heard.
    b.members['hope']![staffMei.uid] = staffMei;
    await go(tester, '/c/hope');
    expect(findShown('申請後，管理員允許就會加入'), findsOneWidget);

    await tapText(tester, '申請加入');
    await tapText(tester, '申請加入');
    expect(b.joinRequests['hope']?[staffMei.uid], isNull);
    expect(find.text('已送出申請'), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(findShown('希望堂'), findsWidgets);
  });

  testWidgets('in no church on this phone, but in this one on the backend: asking takes them in', (tester) async {
    final b = newcomer();
    await pumpApp(tester, b);
    b.members['hope']!['new'] = const Member(uid: 'new', name: '新朋友');
    await go(tester, '/c/hope');
    await tapText(tester, '申請加入');
    await tapText(tester, '申請加入');
    expect(b.joinRequests['hope']?['new'], isNull);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('turned down, they are told so and may ask again', (tester) async {
    final b = newcomer();
    b.joinRequests['hope'] = {'new': request(rejectedAt: testNow)};
    await pumpApp(tester, b);
    await go(tester, '/c/hope');
    expect(findShown('這次申請沒有通過，請直接聯絡教會'), findsOneWidget);

    await tapText(tester, '再申請一次');
    await tapText(tester, '申請加入');
    expect(b.joinRequests['hope']!['new']!.rejectedAt, isNull);
    expect(findShown('已送出申請，管理員允許後就會加入'), findsOneWidget);
  });

  testWidgets('a church that takes no requests asks for an invite instead', (tester) async {
    final b = newcomer();
    b.churches['hope'] = b.churches['hope']!.copyWith(takesJoinRequests: false);
    await pumpApp(tester, b);
    await go(tester, '/c/hope');
    expect(findShown('請向管理員要邀請連結'), findsOneWidget);
    expect(findShown('申請加入'), findsNothing);
  });

  testWidgets('an admin sees who asked on top of 同工, and lets one in and turns one down', (tester) async {
    final b = seededChurch();
    b.joinRequests['grace'] = {
      'new': request(note: '我是敬拜團的小明'),
      'other': request(uid: 'other', name: '陌生人'),
    };
    final telemetry = RecordingTelemetry();
    await pumpApp(tester, b, overrides: [telemetryProvider.overrideWithValue(telemetry)]);
    await go(tester, '/me/members');
    expect(findShown('2 位申請加入'), findsOneWidget);
    expect(findShownContaining('我是敬拜團的小明new@example.com10'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('允許新朋友加入'));
    await settle(tester);
    expect(b.members['grace']!['new']!.name, '新朋友');
    expect(b.joinRequests['grace']!.containsKey('new'), isFalse);
    expect(find.text('新朋友加入了'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('拒絕陌生人的申請'));
    await settle(tester);
    expect(find.text('已拒絕陌生人的申請'), findsOneWidget);
    expect(findShown('陌生人'), findsNothing, reason: 'hidden at once');
    await tapText(tester, '復原');
    expect(findShown('陌生人'), findsOneWidget);
    expect(b.joinRequests['grace']!['other']!.rejectedAt, isNull);

    await tester.tap(find.bySemanticsLabel('拒絕陌生人的申請'));
    await settle(tester);
    await tester.pump(const Duration(seconds: 6));
    await settle(tester);
    expect(b.members['grace']!['other'], isNull);
    expect(b.joinRequests['grace']!['other']!.rejectedAt, testNow);
    expect(findShown('申請加入'), findsNothing, reason: 'nobody waiting');
    expect(telemetry.named('join_request_answer'), [
      {'result': 'allow'},
      {'result': 'decline'},
    ], reason: 'the turn-down undone is not counted');
  });

  testWidgets('requests a month old are gone', (tester) async {
    final b = seededChurch();
    b.joinRequests['grace'] = {
      'new': JoinRequest(
        uid: 'new',
        name: '新朋友',
        createdAt: testNow.subtract(const Duration(days: JoinRequest.days)),
      ),
    };
    await pumpApp(tester, b);
    await go(tester, '/me/members');
    expect(findShown('新朋友'), findsNothing);
  });

  testWidgets('an admin stops taking requests in 邀請; only admins see the switch', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/me/invites');
    await tapText(tester, '開放申請加入');
    expect(b.churches['grace']!.takesJoinRequests, isFalse);
    await tapText(tester, '開放申請加入');
    expect(b.churches['grace']!.takesJoinRequests, isTrue);

    await pumpApp(tester, seededChurch(as: staffMei));
    await go(tester, '/me/church');
    expect(findShown('開放申請加入'), findsNothing);
  });

  testWidgets('a church taking no requests can only turn down those waiting', (tester) async {
    final b = seededChurch();
    b.joinRequests['grace'] = {'new': request()};
    b.churches['grace'] = b.churches['grace']!.copyWith(takesJoinRequests: false);
    await pumpApp(tester, b);
    await go(tester, '/me/members');
    expect(find.bySemanticsLabel('允許新朋友加入'), findsNothing);
    await tester.tap(find.bySemanticsLabel('拒絕新朋友的申請'));
    await settle(tester);
    await tester.pump(const Duration(seconds: 6));
    await settle(tester);
    expect(b.joinRequests['grace']!['new']!.rejectedAt, testNow);
  });

  testWidgets('waiting on a church that stopped taking requests: an invite link instead, or take it back', (
    tester,
  ) async {
    final b = newcomer();
    b.joinRequests['hope'] = {'new': request()};
    b.churches['hope'] = b.churches['hope']!.copyWith(takesJoinRequests: false);
    await pumpApp(tester, b);
    await go(tester, '/c/hope');
    expect(findShown('請向管理員要邀請連結'), findsOneWidget);
    expect(find.text('輸入邀請碼'), findsNothing);
    await tapText(tester, '取消申請');
    expect(b.joinRequests['hope']!.containsKey('new'), isFalse);
  });

  testWidgets('turned down while away, they see it on coming back', (tester) async {
    final b = newcomer();
    b.joinRequests['hope'] = {'new': request()};
    await pumpApp(tester, b);
    await go(tester, '/c/hope');
    expect(findShown('已送出申請，管理員允許後就會加入'), findsOneWidget);

    b.joinRequests['hope']!['new'] = request(rejectedAt: testNow);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(findShown('這次申請沒有通過，請直接聯絡教會'), findsOneWidget);
  });

  testWidgets('cancelling the note sends nothing', (tester) async {
    final b = newcomer();
    await pumpApp(tester, b);
    await go(tester, '/c/hope');
    await tapText(tester, '申請加入');
    await tapText(tester, '取消');
    expect(b.joinRequests['hope'], isNull);
    expect(findShown('申請加入'), findsOneWidget);
  });

  testWidgets('an email not yet verified, its Google linked, cannot ask until it verifies', (tester) async {
    final b = MemoryBackend(clock: testClock);
    b.addChurch('希望堂', id: 'hope');
    b.addMember('hope', pastor);
    await b.auth.registerWithEmail('新朋友', 'new@example.com', 'secret123', AppLanguage.zhHant);
    b.auth.googleAccount = 'new@gmail.com';
    await b.auth.linkGoogle();
    await pumpApp(tester, b);
    await go(tester, '/c/hope');
    expect(findShown('到信箱點驗證連結'), findsOneWidget, reason: 'the banner, as on the welcome page');
    final ask = tester.widget<FilledButton>(find.widgetWithText(FilledButton, '申請加入'));
    expect(ask.onPressed, isNull, reason: 'told before typing a note, not after');

    b.auth.verify('new@example.com');
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
    await tapText(tester, '申請加入');
    await tapText(tester, '申請加入');
    expect(b.joinRequests['hope'], isNotNull);
  });

  testWidgets('turned down by a church that since stopped taking requests: no asking again', (tester) async {
    final b = newcomer();
    b.joinRequests['hope'] = {'new': request(rejectedAt: testNow)};
    b.churches['hope'] = b.churches['hope']!.copyWith(takesJoinRequests: false);
    await pumpApp(tester, b);
    await go(tester, '/c/hope');
    expect(findShown('這次申請沒有通過，請直接聯絡教會'), findsOneWidget);
    expect(findShown('再申請一次'), findsNothing);
    await tapText(tester, '回首頁');
    expect(findShown('加入你的教會'), findsOneWidget);
  });

  testWidgets('the admins, and only they, can mute being told of requests', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/me/notifications');
    expect(find.text('有人申請加入教會時'), findsOneWidget);
    await tester.tap(find.text('申請加入'));
    await settle(tester);
    expect(b.members['grace']!['pastor']!.mutedNotifications, {NotificationKind.joinRequest});

    await pumpApp(tester, seededChurch(as: staffMei));
    await go(tester, '/me/notifications');
    expect(find.text('申請加入'), findsNothing);
  });

  testWidgets('one already in the church is not listed; one taken back meanwhile cannot be let in', (tester) async {
    final b = seededChurch();
    b.joinRequests['grace'] = {
      'mei': request(uid: 'mei', name: '李美玉'),
      'new': request(),
    };
    await pumpApp(tester, b);
    await go(tester, '/me/members');
    expect(findShown('1 位申請加入'), findsOneWidget);

    b.joinRequests['grace']!.remove('new');
    await tester.tap(find.bySemanticsLabel('允許新朋友加入'));
    await settle(tester);
    expect(find.text('這個申請已經取消或過期了'), findsOneWidget);
    expect(b.members['grace']!['new'], isNull);
  });

  testWidgets('開放申請加入 turns at once, 儲存中… while the backend has it', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/me/invites');
    b.writeHeld = Completer();
    await tapText(tester, '開放申請加入');
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse, reason: 'off at once');
    expect(find.text('儲存中…'), findsOneWidget);
    expect(b.churches['grace']!.takesJoinRequests, isTrue, reason: 'not written yet');
    b.writeHeld!.complete();
    await settle(tester);
    expect(b.churches['grace']!.takesJoinRequests, isFalse);
  });
}
