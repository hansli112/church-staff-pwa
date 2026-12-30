/// The contract both [Backend] adapters keep, written once against the
/// interface.
///
/// memory_contract_test.dart runs it on MemoryBackend (the widget tests'
/// and the demo's fake), firebase_contract_test.dart on FirebaseBackend
/// against the emulators, in Chrome. A rule MemoryBackend enforces belongs
/// here, so the fake cannot drift from firestore.rules, storage.rules and
/// the Cloud Functions. What the fake scripts instead (a move file's
/// contents, fetched pages, webhook deliveries, Google Calendar, photo
/// recognition, the funding target) stays out.
///
/// A refusal is always [CloudErrorCode.permissionDenied], whether the
/// security rules refused a direct read or write or a function refused.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/languages.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/event_roster.dart';
import 'package:martha/domain/holidays.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/limits.dart';
import 'package:martha/domain/offering.dart';
import 'package:martha/domain/roster_news.dart';
import 'package:martha/domain/share_changes.dart';
import 'package:martha/domain/staff_order.dart';
import 'package:martha/domain/swap.dart';

import 'world.dart';

const sunday = Service(
  id: 'sunday',
  name: '主日崇拜',
  weekdays: [DateTime.sunday],
  duties: ['司會', '司琴', '招待'],
  events: [EventTag(name: '聖餐', color: 0)],
);
const youth = Service(id: 'youth', name: '青年崇拜', weekdays: [DateTime.saturday], duties: ['司會']);

/// Somewhere nothing listens: fetching it fails at once, the same way
/// everywhere.
const unreachable = 'https://127.0.0.1:9/feed.json';

/// 恩典堂 with Sunday and youth services: 王牧師 its admin, 林同工 a roster
/// editor for Sunday, 李美玉 on staff. Signed in as 王牧師.
class Grace {
  Grace._(this.w);

  final ContractWorld w;
  late final String cid;
  late final String pastor;
  late final String editor;
  late final String mei;

  static const pastorEmail = 'pastor@example.com';
  static const editorEmail = 'editor@example.com';
  static const meiEmail = 'mei@example.com';

  CloudApi get cloud => w.backend.cloud;
  ChurchData get church => w.backend.church(cid);

  static Future<Grace> open(ContractWorld w) async {
    final g = Grace._(w);
    g.pastor = await w.signUp(pastorEmail, name: '王牧師');
    g.cid = await g.cloud.createChurch('恩典堂');
    await g.church.putServices(const [sunday, youth]);
    final invite = await g.church.joiningWrites.createInvite(validFor: const Duration(days: 7));
    g.editor = await w.signUp(editorEmail, name: '林同工');
    await g.cloud.redeemInvite(invite.code);
    g.mei = await w.signUp(meiEmail, name: '李美玉');
    await g.cloud.redeemInvite(invite.code);
    await w.signIn(pastorEmail);
    await g.church.putMember(
      Member(
        uid: g.editor,
        name: '林同工',
        // 主日崇拜's 負責人 (#82).
        identities: const [ServiceLead('sunday')],
        zones: const [
          Zone(serviceType: 'sunday', duties: ['司會']),
        ],
      ),
    );
    return g;
  }

  /// Suspends the church as a platform operator, then signs in as [as].
  Future<void> suspend({String as = pastorEmail}) async {
    await w.signUp('operator@example.com');
    await w.makeOperator('operator@example.com');
    await cloud.adminSetStatus(cid, ChurchStatus.suspended);
    await w.signIn(as);
  }
}

Roster sundayOn(int day, {List<Duty> duties = const [], List<EventTag> events = const []}) =>
    Roster(type: 'sunday', day: Day(2026, 10, day), duties: duties, events: events);

/// Who a write setting a church up is by, to [ChurchData.saveRosters]: one
/// who arranges every day whole. It only routes the write; the backend
/// checks whoever is signed in.
const arrangesAll = Member(uid: 'setup', name: '', role: Role.admin);

/// Shorthands over the compare-and-set writes, for setting a church up.
extension ContractWrites on ChurchData {
  /// Writes [rosters] where nothing is saved yet, or over [over].
  Future<void> putRosters(List<Roster> rosters, {List<Roster> over = const []}) => saveRosters(
    RosterChange(
      before: {for (final r in rosters) r.id: over.where((o) => o.id == r.id).firstOrNull},
      after: {for (final r in rosters) r.id: r},
    ),
    by: arrangesAll,
  );

  Future<void> putRoster(Roster roster, {Roster? over}) => putRosters([roster], over: [?over]);

  Future<void> dropRoster(Roster roster) => saveRosters(
    RosterChange(before: {roster.id: roster}, after: {roster.id: null}),
    by: arrangesAll,
  );

  /// Changes the rankings in [changes] of [serviceType]'s staff order as
  /// saved now; null removes one.
  Future<void> putStaffOrder(String serviceType, Map<String, List<String>?> changes) async {
    final before = await staffOrder(serviceType).first;
    await saveRosters(
      RosterChange(
        before: const {},
        after: const {},
        staffOrder: (serviceType: serviceType, before: before, after: before.withChanges(changes)),
      ),
      by: arrangesAll,
    );
  }

  Future<void> putServices(List<Service> list) async =>
      compareAndSetServiceList(before: (await services().first).services, after: list);

  Future<void> putMember(Member next) async =>
      compareAndSetMember(before: (await member(next.uid).first)!, after: next);
}

/// A 1×1 PNG.
const png = [
  0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0x00, 0x00, 0x00, 0x0d, 0x49, 0x48, 0x44, 0x52, //
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0x1f, 0x15, 0xc4,
  0x89, 0x00, 0x00, 0x00, 0x0d, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9c, 0x63, 0xf8, 0xcf, 0xc0, 0xf0,
  0x1f, 0x00, 0x05, 0x00, 0x01, 0xff, 0x89, 0x99, 0x3d, 0x1d, 0x00, 0x00, 0x00, 0x00, 0x49, 0x45,
  0x4e, 0x44, 0xae, 0x42, 0x60, 0x82,
];

Matcher fails(CloudErrorCode code, {CloudReason? reason, List<String>? churches}) {
  var m = isA<CloudException>().having((e) => e.code, 'code', code);
  if (reason != null) m = m.having((e) => e.reason, 'reason', reason);
  if (churches != null) m = m.having((e) => e.churches, 'churches', churches);
  return throwsA(m);
}

/// Refused for lack of permission, by the rules or by a function.
Matcher denied() => fails(CloudErrorCode.permissionDenied);

Matcher authFails(AuthErrorCode code) => throwsA(isA<AuthException>().having((e) => e.code, 'code', code));

