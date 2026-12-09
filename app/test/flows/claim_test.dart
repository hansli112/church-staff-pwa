import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/core/languages.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/state/session.dart';

import '../support/harness.dart';
import '../support/seed.dart';
import '../support/telemetry.dart';

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(findShown(text).last);
  await settle(tester);
}

Future<void> go(WidgetTester tester, String location) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
  await settle(tester);
}

const meiPending = PendingMember(
  id: 'old-mei',
  name: '李美玉',
  email: 'mei@example.com',
  role: Role.leader,
  groups: {Group.rosterEditors},
  zones: [
    Zone(serviceType: 'sunday', duties: ['司琴']),
  ],
);

/// 恩典堂, moved from self-host, with 李美玉 pending; 李美玉 signs in fresh.
MemoryBackend movedChurch({bool signIn = true}) {
  final b = MemoryBackend(clock: testClock);
  final cid = b.addChurch('恩典堂', id: 'grace');
  b.setServices(cid, const [sundayService]);
  b.addMember(cid, pastor);
  b.addPending(cid, meiPending, rosterIds: [Roster.idFor('sunday', Day(2026, 10, 4))]);
  b.rosters[cid]![Roster.idFor('sunday', Day(2026, 10, 4))] = Roster(
    type: 'sunday',
    day: Day(2026, 10, 4),
    duties: const [
      Duty(role: '司琴', people: ['李美玉'], uids: {'李美玉': 'old-mei'}),
    ],
  );
  if (signIn) b.auth.signInAs('mei@example.com', uid: 'new-mei', name: '美玉');
  return b;
}

void main() {
  testWidgets('signing in with the same email offers to join; joining brings back the rosters', (tester) async {
    final b = movedChurch();
    final telemetry = RecordingTelemetry();
    await pumpApp(tester, b, overrides: [telemetryProvider.overrideWithValue(telemetry)]);
    expect(findShown('加入〈恩典堂〉？'), findsOneWidget);
    expect(findShown('你之前的服事資料已經搬到馬大別忙了'), findsOneWidget);
    await tapText(tester, '加入');

    final m = b.members['grace']!['new-mei']!;
    expect(m.role, Role.leader);
    // Self-host's roster editing was their 牧區's: its 負責人 now (#82).
    expect(m.groups, isEmpty);
    expect(m.leadTypes, ['sunday']);
    expect(m.serves('sunday', '司琴'), isTrue);
    expect(b.rosters['grace']!.values.single.duties.single.uids, {'李美玉': 'new-mei'});
    expect(b.pendingMembers['grace'], isEmpty);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('我接下來的服事'), findsOneWidget, reason: 'their roster day is theirs again');
    expect(telemetry.named('join_group'), [
      {'method': 'claim'},
    ]);
  });

  testWidgets('on the church URL, data waiting under my email is joined, not asked for', (tester) async {
    final b = movedChurch();
    b.churches['grace'] = b.churches['grace']!.copyWith(takesJoinRequests: true);
    b.addChurch('希望堂', id: 'hope');
    b.addMember('hope', const Member(uid: 'new-mei', name: '美玉'));
    await pumpApp(tester, b);
    await go(tester, '/c/grace');
    expect(findShown('加入〈恩典堂〉？'), findsOneWidget);
    expect(find.text('申請加入'), findsNothing, reason: 'theirs to take, no admin needed');
    await tapText(tester, '加入');
    expect(b.members['grace']!['new-mei']!.serves('sunday', '司琴'), isTrue);
    expect(b.joinRequests['grace'] ?? const {}, isEmpty);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('on the welcome page, declined data leaves the other ways in', (tester) async {
    await pumpApp(tester, movedChurch());
    expect(findShown('加入〈恩典堂〉？'), findsOneWidget);
    expect(findShown('加入你的教會'), findsNothing);
    await tapText(tester, '不加入');
    expect(findShown('加入〈恩典堂〉？'), findsNothing);
    expect(findShown('請教會的管理員給你邀請連結'), findsOneWidget);
    expect(findShown('建立新教會'), findsOneWidget);
  });

  testWidgets('on the church URL, declined data leaves asking to join', (tester) async {
    final b = movedChurch();
    b.churches['grace'] = b.churches['grace']!.copyWith(takesJoinRequests: true);
    b.addChurch('希望堂', id: 'hope');
    b.addMember('hope', const Member(uid: 'new-mei', name: '美玉'));
    await pumpApp(tester, b);
    await go(tester, '/c/grace');
    await tapText(tester, '不加入');
    expect(findShown('申請加入'), findsWidgets);
  });

  testWidgets('joining by invite with the email of moved data joins as it: nothing left to merge', (tester) async {
    final b = movedChurch();
    b.invites['GRACE2026'] = Invite(
      code: 'GRACE2026',
      churchId: 'grace',
      churchName: '恩典堂',
      expiresAt: testNow.add(const Duration(days: 7)),
    );
    await pumpApp(tester, b);
    await go(tester, '/c/grace/join/GRACE2026');
    await tapText(tester, '加入');
    final m = b.members['grace']!['new-mei']!;
    expect(m.role, Role.leader);
    expect(b.pendingMembers['grace'], isEmpty);
    expect(b.rosters['grace']!.values.single.duties.single.uids, {'李美玉': 'new-mei'});
  });

  testWidgets('someone whose only church was deleted is still offered the data waiting for them', (tester) async {
    final b = movedChurch();
    final gone = b.addChurch('刪除堂');
    b.addMember(gone, const Member(uid: 'new-mei', name: '美玉'));
    b.churches[gone] = b.churches[gone]!.copyWith(status: ChurchStatus.deleted);
    await pumpApp(tester, b);
    expect(findShown('〈刪除堂〉已刪除'), findsOneWidget);
    expect(findShown('加入〈恩典堂〉？'), findsOneWidget);
    await tapText(tester, '加入');
    expect(b.members['grace']!['new-mei'], isNotNull);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('joining is said once in, and not asked again while the rosters are still being pointed at them', (
    tester,
  ) async {
    final b = movedChurch();
    final repoint = b.claimRepointHeld = Completer<void>();
    await pumpApp(tester, b);
    // With 加入 to say yes to, the question is the page: the other ways in
    // once it is answered.
    expect(find.widgetWithText(FilledButton, '加入'), findsOneWidget);
    expect(findShown('建立新教會'), findsNothing);
    await tapText(tester, '加入');

    expect(find.byType(NavigationBar), findsOneWidget, reason: 'in the church already');
    expect(findShown('加入〈恩典堂〉？'), findsNothing);
    repoint.complete();
    await settle(tester);
    expect(findShown('已加入〈恩典堂〉'), findsOneWidget);
    expect(findShown('加入〈恩典堂〉？'), findsNothing);
  });

  group('by name, a pending member with no email', () {
    const huangPending = PendingMember(
      id: 'old-huang',
      name: '黃鎮台',
      zones: [
        Zone(serviceType: 'sunday', duties: ['招待']),
      ],
    );

    /// Joined by invite as 黃鎮台, the name of a pending member with no email.
    MemoryBackend joinedByInvite({String name = '黃鎮台'}) {
      final huang = Member(uid: 'huang', name: name);
      final b = seededChurch(as: huang, extra: [huang]);
      b.addPending('grace', huangPending, rosterIds: [Roster.idFor('sunday', Day(2026, 10, 18))]);
      b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 18))] = Roster(
        type: 'sunday',
        day: Day(2026, 10, 18),
        duties: const [
          Duty(role: '招待', people: ['黃鎮台'], uids: {'黃鎮台': 'old-huang'}),
        ],
      );
      return b;
    }

    testWidgets('home asks if it is them; yes brings their days, no admin needed', (tester) async {
      final b = joinedByInvite();
      await pumpApp(tester, b);
      expect(findShown('服事表上的「黃鎮台」是你嗎？'), findsOneWidget);
      expect(findShown('10/18'), findsOneWidget, reason: 'a day of theirs to know them by');
      expect(findShown('主日崇拜：招待'), findsOneWidget);
      expect(findShown('是的話，「黃鎮台」的服事和所屬聚會都會接過來'), findsOneWidget);
      await tapText(tester, '是我');

      expect(findShown('已接上「黃鎮台」的服事'), findsOneWidget);
      expect(find.textContaining('是你嗎？'), findsNothing);
      expect(b.pendingMembers['grace'], isEmpty);
      expect(b.members['grace']!['huang']!.serves('sunday', '招待'), isTrue);
      expect(b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 18))]!.duties.single.uids, {'黃鎮台': 'huang'});
    });

    testWidgets('with no days on the rosters, what they serve is said instead', (tester) async {
      final b = joinedByInvite();
      b.pendingRosterIds['grace']!['old-huang'] = [];
      await pumpApp(tester, b);
      expect(findShown('主日崇拜：招待'), findsOneWidget);
    });

    testWidgets('no keeps it for the admin, and does not ask again on this device', (tester) async {
      final b = joinedByInvite();
      await pumpApp(tester, b);
      await tapText(tester, '不是');
      expect(find.textContaining('是你嗎？'), findsNothing);
      expect(b.pendingMembers['grace']!.containsKey('old-huang'), isTrue);
    });

    testWidgets('joined as the given name, then the surname: asked about the name on the list', (tester) async {
      final b = joinedByInvite(name: '鎮台 黃');
      await pumpApp(tester, b);
      expect(findShown('服事表上的「黃鎮台」是你嗎？'), findsOneWidget);
    });

    testWidgets('joined as the given name alone: asked about the full name on the list', (tester) async {
      final b = joinedByInvite(name: '鎮台');
      await pumpApp(tester, b);
      expect(findShown('服事表上的「黃鎮台」是你嗎？'), findsOneWidget);
    });

    testWidgets('two on the list alike are not asked, the admin merges', (tester) async {
      final b = joinedByInvite(name: '鎮台');
      b.addPending('grace', const PendingMember(id: 'old-lin', name: '林鎮台'));
      await pumpApp(tester, b);
      expect(find.textContaining('是你嗎？'), findsNothing);
    });

    testWidgets('someone else in the church is not asked', (tester) async {
      final b = joinedByInvite();
      b.auth.signInAs('mei@example.com', uid: 'mei', name: '李美玉');
      await pumpApp(tester, b);
      expect(find.textContaining('是你嗎？'), findsNothing);
    });
  });

  testWidgets('declining joins nothing and does not ask again on this device', (tester) async {
    final b = movedChurch();
    await pumpApp(tester, b);
    await tapText(tester, '不加入');
    expect(findShown('加入〈恩典堂〉？'), findsNothing);
    expect(b.members['grace']!.containsKey('new-mei'), isFalse);
    expect(b.pendingMembers['grace']!.containsKey('old-mei'), isTrue, reason: 'kept for the admin');
    expect(find.text('加入你的教會'), findsOneWidget);
  });

  testWidgets('an unverified email is not asked', (tester) async {
    final b = movedChurch(signIn: false);
    await b.auth.registerWithEmail('美玉', 'mei@example.com', 'secret123', AppLanguage.zhHant);
    await pumpApp(tester, b);
    expect(find.text('到信箱點驗證連結'), findsOneWidget);
    expect(find.textContaining('加入〈恩典堂〉？'), findsNothing);
  });

  testWidgets('the sign-in page tells old password users to register again, right under a wrong password', (
    tester,
  ) async {
    await pumpApp(tester, MemoryBackend(clock: testClock));
    await tapText(tester, '用 email 登入');
    final note = findShownContaining('從舊版搬過來的同工：請用同一個 email 註冊新帳號');
    expect(note, findsOneWidget);
    expect(
      tester.getRect(note).top,
      greaterThan(tester.getRect(find.widgetWithText(TextButton, '忘記密碼')).bottom),
      reason: 'at the bottom until a password is wrong',
    );

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'mei@example.com');
    await tester.enterText(fields.at(1), 'old-password');
    await tester.tap(find.widgetWithText(FilledButton, '登入'));
    await settle(tester);
    final error = findShown('email 或密碼不對');
    expect(note, findsOneWidget, reason: 'moved, not repeated');
    expect(tester.getRect(note).top, greaterThan(tester.getRect(error).bottom));
    expect(
      tester.getRect(note).bottom,
      lessThan(tester.getRect(find.widgetWithText(FilledButton, '登入')).top),
      reason: 'under the error, before anything else',
    );
  });

  testWidgets('an admin can delete pending data, after confirming', (tester) async {
    final b = seededChurch();
    b.pendingMembers['grace'] = {'old-x': const PendingMember(id: 'old-x', name: '舊同工', email: 'x@example.com')};
    await pumpApp(tester, b);
    await go(tester, '/me/members');
    await tapText(tester, '舊同工');
    await tapText(tester, '刪除這筆資料');
    expect(findShown('對方就不能用 email 認領了。服事表上的名字會保留。'), findsOneWidget);
    await tapText(tester, '刪除');
    expect(b.pendingMembers['grace'], isEmpty);
  });

  testWidgets(
    'the merge dialog says the 身分 set before they joined go to the member',
    (tester) async {
      final b = seededChurch(
        extra: const [
          Member(uid: 'mei-google', name: '美玉', email: 'mei@gmail.com'),
        ],
      );
      b.addPending(
        'grace',
        meiPending.copyWith(
          identities: const [
            OfficeIdentity(),
            PastorIdentity(['sunday']),
          ],
        ),
      );
      await pumpApp(tester, b);
      await go(tester, '/me/members/mei-google');
      await tester.scrollUntilVisible(
        find.text('合併沒有帳號的同工'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tapText(tester, '合併沒有帳號的同工');
      await tapText(tester, '李美玉');
      expect(findShownContaining('李美玉先設好的行政、主日崇拜 牧者會一起加給美玉'), findsOneWidget);
      await tapText(tester, '合併');
      final m = b.members['grace']!['mei-google']!;
      expect(
        m.identities,
        containsAll(const [
          OfficeIdentity(),
          PastorIdentity(['sunday']),
        ]),
      );
    },
  );

  testWidgets('an admin merges pending data into someone who joined with another email', (tester) async {
    final b = seededChurch(
      extra: const [Member(uid: 'mei-google', name: '美玉', email: 'mei@gmail.com')],
    );
    b.addPending('grace', meiPending, rosterIds: [Roster.idFor('sunday', Day(2026, 10, 18))]);
    b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 18))] = Roster(
      type: 'sunday',
      day: Day(2026, 10, 18),
      duties: const [
        Duty(role: '司琴', people: ['李美玉'], uids: {'李美玉': 'old-mei'}),
      ],
    );
    await pumpApp(tester, b);
    await go(tester, '/me/members/mei-google');
    expect(b.warmedUp, contains(WarmUp.mergePending), reason: 'a merge waits on the backend');
    await tester.scrollUntilVisible(find.text('合併沒有帳號的同工'), 200, scrollable: find.byType(Scrollable).last);
    await tapText(tester, '合併沒有帳號的同工');
    await tapText(tester, '李美玉');
    expect(find.text('李美玉和美玉是同一個人？'), findsOneWidget);
    expect(findShownContaining('合併後無法分開'), findsOneWidget, reason: 'no 復原 after');
    expect(findShownContaining('主日崇拜：司琴'), findsOneWidget, reason: 'what they serve, to be sure of them');
    b.mergeHeld = Completer();
    await tapText(tester, '合併');
    await savingShows(tester);
    expect(find.text('儲存中…'), findsOneWidget, reason: 'a merge takes seconds: it shows it is on its way');
    b.mergeHeld!.complete();
    await settle(tester);
    expect(find.text('儲存中…'), findsNothing);

    final m = b.members['grace']!['mei-google']!;
    expect(m.groups, isEmpty);
    expect(m.leadTypes, ['sunday']);
    expect(m.serves('sunday', '司琴'), isTrue);
    expect(b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 18))]!.duties.single.uids, {'李美玉': 'mei-google'});
    expect(b.pendingMembers['grace'], isEmpty);
    expect(find.text('已合併'), findsOneWidget);
    expect(find.text('合併沒有帳號的同工'), findsNothing, reason: 'nothing left to merge');
  });

  testWidgets('合併 says their 小組 on a line, then each service on its own', (tester) async {
    final b = seededChurch(
      extra: const [Member(uid: 'mei-google', name: '美玉', email: 'mei@gmail.com')],
    );
    b.smallGroups['grace'] = {
      'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday'),
      'faith': const SmallGroupDetails(id: 'faith', name: '信實小組', service: 'sunday'),
    };
    b.addPending(
      'grace',
      meiPending.copyWith(
        zones: const [
          Zone(serviceType: 'sunday', duties: ['司琴', '招待']),
          Zone(serviceType: 'youth', duties: ['司會']),
        ],
        smallGroups: {'joy', 'faith'},
      ),
    );
    await pumpApp(tester, b);
    await go(tester, '/me/members/mei-google');
    await tester.scrollUntilVisible(find.text('合併沒有帳號的同工'), 200, scrollable: find.byType(Scrollable).last);
    await tapText(tester, '合併沒有帳號的同工');
    await tapText(tester, '李美玉');
    expect(
      find.byWidgetPredicate(
        (w) => w is BalancedText && w.text.startsWith('小組：信實小組、喜樂小組\n主日崇拜：司琴、招待\n青年崇拜：司會\n\n'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('someone without an email who joined by invite is offered to merge on 同工, by the same name', (
    tester,
  ) async {
    const huangPending = PendingMember(
      id: 'old-huang',
      name: '黃鎮台',
      zones: [
        Zone(serviceType: 'sunday', duties: ['招待']),
      ],
    );
    final b = seededChurch(
      extra: const [Member(uid: 'huang', name: '黃鎮台')],
    );
    b.addPending('grace', huangPending, rosterIds: [Roster.idFor('sunday', Day(2026, 10, 18))]);
    b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 18))] = Roster(
      type: 'sunday',
      day: Day(2026, 10, 18),
      duties: const [
        Duty(role: '招待', people: ['黃鎮台'], uids: {'黃鎮台': 'old-huang'}),
      ],
    );
    await pumpApp(tester, b);
    await go(tester, '/me/members');
    expect(findShownContaining('有同名、沒有帳號的同工'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('合併黃鎮台'));
    await settle(tester);
    expect(find.text('這兩位黃鎮台是同一個人？'), findsOneWidget, reason: 'one name, said once');
    await tapText(tester, '合併');

    expect(b.pendingMembers['grace'], isEmpty);
    expect(b.members['grace']!['huang']!.serves('sunday', '招待'), isTrue);
    expect(b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 18))]!.duties.single.uids, {'黃鎮台': 'huang'});
    expect(find.textContaining('有同名、沒有帳號的同工'), findsNothing);
  });

  testWidgets('only admins are offered a merge on 同工', (tester) async {
    final b = seededChurch(
      as: editor,
      extra: const [Member(uid: 'huang', name: '黃鎮台')],
    );
    b.pendingMembers['grace'] = {'old-huang': const PendingMember(id: 'old-huang', name: '黃鎮台')};
    await pumpApp(tester, b);
    await go(tester, '/me/members');
    expect(find.textContaining('有同名、沒有帳號的同工'), findsNothing);
  });

  testWidgets('picking pending data to merge lists the same name first', (tester) async {
    final b = seededChurch(
      extra: const [Member(uid: 'huang', name: '黃鎮台')],
    );
    b.pendingMembers['grace'] = {
      'old-a': const PendingMember(id: 'old-a', name: '王大明', email: 'a@example.com'),
      'old-huang': const PendingMember(id: 'old-huang', name: '黃鎮台'),
    };
    await pumpApp(tester, b);
    await go(tester, '/me/members/huang');
    await tester.scrollUntilVisible(find.text('合併沒有帳號的同工'), 200, scrollable: find.byType(Scrollable).last);
    expect(findShown('原本就在服事表上的話，合併後會接上原本的服事'), findsOneWidget);
    await tapText(tester, '合併沒有帳號的同工');
    final huang = tester.getTopLeft(findShown('黃鎮台').last).dy;
    final other = tester.getTopLeft(findShown('王大明')).dy;
    expect(huang, lessThan(other));
  });

  testWidgets('without pending data there is nothing to merge; non-admins cannot merge', (tester) async {
    await pumpApp(tester, seededChurch());
    await go(tester, '/me/members/mei');
    expect(find.text('合併沒有帳號的同工'), findsNothing);
    final b = seededChurch(as: editor);
    b.pendingMembers['grace'] = {'old-mei': meiPending};
    await expectLater(b.church('grace').mergePending('old-mei', 'mei'), throwsA(isA<Object>()));
    expect(b.pendingMembers['grace']!.length, 1);
  });

  group('picking whom to merge', () {
    const ming = Member(uid: 'ming', name: '小明');
    const wang = PendingMember(
      id: 'old-wang',
      name: '王小明',
      zones: [
        Zone(serviceType: 'sunday', duties: ['招待']),
      ],
      smallGroups: {'joy'},
    );
    const chen = PendingMember(id: 'old-chen', name: '陳大華');

    MemoryBackend church() {
      final b = seededChurch(extra: const [ming]);
      b.smallGroups['grace'] = {'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday')};
      b.pendingMembers['grace'] = {'old-chen': chen, 'old-wang': wang};
      return b;
    }

    testWidgets('one already in a service is offered it last, under 加入聚會', (tester) async {
      await pumpApp(tester, church());
      await go(tester, '/me/members/mei');
      await tester.scrollUntilVisible(find.text('合併沒有帳號的同工'), 200, scrollable: find.byType(Scrollable).last);
      final merge = tester.getTopLeft(find.text('合併沒有帳號的同工')).dy;
      expect(merge, greaterThan(tester.getTopLeft(find.text('加入聚會')).dy));
    });

    testWidgets('one in no service yet is offered it first, above 加入聚會', (tester) async {
      await pumpApp(tester, church());
      await go(tester, '/me/members/ming');
      final merge = tester.getTopLeft(find.text('合併沒有帳號的同工')).dy;
      expect(merge, lessThan(tester.getTopLeft(find.text('加入聚會')).dy));
    });

    testWidgets('a name inside theirs comes first; each says their 小組 and what they serve', (tester) async {
      await pumpApp(tester, church());
      await go(tester, '/me/members/ming');
      await tapText(tester, '合併沒有帳號的同工');
      expect(find.text('選一位沒有帳號的同工'), findsOneWidget);
      expect(tester.getTopLeft(findShown('王小明')).dy, lessThan(tester.getTopLeft(findShown('陳大華')).dy));
      expect(findShownContaining('喜樂小組'), findsOneWidget);
      expect(findShownContaining('主日崇拜：招待'), findsOneWidget);
    });

    testWidgets('the list can be searched', (tester) async {
      await pumpApp(tester, church());
      await go(tester, '/me/members/ming');
      await tapText(tester, '合併沒有帳號的同工');
      await tester.enterText(find.byType(TextField).last, '大華');
      await settle(tester);
      expect(findShown('王小明'), findsNothing);
      await tapText(tester, '陳大華');
      expect(find.text('陳大華和小明是同一個人？'), findsOneWidget);
    });
  });
}