/// Registers the contract's tests; [open] gives a fresh, empty world for
/// each one.
void contractTests(Future<ContractWorld> Function() open) {
  late ContractWorld w;
  setUp(() async => w = await open());

  AuthGateway auth() => w.backend.auth;
  CloudApi cloud() => w.backend.cloud;

  group('accounts', () {
    test('a password account needs a valid email, 6 characters and an unused email', () async {
      await expectLater(
        auth().registerWithEmail('A', 'not-an-email', contractPassword, AppLanguage.zhHant),
        authFails(AuthErrorCode.invalidEmail),
      );
      await expectLater(
        auth().registerWithEmail('A', 'a@example.com', '12345', AppLanguage.zhHant),
        authFails(AuthErrorCode.weakPassword),
      );
      await w.signUp('a@example.com');
      await w.signOut();
      await expectLater(
        auth().registerWithEmail('A', 'a@example.com', contractPassword, AppLanguage.zhHant),
        authFails(AuthErrorCode.emailInUse),
      );
    });

    test('a wrong password or an unknown email is an invalid credential', () async {
      final uid = await w.signUp('a@example.com');
      await w.signOut();
      await expectLater(
        auth().signInWithEmail('a@example.com', 'wrong-password'),
        authFails(AuthErrorCode.invalidCredential),
      );
      await expectLater(
        auth().signInWithEmail('b@example.com', contractPassword),
        authFails(AuthErrorCode.invalidCredential),
      );
      await auth().signInWithEmail(' a@example.com ', contractPassword);
      expect(auth().currentUser?.uid, uid);
    });

    test('a password account is unverified until the link is clicked, and cannot open a church', () async {
      await w.signUp('a@example.com', verified: false);
      expect(auth().currentUser!.verified, isFalse);
      await expectLater(cloud().createChurch('恩典堂'), fails(CloudErrorCode.unverifiedEmail));
      await w.verify('a@example.com');
      await auth().reload();
      expect(auth().currentUser!.verified, isTrue);
      expect(await cloud().createChurch('恩典堂'), isNotEmpty);
    });

    test('the operator claim', () async {
      await w.signUp('op@example.com');
      expect(await auth().isOperator(), isFalse);
      await w.makeOperator('op@example.com');
      expect(await auth().isOperator(), isTrue);
    });

    test('a profile is made once and kept; saving changes it', () async {
      final uid = await w.signUp('a@example.com');
      final profiles = w.backend.profiles;
      await profiles.ensure(UserProfile(uid: uid, name: '小明', email: 'a@example.com'));
      await profiles.ensure(UserProfile(uid: uid, name: 'Google 名字', email: 'a@example.com'));
      expect((await profiles.watch(uid).first)!.name, '小明');
      await profiles.save(UserProfile(uid: uid, name: '王小明', email: 'a@example.com', locale: 'zh-Hant'));
      final saved = (await profiles.watch(uid).first)!;
      expect((saved.name, saved.locale), ('王小明', 'zh-Hant'));
    });

    test('a profile the push setup started without a name is filled in, and what is there is kept', () async {
      final uid = await w.signUp('a@example.com');
      final profiles = w.backend.profiles;
      await w.leaveOnlyPushStatus(uid);
      await profiles.ensure(UserProfile(uid: uid, name: '小明', email: 'a@example.com'));
      var p = (await profiles.watch(uid).first)!;
      expect((p.name, p.email), ('小明', 'a@example.com'));
      await profiles.ensure(UserProfile(uid: uid, name: 'Google 名字', email: 'b@example.com'));
      p = (await profiles.watch(uid).first)!;
      expect((p.name, p.email), ('小明', 'a@example.com'));
    });

    test('the language shown is kept apart from the one chosen, and saving keeps it', () async {
      final uid = await w.signUp('a@example.com');
      final profiles = w.backend.profiles;
      await profiles.ensure(UserProfile(uid: uid, name: '小明', email: 'a@example.com'));
      await profiles.setAppLocale(uid, 'en');
      var p = (await profiles.watch(uid).first)!;
      expect((p.locale, p.appLocale), (null, 'en'));
      await profiles.save(UserProfile(uid: uid, name: '王小明', email: 'a@example.com', locale: 'zh-Hant'));
      p = (await profiles.watch(uid).first)!;
      expect((p.locale, p.appLocale), ('zh-Hant', 'en'));
      await expectLater(profiles.setAppLocale(uid, 'x' * 40), denied());
    });

    test('the day the app is open is kept, saving keeps it, and only a day is taken', () async {
      final uid = await w.signUp('a@example.com');
      final profiles = w.backend.profiles;
      await profiles.ensure(UserProfile(uid: uid, name: '小明', email: 'a@example.com'));
      await profiles.markSeen(uid, '2026-10-01');
      await profiles.save(UserProfile(uid: uid, name: '王小明', email: 'a@example.com'));
      expect((await profiles.watch(uid).first)!.seenOn, '2026-10-01');
      await expectLater(profiles.markSeen(uid, 'today'), denied());
    });

    test('a profile name holds 40 characters; far past it is refused', () async {
      // Between 40 characters and 160 UTF-16 units the rules let it through
      // and the app stops it; outside that band both say the same.
      final uid = await w.signUp('a@example.com');
      final profiles = w.backend.profiles;
      await profiles.save(UserProfile(uid: uid, name: '🙏' * 40, email: 'a@example.com'));
      expect((await profiles.watch(uid).first)!.name, '🙏' * 40);
      await expectLater(profiles.save(UserProfile(uid: uid, name: 'A' * 161, email: 'a@example.com')), denied());
    });

    test('the only admin of a church cannot delete their account', () async {
      final g = await Grace.open(w);
      await expectLater(cloud().deleteAccount(), fails(CloudErrorCode.lastAdmin, churches: ['恩典堂']));
      await g.church.putMember(Member(uid: g.editor, name: '林同工', role: Role.admin));
      await cloud().deleteAccount();
      await expectLater(
        auth().signInWithEmail(Grace.pastorEmail, contractPassword),
        authFails(AuthErrorCode.invalidCredential),
      );
      await w.signIn(Grace.editorEmail);
      expect((await g.church.members().first).map((m) => m.uid), unorderedEquals([g.editor, g.mei]));
    });

    test('a church no one else is in is deleted with its admin', () async {
      await w.signUp(Grace.pastorEmail, name: '王牧師');
      final cid = await cloud().createChurch('恩典堂');
      await cloud().deleteAccount();
      await w.signUp(Grace.editorEmail);
      await expectLater(cloud().churchPreview(cid), fails(CloudErrorCode.notFound));
    });

    test('a deleted church does not hold its admin back', () async {
      final g = await Grace.open(w);
      await g.church.deleteChurch();
      await cloud().deleteAccount();
      await expectLater(
        auth().signInWithEmail(Grace.pastorEmail, contractPassword),
        authFails(AuthErrorCode.invalidCredential),
      );
    });
  });

  group('通知列表 (#89)', () {
    NotificationItem sent(String id, String churchId, DateTime at) => NotificationItem(
      id: id,
      churchId: churchId,
      kind: NotificationKind.reminder,
      title: '平安，這週的服事',
      body: '10/25（週日）主日崇拜 司琴',
      link: '/home',
      at: at,
    );

    test('only its owner reads it, newest first; seeing one church\'s list reads only that', () async {
      final uid = await w.signUp('a@example.com', name: '小明');
      await w.backend.profiles.ensure(UserProfile(uid: uid, name: '小明', email: 'a@example.com'));
      final profiles = w.backend.profiles;
      final t = DateTime.utc(2026, 10, 25, 11);
      await w.addNotification(uid, sent('n1', 'C1', t));
      await w.addNotification(uid, sent('n2', 'C1', t.add(const Duration(hours: 1))));
      await w.addNotification(uid, sent('n3', 'C2', t.add(const Duration(minutes: 30))));

      final list = await profiles.notifications(uid).first;
      expect([for (final n in list) n.id], ['n2', 'n3', 'n1']);
      final n2 = list.first;
      expect(
        (n2.churchId, n2.kind, n2.title, n2.body, n2.link),
        (
          'C1',
          NotificationKind.reminder,
          '平安，這週的服事',
          '10/25（週日）主日崇拜 司琴',
          '/home',
        ),
      );
      expect(unreadNotifications(list, (await profiles.watch(uid).first)!.notificationsSeen), 3);

      await profiles.markNotificationsSeen(uid, 'C1', n2.at);
      final seen = (await profiles.watch(uid).first)!.notificationsSeen;
      expect(unreadNotifications(list, seen), 1, reason: "C2's is still unread");
      await profiles.save(UserProfile(uid: uid, name: '王小明', email: 'a@example.com'));
      expect((await profiles.watch(uid).first)!.notificationsSeen, seen, reason: 'saving the profile keeps it');
      // A tapped one, from a list seen in the cache: never back from what is seen.
      await profiles.markNotificationsSeen(uid, 'C1', t, onlyForward: true);
      expect((await profiles.watch(uid).first)!.notificationsSeen, seen, reason: 'n1 is older than n2, seen');
      await profiles.markNotificationsSeen(uid, 'C2', t, onlyForward: true);
      expect(
        (await profiles.watch(uid).first)!.notificationsSeen['C2']?.millisecondsSinceEpoch,
        t.millisecondsSinceEpoch,
        reason: 'never seen there: forward',
      );

      await w.signUp('b@example.com');
      await expectLater(profiles.notifications(uid).first, denied());
      await expectLater(profiles.markNotificationsSeen(uid, 'C1', n2.at), denied());
    });

    test("leaving a church takes its notifications out of the list; the other church's stay", () async {
      final g = await Grace.open(w);
      final other = await g.cloud.createChurch('活水堂');
      final invite = await w.backend.church(other).joiningWrites.createInvite(validFor: const Duration(days: 1));
      await w.signIn(Grace.meiEmail);
      await g.cloud.redeemInvite(invite.code);
      await w.addNotification(g.mei, sent('here', g.cid, DateTime.utc(2026, 10, 25)));
      await w.addNotification(g.mei, sent('there', other, DateTime.utc(2026, 10, 25)));
      await g.church.removeMember(g.mei);
      // Firebase: by the onMemberDeleted trigger, a moment later.
      await w.notificationsGone(g.mei, g.cid);
      final left = await w.backend.profiles.notifications(g.mei).first;
      expect([for (final n in left) n.id], ['there']);
    });

    test('its owner deletes some of theirs; nobody else can, and the others stay', () async {
      final uid = await w.signUp('a@example.com', name: '小明');
      await w.backend.profiles.ensure(UserProfile(uid: uid, name: '小明', email: 'a@example.com'));
      final profiles = w.backend.profiles;
      final t = DateTime.utc(2026, 10, 25, 11);
      await w.addNotification(uid, sent('n1', 'C1', t));
      await w.addNotification(uid, sent('n2', 'C1', t.add(const Duration(hours: 1))));
      await w.addNotification(uid, sent('n3', 'C2', t.add(const Duration(minutes: 30))));

      await profiles.deleteNotifications(uid, ['n1', 'n3']);
      expect([for (final n in await profiles.notifications(uid).first) n.id], ['n2']);
      await profiles.deleteNotifications(uid, const []);
      await profiles.deleteNotifications(uid, ['not-there']);

      await w.signUp('b@example.com');
      await expectLater(profiles.deleteNotifications(uid, ['n2']), denied());
      await w.signIn('a@example.com');
      expect([for (final n in await profiles.notifications(uid).first) n.id], ['n2']);
    });
  });

  group('refusals', () {
    test('a direct read or write the rules refuse fails as a function refusing does', () async {
      final g = await Grace.open(w);
      await w.signIn(Grace.meiEmail);
      await expectLater(
        g.church.save(const WebhookSetting(WebhookSettings(url: 'https://hook.example/x'))),
        denied(),
        reason: 'a function',
      );
      await expectLater(g.church.putRoster(sundayOn(4)), denied(), reason: 'a write');
      await expectLater(g.church.putRosters([sundayOn(4), sundayOn(11)]), denied(), reason: 'a batch');
      await expectLater(
        g.church.putStaffOrder('sunday', {
          '司會': ['李美玉'],
        }),
        denied(),
        reason: 'a transaction',
      );
      await expectLater(
        g.church.putMember(Member(uid: g.mei, name: '李美玉', role: Role.admin)),
        denied(),
        reason: 'an update',
      );
      await expectLater(
        g.church.joiningWrites.createInvite(validFor: const Duration(days: 7)),
        denied(),
        reason: 'outside the church',
      );
      await expectLater(g.church.uploadLogo(png), denied(), reason: 'Storage');
      await expectLater(g.church.readOnce.members(), denied(), reason: 'a one-off read');
      await expectLater(g.church.members().first, denied(), reason: 'a listener');
    });

    test('a stranger\'s direct write fails the same way', () async {
      final g = await Grace.open(w);
      await w.signUp('outsider@example.com');
      await expectLater(g.church.putRoster(sundayOn(4)), denied());
      await expectLater(g.church.removeMember(g.mei), denied());
      await expectLater(g.church.photos.quota(), denied());
    });
  });

  group('churches', () {
    test('the creator is the admin, with the default services; it is in their memberships', () async {
      final uid = await w.signUp('a@example.com', name: '王牧師');
      final cid = await cloud().createChurch('  恩典堂 ');
      final church = w.backend.church(cid);
      final c = (await church.church().first)!;
      expect((c.name, c.status), ('恩典堂', ChurchStatus.active));
      final me = (await church.member(uid).first)!;
      expect((me.name, me.role), ('王牧師', Role.admin));
      final services = (await church.services().first).services;
      expect(services.map((s) => (s.id, s.duties.join('、'))), [('sunday', '司會、敬拜、司琴、音控、投影、招待')]);
      final mine = await w.backend.memberships.watchMine(uid).first;
      expect(mine.map((m) => (m.churchId, m.member.role)), [(cid, Role.admin)]);
    });

    test("its services are in its maker's language", () async {
      await w.signUp('a@example.com');
      final cid = await cloud().createChurch('Grace Church', language: AppLanguage.en);
      final services = (await w.backend.church(cid).services().first).services;
      expect(services.map((s) => (s.name, s.duties.first)), [('Sunday Service', 'Host')]);
    });

    test('without one, the language its maker’s app last showed', () async {
      final uid = await w.signUp('a@example.com');
      await w.backend.profiles.ensure(UserProfile(uid: uid, name: 'Amy', email: 'a@example.com'));
      await w.backend.profiles.setAppLocale(uid, 'en');
      final cid = await cloud().createChurch('Grace Church');
      expect((await w.backend.church(cid).services().first).services.single.name, 'Sunday Service');
    });

    test('a church is made in the time zone asked for', () async {
      await w.signUp('a@example.com');
      final cid = await cloud().createChurch('洛杉磯恩典堂', timeZone: ChurchTimeZone.losAngeles);
      expect((await w.backend.church(cid).church().first)!.timeZone, ChurchTimeZone.losAngeles);
    });

    test('a church is made in the country asked for, else none', () async {
      await w.signUp('a@example.com');
      final cid = await cloud().createChurch('Grace', timeZone: ChurchTimeZone.toronto, country: HolidayCountry.us);
      expect((await w.backend.church(cid).church().first)!.country, 'US');
      final none = await cloud().createChurch('Grace');
      expect((await w.backend.church(none).church().first)!.country, isNull);
    });

    test('two churches may have the same name', () async {
      await w.signUp('a@example.com');
      final a = await cloud().createChurch('恩典堂');
      await w.signUp('b@example.com');
      final b = await cloud().createChurch('恩典堂');
      expect(b, isNot(a));
      expect((await w.backend.church(b).church().first)!.name, '恩典堂');
    });

    test('a church name is 1 to 60 characters as a person counts them', () async {
      await w.signUp('a@example.com');
      await expectLater(cloud().createChurch('   '), fails(CloudErrorCode.unknown));
      await expectLater(cloud().createChurch('🙏' * 61), fails(CloudErrorCode.unknown));
      expect(await cloud().createChurch('🙏' * 60), isNotEmpty, reason: '60 characters in 120 UTF-16 units');
    });

    test('only members read the church', () async {
      final g = await Grace.open(w);
      await w.signUp('outsider@example.com');
      await expectLater(g.church.church().first, denied());
      await expectLater(g.church.services().first, denied());
      await expectLater(g.church.rosters(from: Day(2026, 1, 1)).first, denied());
    });

    test('anyone may preview an open church by its ID', () async {
      final g = await Grace.open(w);
      await w.signOut();
      expect((await cloud().churchPreview(g.cid)).name, '恩典堂');
      await expectLater(cloud().churchPreview('nosuchchurch'), fails(CloudErrorCode.notFound));
      await g.suspend();
      await expectLater(cloud().churchPreview(g.cid), fails(CloudErrorCode.notFound));
    });

    // 9 to 32 UTF-16 units is the app's to stop: the rules only guard
    // against 8 × 4 (firestore.rules), MemoryBackend counts characters.
    test('the home-screen name: admins, 1 to 8 characters, null for the church name', () async {
      final g = await Grace.open(w);
      await expectLater(g.church.save(const ChurchFields(homeName: ('',))), denied());
      await expectLater(g.church.save(ChurchFields(homeName: ('A' * 33,))), denied());
      await g.church.save(ChurchFields(homeName: ('👍🏽' * 8,)));
      expect((await g.church.church().first)!.homeName, '👍🏽' * 8);
      await g.church.save(const ChurchFields(homeName: ('恩典',)));
      expect((await g.church.church().first)!.homeName, '恩典');
      await g.church.save(const ChurchFields(homeName: (null,)));
      expect((await g.church.church().first)!.homeName, isNull);
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.save(const ChurchFields(homeName: ('美玉堂',))), denied());
    });

    test("the church's own settings: each given is written, the others left", () async {
      final g = await Grace.open(w);
      await g.church.save(
        ChurchFields(homeName: ('恩典',), attendanceSince: (Day(2026, 10, 1),), takesJoinRequests: false),
      );
      final all = (await g.church.church().first)!;
      expect((all.homeName, all.attendanceSince, all.takesJoinRequests), ('恩典', Day(2026, 10, 1), false));
      await g.church.save(const ChurchFields(homeName: (null,)));
      final one = (await g.church.church().first)!;
      expect((one.homeName, one.attendanceSince, one.takesJoinRequests), (null, Day(2026, 10, 1), false));
      await g.church.save(const ChurchFields(takesJoinRequests: true));
      expect((await g.church.church().first)!.takesJoinRequests, isTrue);
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.save(const ChurchFields(takesJoinRequests: false)), denied());
      await w.signIn(Grace.pastorEmail);
      await g.church.save(const ChurchFields(attendanceSince: (null,)));
      expect((await g.church.church().first)!.attendanceSince, isNull);
    });

    test("the church's country (國家或地區): admins, one of the countries or other", () async {
      final g = await Grace.open(w);
      expect((await g.church.church().first)!.country, isNull);
      await g.church.save(const ChurchFields(country: 'JP'));
      expect((await g.church.church().first)!.country, 'JP');
      await g.church.save(const ChurchFields(country: HolidayCountry.other));
      expect((await g.church.church().first)!.country, 'other');
      await expectLater(g.church.save(const ChurchFields(country: 'FR')), denied());
      await expectLater(g.church.save(const ChurchFields(country: 'tw')), denied());
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.save(const ChurchFields(country: 'TW')), denied());
      expect((await g.church.church().first)!.country, 'other');
    });

    test("the church's time zone: Taipei until an admin sets another (#73)", () async {
      final g = await Grace.open(w);
      expect((await g.church.church().first)!.timeZone, ChurchTimeZone.taipei);
      await g.church.setTimeZone(ChurchTimeZone.chicago);
      expect((await g.church.church().first)!.timeZone, ChurchTimeZone.chicago);
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.setTimeZone(ChurchTimeZone.london), denied());
      expect((await g.church.church().first)!.timeZone, ChurchTimeZone.chicago);
    });

    test('only admins rename the church, trimmed', () async {
      final g = await Grace.open(w);
      await g.church.renameChurch(' 恩典之家 ');
      expect((await g.church.church().firstWhere((c) => c?.name == '恩典之家'))!.name, '恩典之家');
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.renameChurch('甲'), denied());
    });

    test('only admins upload the logo', () async {
      final g = await Grace.open(w);
      await g.church.uploadLogo(png);
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.uploadLogo(png), denied());
    });

    test('an admin deletes an open church and restores it', () async {
      final g = await Grace.open(w);
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.deleteChurch(), denied());
      await w.signIn(Grace.pastorEmail);
      await g.church.deleteChurch();
      final deleted = (await g.church.church().first)!;
      expect(deleted.status, ChurchStatus.deleted);
      expect(deleted.deletedAt, isNotNull);
      await g.church.restoreChurch();
      expect((await g.church.church().first)!.status, ChurchStatus.active);
      await g.church.restoreChurch();
      expect((await g.church.church().first)!.status, ChurchStatus.active, reason: 'an open church stays open');
    });

    test('a church deleted over 30 days ago cannot be restored', () async {
      final g = await Grace.open(w);
      await g.church.deleteChurch();
      await w.backdateDeletion(g.cid, const Duration(days: 31));
      await expectLater(g.church.restoreChurch(), fails(CloudErrorCode.churchClosed));
      expect((await g.church.church().first)!.status, ChurchStatus.deleted);
    });

    test('a deleted church: its members are told it is closed, its admin may only restore it', () async {
      final g = await Grace.open(w);
      await g.church.deleteChurch();
      await expectLater(g.church.deleteChurch(), fails(CloudErrorCode.churchClosed));
      await expectLater(
        g.church.save(const WebhookSetting(WebhookSettings(url: 'https://hook.example/x'))),
        fails(CloudErrorCode.churchClosed),
      );
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.restoreChurch(), denied());
      await expectLater(g.church.photos.quota(), fails(CloudErrorCode.churchClosed));
      await w.signUp('outsider@example.com');
      await expectLater(g.church.photos.quota(), denied());
      await w.signIn(Grace.pastorEmail);
      await g.church.restoreChurch();
      expect((await g.church.photos.quota()).limit, 30);
    });
  });

  group('奉獻統計 (#135)', () {
    const tithe = OfferingCategory(id: 'tithe', name: '十一奉獻');
    const thanks = OfferingCategory(id: 'thanks', name: '感恩', order: 1);
    const settings = OfferingSettings(categories: [tithe, thanks], currency: OfferingCurrency.twd);

    Future<(Grace, Day)> opened() async {
      final g = await Grace.open(w);
      final today = (await g.church.church().first)!.timeZone.today(DateTime.now());
      await g.church.save(ChurchFields(offeringSince: (today,)));
      await g.church.offering.saveSettings(settings);
      return (g, today);
    }

    test('an admin turns it on and sets the types; a 同工 reads them, sets nothing', () async {
      final (g, today) = await opened();
      expect((await g.church.church().first)!.offeringSince, today);
      await w.signIn(Grace.meiEmail);
      expect(await g.church.offering.settings().first, settings);
      await expectLater(g.church.offering.saveSettings(settings.copyWith(currency: OfferingCurrency.jpy)), denied());
    });

    test('a filler fills in and learns only that it is filled; amounts stay with who see them', () async {
      final (g, today) = await opened();
      await g.church.offering.saveFillers('service:sunday', [g.mei]);
      await w.signIn(Grace.meiEmail);
      expect(await g.church.offering.fillers('service:sunday').firstWhere((f) => f.isNotEmpty), [g.mei]);
      const given = OfferingDay(amounts: {'tithe': 1000, 'thanks': 250}, confirmedBy: '王弟兄');
      await g.church.offering.save('service:sunday', today, given);
      final filled = await g.church.offering.filled('service:sunday').firstWhere((f) => f.isNotEmpty);
      expect(filled.keys, [today]);
      await expectLater(g.church.offering.days('service:sunday').first, denied());
      await expectLater(g.church.offering.day('service:sunday', today), denied(), reason: 'hers too: through week()');
      await expectLater(
        g.church.offering.save('service:sunday', Day(2026, 1, 4), given),
        denied(),
        reason: 'a filler fills this week only',
      );
      await expectLater(g.church.offering.saveFillers('service:sunday', [g.mei, g.editor]), denied());
      expect(await g.church.offering.week('service:sunday'), {today: given}, reason: 'a filler reads back this week');
      await w.signIn(Grace.pastorEmail);
      expect((await g.church.offering.days('service:sunday').firstWhere((d) => d.isNotEmpty))[today], given);
      await g.church.offering.save('service:sunday', Day(2026, 1, 4), const OfferingDay.none());
      expect(await g.church.offering.day('service:sunday', Day(2026, 1, 4)), const OfferingDay.none());
      expect(await g.church.offering.day('service:sunday', Day(2026, 1, 5)), isNull, reason: 'none told that day');
      await g.church.offering.save('service:sunday', today, null);
      expect((await g.church.offering.filled('service:sunday').firstWhere((f) => f.length == 1)).keys, [
        Day(2026, 1, 4),
      ]);
    });

    test("a service's 奉獻統計 is off for a while: its 牧者 sets the pauses, every 同工 reads them; "
        'saving 負責回報 keeps them', () async {
      final (g, today) = await opened();
      final off = [AttendancePause.off(today)];
      expect(await g.church.offering.pauses('service:sunday').first, isEmpty, reason: 'on until turned off');
      // Before anyone was named: the doc is not there yet.
      await g.church.offering.savePauses('service:sunday', off);
      expect(await g.church.offering.pauses('service:sunday').firstWhere((p) => p.isNotEmpty), off);
      await g.church.offering.saveFillers('service:sunday', [g.mei]);
      expect(await g.church.offering.fillers('service:sunday').firstWhere((f) => f.isNotEmpty), [g.mei]);
      expect(await g.church.offering.pauses('service:sunday').first, off);
      await w.signIn(Grace.meiEmail);
      expect(await g.church.offering.pauses('service:sunday').first, off);
      await expectLater(g.church.offering.savePauses('service:sunday', const []), denied(), reason: 'a filler');
      // Off, what is missed may still be filled in.
      await g.church.offering.save('service:sunday', today, const OfferingDay(amounts: {'tithe': 1}));
      await w.signIn(Grace.editorEmail);
      await expectLater(g.church.offering.savePauses('service:sunday', const []), denied(), reason: 'a 負責人');
    });

    test('財務 sets who fills it in and never its 奉獻統計 off', () async {
      final (g, _) = await opened();
      await g.church.offering.saveSettings(settings.copyWith(access: OfferingAccess(finance: [g.mei])));
      await w.signIn(Grace.meiEmail);
      await g.church.offering.saveFillers('service:sunday', [g.mei]);
      await expectLater(
        g.church.offering.savePauses('service:sunday', [AttendancePause.off(Day(2026, 10, 4))]),
        denied(),
      );
    });

    test('a filler never changes or reads a day another filled: not its amounts, not none, not clear', () async {
      final (g, today) = await opened();
      await g.church.offering.saveFillers('service:sunday', [g.mei]);
      const money = OfferingDay(amounts: {'tithe': 9000});
      await g.church.offering.save('service:sunday', today, money);
      await w.signIn(Grace.meiEmail);
      for (final over in [
        const OfferingDay(amounts: {'tithe': 1}),
        const OfferingDay.none(),
        null,
      ]) {
        await expectLater(g.church.offering.save('service:sunday', today, over), denied());
      }
      expect(await g.church.offering.week('service:sunday'), isEmpty, reason: 'the amounts are not hers to read');
      const own = OfferingDay(amounts: {'tithe': 3});
      await g.church.offering.save('service:sunday', today.addDays(-1), own);
      expect(await g.church.offering.week('service:sunday'), {today.addDays(-1): own});
      await w.signIn(Grace.pastorEmail);
      expect((await g.church.offering.days('service:sunday').firstWhere((d) => d.isNotEmpty))[today], money);
    });

    test('行政 fills in like a filler without seeing the amounts, the switch being off', () async {
      final (g, today) = await opened();
      await g.church.putMember(Member(uid: g.mei, name: '李美玉', groups: const {Group.rosterEditors}));
      const given = OfferingDay(amounts: {'tithe': 7});
      await w.signIn(Grace.meiEmail);
      await g.church.offering.save('service:sunday', today, given);
      await expectLater(g.church.offering.days('service:sunday').first, denied());
      await expectLater(
        g.church.offering.save('service:sunday', today.addDays(-8), given),
        denied(),
        reason: 'this week only, as a filler',
      );
      expect(await g.church.offering.week('service:sunday'), {today: given});
    });

    test('a 同工 who is no filler, a 負責人 and 行政 (switch off) see and fill nothing', () async {
      final (g, today) = await opened();
      for (final email in [Grace.meiEmail, Grace.editorEmail]) {
        await w.signIn(email);
        await expectLater(g.church.offering.days('service:sunday').first, denied());
        await expectLater(
          g.church.offering.save('service:sunday', today, const OfferingDay(amounts: {'tithe': 1})),
          denied(),
        );
      }
    });

    test('a filler who is not named reads no week; a viewer reads the week too', () async {
      final (g, today) = await opened();
      const given = OfferingDay(amounts: {'tithe': 5});
      await g.church.offering.save('service:sunday', today, given);
      expect(await g.church.offering.week('service:sunday'), {today: given});
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.offering.week('service:sunday'), denied());
    });

    test('a type taken away stays under its name for what was counted; no new amount takes it', () async {
      final (g, today) = await opened();
      const was = OfferingDay(amounts: {'tithe': 5, 'thanks': 7});
      await g.church.offering.save('service:sunday', today, was);
      const gone = OfferingCategory(id: 'thanks', name: '感恩', order: 1, removed: true);
      await g.church.offering.saveSettings(settings.copyWith(categories: [tithe, gone]));
      expect((await g.church.offering.settings().first)!.categories, [tithe, gone]);
      await g.church.offering.save('service:sunday', today, was.copyWith(confirmedBy: '王'));
      await expectLater(
        g.church.offering.save('service:sunday', today.addDays(-1), const OfferingDay(amounts: {'thanks': 1})),
        throwsA(isA<CloudException>()),
      );
    });

    test('提醒 asks who fills it in, once a day; not once filled in, and not by a filler', () async {
      final (g, today) = await opened();
      final sunday = today.addDays(-(today.weekday % 7));
      await g.church.save(ChurchFields(offeringSince: (today.addDays(-20),)));
      await g.church.putRosters([Roster(type: 'sunday', day: sunday, duties: const [])]);
      expect(await g.church.offering.remind('service:sunday', sunday), (
        people: 0,
        late: false,
      ), reason: 'nobody fills it in');
      final before = sunday.addDays(-7);
      await g.church.putRosters([Roster(type: 'sunday', day: before, duties: const [])]);
      await g.church.offering.saveFillers('service:sunday', [g.mei]);
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.offering.remind('service:sunday', sunday), denied());
      await w.signIn(Grace.pastorEmail);
      expect(
        await g.church.offering.remind('service:sunday', before),
        (people: 0, late: true),
        reason: 'she may fill in only the last 7 days',
      );
      expect(await g.church.offering.remind('service:sunday', sunday), (people: 1, late: false));
      await expectLater(
        g.church.offering.remind('service:sunday', sunday),
        throwsA(isA<CloudException>().having((e) => e.reason, 'reason', CloudReason.remindedToday)),
      );
      await g.church.offering.save('service:sunday', sunday, const OfferingDay.none());
      await expectLater(
        g.church.offering.remind('service:sunday', sunday),
        throwsA(isA<CloudException>().having((e) => e.code, 'code', CloudErrorCode.conflict)),
      );
    });

    test('a type taken away or given back changes only that type, whatever else changed meanwhile', () async {
      final (g, _) = await opened();
      await g.church.offering.setTypeRemoved('thanks', removed: true);
      const gone = OfferingCategory(id: 'thanks', name: '感恩', order: 1, removed: true);
      expect((await g.church.offering.settings().first)!.categories, [tithe, gone]);
      const now = OfferingSettings(
        categories: [
          OfferingCategory(id: 'tithe', name: '什一'),
          gone,
        ],
        currency: OfferingCurrency.jpy,
        access: OfferingAccess(officeSees: true),
      );
      await g.church.offering.saveSettings(now);
      await g.church.offering.setTypeRemoved('thanks', removed: false);
      expect(
        await g.church.offering.settings().first,
        now.copyWith(
          categories: const [
            OfferingCategory(id: 'tithe', name: '什一'),
            thanks,
          ],
        ),
      );
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.offering.setTypeRemoved('thanks', removed: true), denied());
    });

    test('a type is not given back once as many as may be are in use', () async {
      final (g, _) = await opened();
      const gone = OfferingCategory(id: 'thanks', name: '感恩', order: 1, removed: true);
      final full = settings.copyWith(
        categories: [
          gone,
          for (var i = 0; i < Limits.offeringCategories; i++) OfferingCategory(id: 'c$i', name: '類$i', order: i),
        ],
      );
      await g.church.offering.saveSettings(full);
      await expectLater(
        g.church.offering.setTypeRemoved('thanks', removed: false),
        throwsA(isA<CloudException>().having((e) => e.code, 'code', CloudErrorCode.conflict)),
      );
      expect(await g.church.offering.settings().first, full);
    });

    test('an amount of a type the church has not, a negative or a too large one is refused', () async {
      final (g, today) = await opened();
      for (final bad in [
        const OfferingDay(amounts: {'zzz': 1}),
        const OfferingDay(amounts: {'tithe': -1}),
        const OfferingDay(amounts: {'tithe': Limits.offeringAmount + 1}),
        OfferingDay(amounts: const {'tithe': 1}, confirmedBy: 'x' * 41),
      ]) {
        await expectLater(g.church.offering.save('service:sunday', today, bad), throwsA(isA<CloudException>()));
      }
    });
  });

  group('a suspended church', () {
    test('its members see only its status, and may leave', () async {
      final g = await Grace.open(w);
      await g.suspend(as: Grace.meiEmail);
      expect((await g.church.church().first)!.status, ChurchStatus.suspended);
      await expectLater(g.church.services().first, denied());
      await expectLater(g.church.save(NotificationPrefs(g.mei, muted: {NotificationKind.reminder})), denied());
      await g.church.removeMember(g.mei);
      await expectLater(g.church.church().first, denied());
    });

    test('its admin can change nothing, and the functions say why', () async {
      final g = await Grace.open(w);
      await g.church.churchLink.save(const ChurchLink(title: '官網', url: 'https://grace.example'));
      await w.addPending(g.cid, const PendingMember(id: 'old-1', name: '舊同工'));
      await g.suspend();
      await expectLater(g.church.joiningWrites.createInvite(validFor: const Duration(days: 7)), denied());
      await expectLater(g.church.putRoster(sundayOn(4)), denied());
      final closed = fails(CloudErrorCode.churchClosed);
      await expectLater(g.church.deleteChurch(), closed);
      await expectLater(g.church.restoreChurch(), closed);
      await expectLater(g.church.mergePending('old-1', g.mei), closed);
      await expectLater(
        g.church.churchLink.save(const ChurchLink(title: '官網', url: 'https://grace.example', source: unreachable)),
        denied(),
      );
      await expectLater(g.church.save(const WebhookSetting(WebhookSettings(url: 'https://hook.example/x'))), closed);
      await expectLater(g.church.calendar.authUrl(), closed);
      await expectLater(g.church.photos.quota(), closed);
      expect((await g.church.church().first)!.status, ChurchStatus.suspended);
    });

    test('its members are told it is closed, whatever they may do; strangers are refused', () async {
      final g = await Grace.open(w);
      await g.suspend(as: Grace.editorEmail);
      final closed = fails(CloudErrorCode.churchClosed);
      const photo = [PhotoInput(mimeType: 'image/png', bytes: png)];
      await expectLater(g.church.photos.recognize('sunday', photo), closed);
      await expectLater(g.church.calendar.events('2026-10'), closed);
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.photos.quota(), closed);
      await expectLater(g.church.save(const WebhookSetting(WebhookSettings(url: 'https://hook.example/x'))), closed);
      await w.signUp('outsider@example.com');
      await expectLater(g.church.photos.quota(), denied());
      await expectLater(g.church.calendar.events('2026-10'), denied());
    });

    test('its invites stop working', () async {
      final g = await Grace.open(w);
      final invite = await g.church.joiningWrites.createInvite(validFor: const Duration(days: 7));
      await g.suspend();
      await w.signUp('new@example.com');
      await expectLater(cloud().previewInvite(invite.code), fails(CloudErrorCode.inviteInvalid));
      await expectLater(cloud().redeemInvite(invite.code), fails(CloudErrorCode.inviteInvalid));
    });
  });

  group('members', () {
    test('admins and roster editors read the member list; staff do not', () async {
      final g = await Grace.open(w);
      expect((await g.church.members().first).map((m) => m.uid), unorderedEquals([g.pastor, g.editor, g.mei]));
      await w.signIn(Grace.editorEmail);
      expect(await g.church.members().first, hasLength(3));
      expect(await g.church.readOnce.members(), hasLength(3));
      expect(await g.church.readOnce.pendingMembers(), isEmpty);
      await w.signIn(Grace.meiEmail);
      expect((await g.church.member(g.mei).first)!.role, Role.staff);
      await expectLater(g.church.members().first, denied());
      await expectLater(g.church.pendingMembers().first, denied());
      await expectLater(g.church.readOnce.members(), denied());
    });

    test('anyone reads their own doc, the church and 奉獻 settings once', () async {
      final g = await Grace.open(w);
      await w.signIn(Grace.meiEmail);
      expect((await g.church.readOnce.member(g.mei))!.role, Role.staff);
      expect((await g.church.readOnce.church())!.name, (await g.church.church().first)!.name);
      expect(await g.church.readOnce.offeringSettings(), await g.church.offering.settings().first);
    });

    test('an admin edits members, but never demotes themself', () async {
      final g = await Grace.open(w);
      final edited = Member(
        uid: g.mei,
        name: '李美玉',
        role: Role.leader,
        groups: const {Group.calendarEditors},
        zones: const [
          Zone(serviceType: 'sunday', duties: ['司琴', '招待']),
        ],
      );
      await g.church.putMember(edited);
      final mei = (await g.church.member(g.mei).first)!;
      expect(mei.role, edited.role);
      expect(mei.groups, edited.groups);
      expect(mei.zones, edited.zones);
      expect((await g.church.member(g.editor).first)!.canEditRosters('sunday'), isTrue);
      await expectLater(g.church.putMember(Member(uid: g.pastor, name: '王牧師')), denied());
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.putMember(Member(uid: g.mei, name: '李美玉', role: Role.admin)), denied());
    });

    test("an admin's edit is refused once the member changed meanwhile, not by the member's own settings", () async {
      final g = await Grace.open(w);
      final shown = (await g.church.member(g.mei).first)!;
      await w.signIn(Grace.meiEmail);
      await g.church.save(NotificationPrefs(g.mei, muted: {NotificationKind.reminder}));
      await w.signIn(Grace.pastorEmail);
      final leader = shown.copyWith(role: Role.leader);
      await g.church.compareAndSetMember(before: shown, after: leader);
      // Sent again, its answer lost: it is saved already.
      await g.church.compareAndSetMember(before: shown, after: leader);
      await expectLater(
        g.church.compareAndSetMember(
          before: shown,
          after: shown.copyWith(groups: {Group.calendarEditors}),
        ),
        fails(CloudErrorCode.conflict),
      );
      final mei = (await g.church.member(g.mei).first)!;
      expect(mei.role, Role.leader);
      expect(mei.groups, isEmpty);
      expect(mei.mutedNotifications, {NotificationKind.reminder});
    });

    test('granting a duty the service has changes only that member’s zones, as they are now; staff cannot', () async {
      final g = await Grace.open(w);
      await g.church.putMember(
        Member(uid: g.mei, name: '李美玉', role: Role.leader, groups: const {Group.calendarEditors}),
      );
      await g.church.grantDuty(g.mei, 'sunday', '招待');
      final mei = (await g.church.member(g.mei).first)!;
      expect(mei.role, Role.leader);
      expect(mei.groups, {Group.calendarEditors});
      expect(mei.serves('sunday', '招待'), isTrue);
      expect(mei.zoneTypes, ['sunday']);
      await expectLater(g.church.grantDuty(g.mei, 'sunday', '音控'), fails(CloudErrorCode.unknown));
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.grantDuty(g.mei, 'sunday', '司琴'), denied());
    });

    test('taking a duty off changes only that member’s duty there, as they are now; staff cannot', () async {
      final g = await Grace.open(w);
      await g.church.putMember(
        Member(
          uid: g.mei,
          name: '李美玉',
          role: Role.leader,
          zones: const [
            Zone(serviceType: 'sunday', duties: ['司琴', '音控'], smallGroups: ['以馬內利']),
          ],
        ),
      );
      await g.church.revokeDuty(g.mei, 'sunday', '司琴');
      final mei = (await g.church.member(g.mei).first)!;
      expect(mei.role, Role.leader);
      expect(mei.serves('sunday', '司琴'), isFalse);
      expect(mei.serves('sunday', '音控'), isTrue);
      expect(mei.zones.single.smallGroups, ['以馬內利'], reason: 'still in the 牧區');
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.revokeDuty(g.mei, 'sunday', '音控'), denied());
    });

    test('a member name holds 40 characters; far past it is refused', () async {
      final g = await Grace.open(w);
      await g.church.putMember(Member(uid: g.mei, name: '🙏' * 40, role: Role.staff));
      expect((await g.church.member(g.mei).first)!.name, '🙏' * 40);
      await expectLater(g.church.putMember(Member(uid: g.mei, name: 'A' * 161, role: Role.staff)), denied());
    });

    test('members leave on their own; only another admin removes someone', () async {
      final g = await Grace.open(w);
      await expectLater(g.church.removeMember(g.pastor), denied());
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.removeMember(g.editor), denied());
      await g.church.removeMember(g.mei);
      expect(await w.backend.memberships.watchMine(g.mei).first, isEmpty);
      await w.signIn(Grace.pastorEmail);
      await g.church.removeMember(g.editor);
      expect((await g.church.members().first).map((m) => m.uid), [g.pastor]);
    });

    test('notification settings are each member\'s own', () async {
      final g = await Grace.open(w);
      await w.signIn(Grace.meiEmail);
      await g.church.save(NotificationPrefs(g.mei, muted: {NotificationKind.reminder}));
      expect((await g.church.member(g.mei).first)!.mutedNotifications, {NotificationKind.reminder});
      await expectLater(g.church.save(NotificationPrefs(g.editor, muted: {NotificationKind.reminder})), denied());
    });

    test('one setting sets what it gives and leaves the rest', () async {
      final g = await Grace.open(w);
      await w.signIn(Grace.meiEmail);
      await g.church.save(NotificationPrefs(g.mei, muted: {NotificationKind.reminder}));
      await g.church.save(NotificationPrefs(g.mei, reminderHour: 8, reminderDays: 3));
      final mei = (await g.church.member(g.mei).first)!;
      expect(mei.mutedNotifications, {NotificationKind.reminder});
      expect((mei.reminderTiming, mei.reminderHour, mei.reminderDays), (ReminderTiming.weekly, 8, 3));
      await expectLater(g.church.save(NotificationPrefs(g.mei, reminderHour: 8, reminderDays: 15)), denied());
      expect((await g.church.member(g.mei).first)!.reminderHour, 8);
    });

    test('reminders come weekly until a member picks another time, which muting keeps', () async {
      final g = await Grace.open(w);
      await w.signIn(Grace.meiEmail);
      expect((await g.church.member(g.mei).first)!.reminderTiming, ReminderTiming.weekly);
      await g.church.save(NotificationPrefs(g.mei, reminderTiming: ReminderTiming.dayBefore));
      await g.church.save(NotificationPrefs(g.mei, muted: {NotificationKind.rosterChange}));
      final mei = (await g.church.member(g.mei).first)!;
      expect(mei.reminderTiming, ReminderTiming.dayBefore);
      expect(mei.mutedNotifications, {NotificationKind.rosterChange});
      await g.church.save(NotificationPrefs(g.mei, reminderTiming: ReminderTiming.both));
      final both = (await g.church.member(g.mei).first)!;
      expect(both.reminderTiming, ReminderTiming.both);
      expect(both.mutedNotifications, {NotificationKind.rosterChange});
      await expectLater(g.church.save(NotificationPrefs(g.editor, reminderTiming: ReminderTiming.both)), denied());
      expect(both.reminderHour, ReminderHours.usual);
      await g.church.save(NotificationPrefs(g.mei, reminderHour: 8));
      final eight = (await g.church.member(g.mei).first)!;
      expect(eight.reminderHour, 8);
      expect(eight.reminderTiming, ReminderTiming.both);
      await expectLater(g.church.save(NotificationPrefs(g.mei, reminderHour: 23)), denied());
      await expectLater(g.church.save(NotificationPrefs(g.editor, reminderHour: 8)), denied());
      expect(eight.reminderDays, ReminderDays.usual);
      await g.church.save(NotificationPrefs(g.mei, reminderDays: 3));
      final three = (await g.church.member(g.mei).first)!;
      expect(three.reminderDays, 3);
      expect(three.reminderHour, 8);
      await expectLater(g.church.save(NotificationPrefs(g.mei, reminderDays: 15)), denied());
      await expectLater(g.church.save(NotificationPrefs(g.editor, reminderDays: 3)), denied());
    });
  });

  group('groups (#82)', () {
    const worship = Ministry(id: 'worship', name: '敬拜團');

    /// 敬拜團, and 李美玉 主日崇拜's 司琴's 負責人.
    Future<Grace> withWorship() async {
      final g = await Grace.open(w);
      await g.church.compareAndSetMinistries(before: const [], after: const [worship]);
      await g.church.putMember((await g.church.member(g.mei).first)!.withIdentities(const [DutyLead('sunday', '司琴')]));
      return g;
    }

    test('admins keep the 事工; everyone reads them; an ID once used stays', () async {
      final g = await withWorship();
      // Sent again, its answer lost: it is saved already.
      await g.church.compareAndSetMinistries(before: const [], after: const [worship]);
      await expectLater(
        g.church.compareAndSetMinistries(before: const [], after: const []),
        fails(CloudErrorCode.conflict),
      );
      await g.church.compareAndSetMinistries(before: const [worship], after: const []);
      expect((await g.church.ministries().first).ids, ['worship']);
      await w.signIn(Grace.editorEmail);
      expect((await g.church.ministries().first).ministries, isEmpty);
      await expectLater(g.church.compareAndSetMinistries(before: const [], after: const [worship]), denied());
    });

    test("a 事工's color is set by its 負責人 or an admin, and nobody else (2026-12-06)", () async {
      final g = await withWorship();
      await g.church.setMinistryColor('worship', 3);
      expect((await g.church.ministries().first).byId('worship')?.color, 3);
      await g.church.putMember((await g.church.member(g.mei).first)!.withIdentities(const [MinistryLead('worship')]));
      await w.signIn(Grace.meiEmail);
      await g.church.setMinistryColor('worship', 5);
      expect((await g.church.ministries().first).byId('worship')?.color, 5);
      await expectLater(g.church.setMinistryColor('worship', 10), fails(CloudErrorCode.unknown));
      await w.signIn(Grace.editorEmail);
      await expectLater(g.church.setMinistryColor('worship', 1), denied());
    });

    test('改到別天 is saved only over the moves it was made on', () async {
      final g = await Grace.open(w);
      await g.church.save(ChurchFields(attendanceSince: (Day(2026, 10, 1),)));
      final id = await g.church.attendance.saveGathering(const Gathering(id: '', name: '長者共餐'));
      final attendance = g.church.attendance;
      final key = 'gathering:$id';
      final one = {Day(2026, 10, 7): Day(2026, 10, 8)};
      final both = {...one, Day(2026, 10, 14): Day(2026, 10, 15)};
      await attendance.savePauses(key, const []);
      await attendance.saveMoves(key, one, before: const {});
      await attendance.saveMoves(key, one, before: const {}); // Sent again, its answer lost.
      await attendance.saveMoves(key, both, before: one);
      await expectLater(attendance.saveMoves(key, const {}, before: one), fails(CloudErrorCode.conflict));
      expect((await attendance.watch(key).firstWhere((r) => r.moves.length == 2)).moves, both);
      await attendance.saveMoves(key, const {}, before: both);
      expect((await attendance.watch(key).firstWhere((r) => r.moves.isEmpty)).moves, isEmpty);
    });

    test("a 事工's 聚會時間 and 人數 are its 負責人's, kept on its 人數統計 (#74)", () async {
      final g = await withWorship();
      await g.church.save(ChurchFields(attendanceSince: (Day(2026, 10, 1),)));
      const key = 'ministry:worship';
      final saturdays = MeetingTime(weekday: DateTime.saturday, every: 2, startsOn: Day(2026, 10, 10));
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.attendance.saveMeetingTime(key, saturdays), denied());
      await w.signIn(Grace.pastorEmail);
      await g.church.putMember((await g.church.member(g.mei).first)!.withIdentities(const [MinistryLead('worship')]));
      await w.signIn(Grace.meiEmail);
      await g.church.attendance.saveMeetingTime(key, saturdays);
      await g.church.attendance.watch(key).firstWhere((r) => r.time == saturdays);
      await g.church.attendance.saveFillers(key, [g.editor]);
      await g.church.attendance.save(key, Day(2026, 10, 10), const AttendanceDay.count(9));
      await g.church.attendance.saveMeetingTime(key, const MeetingTime(weekday: DateTime.sunday));
      final record = await g.church.attendance
          .watch(key)
          .firstWhere((r) => r.time?.weekday == DateTime.sunday && r.days.isNotEmpty);
      expect(record.time, const MeetingTime(weekday: DateTime.sunday), reason: 'every other week, and from when, gone');
      expect(record.fillers, [g.editor]);
      expect(record.days, {Day(2026, 10, 10): const AttendanceDay.count(9)});
      await expectLater(
        g.church.attendance.saveMeetingTime(key, MeetingTime(weekday: DateTime.sunday, startsOn: Day(2026, 10, 10))),
        denied(),
        reason: 'from a day off its weekday',
      );
      await w.signIn(Grace.editorEmail);
      expect((await g.church.attendance.watch(key).first).days, {Day(2026, 10, 10): const AttendanceDay.count(9)});
      await expectLater(g.church.attendance.saveMeetingTime(key, const MeetingTime()), denied());
      await w.signIn(Grace.pastorEmail);
      await g.church.attendance.saveMeetingTime(key, const MeetingTime());
      expect(
        (await g.church.attendance.watch(key).firstWhere((r) => r.time?.weekday == null)).time,
        const MeetingTime(),
      );
    });

    test("a duty's 負責人 arranges only the duties they lead", () async {
      final g = await Grace.open(w);
      await g.church.putMember(
        (await g.church.member(g.mei).first)!.withIdentities(const [DutyLead('sunday', '司琴')]),
      );
      final day = sundayOn(
        4,
        duties: const [
          Duty(role: '司會'),
          Duty(role: '司琴'),
        ],
      );
      await g.church.putRoster(day);
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.putRoster(day.copyWith(duties: const []), over: day), denied());
      final mine = day.copyWith(
        duties: const [
          Duty(role: '司會'),
          Duty(role: '司琴', people: ['李美玉'], uids: {'李美玉': 'mei'}),
        ],
      );
      // Ids are uids in the memory backend and in Firebase alike.
      final played = mine.copyWith(
        duties: [
          mine.duties.first,
          Duty(role: '司琴', people: const ['李美玉'], uids: {'李美玉': g.mei}),
        ],
      );
      final mei = await g.church.member(g.mei).first;
      await g.church.saveRosters(
        RosterChange(before: {day.id: day}, after: {day.id: played}),
        by: mei,
      );
      expect((await g.church.rosters(from: Day(2026, 10, 1)).first).single.duties, played.duties);
      final hosted = played.copyWith(
        duties: [
          Duty(role: '司會', people: const ['李美玉'], uids: {'李美玉': g.mei}),
          played.duties.last,
        ],
      );
      await expectLater(
        g.church.saveRosters(
          RosterChange(before: {day.id: played}, after: {day.id: hosted}),
          by: mei,
        ),
        denied(),
      );
      await expectLater(
        g.church.saveRosters(
          RosterChange(before: {day.id: day}, after: {day.id: played}),
          by: mei,
        ),
        fails(CloudErrorCode.conflict),
      );
    });

    test('one way to save rosters: who writes them decides how they go, not whether they may', () async {
      final g = await Grace.open(w);
      await g.church.putMember(
        (await g.church.member(g.mei).first)!.withIdentities(const [DutyLead('sunday', '司琴')]),
      );
      final day = sundayOn(
        4,
        duties: const [
          Duty(role: '司會'),
          Duty(role: '司琴'),
        ],
      );
      await g.church.putRoster(day);
      final hosted = day.copyWith(
        duties: [
          Duty(role: '司會', people: const ['李美玉'], uids: {'李美玉': g.mei}),
          day.duties.last,
        ],
      );
      await w.signIn(Grace.meiEmail);
      final mei = await g.church.member(g.mei).first;
      await expectLater(
        g.church.saveRosters(
          RosterChange(before: {day.id: day}, after: {day.id: hosted}),
          by: mei,
        ),
        denied(),
        reason: 'a duty she does not lead, checked by the backend',
      );
      await expectLater(
        g.church.saveRosters(
          RosterChange(before: {day.id: day}, after: {day.id: hosted}),
          by: arrangesAll,
        ),
        denied(),
        reason: 'as whole days, the rules check who is signed in',
      );
      await expectLater(
        g.church.saveRosters(
          RosterChange(
            before: const {},
            after: const {},
            staffOrder: (
              serviceType: 'sunday',
              before: StaffOrder(),
              after: StaffOrder({
                '司琴': ['李美玉'],
              }),
            ),
          ),
          by: mei,
        ),
        denied(),
        reason: 'a staff order goes as whole days whoever sends it',
      );
      await w.signIn(Grace.editorEmail);
      final editor = await g.church.member(g.editor).first;
      await g.church.saveRosters(
        RosterChange(before: {day.id: day}, after: {day.id: hosted}),
        by: editor,
      );
      expect((await g.church.rosters(from: Day(2026, 10, 1)).first).single.duties, hosted.duties);
    });

    test('安排服事 (#90): its changes wait for 通知同工, sent by someone who arranges the service', () async {
      final g = await Grace.open(w);
      await w.signIn(Grace.editorEmail);
      final editor = await g.church.member(g.editor).first;
      // Ahead of any clock the backend runs on: a past day tells nobody.
      final day = Roster(type: 'sunday', day: Day(2030, 1, 6), duties: const []);
      final played = day.copyWith(
        duties: [
          Duty(role: '司琴', people: const ['李美玉'], uids: {'李美玉': g.mei}),
        ],
      );
      await g.church.saveRosters(
        RosterChange(before: {day.id: null}, after: {day.id: played}, via: RosterVia.plan),
        by: editor,
      );
      const wait = Duration(seconds: 30);
      final waits = await g.church.plannedWaiting('sunday').firstWhere((v) => v.isNotEmpty).timeout(wait);
      expect(
        [for (final p in waits) (p.rosterId, p.uid, p.roles.join())],
        [(day.id, g.mei, '')],
        reason: 'what she had before: nothing',
      );
      expect(await g.church.plannedWaiting('youth').first, isEmpty, reason: 'each service its own');
      await expectLater(g.church.notifyPlanned(['youth']), denied(), reason: 'not a service he arranges');
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.notifyPlanned(['sunday']), denied());
      await w.signIn(Grace.editorEmail);
      final told = await g.church.notifyPlanned(['sunday']);
      expect(told.people, 1);
      expect(await g.church.plannedWaiting('sunday').firstWhere((v) => v.isEmpty).timeout(wait), isEmpty);
      // Pressed in quiet hours (the backend's own clock), it waits for the
      // morning, and what changes meanwhile goes with it: nothing waits for
      // 通知同工 again.
      if (told.later) return;

      // On and off again: nothing to tell.
      final hosted = played.copyWith(
        duties: [
          Duty(role: '司琴', people: const ['李美玉'], uids: {'李美玉': g.mei}),
          Duty(role: '招待', people: const ['李美玉'], uids: {'李美玉': g.mei}),
        ],
      );
      await g.church.saveRosters(
        RosterChange(before: {day.id: played}, after: {day.id: hosted}, via: RosterVia.plan),
        by: editor,
      );
      expect(await g.church.plannedWaiting('sunday').firstWhere((v) => v.isNotEmpty).timeout(wait), isNotEmpty);
      await g.church.saveRosters(
        RosterChange(before: {day.id: hosted}, after: {day.id: played}, via: RosterVia.plan),
        by: editor,
      );
      await w.plannedGone(g.cid);
      expect(await g.church.plannedWaiting('sunday').first, isEmpty);
    });

    test('通知同工 asks who has notifications off (#341): only who arranges the service, of whom they tell', () async {
      final g = await Grace.open(w);
      await g.church.putMember(
        (await g.church.member(g.mei).first)!.copyWith(
          zones: const [
            Zone(serviceType: 'sunday', duties: ['司琴']),
          ],
        ),
      );
      for (final uid in [g.pastor, g.editor, g.mei]) {
        await w.setDevice(uid, on: false);
      }
      final everyone = [g.pastor, g.editor, g.mei];
      await w.signIn(Grace.editorEmail);
      expect(await g.church.notificationsOff(['sunday'], everyone), isEmpty, reason: 'not turned on yet');
      await w.showNotificationsOff();
      expect(
        await g.church.notificationsOff(['sunday'], everyone),
        {g.mei},
        reason: 'not himself, nor the pastor, who serves nothing there',
      );
      await expectLater(g.church.notificationsOff(['youth'], everyone), denied(), reason: 'not a service he arranges');
      await w.setDevice(g.mei, on: true);
      expect(await g.church.notificationsOff(['sunday'], everyone), isEmpty);

      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.notificationsOff(['sunday'], everyone), denied());
      await g.church.save(NotificationPrefs(g.mei, muted: const {NotificationKind.rosterChange}));
      await w.signIn(Grace.pastorEmail);
      expect(
        await g.church.notificationsOff(['sunday'], everyone),
        {g.editor, g.mei},
        reason: 'a device, but 服事表異動 off in this church',
      );
    });

    test(
      'who has notifications off (#341), asked by a 負責人: only of those of the service or duties they lead',
      () async {
        final g = await Grace.open(w);
        const wait = Duration(seconds: 30);
        final invite = await g.church.joiningWrites.createInvite(validFor: const Duration(days: 7));
        Future<String> join(String name, {List<Zone> zones = const []}) async {
          final uid = await w.signUp('${name.toLowerCase()}@example.com', name: name);
          await g.cloud.redeemInvite(invite.code);
          await w.setDevice(uid, on: false);
          await w.signIn(Grace.pastorEmail);
          if (zones.isNotEmpty) await g.church.putMember((await g.church.member(uid).first)!.copyWith(zones: zones));
          return uid;
        }

        const sound = Zone(serviceType: 'sunday', duties: ['音控']);
        final listed = await join('Listed', zones: const [sound]);
        final otherDuty = await join(
          'OtherDuty',
          zones: const [
            Zone(serviceType: 'sunday', duties: ['司琴']),
          ],
        );
        final otherService = await join(
          'OtherService',
          zones: const [
            Zone(serviceType: 'youth', duties: ['音控']),
          ],
        );
        final inGroup = await join('InGroup');
        final ahead = await join('Ahead');
        final aheadOther = await join('AheadOther');
        final goneBy = await join('GoneBy');
        final takenOff = await join('TakenOff');
        final everyone = [listed, otherDuty, otherService, inGroup, ahead, aheadOther, goneBy, takenOff];
        final joy = await g.church.saveSmallGroup(
          const SmallGroupDetails(id: '', name: '喜樂小組', service: 'sunday'),
          leads: const [],
        );
        await g.church.setGroupMember(inGroup, SmallGroup(joy), member: true);
        await g.church.putMember(
          (await g.church.member(g.mei).first)!.withIdentities(const [DutyLead('sunday', '音控')]),
        );
        await w.showNotificationsOff();

        Duty on(String role, String name, String uid) => Duty(role: role, people: [name], uids: {name: uid});
        // Ahead of, and behind, any clock the backend runs on.
        final next = Roster(
          type: 'sunday',
          day: Day(2030, 1, 6),
          duties: [on('音控', 'Ahead', ahead), on('司琴', 'AheadOther', aheadOther)],
        );
        final later = Roster(type: 'sunday', day: Day(2030, 1, 13), duties: [on('音控', 'TakenOff', takenOff)]);
        final past = Roster(type: 'sunday', day: Day(2020, 1, 5), duties: [on('音控', 'GoneBy', goneBy)]);
        await g.church.putRosters([next, later, past]);
        await w.signIn(Grace.meiEmail);
        expect(await g.church.notificationsOff(['sunday'], everyone), {
          listed,
          ahead,
          takenOff,
        }, reason: 'the duty she leads, on a day ahead');
        await w.signIn(Grace.editorEmail);
        expect(await g.church.notificationsOff(['sunday'], everyone), {
          listed,
          otherDuty,
          inGroup,
          ahead,
          aheadOther,
          takenOff,
        }, reason: 'the whole service, its 小組 too');

        // Taken off in 安排服事: still to be told, but of a day gone by.
        final editor = await g.church.member(g.editor).first;
        final emptied = [
          for (final r in [later, past]) r.copyWith(duties: const []),
        ];
        await g.church.saveRosters(
          RosterChange(
            before: {later.id: later, past.id: past},
            after: {for (final r in emptied) r.id: r},
            via: RosterVia.plan,
          ),
          by: editor,
        );
        await g.church.plannedWaiting('sunday').firstWhere((v) => v.any((p) => p.uid == takenOff)).timeout(wait);
        expect(await g.church.notificationsOff(['sunday'], [takenOff, goneBy]), {takenOff});
        await w.signIn(Grace.meiEmail);
        expect(await g.church.notificationsOff(['sunday'], everyone), {listed, ahead, takenOff});

        // Her duty given to the 小組: whoever is in it.
        await w.signIn(Grace.editorEmail);
        await g.church.putRoster(
          next.copyWith(
            duties: [
              Duty(role: '音控', people: const ['喜樂小組'], groups: {'喜樂小組': joy}),
            ],
          ),
          over: next,
        );
        await w.signIn(Grace.meiEmail);
        expect(await g.church.notificationsOff(['sunday'], everyone), {listed, inGroup, takenOff});
      },
    );

    test('who has notifications off (#341): of one without an account, their family but whoever asks', () async {
      final g = await Grace.open(w);
      const wait = Duration(seconds: 30);
      await w.signIn(Grace.editorEmail);
      final kid = await g.church.addByName('林小恩', const ServiceGroup('sunday'));
      await w.showNotificationsOff();
      for (final uid in [g.pastor, g.mei]) {
        await w.setDevice(uid, on: false);
      }
      await w.setDevice(g.editor, on: true);
      Future<Set<String>> asked() => g.church.notificationsOff(['sunday'], [kid]);
      expect(await asked(), isEmpty, reason: 'nobody to hear of her: told of by nobody, so not off');
      await w.signIn(Grace.meiEmail);
      await g.church.addFamily(kid);
      await g.church.addFamily(g.editor);
      await w.signIn(Grace.editorEmail);
      expect(await asked(), {kid}, reason: 'her mother has none on');
      final asking = (await g.church.family.asking().firstWhere((h) => h.isNotEmpty).timeout(wait)).single;
      await g.church.answerFamily(asking.id, yes: true);
      expect(await asked(), {kid}, reason: 'he has it on, but is the one asking');
      await w.signIn(Grace.pastorEmail);
      expect(await asked(), isEmpty, reason: 'he hears of her');
      await w.setDevice(g.editor, on: false);
      expect(await asked(), {kid});
      await w.setDevice(g.mei, on: true);
      expect(await asked(), isEmpty);
    });

    test('分享圖片 keeps the last picture of a month, for whoever arranges the service', () async {
      final g = await Grace.open(w);
      await g.church.putMember(
        (await g.church.member(g.mei).first)!.withIdentities(const [DutyLead('youth', '司會')]),
      );
      final december = Day(2026, 12, 1);
      final month = SharedMonth.of(
        service: 'sunday',
        month: december,
        duties: const ['司會', '司琴'],
        days: [
          Roster(
            type: 'sunday',
            day: Day(2026, 12, 6),
            duties: [
              Duty(role: '司會', people: const ['李美玉', '訪客'], uids: {'李美玉': g.mei}),
              const Duty(role: '司琴'),
            ],
          ),
          Roster(type: 'sunday', day: Day(2026, 12, 13)),
        ],
      );
      await w.signIn(Grace.editorEmail);
      expect(await g.church.shareSnapshots.last('sunday', december), isNull, reason: 'none shared yet');
      await g.church.shareSnapshots.keep(month, whole: true);
      final kept = (await g.church.shareSnapshots.last('sunday', december))!;
      expect(kept.month, month);
      expect(kept.by, g.editor);
      // 下次 shares one of its days: the other keeps when it was shared.
      final next = SharedMonth.of(
        service: 'sunday',
        month: december,
        duties: const ['司會', '司琴'],
        days: [Roster(type: 'sunday', day: Day(2026, 12, 13))],
      );
      await g.church.shareSnapshots.keep(next, whole: false);
      final after = (await g.church.shareSnapshots.last('sunday', december))!;
      expect(after.month.days, month.days);
      expect(after.atOf('2026-12-06').isAtSameMomentAs(kept.at), isTrue);
      expect(after.atOf('2026-12-13'), after.at);
      expect(await g.church.shareSnapshots.last('sunday', Day(2027, 1, 1)), isNull, reason: 'each month its own');
      await expectLater(g.church.shareSnapshots.last('youth', december), denied(), reason: 'not his service');
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.shareSnapshots.last('sunday', december), denied());
      await expectLater(g.church.shareSnapshots.keep(month, whole: true), denied());
      expect(await g.church.shareSnapshots.last('youth', december), isNull, reason: 'a duty she leads there');
      await w.signIn(Grace.pastorEmail);
      expect((await g.church.shareSnapshots.last('sunday', december))!.by, g.editor);
    });

    test("a group's 負責人 adds and takes out plain 同工 of it; the rest is the admin's", () async {
      final g = await withWorship();
      await w.signIn(Grace.meiEmail);
      // 林同工 leads 主日崇拜, a 身分; a list gives nothing, so 司琴's
      // 負責人 puts him on it (#94), and on no other.
      await g.church.grantDuty(g.editor, 'sunday', '司琴');
      expect((await g.church.member(g.editor).first)!.serves('sunday', '司琴'), isTrue);
      await expectLater(g.church.grantDuty(g.editor, 'sunday', '招待'), denied());
      await g.church.revokeDuty(g.editor, 'sunday', '司琴');
      expect((await g.church.member(g.editor).first)!.serves('sunday', '司琴'), isFalse);
      await w.signIn(Grace.pastorEmail);
      await g.church.putMember((await g.church.member(g.mei).first)!.withIdentities(const []));
      await w.signIn(Grace.editorEmail);
      await expectLater(g.church.setGroupMember(g.mei, const ServiceGroup('youth'), member: true), denied());
      // A plain 同工 now: 林同工 adds her to 主日崇拜, with the duty she played.
      await g.church.setGroupMember(g.mei, const ServiceGroup('sunday'), member: true, duties: const ['司琴']);
      final mei = (await g.church.member(g.mei).first)!;
      expect(mei.zoneTypes, ['sunday']);
      expect(mei.serves('sunday', '司琴'), isTrue);
      await g.church.setGroupMember(g.mei, const ServiceGroup('sunday'), member: false);
      expect((await g.church.member(g.mei).first)!.zoneTypes, isEmpty);
    });
  });

  group('小組 and 人數統計 (#85)', () {
    test("a service's 負責人 opens a 小組 and names its 小組長; its 小組長 sets when it meets, nothing else", () async {
      final g = await Grace.open(w);
      await w.signIn(Grace.editorEmail);
      await expectLater(
        g.church.saveSmallGroup(const SmallGroupDetails(id: '', name: '青年小組', service: 'youth')),
        denied(),
      );
      final id = await g.church.saveSmallGroup(
        const SmallGroupDetails(id: '', name: '喜樂小組', service: 'sunday'),
        leads: [g.mei],
      );
      expect((await g.church.smallGroups().first).single.name, '喜樂小組');
      await w.signIn(Grace.meiEmail);
      final mei = (await g.church.member(g.mei).first)!;
      expect(mei.identities, [SmallGroupLead(id)]);
      final joy = (await g.church.smallGroups().first).single;
      await g.church.saveSmallGroup(joy.copyWith(weekday: () => DateTime.friday));
      expect((await g.church.smallGroups().first).single.weekday, DateTime.friday);
      await expectLater(g.church.saveSmallGroup(joy.copyWith(name: '大喜樂')), denied());
      await expectLater(g.church.deleteSmallGroup(id), denied());
      await w.addPending(g.cid, PendingMember(id: 'old-huang', name: '黃鎮台', smallGroups: {id}));
      await w.signIn(Grace.editorEmail);
      await g.church.deleteSmallGroup(id);
      expect(await g.church.smallGroups().first, isEmpty);
      expect((await g.church.pendingMembers().first).single.smallGroups, isEmpty, reason: 'one without an account too');
      await w.signIn(Grace.meiEmail);
      expect((await g.church.member(g.mei).first)!.leadSmallGroups, isEmpty);
    });

    test('one in no service stays so when saved; none is opened so or taken out of its service', () async {
      final g = await Grace.open(w);
      await w.addSmallGroup(g.cid, const SmallGroupDetails(id: 'lone', name: '散組', service: ''));
      await w.signIn(Grace.pastorEmail);
      final lone = (await g.church.smallGroups().first).single;
      await g.church.saveSmallGroup(lone.copyWith(name: '自由小組'), before: lone);
      final renamed = (await g.church.smallGroups().first).single;
      expect((renamed.name, renamed.service), ('自由小組', ''));
      const fresh = SmallGroupDetails(id: '', name: '新小組', service: '');
      await expectLater(g.church.saveSmallGroup(fresh), fails(CloudErrorCode.unknown));
      final joy = await g.church.saveSmallGroup(const SmallGroupDetails(id: '', name: '喜樂小組', service: 'sunday'));
      await expectLater(
        g.church.saveSmallGroup(SmallGroupDetails(id: joy, name: '喜樂小組', service: '')),
        fails(CloudErrorCode.unknown),
      );
    });

    test('a change saying what it was made over is refused once that changed', () async {
      final g = await Grace.open(w);
      await w.signIn(Grace.editorEmail);
      final id = await g.church.saveSmallGroup(
        const SmallGroupDetails(id: '', name: '喜樂小組', service: 'sunday'),
        leads: [g.mei],
      );
      final joy = (await g.church.smallGroups().first).single;
      await g.church.saveSmallGroup(joy.copyWith(name: '喜樂'), before: joy);
      await expectLater(
        g.church.saveSmallGroup(joy.copyWith(name: '大喜樂'), before: joy),
        fails(CloudErrorCode.conflict),
      );
      final now = (await g.church.smallGroups().first).single;
      await expectLater(
        g.church.saveSmallGroup(now, before: now, leads: const [], leadsBefore: [g.editor]),
        fails(CloudErrorCode.conflict),
      );
      await g.church.saveSmallGroup(now, before: now, leads: const [], leadsBefore: [g.mei]);
      expect(now.id, id);
      expect((await g.church.smallGroups().first).single.name, '喜樂');
    });

    test("a service's 負責人 puts its 小組 in order, kept through saves; never another's or a partial list", () async {
      final g = await Grace.open(w);
      await w.signIn(Grace.editorEmail);
      final joy = await g.church.saveSmallGroup(const SmallGroupDetails(id: '', name: '喜樂小組', service: 'sunday'));
      final peace = await g.church.saveSmallGroup(const SmallGroupDetails(id: '', name: '平安小組', service: 'sunday'));
      await g.church.orderSmallGroups('sunday', [peace, joy]);
      List<(String, int?)> placed(List<SmallGroupDetails> list) => [
        for (final s in [...list]..sort((a, b) => byOrder(a.place, b.place))) (s.id, s.order),
      ];
      expect(placed(await g.church.smallGroups().first), [(peace, 0), (joy, 1)]);
      final shown = (await g.church.smallGroups().first).firstWhere((s) => s.id == joy);
      await g.church.saveSmallGroup(
        shown.copyWith(name: '喜樂'),
        before: shown.copyWith(order: () => null),
      );
      expect(placed(await g.church.smallGroups().first), [(peace, 0), (joy, 1)], reason: 'saving one keeps its place');
      await expectLater(g.church.orderSmallGroups('sunday', [joy]), fails(CloudErrorCode.conflict));
      await w.signIn(Grace.pastorEmail);
      await g.church.saveSmallGroup(SmallGroupDetails(id: peace, name: '平安小組', service: 'youth'));
      expect(
        (await g.church.smallGroups().first).firstWhere((s) => s.id == peace).order,
        isNull,
        reason: 'moved to another service: last there',
      );
      await w.signIn(Grace.editorEmail);
      await expectLater(g.church.orderSmallGroups('youth', const []), denied());
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.orderSmallGroups('sunday', [joy, peace]), denied());
    });

    test('admins put the 其他聚會 in order, kept through saves', () async {
      final g = await Grace.open(w);
      final meal = await g.church.attendance.saveGathering(const Gathering(id: '', name: '長者共餐'));
      final kids = await g.church.attendance.saveGathering(const Gathering(id: '', name: '兒童學習天地'));
      await g.church.attendance.orderGatherings([meal, kids]);
      List<String> names(List<Gathering> list) => [for (final x in list) x.name];
      expect(names(await g.church.attendance.gatherings().first), ['長者共餐', '兒童學習天地']);
      await g.church.attendance.saveGathering(Gathering(id: meal, name: '共餐'));
      final now = await g.church.attendance.gatherings().first;
      expect([for (final x in now) (x.name, x.order)], [('共餐', 0), ('兒童學習天地', 1)]);
      await expectLater(g.church.attendance.orderGatherings([kids]), fails(CloudErrorCode.conflict));
      await g.church.attendance.deleteGathering(kids);
      await expectLater(g.church.attendance.orderGatherings([kids, meal]), fails(CloudErrorCode.conflict));
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.attendance.orderGatherings([meal]), denied());
    });

    test('who a group asks fills in its 人數 and finds it; 其他聚會 are made by admins, read by all', () async {
      final g = await Grace.open(w);
      await g.church.save(ChurchFields(attendanceSince: (Day(2026, 10, 1),)));
      final id = await g.church.attendance.saveGathering(
        const Gathering(
          id: '',
          name: '長者共餐',
          time: MeetingTime(weekday: DateTime.wednesday),
        ),
      );
      await g.church.attendance.saveFillers('gathering:$id', [g.mei]);
      await w.signIn(Grace.meiEmail);
      expect((await g.church.attendance.gatherings().first).single.name, '長者共餐');
      expect(await g.church.attendance.mine().firstWhere((k) => k.isNotEmpty), {'gathering:$id'});
      await g.church.attendance.save('gathering:$id', Day(2026, 10, 7), const AttendanceDay.count(18));
      expect(
        (await g.church.attendance.watch('gathering:$id').firstWhere((r) => r.days.isNotEmpty)).days,
        {Day(2026, 10, 7): const AttendanceDay.count(18)},
      );
      await expectLater(g.church.attendance.saveFillers('gathering:$id', [g.mei, g.editor]), denied());
      await expectLater(g.church.attendance.saveGathering(Gathering(id: id, name: '共餐')), denied());
      await expectLater(
        g.church.attendance.save('service:sunday', Day(2026, 10, 4), const AttendanceDay.count(1)),
        denied(),
      );
    });

    test("leads fill in their group's 人數; 行政 reads a service's; a 同工 neither", () async {
      final g = await Grace.open(w);
      await g.church.save(ChurchFields(attendanceSince: (Day(2026, 10, 1),)));
      expect((await g.church.church().first)!.attendanceSince, Day(2026, 10, 1));
      await w.signIn(Grace.editorEmail);
      await g.church.attendance.save(
        'service:sunday',
        Day(2026, 10, 4),
        const AttendanceDay.count(120, note: '聖餐', newcomers: 3, decisions: 1),
      );
      await g.church.attendance.savePauses('service:sunday', [
        AttendancePause(from: Day(2026, 10, 5), until: Day(2026, 11, 1)),
      ]);
      final record = await g.church.attendance
          .watch('service:sunday')
          .firstWhere((r) => r.days.isNotEmpty && r.pauses.isNotEmpty);
      expect(record.days, {Day(2026, 10, 4): const AttendanceDay.count(120, note: '聖餐', newcomers: 3, decisions: 1)});
      expect(record.pauses, [AttendancePause(from: Day(2026, 10, 5), until: Day(2026, 11, 1))]);
      await expectLater(
        g.church.attendance.save('service:sunday', Day(2026, 10, 4), const AttendanceDay.count(120, newcomers: 121)),
        throwsA(isA<CloudException>()),
        reason: '新朋友 more than 人數',
      );
      await expectLater(
        g.church.attendance.save('service:sunday', Day(2026, 10, 4), const AttendanceDay.count(120, decisions: -1)),
        throwsA(isA<CloudException>()),
        reason: '決志 below 0',
      );
      await expectLater(
        g.church.attendance.save('service:youth', Day(2026, 10, 3), const AttendanceDay.none()),
        denied(),
      );
      await w.signIn(Grace.meiEmail);
      await expectLater(
        g.church.attendance.save('service:sunday', Day(2026, 10, 11), const AttendanceDay.none()),
        denied(),
      );
      await expectLater(g.church.attendance.watch('service:sunday').first, denied());
      await w.signIn(Grace.pastorEmail);
      await g.church.putMember((await g.church.member(g.mei).first)!.withIdentities(const [OfficeIdentity()]));
      await w.signIn(Grace.meiEmail);
      expect((await g.church.attendance.watch('service:sunday').first).days.keys, [Day(2026, 10, 4)]);
    });

    test("a service's 服事項目 fill in its 人數 the days they are on one, and no other day (2026-12-06)", () async {
      final g = await Grace.open(w);
      await g.church.save(ChurchFields(attendanceSince: (Day(2026, 10, 1),)));
      await g.church.putRoster(
        sundayOn(
          4,
          duties: [
            Duty(role: '招待', people: const ['李美玉'], uids: {'李美玉': g.mei}),
          ],
        ),
      );
      await g.church.putRoster(
        sundayOn(
          11,
          duties: const [
            Duty(role: '招待', people: ['路人']),
          ],
        ),
      );
      await w.signIn(Grace.meiEmail);
      await expectLater(
        g.church.attendance.save('service:sunday', Day(2026, 10, 4), const AttendanceDay.count(80)),
        denied(),
        reason: 'no 服事項目 named yet',
      );
      expect(
        await g.church.attendance.watchFillerDuties('service:sunday').first,
        isEmpty,
        reason: 'any 同工 reads it, not refused while none is named: a refused read never listens again',
      );
      await w.signIn(Grace.editorEmail);
      await g.church.attendance.saveFillers('service:sunday', const [], duties: const ['招待']);
      await w.signIn(Grace.meiEmail);
      expect(await g.church.attendance.watchFillerDuties('service:sunday').first, ['招待']);
      final named = await g.church.attendance.watch('service:sunday').firstWhere((r) => r.fillerDuties.isNotEmpty);
      expect(named.fillerDuties, ['招待'], reason: 'any 同工 reads which are named');
      await g.church.attendance.save('service:sunday', Day(2026, 10, 4), const AttendanceDay.count(80));
      await expectLater(
        g.church.attendance.save('service:sunday', Day(2026, 10, 11), const AttendanceDay.count(80)),
        denied(),
        reason: 'not on it that day',
      );
      await g.church.attendance.save('service:sunday', Day(2026, 10, 4), null);
      await expectLater(
        g.church.attendance.saveFillers('service:sunday', const [], duties: const []),
        denied(),
        reason: 'it sets nothing',
      );
      await expectLater(
        g.church.attendance.saveFillers('gathering:x', const [], duties: const ['招待']),
        denied(),
        reason: 'only a service names them',
      );
    });

    test('a 負責人 taken off 負責回報 is kept, and an older save leaves it', () async {
      final g = await Grace.open(w);
      await w.signIn(Grace.editorEmail);
      await g.church.attendance.saveFillers('service:sunday', const [], leadsOff: [g.editor]);
      final off = await g.church.attendance.watch('service:sunday').firstWhere((r) => r.leadsOff.isNotEmpty);
      expect(off.leadsOff, [g.editor]);
      await g.church.attendance.saveFillers('service:sunday', [g.mei]);
      final kept = await g.church.attendance.watch('service:sunday').firstWhere((r) => r.fillers.isNotEmpty);
      expect(kept.leadsOff, [g.editor], reason: 'a save without it leaves it');
      await g.church.attendance.saveFillers('service:sunday', [g.mei], leadsOff: const []);
      final back = await g.church.attendance.watch('service:sunday').firstWhere((r) => r.leadsOff.isEmpty);
      expect(back.fillers, [g.mei]);
    });

    test('a group\'s 人數 from a day on leave out the days before it, its pauses kept', () async {
      final g = await Grace.open(w);
      await g.church.save(ChurchFields(attendanceSince: (Day(2026, 1, 1),)));
      final pauses = [AttendancePause(from: Day(2026, 10, 5), until: Day(2026, 11, 1))];
      await g.church.attendance.savePauses('service:sunday', pauses);
      for (final day in [Day(2026, 3, 1), Day(2026, 9, 27), Day(2026, 10, 4), Day(2026, 11, 29)]) {
        await g.church.attendance.save('service:sunday', day, const AttendanceDay.count(100));
      }
      final all = await g.church.attendance.watch('service:sunday').firstWhere((r) => r.days.length == 4);
      expect(all.pauses, pauses);
      final recent = await g.church.attendance
          .watch('service:sunday', from: Day(2026, 10, 4))
          .firstWhere((r) => r.pauses.isNotEmpty);
      expect(recent.days.keys, unorderedEquals([Day(2026, 10, 4), Day(2026, 11, 29)]));
      expect(recent.pauses, pauses);
    });

    test("a service's 負責回報 stay beside the pauses; 小組 that met together are kept so (#93)", () async {
      final g = await Grace.open(w);
      await g.church.save(ChurchFields(attendanceSince: (Day(2026, 10, 1),)));
      final pauses = [AttendancePause(from: Day(2026, 10, 5), until: Day(2026, 11, 1))];
      await g.church.attendance.savePauses('service:youth', pauses);
      await g.church.attendance.saveFillers('service:youth', [g.mei]);
      await g.church.attendance.savePauses('service:youth', pauses);
      final youth = await g.church.attendance.watch('service:youth').firstWhere((r) => r.fillers.isNotEmpty);
      expect(youth.pauses, pauses);
      expect(youth.fillers, [g.mei]);

      const friday = SmallGroupDetails(id: '', name: '喜樂小組', service: 'sunday', weekday: DateTime.friday);
      final joy = await g.church.saveSmallGroup(friday);
      final peace = await g.church.saveSmallGroup(friday.copyWith(name: '平安小組'));
      final day = Day(2026, 10, 9);
      await g.church.attendance.saveTogether('small:$joy', day, AttendanceDay.count(30, together: ['small:$peace']));
      expect(
        (await g.church.attendance.watch('small:$peace').firstWhere((r) => r.days.isNotEmpty)).days[day],
        AttendanceDay.joined('small:$joy'),
      );
      await g.church.attendance.save('small:$peace', day, const AttendanceDay.count(12));
      await expectLater(
        g.church.attendance.saveTogether('small:$joy', day, AttendanceDay.count(30, together: ['small:$peace'])),
        throwsA(isA<CloudException>().having((e) => e.reason, 'reason', CloudReason.togetherFilled)),
      );
    });

    test('a 小組長 adds a plain 同工 to their 小組', () async {
      final g = await Grace.open(w);
      final id = await g.church.saveSmallGroup(
        const SmallGroupDetails(id: '', name: '喜樂小組', service: 'sunday'),
        leads: [g.editor],
      );
      await w.signIn(Grace.editorEmail);
      await g.church.setGroupMember(g.mei, SmallGroup(id), member: true);
      await w.signIn(Grace.meiEmail);
      expect((await g.church.member(g.mei).first)!.smallGroups, {id});
    });
  });

  group('rosters', () {
    test('saved rosters come back from a day on, oldest first', () async {
      final g = await Grace.open(w);
      final first = sundayOn(
        4,
        events: const [EventTag(name: '聖餐', color: 0)],
        duties: const [
          Duty(role: '司會', people: ['林同工'], uids: {'林同工': 'editor'}),
          Duty(role: '招待', people: ['陳志豪', '訪客'], uids: {'陳志豪': 'hao'}),
        ],
      );
      final second = sundayOn(11, duties: const [Duty(role: '司琴')]);
      final old = Roster(type: 'sunday', day: Day(2026, 9, 27));
      await g.church.putRosters([second, first, old]);
      expect(await g.church.rosters(from: Day(2026, 10, 1)).first, [first, second]);
      expect(await g.church.readOnce.rosters(), unorderedEquals([old, first, second]));
      expect(
        await g.church.pastRosters(from: Day(2026, 9, 27), before: Day(2026, 10, 11)),
        unorderedEquals([old, first]),
      );
      expect(await g.church.pastRosters(from: Day(2026, 9, 28), before: Day(2026, 10, 4)), isEmpty);
      expect(await g.church.rosterBefore(serviceType: 'sunday', before: Day(2026, 10, 11)), first);
      expect(await g.church.rosterBefore(serviceType: 'sunday', before: Day(2026, 10, 4)), old);
      expect(await g.church.rosterBefore(serviceType: 'sunday', before: Day(2026, 9, 27)), isNull);
      expect(await g.church.rosterBefore(serviceType: 'youth', before: Day(2026, 10, 11)), isNull);
      await g.church.dropRoster(first);
      expect(await g.church.rosters(from: Day(2026, 10, 1)).first, [second]);
    });

    test("an event's roster: admins and 行政 write and delete it; a service's 負責人 and staff only read it", () async {
      final g = await Grace.open(w);
      final party = Roster(
        type: '',
        day: Day(2026, 12, 24),
        duties: const [
          Duty(role: '主持', people: ['李美玉'], uids: {'李美玉': 'mei'}),
        ],
        forEvent: RosterEvent(eventId: 'x1', title: '聖誕晚會', lastDay: Day(2026, 12, 25)),
      );
      // 林同工 leads only sunday; an event is in no service (#84 gives
      // groups their own events).
      await w.signIn(Grace.editorEmail);
      await expectLater(g.church.putRoster(party), denied());
      await w.signIn(Grace.pastorEmail);
      await g.church.putRoster(party);
      await w.signIn(Grace.meiEmail);
      expect(await g.church.rosters(from: Day(2026, 12, 1)).first, [party]);
      await expectLater(g.church.putRoster(party.copyWith(duties: const []), over: party), denied());
      await expectLater(g.church.dropRoster(party), denied());
      // Still on the day after it began; and there to copy from later.
      expect(await g.church.rosters(from: Day(2026, 12, 25)).first, [party]);
      expect(await g.church.rosters(from: Day(2026, 12, 26)).first, isEmpty);
      expect(await g.church.eventRosters(), [party]);
      await w.signIn(Grace.pastorEmail);
      await g.church.putMember((await g.church.member(g.mei).first)!.withIdentities(const [OfficeIdentity()]));
      await w.signIn(Grace.meiEmail);
      await g.church.dropRoster(party);
      expect(await g.church.rosters(from: Day(2026, 12, 24)).first, isNot(contains(party)));
    });

    test("a service's 負責人 edits only its rosters; staff read", () async {
      final g = await Grace.open(w);
      await w.signIn(Grace.editorEmail);
      await g.church.putRoster(sundayOn(4));
      await expectLater(g.church.putRoster(Roster(type: 'youth', day: Day(2026, 10, 3))), denied());
      await w.signIn(Grace.meiEmail);
      expect(await g.church.rosters(from: Day(2026, 10, 1)).first, [sundayOn(4)]);
      await expectLater(g.church.putRoster(sundayOn(11)), denied());
      await expectLater(g.church.dropRoster(sundayOn(4)), denied());
      await w.signIn(Grace.editorEmail);
      await g.church.dropRoster(sundayOn(4));
    });

    test('nobody writes a roster for a service the church does not have', () async {
      final g = await Grace.open(w);
      await expectLater(g.church.putRoster(Roster(type: 'ghost', day: Day(2026, 10, 4))), denied());
    });

    test('the staff order is kept per duty by that service\'s editors', () async {
      final g = await Grace.open(w);
      await w.signIn(Grace.editorEmail);
      await g.church.putStaffOrder('sunday', {
        '司會': ['林同工', '王牧師'],
        '招待': ['李美玉'],
      });
      await g.church.putStaffOrder('sunday', {'招待': null});
      final order = StaffOrder({
        '司會': ['林同工', '王牧師'],
      });
      expect(await g.church.staffOrder('sunday').first, order);
      expect(await g.church.readOnce.staffOrders(), {'sunday': order});
      await expectLater(
        g.church.putStaffOrder('youth', {
          '司會': ['林同工'],
        }),
        denied(),
      );
    });

    test('admins save the services, none too (the last deleted); IDs once used stay valid', () async {
      final g = await Grace.open(w);
      await g.church.putServices(const []);
      expect((await g.church.services().first).services, isEmpty);
      const renamed = Service(id: 'sunday', name: '主日', weekdays: [DateTime.sunday], duties: ['司會']);
      await g.church.putServices(const [renamed]);
      final settings = await g.church.services().first;
      expect(settings.services, const [renamed]);
      expect(settings.ids, containsAll(['sunday', 'youth']));
      await g.church.putRoster(Roster(type: 'youth', day: Day(2026, 10, 3)));
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.putServices(const [sunday]), denied());
    });

    test('a service every other week or on some weeks of each month is saved as read, and changed again', () async {
      final g = await Grace.open(w);
      final now = (await g.church.services().first).services.firstWhere((s) => s.id == 'youth');
      final biweekly = now.meetingOn(const [DateTime.wednesday], every: 2, startsOn: Day(2026, 11, 25));
      await g.church.compareAndSetService(before: now, after: biweekly);
      expect((await g.church.services().first).byId('youth'), biweekly);
      final monthly = biweekly.meetingOn(const [DateTime.friday], monthWeeks: const [1, 3]);
      await g.church.compareAndSetService(before: biweekly, after: monthly);
      expect((await g.church.services().first).byId('youth'), monthly);
      final list = (await g.church.services().first).services;
      await g.church.putServices([for (final s in list) s.id == 'youth' ? biweekly : s]);
      expect((await g.church.services().first).byId('youth'), biweekly);
    });
  });

  group('不能服事的日子 (#91)', () {
    test("a member keeps her own; whoever arranges sees everyone's, and asks those on the lists", () async {
      final g = await Grace.open(w);
      await g.church.putMember(
        Member(
          uid: g.mei,
          name: '李美玉',
          zones: const [
            Zone(serviceType: 'sunday', duties: ['司琴']),
          ],
        ),
      );
      final trip = UnavailableDays([
        UnavailableSpan(Day(2030, 12, 20), Day(2030, 12, 27), note: '出國', can: const ['sunday/司琴']),
      ]);
      const wait = Duration(seconds: 30);
      await w.signIn(Grace.meiEmail);
      final kept = await g.church.saveUnavailable(trip, since: null);
      expect(await g.church.unavailable.of(g.mei).firstWhere((d) => !d.isEmpty).timeout(wait), trip);
      await expectLater(
        g.church.saveUnavailable(
          const UnavailableDays().add(Day(2030, 12, 1), Day(2030, 12, 1), note: '一' * 31),
          since: kept,
        ),
        throwsA(isA<CloudException>()),
        reason: 'a reason of at most 30 characters',
      );
      await expectLater(g.church.unavailable.everyones().first, denied(), reason: 'she arranges nothing');
      await expectLater(g.church.unavailable.of(g.editor).first, denied());
      await expectLater(g.church.askUnavailable('sunday', from: Day(2030, 12, 1), to: Day(2031, 1, 1)), denied());

      await w.signIn(Grace.editorEmail);
      expect((await g.church.unavailable.everyones().firstWhere((m) => m.isNotEmpty).timeout(wait))[g.mei], trip);
      expect(await g.church.unavailable.of(g.mei).first, trip);
      await g.church.saveUnavailable(const UnavailableDays(), since: null);
      expect(await g.church.unavailable.of(g.mei).first, trip, reason: 'his own, not hers');
      expect(await g.church.unavailable.sentMonths().first, isEmpty);
      await expectLater(
        g.church.askUnavailable('youth', from: Day(2030, 12, 1), to: Day(2031, 1, 1)),
        denied(),
        reason: 'not a service he arranges',
      );
      expect(await g.church.askUnavailable('sunday', from: Day(2030, 12, 1), to: Day(2031, 1, 1)), 1);
      expect(
        await g.church.remindUnavailable('sunday', from: Day(2030, 12, 1), to: Day(2031, 1, 1)),
        1,
        reason: 'she has not sent hers',
      );

      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.remindUnavailable('sunday', from: Day(2030, 12, 1), to: Day(2031, 1, 1)), denied());
      await expectLater(g.church.unavailable.sentMonths().first, denied());
      final asked = await g.church.unavailable.askedOfMe().firstWhere((a) => a != null).timeout(wait);
      expect((asked!.from, asked.to, asked.sent), (Day(2030, 12, 1), Day(2031, 1, 1), false));
      await g.church.saveUnavailable(const UnavailableDays(), since: kept);
      await g.church.sendUnavailable(month: Day(2030, 12, 1));
      final partly = await g.church.unavailable
          .askedOfMe()
          .firstWhere((a) => a?.sentMonths.has(Day(2030, 12, 1)) ?? false)
          .timeout(wait);
      expect(partly!.sent, false, reason: 'one month of the two');
      await expectLater(g.church.sendUnavailable(month: Day(2031, 3, 1)), throwsA(isA<CloudException>()));
      await g.church.sendUnavailable(month: Day(2031, 1, 1));
      expect(await g.church.unavailable.askedOfMe().firstWhere((a) => a?.sent ?? false).timeout(wait), isNotNull);
      expect(await g.church.unavailable.of(g.mei).first, const UnavailableDays());

      await w.signIn(Grace.editorEmail);
      expect(
        await g.church.unavailable.sentMonths().firstWhere((m) => m.isNotEmpty).timeout(wait),
        {
          g.mei: SentMonths([(from: Day(2030, 12, 1), to: Day(2031, 1, 1))]),
        },
      );
      expect(await g.church.remindUnavailable('sunday', from: Day(2030, 12, 1), to: Day(2031, 1, 1)), 0);
      expect(
        await g.church.askUnavailable('sunday', from: Day(2030, 12, 1), to: Day(2031, 3, 1)),
        1,
        reason: 'she sent only through January',
      );

      await w.signIn(Grace.meiEmail);
      final rest = await g.church.unavailable.askedOfMe().firstWhere((a) => a?.to == Day(2031, 3, 1)).timeout(wait);
      expect((rest!.from, rest.sent), (Day(2031, 2, 1), false));
    });
  });

  group('替人填不能服事的日子', () {
    test("an admin keeps anyone's, a 負責人 only one's without an account; nothing over a change made since", () async {
      final g = await Grace.open(w);
      const wait = Duration(seconds: 30);
      final sunday = const UnavailableDays().add(Day(2030, 12, 22), Day(2030, 12, 22));
      await w.signIn(Grace.editorEmail);
      final kid = await g.church.addByName('林小恩', const ServiceGroup('sunday'));
      await g.church.saveUnavailable(sunday, uid: kid, since: null);
      final kids = await g.church.unavailable
          .everyones()
          .map((m) => m[kid])
          .firstWhere((d) => d != null && !d.isEmpty)
          .timeout(wait);
      expect((kids!.spans.single.by, kids.spans.single.byName), (g.editor, '林同工'));
      await expectLater(g.church.saveUnavailable(sunday, uid: g.mei, since: null), denied(), reason: 'she keeps hers');

      await w.signIn(Grace.pastorEmail);
      final at = await g.church.saveUnavailable(sunday, uid: g.mei, since: null);
      await w.signIn(Grace.meiEmail);
      final mine = await g.church.unavailable.of(g.mei).firstWhere((d) => !d.isEmpty).timeout(wait);
      expect((mine.spans.single.by, mine.updatedAt), (g.pastor, at));
      await expectLater(
        g.church.saveUnavailable(const UnavailableDays(), since: null),
        throwsA(isA<CloudException>().having((e) => e.code, 'code', CloudErrorCode.conflict)),
        reason: 'made over nothing, when the pastor kept some since',
      );
      await g.church.saveUnavailable(const UnavailableDays(), since: mine.updatedAt);
      expect(await g.church.unavailable.of(g.mei).firstWhere((d) => d.isEmpty).timeout(wait), const UnavailableDays());
      expect(await g.church.unavailable.askedOfMe().first, isNull, reason: 'kept for her, she has sent nothing');
    });

    test(
      'kept for one without an account: theirs once merged into a member, joined with her own; gone with them',
      () async {
        final g = await Grace.open(w);
        const wait = Duration(seconds: 30);
        await w.signIn(Grace.editorEmail);
        final kid = await g.church.addByName('林小恩', const ServiceGroup('sunday'));
        final other = await g.church.addByName('蔡志翰', const ServiceGroup('sunday'));
        await g.church.saveUnavailable(
          const UnavailableDays().add(Day(2030, 12, 22), Day(2030, 12, 22)),
          uid: kid,
          since: null,
        );
        await g.church.saveUnavailable(
          const UnavailableDays().add(Day(2030, 12, 22), Day(2030, 12, 22)),
          uid: other,
          since: null,
        );
        await w.signIn(Grace.meiEmail);
        await g.church.saveUnavailable(
          const UnavailableDays().add(Day(2030, 12, 21), Day(2030, 12, 21), note: '出國'),
          since: null,
        );

        await w.signIn(Grace.pastorEmail);
        await g.church.unavailable.everyones().firstWhere((m) => m[other] != null && m[g.mei] != null).timeout(wait);
        await g.church.mergePending(kid, g.mei);
        await g.church.deletePendingMember(other);
        final all = await g.church.unavailable
            .everyones()
            .firstWhere((m) => m[kid] == null && m[other] == null && (m[g.mei]?.spans.length ?? 0) == 1)
            .timeout(wait);
        expect(all[g.mei], const UnavailableDays().add(Day(2030, 12, 21), Day(2030, 12, 22), note: '出國'));
      },
    );
  });

  group('家人', () {
    test('one without an account is in at once; one with an account is asked, and answers', () async {
      final g = await Grace.open(w);
      const wait = Duration(seconds: 30);
      await w.signIn(Grace.editorEmail);
      final kid = await g.church.addByName('林小恩', const ServiceGroup('sunday'));
      await w.signIn(Grace.meiEmail);
      final addable = await g.church.family.addable();
      expect(
        {for (final p in addable) p.id: (p.name, p.account)},
        {
          g.pastor: ('王牧師', true),
          g.editor: ('林同工', true),
          kid: ('林小恩', false),
        },
      );
      await expectLater(g.church.addFamily(g.mei), throwsA(isA<CloudException>()), reason: 'not herself');
      await g.church.addFamily(kid);
      await g.church.addFamily(g.editor);
      final mine =
          (await g.church.family.mine().firstWhere((h) => h.isNotEmpty && h.single.invited.isNotEmpty).timeout(wait))
              .single;
      expect(
        [mine.people, mine.noAccount, mine.invited],
        [
          [g.mei, kid],
          [kid],
          [g.editor],
        ],
      );
      expect(mine.names, {g.mei: '李美玉', kid: '林小恩', g.editor: '林同工'});

      // Who arranges and reads no households still sees that her family
      // hears of her (安排服事 counts her for 通知).
      await w.signIn(Grace.editorEmail);
      expect(
        (await g.church
                .pendingMembers()
                .firstWhere((p) => p.any((p) => p.id == kid && p.heardBy.isNotEmpty))
                .timeout(wait))
            .where((p) => p.id == kid)
            .single
            .heardBy,
        {g.mei},
      );

      await w.signIn(Grace.pastorEmail);
      expect(await g.church.family.mine().first, isEmpty, reason: 'not his family');
      expect(await g.church.family.asking().first, isEmpty);

      await w.signIn(Grace.editorEmail);
      final asking = (await g.church.family.asking().firstWhere((h) => h.isNotEmpty).timeout(wait)).single;
      expect(asking.askerOf(g.editor), '李美玉');
      await g.church.answerFamily(asking.id, yes: true);
      final joined = (await g.church.family.mine().firstWhere((h) => h.isNotEmpty).timeout(wait)).single;
      expect(
        [joined.people, joined.invited],
        [
          [g.mei, kid, g.editor],
          const <String>[],
        ],
      );

      await w.signIn(Grace.meiEmail);
      await expectLater(
        g.church.removeFromHousehold(joined.id, kid),
        throwsA(isA<CloudException>()),
        reason: 'only an admin, on their page',
      );
      await w.signIn(Grace.pastorEmail);
      final hers = await g.church.family.householdsOf(kid).firstWhere((h) => h.isNotEmpty).timeout(wait);
      expect(hers.single.id, joined.id);
      await g.church.removeFromHousehold(joined.id, kid);
      expect(await g.church.family.householdsOf(kid).firstWhere((h) => h.isEmpty).timeout(wait), isEmpty);

      await w.signIn(Grace.meiEmail);
      await g.church.removeFamily(g.editor);
      expect(
        await g.church.family.mine().firstWhere((h) => h.isEmpty).timeout(wait),
        isEmpty,
        reason: 'one alone is no family',
      );
    });
  });

  group('備註', () {
    test('whoever arranges the day keeps its note and files; everyone reads it, nobody else writes', () async {
      final g = await Grace.open(w);
      const wait = Duration(seconds: 30);
      const id = '2030-12-22_sunday';
      await w.signIn(Grace.editorEmail);
      final file = await g.church.rosterNotes.upload(
        id,
        name: '恩典夠我用.pdf',
        type: 'application/pdf',
        bytes: Uint8List.fromList([1, 2, 3]),
      );
      expect(file.size, 3);
      await g.church.rosterNotes.save(id, RosterNote(text: '歌單', files: [file]));
      final note = (await g.church.rosterNotes.watch().firstWhere((n) => n.containsKey(id)).timeout(wait))[id]!;
      expect(note.text, '歌單');
      expect([for (final f in note.files) (f.name, f.type, f.size)], [('恩典夠我用.pdf', 'application/pdf', 3)]);
      await expectLater(
        g.church.rosterNotes.save('2030-12-22_youth', const RosterNote(text: 'x')),
        denied(),
        reason: 'not a service he arranges',
      );

      await w.signIn(Grace.meiEmail);
      expect((await g.church.rosterNotes.watch().firstWhere((n) => n.containsKey(id)).timeout(wait))[id], note);
      await expectLater(g.church.rosterNotes.save(id, const RosterNote(text: 'x')), denied());
      await expectLater(
        g.church.rosterNotes.upload(id, name: 'a.pdf', type: 'application/pdf', bytes: Uint8List(1)),
        throwsA(isA<CloudException>()),
        reason: 'she arranges nothing',
      );

      await w.signIn(Grace.editorEmail);
      await g.church.rosterNotes.save(id, const RosterNote());
      expect(await g.church.rosterNotes.watch().firstWhere((n) => !n.containsKey(id)).timeout(wait), isEmpty);
    });
  });

  group('找人代／交換 (#92)', () {
    /// 李美玉 plays on 1/6, 林同工 on 1/13; both are on 司琴's list.
    Future<(Grace, Roster, Roster)> pianists() async {
      final g = await Grace.open(w);
      await g.church.putMember(
        Member(
          uid: g.mei,
          name: '李美玉',
          zones: const [
            Zone(serviceType: 'sunday', duties: ['司琴']),
          ],
        ),
      );
      await g.church.putMember(
        Member(
          uid: g.editor,
          name: '林同工',
          identities: const [ServiceLead('sunday')],
          zones: const [
            Zone(serviceType: 'sunday', duties: ['司會', '司琴']),
          ],
        ),
      );
      final mine = Roster(
        type: 'sunday',
        day: Day(2030, 1, 6),
        duties: [
          Duty(role: '司琴', people: const ['李美玉'], uids: {'李美玉': g.mei}),
        ],
      );
      final his = Roster(
        type: 'sunday',
        day: Day(2030, 1, 13),
        duties: [
          Duty(role: '司琴', people: const ['林同工'], uids: {'林同工': g.editor}),
        ],
      );
      await g.church.putRosters([mine, his]);
      return (g, mine, his);
    }

    const wait = Duration(seconds: 30);
    Future<List<String>> playing(Grace g, Roster r, int n) async {
      final saved = await g.church
          .rosters(from: r.day)
          .map((all) => all.firstWhere((x) => x.id == r.id))
          .firstWhere(
            (x) => x.duties.single.people.length == n,
          );
      return saved.duties.single.people;
    }

    test('找一位同工代: whom it may ask, then the one picked alone; their 不方便 ends it', () async {
      final (g, mine, _) = await pianists();
      await w.signIn(Grace.meiEmail);
      final people = (await g.church.coverCandidates(mine, '司琴')).people;
      expect([for (final p in people) p.name], ['林同工']);
      expect(await g.church.askCover(mine, '司琴', to: people.single.uid), 1);
      final r = (await g.church.swaps.mineOpen().firstWhere((l) => l.isNotEmpty).timeout(wait)).single;
      expect((r.chosen, r.toName), (true, '林同工'));
      expect(r.asked, [people.single.uid]);

      await w.signIn(Grace.editorEmail);
      await g.church.answerSwap(r.id, yes: false);
      expect(
        (await g.church.swaps.request(r.id).firstWhere((x) => x!.status != SwapStatus.open).timeout(wait))!.status,
        SwapStatus.declined,
      );
    });

    test('請人代: who asked is named as the duty lists them, not as an old binding had them', () async {
      final (g, _, _) = await pianists();
      // 舊名 was taken off the duty (a binding whose name is gone), listed first.
      final mine = Roster(
        type: 'sunday',
        day: Day(2030, 1, 20),
        duties: [
          Duty(role: '司琴', people: const ['李美玉'], uids: {'舊名': g.mei, '李美玉': g.mei}),
        ],
      );
      await g.church.putRosters([mine]);
      await w.signIn(Grace.meiEmail);
      expect(await g.church.askCover(mine, '司琴'), 1);
      final open = await g.church.swaps.mineOpen().firstWhere((l) => l.isNotEmpty).timeout(wait);
      expect(open.single.fromName, '李美玉');
    });

    test('one asked takes a cover, and can give it back; who asked takes theirs back', () async {
      final (g, mine, _) = await pianists();
      await w.signIn(Grace.meiEmail);
      expect(await g.church.askCover(mine, '司琴'), 1);
      await expectLater(g.church.askCover(mine, '司琴'), throwsA(isA<CloudException>()), reason: 'one at a time');
      final id = (await g.church.swaps.mineOpen().firstWhere((l) => l.isNotEmpty).timeout(wait)).single.id;

      await w.signIn(Grace.pastorEmail);
      await expectLater(g.church.swaps.request(id).first, denied(), reason: 'not asked');

      await w.signIn(Grace.editorEmail);
      expect((await g.church.swaps.request(id).first)!.kind, SwapKind.cover);
      await g.church.answerSwap(id, yes: true);
      expect(await playing(g, mine, 1).timeout(wait), ['林同工']);
      await g.church.undoSwap(id);
      expect((await g.church.swaps.request(id).firstWhere((r) => r!.isOpen).timeout(wait))!.taker, isNull);
      expect(
        (await g.church.rosters(from: mine.day).first).firstWhere((x) => x.id == mine.id).duties.single.people,
        ['李美玉'],
      );

      await w.signIn(Grace.meiEmail);
      await g.church.withdrawSwap(id);
      await w.signIn(Grace.editorEmail);
      await expectLater(
        g.church.answerSwap(id, yes: true),
        fails(CloudErrorCode.unknown, reason: CloudReason.swapClosed),
      );
    });

    test('還沒有人接手 (#267): a lead sees an open cover they are not waiting on, and only their own', () async {
      final (g, mine, _) = await pianists();
      await w.signIn(Grace.meiEmail);
      expect(await g.church.askCover(mine, '司琴'), 1);
      final id = (await g.church.swaps.mineOpen().firstWhere((l) => l.isNotEmpty).timeout(wait)).single.id;
      expect(await g.church.swaps.openCovers().first, isEmpty, reason: 'who asked');

      await w.signIn(Grace.editorEmail);
      // Listening before the row is written, as 首頁 is; opening a listener
      // while it is may miss it on the emulator (FirebaseWorld._until).
      final covers = StreamIterator(g.church.swaps.openCovers());
      addTearDown(covers.cancel);
      expect(await covers.moveNext().timeout(wait), isTrue);
      expect(covers.current, isEmpty, reason: 'asked: under 等你回覆');
      await g.church.answerSwap(id, yes: false);
      while (covers.current.isEmpty) {
        expect(await covers.moveNext().timeout(wait), isTrue);
      }
      final open = covers.current.single;
      await covers.cancel();
      expect(
        (open.requestId, open.serviceId, open.day, open.duty, open.from, open.fromName),
        (id, 'sunday', mine.day, '司琴', g.mei, '李美玉'),
      );

      await w.signIn(Grace.pastorEmail);
      expect(await g.church.swaps.openCovers().first, isEmpty, reason: 'the service has a lead');

      await w.signIn(Grace.meiEmail);
      await g.church.withdrawSwap(id);
      await w.openCoversGone(g.church.churchId);
      await w.signIn(Grace.editorEmail);
      expect(await g.church.swaps.openCovers().first.timeout(wait), isEmpty, reason: 'taken back');
    });

    test('還沒有人接手 (#267): a row leaves the list a lead has open, once the day has no 聚會', () async {
      final (g, mine, _) = await pianists();
      await w.signIn(Grace.meiEmail);
      expect(await g.church.askCover(mine, '司琴'), 1);
      final id = (await g.church.swaps.mineOpen().firstWhere((l) => l.isNotEmpty).timeout(wait)).single.id;

      await w.signIn(Grace.editorEmail);
      final covers = StreamIterator(g.church.swaps.openCovers());
      addTearDown(covers.cancel);
      expect(await covers.moveNext().timeout(wait), isTrue);
      await g.church.answerSwap(id, yes: false);
      while (covers.current.isEmpty) {
        expect(await covers.moveNext().timeout(wait), isTrue);
      }
      expect(covers.current.single.requestId, id);

      await g.church.putRosters(
        [Roster(type: mine.type, day: mine.day, duties: mine.duties, noService: true)],
        over: [mine],
      );
      // Asked of the backend as well: the list open here may show itself
      // empty for a moment on the emulator with the row still there.
      await w.openCoversGone(g.cid);
      while (covers.current.isNotEmpty) {
        expect(await covers.moveNext().timeout(wait), isTrue);
      }
    });

    test('the one asked to swap accepts, and the two days trade', () async {
      final (g, mine, his) = await pianists();
      await w.signIn(Grace.meiEmail);
      await g.church.askSwap(mine, '司琴', his, g.editor);
      final id = (await g.church.swaps.mineOpen().firstWhere((l) => l.isNotEmpty).timeout(wait)).single.id;
      await w.signIn(Grace.editorEmail);
      await g.church.answerSwap(id, yes: true);
      final days = await g.church
          .rosters(from: mine.day)
          .firstWhere(
            (all) => all.firstWhere((x) => x.id == mine.id).duties.single.people.contains('林同工'),
          );
      expect(days.firstWhere((x) => x.id == his.id).duties.single.people, ['李美玉']);
    });

    test('a day with no 聚會 is refused for every way of asking, each on a day of its own', () async {
      final (g, mine, his) = await pianists();
      Roster off(int day, String who, String uid, {bool noService = true}) => Roster(
        type: 'sunday',
        day: Day(2030, 3, day),
        duties: [
          Duty(role: '司琴', people: [who], uids: {who: uid}),
        ],
        noService: noService,
      );
      // Each refusal on a day nothing was asked on yet, so none can be
      // the answer of an open request.
      final days = [for (var i = 0; i < 4; i++) off(3 + 7 * i, '李美玉', g.mei)];
      final theirs = off(3 + 7 * 4, '林同工', g.editor);
      await g.church.putRosters([...days, theirs]);
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.askCover(days[0], '司琴'), fails(CloudErrorCode.unknown));
      await expectLater(g.church.askCover(days[1], '司琴', to: g.editor), fails(CloudErrorCode.unknown));
      await expectLater(g.church.askSwap(days[2], '司琴', his, g.editor), fails(CloudErrorCode.unknown));
      await expectLater(g.church.coverCandidates(days[3], '司琴'), fails(CloudErrorCode.unknown));
      await expectLater(g.church.swapCandidates(days[3], '司琴'), fails(CloudErrorCode.unknown));
      // The other day of a swap with none: not asked, nor a candidate.
      await expectLater(g.church.askSwap(mine, '司琴', theirs, g.editor), fails(CloudErrorCode.unknown));
      expect(await g.church.swapCandidates(mine, '司琴'), [(uid: g.editor, name: '林同工', day: his.day)]);
    });

    test('taking a request whose day, or the other day of a swap, has since no 聚會 is refused', () async {
      final (g, mine, his) = await pianists();
      await w.signIn(Grace.meiEmail);
      await g.church.askSwap(mine, '司琴', his, g.editor);
      final id = (await g.church.swaps.mineOpen().firstWhere((l) => l.isNotEmpty).timeout(wait)).single.id;
      await w.signIn(Grace.editorEmail);
      await g.church.putRosters(
        [Roster(type: his.type, day: his.day, duties: his.duties, noService: true)],
        over: [his],
      );
      await expectLater(
        g.church.answerSwap(id, yes: true),
        fails(CloudErrorCode.unknown, reason: CloudReason.swapClosed),
      );
      expect(
        (await g.church.rosters(from: mine.day).first).firstWhere((x) => x.id == mine.id).duties.single.people,
        ['李美玉'],
      );
    });

    test('和別週交換: whom it may ask; not one who cannot serve my day', () async {
      final (g, mine, his) = await pianists();
      await w.signIn(Grace.meiEmail);
      final people = await g.church.swapCandidates(mine, '司琴');
      expect([for (final p in people) (p.uid, p.name, p.day)], [(g.editor, '林同工', his.day)]);

      await w.signIn(Grace.editorEmail);
      await g.church.saveUnavailable(const UnavailableDays().add(mine.day, mine.day), since: null);
      await w.signIn(Grace.meiEmail);
      expect(await g.church.swapCandidates(mine, '司琴'), isEmpty);
      await expectLater(
        g.church.askSwap(mine, '司琴', his, g.editor),
        fails(CloudErrorCode.unknown, reason: CloudReason.away),
      );
    });
  });

  group('申請加入 (#88)', () {
    test('someone asks to join; only admins read and answer; let in, they are staff', () async {
      final g = await Grace.open(w);
      await w.signOut();
      final uid = await w.signUp('new@example.com', name: '新朋友');
      expect((await cloud().churchPreview(g.cid)).takesJoinRequests, isTrue);
      await cloud().requestToJoin(g.cid, note: '我是小明');
      expect((await cloud().churchPreview(g.cid)).joinRequest, JoinRequestState.pending);
      await expectLater(g.church.joining.requests().first, denied());

      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.joining.requests().first, denied());
      await expectLater(g.church.answerJoinRequest(uid, allow: true), denied());

      await w.signIn(Grace.pastorEmail);
      final r = (await g.church.joining.requests().first).single;
      expect((r.uid, r.name, r.email, r.note, r.rejectedAt), (uid, '新朋友', 'new@example.com', '我是小明', null));
      await g.church.answerJoinRequest(uid, allow: true);
      expect(await g.church.joining.requests().first, isEmpty);
      final me = (await g.church.member(uid).first)!;
      expect((me.name, me.role, me.zones.isEmpty), ('新朋友', Role.staff, true));
    });

    test('turned down, they see so and may ask again; a church taking none refuses', () async {
      final g = await Grace.open(w);
      await w.signOut();
      final uid = await w.signUp('new@example.com', name: '新朋友');
      await cloud().requestToJoin(g.cid);
      await w.signIn(Grace.pastorEmail);
      await g.church.answerJoinRequest(uid, allow: false);
      expect((await g.church.joining.requests().first).single.rejectedAt, isNotNull);
      await expectLater(
        g.church.answerJoinRequest(uid, allow: true),
        fails(CloudErrorCode.unknown, reason: CloudReason.requestGone),
      );
      await g.church.save(const ChurchFields(takesJoinRequests: false));
      expect((await g.church.church().first)!.takesJoinRequests, isFalse);

      await w.signIn('new@example.com');
      final preview = await cloud().churchPreview(g.cid);
      expect((preview.takesJoinRequests, preview.joinRequest), (false, JoinRequestState.rejected));
      await expectLater(
        cloud().requestToJoin(g.cid),
        fails(CloudErrorCode.unknown, reason: CloudReason.requestsClosed),
      );

      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.save(const ChurchFields(takesJoinRequests: true)), denied());
      await w.signIn(Grace.pastorEmail);
      await g.church.save(const ChurchFields(takesJoinRequests: true));
      expect((await g.church.church().first)!.takesJoinRequests, isTrue);

      await w.signIn('new@example.com');
      await cloud().requestToJoin(g.cid);
      expect((await cloud().churchPreview(g.cid)).joinRequest, JoinRequestState.pending);
      await cloud().withdrawJoinRequest(g.cid);
      expect((await cloud().churchPreview(g.cid)).joinRequest, isNull);
    });

    test('a member is told they are in, by the preview and on asking, and nothing is asked', () async {
      final g = await Grace.open(w);
      await w.signIn(Grace.meiEmail);
      expect((await cloud().churchPreview(g.cid)).member, isTrue);
      expect(await cloud().requestToJoin(g.cid), isTrue);
      expect((await cloud().churchPreview(g.cid)).joinRequest, isNull);
      await w.signOut();
      expect((await cloud().churchPreview(g.cid)).member, isFalse);
      await w.signUp('new@example.com', name: '新朋友');
      expect((await cloud().churchPreview(g.cid)).member, isFalse);
      expect(await cloud().requestToJoin(g.cid), isFalse);
    });

    test('an unverified email cannot ask yet', () async {
      final g = await Grace.open(w);
      await w.signOut();
      await w.signUp('new@example.com', name: '新朋友', verified: false);
      await expectLater(cloud().requestToJoin(g.cid), fails(CloudErrorCode.unverifiedEmail));
    });
  });

  group('invites', () {
    test('admins make, list and revoke invites, good for under 31 days', () async {
      final g = await Grace.open(w);
      await expectLater(g.church.joiningWrites.createInvite(validFor: const Duration(days: 32)), denied());
      final invite = await g.church.joiningWrites.createInvite(validFor: const Duration(days: 30));
      expect((invite.churchId, invite.churchName), (g.cid, '恩典堂'));
      expect((await g.church.joining.invites().first).map((i) => (i.code, i.revoked)), contains((invite.code, false)));
      await g.church.joiningWrites.revokeInvite(invite.code);
      expect((await g.church.joining.invites().first).map((i) => (i.code, i.revoked)), contains((invite.code, true)));
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.joiningWrites.createInvite(validFor: const Duration(days: 7)), denied());
      await expectLater(g.church.joining.invites().first, denied());
    });

    test('a live invite can have its days counted again from now; an ended one cannot', () async {
      final g = await Grace.open(w);
      final invite = await g.church.joiningWrites.createInvite(validFor: const Duration(days: 1), zoneTypes: ['youth']);
      final renewed = await g.church.joiningWrites.renewInvite(invite.code, validFor: const Duration(days: 30));
      expect(renewed.code, invite.code);
      expect(renewed.zoneTypes, ['youth']);
      expect(renewed.expiresAt.isAfter(invite.expiresAt.add(const Duration(days: 28))), isTrue);
      final listed = (await g.church.joining.invites().first).singleWhere((i) => i.code == invite.code);
      expect(listed.expiresAt.difference(renewed.expiresAt).inSeconds.abs(), lessThan(5));
      await expectLater(g.church.joiningWrites.renewInvite(invite.code, validFor: const Duration(days: 32)), denied());

      final expired = await g.church.joiningWrites.createInvite(validFor: const Duration(minutes: -1));
      await expectLater(g.church.joiningWrites.renewInvite(expired.code, validFor: const Duration(days: 30)), denied());
      await g.church.joiningWrites.revokeInvite(invite.code);
      await expectLater(g.church.joiningWrites.renewInvite(invite.code, validFor: const Duration(days: 30)), denied());

      final other = await g.church.joiningWrites.createInvite(validFor: const Duration(days: 1));
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.joiningWrites.renewInvite(other.code, validFor: const Duration(days: 30)), denied());
    });

    test('an invite joins its church as staff, once, until it expires or is revoked', () async {
      final g = await Grace.open(w);
      final invite = await g.church.joiningWrites.createInvite(validFor: const Duration(days: 7));
      final expired = await g.church.joiningWrites.createInvite(validFor: const Duration(minutes: -1));
      final revoked = await g.church.joiningWrites.createInvite(validFor: const Duration(days: 7));
      await g.church.joiningWrites.revokeInvite(revoked.code);
      await w.signOut();
      expect(await cloud().invitedChurchName(invite.code), '恩典堂');

      final uid = await w.signUp('new@example.com', name: '新朋友');
      expect((await cloud().previewInvite(invite.code.toLowerCase())).churchId, g.cid);
      expect(await cloud().redeemInvite(invite.code), g.cid);
      expect(await cloud().redeemInvite(invite.code), g.cid, reason: 'joining twice is a no-op');
      final me = (await g.church.member(uid).first)!;
      expect((me.name, me.role), ('新朋友', Role.staff));

      await expectLater(cloud().previewInvite('NOPE2345'), fails(CloudErrorCode.inviteInvalid));
      await expectLater(cloud().redeemInvite(revoked.code), fails(CloudErrorCode.inviteInvalid));
      await expectLater(cloud().redeemInvite(expired.code), fails(CloudErrorCode.inviteExpired));
    });

    test("joining with an invite's 牧區 belongs to those the church has", () async {
      final g = await Grace.open(w);
      final invite = await g.church.joiningWrites.createInvite(
        validFor: const Duration(days: 7),
        zoneTypes: ['youth', 'gone'],
      );
      expect((await g.church.joining.invites().first).firstWhere((i) => i.code == invite.code).zoneTypes, [
        'youth',
        'gone',
      ]);
      await w.signOut();
      final uid = await w.signUp('new@example.com', name: '新朋友');
      await cloud().redeemInvite(invite.code);
      final me = (await g.church.member(uid).first)!;
      expect(me.zones, const [Zone(serviceType: 'youth')]);
    });
  });

  group('church link', () {
    // Between the limit and limit × 4 UTF-16 units is the app's to stop, as
    // for the home-screen name.
    test('admins save it within its limits; members read it', () async {
      final g = await Grace.open(w);
      for (final bad in [
        const ChurchLink(title: '', url: 'https://grace.example'),
        ChurchLink(title: 'T' * 121, url: 'https://grace.example'),
        ChurchLink(title: '官網', body: 'b' * 481, url: 'https://grace.example'),
        const ChurchLink(title: '官網', url: 'http://grace.example'),
      ]) {
        await expectLater(g.church.churchLink.save(bad), denied(), reason: '${bad.title} ${bad.url}');
      }
      final link = ChurchLink(title: '👍🏽' * 30, body: '👍🏽' * 120, url: 'https://grace.example/give');
      await g.church.churchLink.save(link);
      await w.signIn(Grace.meiEmail);
      expect(await g.church.churchLink.watch().first, link);
      await expectLater(g.church.churchLink.save(null), denied());
      await w.signIn(Grace.pastorEmail);
      await g.church.churchLink.save(null);
      expect(await g.church.churchLink.watch().first, isNull);
    });

    test('another device sees the settings an admin changes', () async {
      final g = await Grace.open(w);
      final elsewhere = w.anotherDevice(g.cid);
      const link = ChurchLink(title: '官網', url: 'https://grace.example');
      const renamed = Service(id: 'sunday', name: '主日', weekdays: [DateTime.sunday], duties: ['司會']);
      await g.church.churchLink.save(link);
      await g.church.putServices(const [renamed]);
      await w.signIn(Grace.meiEmail);
      await expectLater(elsewhere.churchLink.watch(), emitsThrough(link));
      await expectLater(elsewhere.services().map((s) => s.services), emitsThrough(const [renamed]));
      await w.signIn(Grace.pastorEmail);
      await g.church.churchLink.save(null);
      await expectLater(w.anotherDevice(g.cid).churchLink.watch(), emitsThrough(isNull));
    });

    test('its content source: admins, https; a failed fetch is kept and said; it comes back with the link', () async {
      final g = await Grace.open(w);
      await expectLater(
        g.church.churchLink.save(
          const ChurchLink(title: '官網', url: 'https://grace.example', source: 'http://feed.example'),
        ),
        fails(CloudErrorCode.unknown, reason: CloudReason.notHttps),
      );

      const sourced = ChurchLink(title: '官網', url: 'https://grace.example', source: unreachable, fetchMinute: 300);
      final result = await g.church.churchLink.save(sourced);
      expect(result.error, LinkFetchError.network);
      final link = (await g.church.churchLink.watch().first)!;
      expect((link.source, link.fetchMinute), (unreachable, 300));
      final content = (await g.church.churchLink.content().first)!;
      expect((content.source, content.error), (unreachable, LinkFetchError.network));
      expect(content.fetchedAt, isNull);

      // The same source again is not fetched again.
      final renamed = await g.church.churchLink.save(
        const ChurchLink(title: '教會官網', url: 'https://grace.example', source: unreachable, fetchMinute: 300),
      );
      expect(renamed.ok, isTrue);
      expect((await g.church.churchLink.watch().first)!.title, '教會官網');

      // Removed, then put back as it was (undo): the source comes back too.
      await g.church.churchLink.save(null);
      await g.church.churchLink.save(sourced);
      final back = (await g.church.churchLink.watch().first)!;
      expect((back.title, back.source, back.fetchMinute), ('官網', unreachable, 300));

      await g.church.churchLink.save(const ChurchLink(title: '官網', url: 'https://grace.example'));
      expect((await g.church.churchLink.watch().first)!.source, isNull);
      expect(await g.church.churchLink.content().first, isNull);

      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.churchLink.save(sourced), denied());
    });
  });

  group('服事加到手機日曆', () {
    final link = matches(RegExp(r'^https?://.+/ical/[A-Za-z0-9_-]{43}\.ics$'));

    test('each member has a link of their own, the same each time until they reset it', () async {
      final g = await Grace.open(w);
      final mine = await g.church.phoneCalendar.url();
      expect(mine, link);
      expect(await g.church.phoneCalendar.url(), mine);

      await w.signIn(Grace.meiEmail);
      final meis = await g.church.phoneCalendar.url();
      expect(meis, allOf(link, isNot(mine)));
      final next = await g.church.phoneCalendar.reset();
      expect(next, allOf(link, isNot(meis)));
      expect(await g.church.phoneCalendar.url(), next);

      await w.signIn(Grace.pastorEmail);
      expect(await g.church.phoneCalendar.url(), mine, reason: "only Mei's is new");
    });

    test('not in a closed church', () async {
      final g = await Grace.open(w);
      await g.suspend();
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.phoneCalendar.url(), fails(CloudErrorCode.churchClosed));
      await expectLater(g.church.phoneCalendar.reset(), fails(CloudErrorCode.churchClosed));
    });
  });

  group('webhook', () {
    test('admins set it up: https; the secret is made here, read back and replaced', () async {
      final g = await Grace.open(w);
      const url = 'https://127.0.0.1:9/hook';
      await expectLater(
        g.church.save(const WebhookSetting(WebhookSettings(url: 'http://hook.example'))),
        fails(CloudErrorCode.unknown, reason: CloudReason.notHttps),
      );
      await expectLater(g.church.webhook.rotateSecret(), fails(CloudErrorCode.unknown), reason: 'nothing set up');
      await expectLater(g.church.webhook.secret(), fails(CloudErrorCode.unknown), reason: 'nothing set up');

      await g.church.save(const WebhookSetting(WebhookSettings(url: url, calendar: true)));
      final secret = await g.church.webhook.secret();
      expect(secret, startsWith('whsec_'));
      expect(await g.church.webhook.watch().first, const WebhookSettings(url: url, calendar: true));
      await g.church.save(const WebhookSetting(WebhookSettings(url: url, roster: true)));
      expect(await g.church.webhook.secret(), secret, reason: 'the secret stays');
      expect(await g.church.webhook.watch().first, const WebhookSettings(url: url, roster: true));

      final next = await g.church.webhook.rotateSecret();
      expect(next, allOf(startsWith('whsec_'), isNot(secret)));
      expect(await g.church.webhook.secret(), next);

      final delivery = await g.church.webhook.test();
      final last = (await g.church.webhook.watch().first)!.lastDelivery!;
      expect((last.ok, last.event), (delivery.ok, 'ping'));

      await g.church.save(const WebhookSetting(null));
      expect(await g.church.webhook.watch().first, isNull);
      await expectLater(g.church.webhook.secret(), fails(CloudErrorCode.unknown), reason: 'forgotten');
    });

    test('每週服事表: on, a day, an hour and the services left out; not an hour off the list', () async {
      final g = await Grace.open(w);
      const url = 'https://127.0.0.1:9/hook';
      const weekly = WeeklyRoster(on: true, weekday: DateTime.friday, hour: 8, skip: ['youth']);
      await g.church.save(const WebhookSetting(WebhookSettings(url: url, roster: true, weekly: weekly)));
      expect(await g.church.webhook.watch().first, const WebhookSettings(url: url, roster: true, weekly: weekly));
      await g.church.save(WebhookSetting(WebhookSettings(url: url, weekly: weekly.copyWith(on: false))));
      expect((await g.church.webhook.watch().first)!.weekly, weekly.copyWith(on: false));
      await expectLater(
        g.church.save(const WebhookSetting(WebhookSettings(url: url, weekly: WeeklyRoster(on: true, hour: 23)))),
        fails(CloudErrorCode.unknown),
      );
    });

    test('什麼時候送通知: each day at any hour, or 立即; not an hour off the clock', () async {
      final g = await Grace.open(w);
      const url = 'https://127.0.0.1:9/hook';
      await g.church.save(const WebhookSetting(WebhookSettings(url: url, calendar: true, digestHour: 21)));
      expect((await g.church.webhook.watch().first)!.digestHour, 21);
      await g.church.save(const WebhookSetting(WebhookSettings(url: url, calendar: true)));
      expect((await g.church.webhook.watch().first)!.digestHour, isNull, reason: '立即');
      for (final hour in [0, 3, 23]) {
        await g.church.save(WebhookSetting(WebhookSettings(url: url, digestHour: hour)));
        expect((await g.church.webhook.watch().first)!.digestHour, hour);
      }
      for (final hour in [-1, 24]) {
        await expectLater(
          g.church.save(WebhookSetting(WebhookSettings(url: url, digestHour: hour))),
          fails(CloudErrorCode.unknown),
        );
      }
    });

    test('立即傳送: only with 每週服事表 on; how it went is the last delivery', () async {
      final g = await Grace.open(w);
      const url = 'https://127.0.0.1:9/hook';
      await expectLater(g.church.webhook.sendWeekly(), fails(CloudErrorCode.unknown), reason: 'nothing set up');
      await g.church.save(const WebhookSetting(WebhookSettings(url: url, roster: true)));
      await expectLater(g.church.webhook.sendWeekly(), fails(CloudErrorCode.unknown), reason: '每週服事表 off');
      await g.church.save(const WebhookSetting(WebhookSettings(url: url, weekly: WeeklyRoster(on: true))));
      final delivery = await g.church.webhook.sendWeekly();
      final last = (await g.church.webhook.watch().first)!.lastDelivery!;
      expect(
        (last.ok, last.status, last.error, last.event),
        (delivery.ok, delivery.status, delivery.error, 'roster.weekly'),
      );
    });

    test('is the admins\' alone', () async {
      final g = await Grace.open(w);
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.webhook.watch().first, denied());
      await expectLater(g.church.save(const WebhookSetting(WebhookSettings(url: 'https://hook.example/x'))), denied());
      await expectLater(g.church.webhook.test(), denied());
      await expectLater(g.church.webhook.sendWeekly(), denied());
      await expectLater(g.church.webhook.secret(), denied());
      await expectLater(g.church.webhook.rotateSecret(), denied());
    });
  });

  group('pending members', () {
    const pid = 'old-mei';
    const pending = PendingMember(
      id: pid,
      name: '美玉',
      email: 'Mei.Old@Example.com',
      role: Role.leader,
      groups: {Group.rosterEditors},
      zones: [
        Zone(serviceType: 'sunday', duties: ['司琴']),
      ],
    );
    final hers = sundayOn(
      4,
      duties: const [
        Duty(role: '司琴', people: ['美玉'], uids: {'美玉': pid}),
      ],
    );

    Future<Grace> moved() async {
      final g = await Grace.open(w);
      await g.church.putRoster(hers);
      await w.addPending(g.cid, pending, rosterIds: [hers.id]);
      return g;
    }

    test('wait for their verified email, in open churches', () async {
      final g = await moved();
      await w.signIn(Grace.editorEmail);
      expect(await g.church.pendingMembers().first, [pending]);
      await w.signUp('mei.old@example.com', verified: false);
      expect(await cloud().pendingClaims(), isEmpty);
      await expectLater(cloud().claimPending(g.cid, pid), fails(CloudErrorCode.unverifiedEmail));
      await w.verify('mei.old@example.com');
      await auth().reload();
      final claims = await cloud().pendingClaims();
      expect(claims.map((c) => (c.churchId, c.churchName, c.pendingId, c.name)), [(g.cid, '恩典堂', pid, '美玉')]);
      await w.signIn(Grace.meiEmail);
      expect(await cloud().pendingClaims(), isEmpty);
      await expectLater(cloud().claimPending(g.cid, pid), denied());
    });

    test('a closed church cannot be claimed into', () async {
      final g = await moved();
      await g.suspend();
      await w.signUp('mei.old@example.com');
      expect(await cloud().pendingClaims(), isEmpty);
      await expectLater(cloud().claimPending(g.cid, pid), fails(CloudErrorCode.churchClosed));
    });

    test('claiming one makes them a member and gives their rosters back', () async {
      final g = await moved();
      // A day they were put on since the move is pointed at them too.
      final since = sundayOn(
        25,
        duties: const [
          Duty(role: '司琴', people: ['美玉'], uids: {'美玉': pid}),
        ],
      );
      await g.church.putRoster(since);
      final uid = await w.signUp('mei.old@example.com');
      await expectLater(cloud().claimPending(g.cid, 'nobody'), fails(CloudErrorCode.notFound));
      expect(await cloud().claimPending(g.cid, pid), g.cid);
      final me = (await g.church.member(uid).first)!;
      expect((me.name, me.role), ('美玉', pending.role));
      // Their self-host roster editing was their 牧區's: its 負責人 now (#82).
      expect(me.groups, isEmpty);
      expect(me.leadTypes, ['sunday']);
      expect(me.zones, pending.zones);
      final rosters = await g.church.rosters(from: Day(2026, 10, 1)).first;
      expect(rosters.first.duties.single.uids, {'美玉': uid});
      expect(rosters.last.duties.single.uids, {'美玉': uid});
      expect(await cloud().claimPending(g.cid, pid), g.cid, reason: 'a retry by the same person');
      expect(await cloud().pendingClaims(), isEmpty);
      expect(await g.church.pendingMembers().first, isEmpty);
    });

    test('one with no email is asked of someone who joined under its name, who takes it', () async {
      final g = await Grace.open(w);
      const huang = PendingMember(
        id: 'old-huang',
        name: '黃鎮台',
        zones: [
          Zone(serviceType: 'sunday', duties: ['招待']),
        ],
      );
      final his = sundayOn(
        11,
        duties: const [
          Duty(role: '招待', people: ['黃鎮台'], uids: {'黃鎮台': 'old-huang'}),
        ],
      );
      await g.church.putRoster(his);
      await w.addPending(g.cid, huang, rosterIds: [his.id]);
      final invite = await g.church.joiningWrites.createInvite(validFor: const Duration(days: 7));
      final uid = await w.signUp('huang@example.com', name: '黃鎮台');
      expect(await cloud().pendingClaims(), isEmpty, reason: 'not in the church yet');
      await g.cloud.redeemInvite(invite.code);
      final claims = await cloud().pendingClaims();
      expect(claims.map((c) => (c.churchId, c.pendingId, c.name, c.byName)), [(g.cid, 'old-huang', '黃鎮台', true)]);
      expect(claims.single.serves.map((s) => (s.day, s.service, s.duty)), [(his.day, '主日崇拜', '招待')]);
      await w.signIn(Grace.meiEmail);
      expect(await cloud().pendingClaims(), isEmpty, reason: 'another name');
      await expectLater(cloud().claimPending(g.cid, 'old-huang'), denied());

      await w.signIn('huang@example.com');
      expect(await cloud().claimPending(g.cid, 'old-huang'), g.cid);
      expect((await g.church.member(uid).first)!.zones, huang.zones);
      expect((await g.church.rosters(from: Day(2026, 10, 1)).first).single.duties.single.uids, {'黃鎮台': uid});
      expect(await cloud().pendingClaims(), isEmpty);
    });

    test('a day the pending member was taken off is not listed to know them by', () async {
      final g = await Grace.open(w);
      await w.addPending(
        g.cid,
        const PendingMember(id: 'old-huang', name: '黃鎮台'),
        rosterIds: [sundayOn(11).id],
      );
      // 黃鎮台 was replaced on the day: his old binding is left, his name is not listed.
      await g.church.putRoster(
        sundayOn(
          11,
          duties: const [
            Duty(role: '招待', people: ['王小明'], uids: {'黃鎮台': 'old-huang', '王小明': 'wang'}),
          ],
        ),
      );
      final invite = await g.church.joiningWrites.createInvite(validFor: const Duration(days: 7));
      await w.signUp('huang@example.com', name: '黃鎮台');
      await g.cloud.redeemInvite(invite.code);
      expect((await cloud().pendingClaims()).single.serves, isEmpty);
    });

    test('one with no email is asked of someone who joined under the name written their way', () async {
      final g = await Grace.open(w);
      await w.addPending(g.cid, const PendingMember(id: 'old-huang', name: '黃忠秋'));
      await w.addPending(g.cid, const PendingMember(id: 'old-su', name: '蘇琬婷'));
      await w.addPending(g.cid, const PendingMember(id: 'old-lin', name: '林志明'));
      await w.addPending(g.cid, const PendingMember(id: 'old-chen', name: '陳志明'));
      final invite = await g.church.joiningWrites.createInvite(validFor: const Duration(days: 7));

      // A Google name: the given name, then the surname.
      await w.signUp('huang@example.com', name: '忠秋 黃');
      await g.cloud.redeemInvite(invite.code);
      expect((await cloud().pendingClaims()).map((c) => (c.pendingId, c.name, c.byName)), [('old-huang', '黃忠秋', true)]);
      expect(await cloud().claimPending(g.cid, 'old-huang'), g.cid);

      // The given name alone.
      await w.signUp('su@example.com', name: '琬婷');
      await g.cloud.redeemInvite(invite.code);
      expect((await cloud().pendingClaims()).map((c) => (c.pendingId, c.name)), [('old-su', '蘇琬婷')]);
      await expectLater(cloud().claimPending(g.cid, 'old-lin'), denied(), reason: 'another name');

      // Two alike: the admin merges.
      await w.signUp('ming@example.com', name: '志明');
      await g.cloud.redeemInvite(invite.code);
      expect(await cloud().pendingClaims(), isEmpty);
      await expectLater(cloud().claimPending(g.cid, 'old-lin'), denied(), reason: 'two alike: the admin merges');
      await expectLater(cloud().claimPending(g.cid, 'old-chen'), denied(), reason: 'two alike: the admin merges');
    });

    test(
      "one's duties and 小組 are set as a member's are, and every day they were put on is theirs once claimed",
      () async {
        final g = await Grace.open(w);
        final joy = await g.church.saveSmallGroup(
          const SmallGroupDetails(id: '', name: '喜樂小組', service: 'sunday'),
          leads: const [],
        );
        const huang = PendingMember(
          id: 'old-huang',
          name: '黃鎮台',
          zones: [
            Zone(serviceType: 'sunday', duties: ['招待']),
          ],
        );
        await w.addPending(g.cid, huang);
        // 林同工 leads 主日崇拜: what 黃鎮台 serves there, and his 小組 in it.
        await w.signIn(Grace.editorEmail);
        await g.church.grantDuty('old-huang', 'sunday', '司琴');
        await g.church.revokeDuty('old-huang', 'sunday', '招待');
        await g.church.setGroupMember('old-huang', SmallGroup(joy), member: true);
        await expectLater(g.church.setGroupMember('old-huang', const ServiceGroup('youth'), member: true), denied());
        expect(await g.church.pendingMembers().firstWhere((p) => p.single.smallGroups.isNotEmpty), [
          huang.copyWith(
            zones: const [
              Zone(serviceType: 'sunday', duties: ['司琴']),
            ],
            smallGroups: {joy},
          ),
        ]);
        final his = sundayOn(
          18,
          duties: const [
            Duty(role: '司琴', people: ['黃鎮台'], uids: {'黃鎮台': 'old-huang'}),
          ],
        );
        await g.church.putRoster(his);

        await w.signIn(Grace.pastorEmail);
        final invite = await g.church.joiningWrites.createInvite(validFor: const Duration(days: 7));
        final uid = await w.signUp('huang@example.com', name: '黃鎮台');
        await g.cloud.redeemInvite(invite.code);
        expect(await cloud().claimPending(g.cid, 'old-huang'), g.cid);
        final him = (await g.church.member(uid).first)!;
        expect(him.zones, const [
          Zone(serviceType: 'sunday', duties: ['司琴']),
        ]);
        expect(him.smallGroups, {joy});
        expect((await g.church.rosters(from: Day(2026, 10, 1)).first).single.duties.single.uids, {'黃鎮台': uid});
      },
    );

    test("a service's 負責人 adds one by name, who is claimed by name on joining", () async {
      final g = await Grace.open(w);
      await w.signIn(Grace.editorEmail);
      await expectLater(g.church.addByName('王小明', const ServiceGroup('youth')), denied());
      final id = await g.church.addByName(' 王小明 ', const ServiceGroup('sunday'));
      await expectLater(g.church.addByName('王小明', const ServiceGroup('sunday')), fails(CloudErrorCode.duplicateName));
      await expectLater(g.church.addByName('李美玉', const ServiceGroup('sunday')), fails(CloudErrorCode.duplicateName));
      final added = (await g.church.pendingMembers().firstWhere((p) => p.isNotEmpty)).single;
      expect((added.id, added.name, added.email), (id, '王小明', ''));
      expect(added.zones, const [Zone(serviceType: 'sunday')]);
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.addByName('陳小華', const ServiceGroup('sunday')), denied());

      await w.signIn(Grace.pastorEmail);
      final invite = await g.church.joiningWrites.createInvite(validFor: const Duration(days: 7));
      await w.signUp('ming@example.com', name: '王小明');
      await g.cloud.redeemInvite(invite.code);
      expect((await cloud().pendingClaims()).map((c) => (c.pendingId, c.byName)), [(id, true)]);
    });

    test('an admin merges one into a member, who keeps their role and gains the rest', () async {
      final g = await moved();
      await g.church.putMember(
        Member(
          uid: g.mei,
          name: '李美玉',
          groups: const {Group.calendarEditors},
          zones: const [
            Zone(serviceType: 'sunday', duties: ['招待']),
            Zone(serviceType: 'youth', duties: ['司會']),
          ],
        ),
      );
      await expectLater(g.church.mergePending('nobody', g.mei), fails(CloudErrorCode.notFound));
      await g.church.mergePending(pid, g.mei);
      final mei = (await g.church.member(g.mei).first)!;
      expect(mei.role, Role.staff);
      // Their calendar-editors was 行政: held as a 身分, with both groups.
      expect(mei.identities, const [OfficeIdentity(), ServiceLead('sunday')]);
      expect(mei.groups, {Group.rosterEditors, Group.calendarEditors});
      expect(mei.leadTypes, ['sunday']);
      expect(mei.zones, const [
        Zone(serviceType: 'sunday', duties: ['招待', '司琴']),
        Zone(serviceType: 'youth', duties: ['司會']),
      ]);
      expect((await g.church.rosters(from: Day(2026, 10, 1)).first).single.duties.single.uids, {'美玉': g.mei});
      expect(await g.church.pendingMembers().first, isEmpty);
    });

    test('an admin renames one, on their rosters too; not to a name taken, and nobody else', () async {
      final g = await moved();
      await expectLater(g.church.renamePending(pid, '李美玉'), fails(CloudErrorCode.duplicateName));
      await g.church.renamePending(pid, ' 王美玉 ');
      expect((await g.church.pendingMembers().first).single.name, '王美玉');
      final duty = (await g.church.rosters(from: Day(2026, 10, 1)).first).single.duties.single;
      expect(duty.people, ['王美玉']);
      expect(duty.uids, {'王美玉': pid});
      await w.signIn(Grace.editorEmail);
      await expectLater(g.church.renamePending(pid, '陳美玉'), denied());
    });

    test('an admin or 行政 renames a member, on their rosters too, to a name nobody has; nobody else', () async {
      final g = await Grace.open(w);
      await g.church.putRoster(
        sundayOn(
          4,
          duties: [
            Duty(role: '司琴', people: const ['李美玉'], uids: {'李美玉': g.mei}),
          ],
        ),
      );
      await g.church.renameMember(g.mei, ' 美玉姐 ');
      expect((await g.church.member(g.mei).first)!.name, '美玉姐');
      final duty = (await g.church.rosters(from: Day(2026, 10, 1)).first).single.duties.single;
      expect(duty.people, ['美玉姐']);
      expect(duty.uids, {'美玉姐': g.mei});
      await expectLater(g.church.renameMember('nobody', '某人'), fails(CloudErrorCode.notFound));
      await g.church.addByName('黃鎮台', const ServiceGroup('sunday'));
      await expectLater(
        g.church.renameMember(g.mei, '黃鎮台'),
        fails(CloudErrorCode.duplicateName),
        reason: 'nobody else has it',
      );

      await w.signIn(Grace.editorEmail);
      await expectLater(g.church.renameMember(g.mei, '小美'), denied());
      await w.signIn(Grace.pastorEmail);
      await g.church.putMember((await g.church.member(g.mei).first)!.withIdentities(const [OfficeIdentity()]));
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.renameMember(g.editor, '王牧師'), fails(CloudErrorCode.duplicateName));
      await g.church.renameMember(g.editor, '林弟兄');
      expect((await g.church.member(g.editor).first)!.name, '林弟兄');
      await expectLater(g.church.renameMember(g.pastor, '牧師'), denied(), reason: 'an admin, by 行政');
    });

    test('one who joined says which of them they are; an admin says yes', () async {
      final g = await moved();
      final invite = await g.church.joiningWrites.createInvite(validFor: const Duration(days: 7));
      final uid = await w.signUp('ming@example.com', name: '小明');
      await g.cloud.redeemInvite(invite.code);
      expect((await g.church.claims.candidates()).map((c) => (c.pendingId, c.name)), [(pid, '美玉')]);
      await expectLater(g.church.answerClaim(uid, allow: true), denied());
      await g.church.askClaim(pid);
      expect((await g.church.claims.askOf(uid).firstWhere((a) => a != null))!.pendingName, '美玉');
      await g.church.askClaim(null);
      expect(await g.church.claims.askOf(uid).firstWhere((a) => a == null), isNull);
      await g.church.askClaim(pid);

      await w.signIn(Grace.pastorEmail);
      expect((await g.church.claims.asks().firstWhere((l) => l.isNotEmpty)).single.uid, uid);
      await g.church.answerClaim(uid, allow: true);
      expect(await g.church.pendingMembers().first, isEmpty);
      expect((await g.church.member(uid).first)!.serves('sunday', '司琴'), isTrue);
      expect(await g.church.claims.asks().firstWhere((l) => l.isEmpty), isEmpty);
    });

    test('an admin says no: the ask goes, they stay apart', () async {
      final g = await moved();
      final invite = await g.church.joiningWrites.createInvite(validFor: const Duration(days: 7));
      final uid = await w.signUp('ming@example.com', name: '小明');
      await g.cloud.redeemInvite(invite.code);
      await g.church.askClaim(pid);
      await w.signIn(Grace.pastorEmail);
      await g.church.claims.asks().firstWhere((l) => l.isNotEmpty);
      await g.church.answerClaim(uid, allow: false);
      expect(await g.church.claims.asks().firstWhere((l) => l.isEmpty), isEmpty);
      expect((await g.church.pendingMembers().first).single.id, pid);
      await expectLater(g.church.answerClaim(uid, allow: false), fails(CloudErrorCode.notFound));
    });

    test('only admins set the identities they get once they join', () async {
      final g = await moved();
      await w.signIn(Grace.editorEmail);
      await expectLater(
        g.church.setPendingIdentities(pid, const [PastorIdentity(null)]),
        denied(),
      );
      await w.signIn(Grace.pastorEmail);
      await g.church.setPendingIdentities(pid, const [PastorIdentity(null)]);
      expect(
        (await g.church.pendingMembers().firstWhere(
          (l) => l.single.identities.isNotEmpty,
        )).single.identities,
        const [PastorIdentity(null)],
      );
      await g.church.setPendingIdentities(pid, const []);
      expect(
        (await g.church.pendingMembers().firstWhere(
          (l) => l.single.identities.isEmpty,
        )).single.identities,
        isEmpty,
      );
    });

    test('only admins take a service off a 牧者 and give it back; whether its 負責人 too is answered', () async {
      final g = await moved();
      await w.signIn(Grace.pastorEmail);
      await g.church.setPendingIdentities(pid, const [PastorIdentity(null)]);
      Future<PendingMember> off(List<String> services) async => (await g.church.pendingMembers().firstWhere(
        (l) => listEquals(l.single.pastorOff, services),
      )).single;
      expect(await g.church.run(const SetServicePastor(pid, 'youth', leads: false)), isFalse);
      await off(const ['youth']);
      await g.church.run(const SetServicePastor(pid, 'youth', leads: true));
      await off(const []);
      await w.signIn(Grace.editorEmail);
      await expectLater(g.church.run(const SetServicePastor(pid, 'youth', leads: false)), denied());
    });

    test('an admin who is a 牧者 is taken off a service too, still an admin', () async {
      final g = await Grace.open(w);
      final pastor = (await g.church.member(g.pastor).first)!;
      await g.church.putMember(pastor.withIdentities([...pastor.identities, const PastorIdentity(null)]));
      expect(await g.church.run(SetServicePastor(g.pastor, 'youth', leads: false)), isFalse);
      final off = await g.church.member(g.pastor).firstWhere((m) => m!.pastorOff.isNotEmpty);
      expect(off!.pastorOff, ['youth']);
      expect(off.isAdmin, isTrue);
      await g.church.run(SetServicePastor(g.pastor, 'youth', leads: true));
      expect((await g.church.member(g.pastor).firstWhere((m) => m!.pastorOff.isEmpty))!.isAdmin, isTrue);
    });

    test('only admins merge or delete them', () async {
      final g = await moved();
      await w.signIn(Grace.editorEmail);
      await expectLater(g.church.mergePending(pid, g.mei), denied());
      await expectLater(g.church.deletePendingMember(pid), denied());
      await w.signIn(Grace.pastorEmail);
      await g.church.deletePendingMember(pid);
      expect(await g.church.pendingMembers().first, isEmpty);
    });
  });

  group('calendar', () {
    test('admins connect it, calendar editors write, members read', () async {
      final g = await Grace.open(w);
      expect((await g.church.calendar.authUrl()).host, 'accounts.google.com');
      await w.signIn(Grace.meiEmail);
      expect((await g.church.calendar.settings().first).connected, isFalse);
      await expectLater(g.church.calendar.authUrl(), denied());
      await expectLater(g.church.calendar.choices(), denied());
      await expectLater(g.church.calendarWrites.disconnect(), denied());
      final event = CalendarEvent(title: '同工會', start: DateTime(2026, 10, 4, 14), end: DateTime(2026, 10, 4, 15));
      await expectLater(g.church.calendarWrites.save(event), denied());
      await expectLater(
        g.church.calendarWrites.save(event, previous: event.copyWith(end: DateTime(2026, 10, 5))),
        denied(),
      );
      await expectLater(g.church.calendarWrites.delete(event), denied());
      await w.signUp('outsider@example.com');
      await expectLater(g.church.calendar.events('2026-10'), denied());
    });

    test('without Google Calendar: events are added, changed, given rosters, deleted and brought back', () async {
      final g = await Grace.open(w);
      final writes = g.church.calendarWrites;
      Future<List<(String?, String)>> listed() async => [
        for (final e in await g.church.calendar.events('2026-12')) (e.id, e.title),
      ];
      final party = await writes.save(
        CalendarEvent(title: '聖誕晚會', start: DateTime.utc(2026, 12, 24, 19), end: DateTime.utc(2026, 12, 24, 21)),
      );
      expect(await listed(), [(party.id, '聖誕晚會')]);
      final duties = [
        Duty(role: '主持', people: const ['李美玉'], uids: {'李美玉': g.mei}),
      ];
      await g.church.putRoster(eventRoster(party, duties: duties).copyWith(saved: true));

      final moved = await writes.save(
        party.copyWith(title: '聖誕感恩晚會', start: DateTime.utc(2026, 12, 23, 19), end: DateTime.utc(2026, 12, 23, 21)),
        previous: party,
      );
      expect(await listed(), [(party.id, '聖誕感恩晚會')]);
      expect((await g.church.eventRosters()).single.day, Day(2026, 12, 23));

      await writes.delete(moved);
      expect(await listed(), isEmpty);
      expect(await g.church.eventRosters(), isEmpty);
      await expectLater(writes.delete(moved), fails(CloudErrorCode.notFound));
      await expectLater(writes.save(moved, previous: moved), fails(CloudErrorCode.notFound));

      final again = await writes.save(
        CalendarEvent(title: moved.title, start: moved.start, end: moved.end),
        restoreRosterOf: moved.id,
      );
      expect(await listed(), [(again.id, '聖誕感恩晚會')]);
      expect((await g.church.eventRosters()).single.duties, duties);

      // Members read them; those of no group's do not write.
      await w.signIn(Grace.meiEmail);
      expect(await listed(), [(again.id, '聖誕感恩晚會')]);
      await expectLater(writes.save(again.copyWith(title: '改'), previous: again), denied());
    });

    test('the past events to start a new one from: one of each name, for those who make events', () async {
      final g = await Grace.open(w);
      // Over whenever this runs, and not long ago.
      final last = DateTime.now().toUtc().subtract(const Duration(days: 40));
      CalendarEvent on(DateTime day, {String? location}) => CalendarEvent(
        title: '同工退修會',
        start: DateTime.utc(day.year, day.month, day.day, 19),
        end: DateTime.utc(day.year, day.month, day.day, 21),
        location: location,
      );
      await g.church.calendarWrites.save(on(last.subtract(const Duration(days: 30))));
      await g.church.calendarWrites.save(on(last, location: '副堂'));

      final past = await g.church.calendar.pastEvents();
      expect([for (final e in past) (e.title, e.start, e.location)], [('同工退修會', on(last).start, '副堂')]);

      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.calendar.pastEvents(), denied());
    });

    test('what the church added stays, with its roster, as Google Calendar comes and goes', () async {
      final g = await Grace.open(w);
      final party = await g.church.calendarWrites.save(
        CalendarEvent(title: '聖誕晚會', start: DateTime.utc(2026, 12, 24, 19), end: DateTime.utc(2026, 12, 24, 21)),
      );
      await g.church.putRoster(
        eventRoster(
          party,
          duties: const [
            Duty(role: '主持', people: ['李美玉']),
          ],
        ).copyWith(saved: true),
      );
      await w.connectCalendar(g.cid);
      expect((await g.church.calendar.settings().firstWhere((s) => s.picked)).calendarName, '教會行事曆');
      final meeting = await g.church.calendarWrites.save(
        CalendarEvent(title: '同工會', start: DateTime.utc(2026, 12, 28, 19), end: DateTime.utc(2026, 12, 28, 21)),
      );
      await g.church.calendarWrites.disconnect();
      expect((await g.church.calendar.settings().firstWhere((s) => !s.connected)).prompt, CalendarPrompt.connect);
      expect(
        {
          for (final e in await g.church.calendar.events('2026-12')) (e.id, e.title),
        },
        {(party.id, '聖誕晚會'), (meeting.id, '同工會')},
      );
      expect((await g.church.eventRosters()).single.duties.single.people, ['李美玉']);
    });

    test('who connected Google Calendar: taken over, no longer an admin, and gone (#228p)', () async {
      final g = await Grace.open(w);
      Future<CalendarSettings> settled(bool Function(CalendarSettings) test) =>
          g.church.calendar.settings().firstWhere(test);
      Future<void> editorIs(Role role) async {
        await w.signIn(Grace.pastorEmail);
        await g.church.putMember(Member(uid: g.editor, name: '林同工', role: role));
      }

      await w.connectCalendar(g.cid);
      expect((await settled((s) => s.picked)).connectedBy, g.pastor);

      // Another admin takes it over: the calendar picked stays.
      await editorIs(Role.admin);
      await w.signIn(Grace.editorEmail);
      await w.takeOverCalendar(g.cid);
      final taken = await settled((s) => s.connectedBy == g.editor);
      expect((taken.usable, taken.calendarId, taken.calendarName), (true, 'cal-1', '教會行事曆'));

      // No longer an admin, it stays connected; theirs only to disconnect.
      await editorIs(Role.staff);
      expect((await g.church.calendar.settings().first).syncsBy(g.editor), isTrue);
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.calendarWrites.disconnect(), denied());
      await expectLater(g.church.calendar.choices(), denied());
      await w.signIn(Grace.editorEmail);
      await expectLater(g.church.calendar.authUrl(takeOver: true), denied());
      await expectLater(g.church.calendarWrites.select('cal-2', '別本'), denied());
      expect((await g.church.calendar.choices()).where((c) => !c.primary), isEmpty);
      await g.church.calendarWrites.disconnect();
      final withdrew = await settled((s) => !s.connected);
      expect((withdrew.prompt, withdrew.connectorGone), (CalendarPrompt.connectorLeft, ConnectorGone.withdrew));

      // Out of the church, it goes with them.
      await editorIs(Role.admin);
      await w.signIn(Grace.editorEmail);
      await w.connectCalendar(g.cid);
      await w.signIn(Grace.pastorEmail);
      await settled((s) => s.syncsBy(g.editor));
      await g.church.removeMember(g.editor);
      expect((await settled((s) => !s.connected)).connectorGone, ConnectorGone.left);
    });

    test('a new event sent again under its request is there once, with Google Calendar or not', () async {
      final g = await Grace.open(w);
      final writes = g.church.calendarWrites;
      for (final (n, connected) in [false, true].indexed) {
        if (connected) await w.connectCalendar(g.cid);
        final event = CalendarEvent(
          title: '禱告會$n',
          start: DateTime.utc(2026, 12, 20 + n, 19),
          end: DateTime.utc(2026, 12, 20 + n, 21),
        );
        Future<List<String?>> there() async => [
          for (final e in await g.church.calendar.events('2026-12'))
            if (e.title.startsWith('禱告會$n')) e.id,
        ];
        final request = 'request-${'$n' * 16}';
        final first = await writes.save(event, requestId: request);
        final again = await writes.save(event.copyWith(title: '禱告會$n（改）'), requestId: request);
        expect((again.id, again.title), (first.id, '禱告會$n'), reason: 'as it is');
        expect(await there(), [first.id]);
        final other = await writes.save(event, requestId: 'another-${'$n' * 16}');
        expect(await there(), unorderedEquals([first.id, other.id]));
        await writes.delete(first);
        await expectLater(writes.save(event, requestId: request), fails(CloudErrorCode.notFound));
        expect(await there(), [other.id]);
      }
    });

    test("a group's 負責人 writes its events and arranges their rosters, not the church's (#84)", () async {
      final g = await Grace.open(w);
      await w.connectCalendar(g.cid);
      final church = await g.church.calendarWrites.save(
        CalendarEvent(title: '同工會', start: DateTime.utc(2026, 12, 20, 19), end: DateTime.utc(2026, 12, 20, 21)),
      );
      await w.signIn(Grace.editorEmail);
      // 林同工 leads 主日崇拜.
      final ours = await g.church.calendarWrites.save(
        CalendarEvent(
          title: '主日同工聚集',
          start: DateTime.utc(2026, 12, 22, 19),
          end: DateTime.utc(2026, 12, 22, 21),
          group: 'service:sunday',
        ),
      );
      expect(ours.group, 'service:sunday');
      await g.church.calendarWrites.save(ours.copyWith(title: '主日同工聚集（改）'), previous: ours);
      await g.church.putRoster(
        eventRoster(
          ours,
          duties: const [Duty(role: '主持')],
          calendarId: 'cal-1',
        ),
      );
      await expectLater(g.church.calendarWrites.save(church.copyWith(title: '改')), denied());
      await expectLater(g.church.calendarWrites.save(church.copyWith(groups: const ['service:sunday'])), denied());
      await expectLater(g.church.calendarWrites.delete(church), denied());
      await expectLater(
        g.church.calendarWrites.save(
          CalendarEvent(title: '全教會', start: DateTime.utc(2026, 12, 23, 19), end: DateTime.utc(2026, 12, 23, 21)),
        ),
        denied(),
      );
      await expectLater(g.church.putRoster(eventRoster(church, calendarId: 'cal-1')), denied());
      await g.church.calendarWrites.delete(ours);
    });

    test('an event of several groups: a 負責人 of one may not write it, give it away or add a group (#87)', () async {
      final g = await Grace.open(w);
      await w.connectCalendar(g.cid);
      // 管理員 makes it for two groups; 林同工 leads 主日崇拜 only.
      final both = await g.church.calendarWrites.save(
        CalendarEvent(
          title: '聯合聚集',
          start: DateTime.utc(2026, 12, 22, 19),
          end: DateTime.utc(2026, 12, 22, 21),
          groups: const ['service:sunday', 'service:youth'],
        ),
      );
      expect(both.groups, ['service:sunday', 'service:youth']);
      await w.signIn(Grace.editorEmail);
      await expectLater(g.church.calendarWrites.save(both.copyWith(title: '改'), previous: both), denied());
      await expectLater(g.church.calendarWrites.delete(both), denied());
      final ours = await g.church.calendarWrites.save(
        CalendarEvent(
          title: '主日同工',
          start: DateTime.utc(2026, 12, 23, 19),
          end: DateTime.utc(2026, 12, 23, 21),
          groups: const ['service:sunday'],
        ),
      );
      await expectLater(
        g.church.calendarWrites.save(ours.copyWith(groups: const ['service:sunday', 'service:youth']), previous: ours),
        denied(),
      );
    });

    test("a 負責人 undoing a delete takes back no roster of the church's (#84)", () async {
      final g = await Grace.open(w);
      await w.connectCalendar(g.cid);
      final church = await g.church.calendarWrites.save(
        CalendarEvent(title: '同工會', start: DateTime.utc(2026, 12, 20, 19), end: DateTime.utc(2026, 12, 20, 21)),
      );
      await g.church.putRoster(
        eventRoster(
          church,
          duties: const [Duty(role: '主持')],
          calendarId: 'cal-1',
        ),
      );
      await g.church.calendarWrites.delete(church);
      await w.signIn(Grace.editorEmail);
      await expectLater(
        g.church.calendarWrites.save(
          CalendarEvent(title: '同工會', start: church.start, end: church.end, group: 'service:sunday'),
          restoreRosterOf: church.id,
        ),
        denied(),
      );
    });

    test("an event's roster follows its event: moved, deleted, and the delete undone", () async {
      final g = await Grace.open(w);
      await w.connectCalendar(g.cid);
      final duties = [
        Duty(role: '主持', people: const ['李美玉'], uids: {'李美玉': g.mei}),
      ];
      Roster rosterOf(CalendarEvent e) => eventRoster(e, duties: duties, calendarId: 'cal-1').copyWith(saved: true);
      final party = await g.church.calendarWrites.save(
        CalendarEvent(title: '聖誕晚會', start: DateTime.utc(2026, 12, 24, 19), end: DateTime.utc(2026, 12, 24, 21)),
      );
      await g.church.putRoster(rosterOf(party));

      final moved = await g.church.calendarWrites.save(
        party.copyWith(title: '聖誕感恩晚會', start: DateTime.utc(2026, 12, 23, 19), end: DateTime.utc(2026, 12, 23, 21)),
        previous: party,
      );
      expect(await g.church.eventRosters(), [rosterOf(moved)]);
      expect((await g.church.eventRosters()).single.day, Day(2026, 12, 23));

      await g.church.calendarWrites.delete(moved);
      expect(await g.church.eventRosters(), isEmpty, reason: 'cancelled with its event');

      final again = await g.church.calendarWrites.save(
        CalendarEvent(title: moved.title, start: moved.start, end: moved.end),
        restoreRosterOf: moved.id,
      );
      expect(again.id, isNot(moved.id));
      expect(await g.church.eventRosters(), [rosterOf(again)], reason: 'its duties, on the event made again');
    });

    test("an event's times are on the church's clock, and so are its roster's days", () async {
      final g = await Grace.open(w);
      await g.church.setTimeZone(ChurchTimeZone.losAngeles);
      await w.connectCalendar(g.cid);
      // Late evening in Los Angeles: already the next day in UTC and Taipei.
      final watch = await g.church.calendarWrites.save(
        CalendarEvent(title: '守歲', start: DateTime.utc(2026, 12, 31, 22), end: DateTime.utc(2026, 12, 31, 23, 30)),
      );
      expect((watch.start, watch.end), (DateTime.utc(2026, 12, 31, 22), DateTime.utc(2026, 12, 31, 23, 30)));
      await g.church.putRoster(eventRoster(watch, calendarId: 'cal-1').copyWith(saved: true));

      final earlier = await g.church.calendarWrites.save(
        watch.copyWith(start: DateTime.utc(2026, 12, 30, 22), end: DateTime.utc(2026, 12, 30, 23, 30)),
        previous: watch,
      );
      expect(earlier.start, DateTime.utc(2026, 12, 30, 22));
      final roster = (await g.church.eventRosters()).single;
      expect((roster.day, roster.forEvent!.lastDay), (Day(2026, 12, 30), Day(2026, 12, 30)));
    });
  });

  group('photos', () {
    test('members see the quota; a new church has all 30 photos', () async {
      final g = await Grace.open(w);
      await w.signIn(Grace.meiEmail);
      final quota = await g.church.photos.quota();
      expect((quota.remaining, quota.limit, quota.platformOpen), (30, 30, true));
      await w.signUp('outsider@example.com');
      await expectLater(g.church.photos.quota(), denied());
    });

    test('a photo over 2 MB is refused as too large', () async {
      final g = await Grace.open(w);
      final big = [PhotoInput(mimeType: 'image/png', bytes: List.filled(2 * 1024 * 1024 + 3, 0))];
      await expectLater(
        g.church.photos.recognize('sunday', big),
        fails(CloudErrorCode.unknown, reason: CloudReason.tooLarge),
      );
    });

    test('a PDF over 20 MB is refused as too large', () async {
      final g = await Grace.open(w);
      final big = [PhotoInput(mimeType: 'application/pdf', bytes: Uint8List(20 * 1024 * 1024 + 1))];
      await expectLater(
        g.church.photos.recognize('sunday', big),
        fails(CloudErrorCode.unknown, reason: CloudReason.tooLarge),
      );
    });

    test('a file that is no PDF is refused as unopenable, and counts nothing', () async {
      final g = await Grace.open(w);
      final text = [PhotoInput(mimeType: 'application/pdf', bytes: 'not a PDF'.codeUnits)];
      await expectLater(
        g.church.photos.recognize('sunday', text),
        fails(CloudErrorCode.unknown, reason: CloudReason.unopenable),
      );
      expect((await g.church.photos.quota()).remaining, 30);
    });

    test('with Gemini down, a photo is given back and the app is not taken for offline', () async {
      final g = await Grace.open(w);
      await w.stopPhotoReading();
      await w.signIn(Grace.editorEmail);
      const photo = [PhotoInput(mimeType: 'image/png', bytes: png)];
      await expectLater(
        g.church.photos.recognize('sunday', photo),
        throwsA(
          isA<CloudException>()
              .having((e) => e.code, 'code', CloudErrorCode.unavailable)
              .having((e) => e.reason, 'reason', isNot(CloudReason.offlineReadOnly)),
        ),
      );
      expect(w.backend.connectivity.online, isTrue);
      expect((await g.church.photos.quota()).remaining, 30);
    });

    test('only editors of a service the church has recognize photos for it', () async {
      final g = await Grace.open(w);
      const photo = [PhotoInput(mimeType: 'image/png', bytes: png)];
      await expectLater(g.church.photos.recognize('retreat', photo), denied());
      await w.signIn(Grace.editorEmail);
      await expectLater(g.church.photos.recognize('youth', photo), denied());
      await w.signIn(Grace.meiEmail);
      await expectLater(g.church.photos.recognize('sunday', photo), denied());
      await w.signUp('outsider@example.com');
      await expectLater(g.church.photos.recognize('sunday', photo), denied());
    });
  });

  group('operator', () {
    test('operator calls refuse everyone else', () async {
      final g = await Grace.open(w);
      await expectLater(cloud().adminSearchChurches(''), denied());
      await expectLater(cloud().adminChurches(), denied());
      await expectLater(cloud().adminChurchMembers(g.cid), denied());
      await expectLater(cloud().adminSetStatus(g.cid, ChurchStatus.suspended), denied());
      await expectLater(cloud().adminStats(), denied());
      await expectLater(cloud().adminFunding(), denied());
    });

    test('finds a church, renames it and hands it to a member', () async {
      final g = await Grace.open(w);
      await w.signUp('op@example.com');
      await cloud().createChurch('Other Church');
      await w.makeOperator('op@example.com');
      final found = (await cloud().adminSearchChurches('恩典')).single;
      expect((found.id, found.name, found.status, found.memberCount), (g.cid, '恩典堂', ChurchStatus.active, 3));
      expect(found.admins.map((a) => a.uid), [g.pastor]);
      expect((await cloud().adminSearchChurches(g.cid)).single.id, g.cid);
      expect((await cloud().adminChurchMembers(g.cid)).map((m) => m.uid), unorderedEquals([g.pastor, g.editor, g.mei]));
      await cloud().adminRenameChurch(g.cid, 'Other Church');
      expect((await cloud().adminSearchChurches(g.cid)).single.name, 'Other Church');
      await cloud().adminRenameChurch(g.cid, '恩典教會');
      expect((await cloud().adminSearchChurches(g.cid)).single.name, '恩典教會');
      await cloud().adminTransferAdmin(g.cid, g.mei);
      expect(
        (await cloud().adminSearchChurches(g.cid)).single.admins.map((a) => a.uid),
        unorderedEquals([g.pastor, g.mei]),
      );
      expect(await cloud().adminStats(), isEmpty);
    });

    test('lists the churches not deleted, newest first, and how many there are', () async {
      final g = await Grace.open(w);
      await w.signUp('op@example.com');
      final other = await cloud().createChurch('Other Church');
      await w.makeOperator('op@example.com');
      final page = await cloud().adminChurches();
      expect(page.churches.map((c) => c.id), [other, g.cid]);
      expect((page.total, page.next), (2, null));
      expect(page.churches.last.admins.map((a) => a.uid), [g.pastor]);
      await w.signIn(Grace.pastorEmail);
      await g.church.deleteChurch();
      await w.signIn('op@example.com');
      final left = await cloud().adminChurches();
      expect(left.churches.map((c) => c.id), [other]);
      expect(left.total, 1);
    });

    test('lists a church with where its maker heard of the app, which only its admins say', () async {
      final g = await Grace.open(w);
      await w.signIn(Grace.meiEmail);
      await expectLater(cloud().setHeardFrom(g.cid, HeardFrom.friend), denied());
      await w.signUp('outsider@example.com');
      await expectLater(cloud().setHeardFrom(g.cid, HeardFrom.friend), denied());
      await w.signUp('op@example.com');
      await w.makeOperator('op@example.com');
      Future<HeardFrom?> listed() async => (await cloud().adminSearchChurches(g.cid)).single.heardFrom;
      expect(await listed(), isNull);

      await w.signIn(Grace.pastorEmail);
      for (final answer in HeardFrom.values) {
        await cloud().setHeardFrom(g.cid, answer);
      }
      await w.signIn('op@example.com');
      expect(await listed(), HeardFrom.other);
      expect((await cloud().adminChurches()).churches.single.heardFrom, HeardFrom.other);
      await cloud().adminSetStatus(g.cid, ChurchStatus.suspended);
      await w.signIn(Grace.pastorEmail);
      await expectLater(cloud().setHeardFrom(g.cid, HeardFrom.friend), fails(CloudErrorCode.churchClosed));
    });

    test('suspends and reopens a church, never a deleted one', () async {
      final g = await Grace.open(w);
      await g.suspend(as: 'operator@example.com');
      expect((await cloud().adminSearchChurches(g.cid)).single.status, ChurchStatus.suspended);
      await cloud().adminSetStatus(g.cid, ChurchStatus.active);
      await w.signIn(Grace.meiEmail);
      expect(await g.church.services().first, isNotNull, reason: 'open again');
      await w.signIn(Grace.pastorEmail);
      await g.church.deleteChurch();
      await w.signIn('operator@example.com');
      await expectLater(cloud().adminSetStatus(g.cid, ChurchStatus.active), fails(CloudErrorCode.churchClosed));
    });
  });

  group('platform', () {
    test('no funding until the backend publishes it; errors are logged quietly', () async {
      await w.signUp('a@example.com');
      expect(await w.backend.platform.funding().first, isNull);
      await cloud().logError(message: 'contract', stack: '');
    });
  });
}
