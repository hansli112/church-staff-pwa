import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/core/languages.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/offering.dart';
import 'package:martha/domain/whats_new.dart';
import 'package:martha/domain/whats_new_list.dart';
import 'package:martha/l10n/app_localizations.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../support/harness.dart';
import '../support/seed.dart';

WhatsNew _item(String id, String name, int day, [WhatsNewFor who = WhatsNewFor.everyone]) => WhatsNew(
  id: id,
  date: Day(2026, 9, day),
  who: who,
  text: WhatsNewText(
    zhHant: (name, '$name的說明'),
    zhHans: (name, name),
    en: (name, name),
    ja: (name, name),
    ko: (name, name),
    it: (name, name),
    de: (name, name),
    es: (name, name),
    pt: (name, name),
  ),
);

final _fixture = [
  _item('stats', '圖表', 27, WhatsNewFor.attendanceStats),
  _item('share', '分享', 27),
  _item('calendar', '日曆', 21),
];

Finder get _tabDot => find.byKey(const ValueKey('whats-new-tab-dot'));
Finder _dot(String id) => find.byKey(ValueKey('whats-new-dot-$id'));

Future<void> _openList(WidgetTester tester) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/home/notifications');
  await settle(tester);
}

Future<void> _switchTo(WidgetTester tester, String tab) async {
  await tester.tap(find.descendant(of: find.byType(SegmentedButton<bool>), matching: find.text(tab)));
  await settle(tester);
}

Future<void> _back(WidgetTester tester) async {
  await tester.tap(find.byType(BackButton));
  await settle(tester);
}

final _featureFixture = [..._fixture, _item('switch', '開關', 27, WhatsNewFor.offeringSwitch)];

void _turnOn(MemoryBackend b) => b.churches['grace'] = b.churches['grace']!.copyWith(
  attendanceSince: () => Day(2026, 9, 1),
  offeringSince: () => Day(2026, 9, 1),
);

/// The item IDs this device has put away, seen or passed over.
List<String> _kept(Map<String, Object> prefs) => [
  for (final e in prefs.entries)
    if (e.key.contains('whatsNew')) ...e.value as List<String>,
];

MemoryBackend _asStaff({DateTime? joined}) => seededChurch(as: staffMei)
  ..addMember(
    'grace',
    Member(uid: staffMei.uid, name: staffMei.name, zones: staffMei.zones, joinedAt: joined),
  );

/// 隱私權政策's days, filled in: none are in the shipped app yet.
final _privacy = (announced: Day(2026, 9, 24), effective: Day(2027, 1, 18));

final _policyFixture = [
  ...whatsNewList(privacy: _privacy).where((i) => i.id == privacyId),
  ..._fixture,
];

Finder _row(String name) => find.ancestor(of: findShown(name), matching: find.byType(ListRow));
Finder _chevron(String name) => find.descendant(of: _row(name), matching: find.byIcon(Symbols.chevron_right_rounded));

void main() {
  testWidgets('without its days the privacy policy is not listed', (tester) async {
    await pumpApp(tester, _asStaff(), whatsNew: whatsNewList());
    await _openList(tester);
    await _switchTo(tester, '新功能');
    expect(findShown('隱私權政策'), findsNothing);
    expect(_dot(privacyId), findsNothing);
  });

  testWidgets('the privacy policy: on the day announced, a dot left of ›, gone once seen', (tester) async {
    final b = _asStaff();
    await pumpApp(tester, b, whatsNew: _policyFixture);
    await _openList(tester);
    expect(_tabDot, findsOneWidget);
    await _switchTo(tester, '新功能');
    expect(findShown('新版1月18日生效：排服事的人通知同工時，看得到誰未開啟通知；在歐洲，先經你同意才統計使用狀況'), findsOneWidget);
    double y(String text) => tester.getTopLeft(findShown(text)).dy;
    expect(y('分享'), lessThan(y('9/24')));
    expect(y('9/24'), lessThan(y('隱私權政策')));
    expect(y('隱私權政策'), lessThan(y('9/21')));
    expect(tester.getCenter(_dot(privacyId)).dx, lessThan(tester.getCenter(_chevron('隱私權政策')).dx));

    await _back(tester);
    await _openList(tester);
    await _switchTo(tester, '新功能');
    expect(_dot(privacyId), findsNothing);
    expect(findShown('隱私權政策'), findsOneWidget);
    expect(_chevron('隱私權政策'), findsOneWidget);
  });

  testWidgets('the privacy policy opens its page; an item without one does nothing', (tester) async {
    final launcher = captureLaunches();
    await pumpApp(tester, _asStaff(), whatsNew: _policyFixture);
    await _openList(tester);
    await _switchTo(tester, '新功能');
    expect(_chevron('分享'), findsNothing);
    expect(
      tester.widget<InkWell>(find.descendant(of: _row('分享'), matching: find.byType(InkWell))).onTap,
      isNull,
    );
    await tester.tap(findShown('分享'));
    await settle(tester);
    expect(launcher.opened, isEmpty);

    await tester.tap(findShown('隱私權政策'));
    await settle(tester);
    expect(launcher.opened.single, endsWith('/privacy?lang=zh-Hant&from=app'));
  });

  testWidgets('in German it says the day as German does, and opens the German page', (tester) async {
    final launcher = captureLaunches();
    await pumpApp(tester, _asStaff(), deviceLocales: [AppLanguage.de.locale], whatsNew: _policyFixture);
    await _openList(tester);
    await tester.tap(find.byKey(const ValueKey('whats-new-tab')));
    await settle(tester);
    expect(
      findShown(
        'Neue Fassung ab 18. Januar: Wer den Dienstplan erstellt, sieht beim Informieren, wer Benachrichtigungen nicht eingeschaltet hat; in Europa messen wir die Nutzung nur, wenn du zustimmst',
      ),
      findsOneWidget,
    );
    await tester.tap(findShown('Datenschutzerklärung'));
    await settle(tester);
    expect(launcher.opened.single, endsWith('/de/privacy?lang=de&from=app'));
  });

  testWidgets('通知 opens first; 新功能 lists every item by day, those not for all tagged, without 通知\'s buttons', (
    tester,
  ) async {
    await pumpApp(tester, _asStaff(), whatsNew: _fixture);
    await _openList(tester);
    expect(find.byTooltip('通知設定'), findsOneWidget);
    expect(findShown('分享'), findsNothing);

    await _switchTo(tester, '新功能');
    expect(find.byTooltip('通知設定'), findsNothing);
    expect(findShown('分享的說明'), findsOneWidget);
    expect(findShown('管理員、牧者、行政、聚會負責人'), findsOneWidget);
    expect(findShown('9/27'), findsOneWidget);
    // By day, newest first; what everyone may use first.
    double y(String text) => tester.getTopLeft(findShown(text)).dy;
    expect(y('9/27'), lessThan(y('分享')));
    expect(y('分享'), lessThan(y('圖表')));
    expect(y('圖表'), lessThan(y('9/21')));
    expect(y('9/21'), lessThan(y('日曆')));

    await _switchTo(tester, '通知');
    expect(find.byTooltip('通知設定'), findsOneWidget);
  });

  testWidgets('a dot on the tab and on what is new and mine, gone once seen, on this device', (tester) async {
    final b = _asStaff();
    await pumpApp(tester, b, whatsNew: _fixture);
    // The bell's own dot is for notifications alone.
    expect(find.byTooltip('通知'), findsOneWidget);
    await _openList(tester);
    expect(_tabDot, findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is Semantics && w.properties.label == '未讀'), findsOneWidget);

    await _switchTo(tester, '新功能');
    expect(_tabDot, findsNothing);
    expect(_dot('share'), findsOneWidget);
    expect(_dot('calendar'), findsOneWidget);
    expect(_dot('stats'), findsNothing, reason: 'not theirs');

    await _back(tester);
    await _openList(tester);
    expect(findShown('分享'), findsNothing, reason: '通知 first again');
    expect(_tabDot, findsNothing);
    await _switchTo(tester, '新功能');
    expect(_dot('share'), findsNothing);

    // And after the app is opened again.
    final saved = await phonePrefs();
    await tester.pumpWidget(const SizedBox());
    await pumpApp(tester, b, whatsNew: _fixture, savedPrefs: saved);
    await _openList(tester);
    expect(_tabDot, findsNothing);
  });

  testWidgets('one who joined after they came out has no dot', (tester) async {
    await pumpApp(tester, _asStaff(joined: DateTime.utc(2026, 9, 28)), whatsNew: _fixture);
    await _openList(tester);
    expect(_tabDot, findsNothing);
    await _switchTo(tester, '新功能');
    expect(findShown('分享'), findsOneWidget);
  });

  testWidgets('a 身分 given later lights nothing that was there before', (tester) async {
    final b = _asStaff(joined: DateTime.utc(2026, 9, 26));
    await pumpApp(tester, b, whatsNew: [_item('stats', '圖表', 27, WhatsNewFor.attendanceStats)]);
    b.addMember(
      'grace',
      Member(uid: staffMei.uid, name: staffMei.name, role: Role.admin, joinedAt: DateTime.utc(2026, 9, 26)),
    );
    await settle(tester);
    await _openList(tester);
    expect(_tabDot, findsNothing);
  });

  testWidgets('an admin has dots on the admin items', (tester) async {
    await pumpApp(tester, seededChurch(), whatsNew: _fixture);
    await _openList(tester);
    await _switchTo(tester, '新功能');
    expect(_dot('stats'), findsOneWidget);
  });

  for (final on in [false, true]) {
    testWidgets('奉獻統計 and 人數統計 ${on ? 'on' : 'off'}: ${on ? 'dots' : 'no dot'} for one not an admin', (
      tester,
    ) async {
      final b = _asStaff()
        ..addMember('grace', Member(uid: staffMei.uid, name: staffMei.name, groups: const {Group.pastors}));
      if (on) _turnOn(b);
      await pumpApp(tester, b, whatsNew: _featureFixture);
      await _openList(tester);
      await _switchTo(tester, '新功能');
      expect(_dot('share'), findsOneWidget);
      expect(_dot('stats'), on ? findsOneWidget : findsNothing);
      expect(_dot('switch'), on ? findsOneWidget : findsNothing);
    });
  }

  testWidgets('財務 has the dot of what seeing the amounts lets them', (tester) async {
    final b = _asStaff();
    _turnOn(b);
    b.offeringSettings['grace'] = OfferingSettings(
      categories: const [],
      currency: OfferingCurrency.twd,
      access: OfferingAccess(finance: [staffMei.uid]),
    );
    await pumpApp(
      tester,
      b,
      whatsNew: [..._featureFixture, _item('amounts', '補填', 27, WhatsNewFor.offeringAmounts)],
    );
    await _openList(tester);
    await _switchTo(tester, '新功能');
    expect(_dot('amounts'), findsOneWidget);
    expect(_dot('switch'), findsNothing);
  });

  testWidgets('an admin has the dots with both off', (tester) async {
    await pumpApp(tester, seededChurch(), whatsNew: _featureFixture);
    await _openList(tester);
    await _switchTo(tester, '新功能');
    expect(_dot('stats'), findsOneWidget);
    expect(_dot('switch'), findsOneWidget);
  });

  testWidgets('nothing is recorded before the server says who I am', (tester) async {
    final b = _asStaff()..readOnceHeld = Completer<void>();
    await pumpApp(tester, b, whatsNew: _fixture);
    await _openList(tester);
    await _switchTo(tester, '新功能');
    expect(findShown('圖表'), findsOneWidget);
    expect(_dot('share'), findsNothing);
    expect(_kept(await phonePrefs()), isEmpty);

    // The phone's copy was old: the server has me an admin.
    b.members['grace']![staffMei.uid] = Member(uid: staffMei.uid, name: staffMei.name, role: Role.admin);
    b.readOnceHeld!.complete();
    await settle(tester);
    expect(_dot('stats'), findsOneWidget);
    expect(_dot('share'), findsOneWidget);
  });

  testWidgets('offline 新功能 shows, nothing recorded; the dots come with the network', (tester) async {
    final b = _asStaff();
    b.setOnline(false);
    await pumpApp(tester, b, whatsNew: _fixture);
    await _openList(tester);
    await _switchTo(tester, '新功能');
    expect(findShown('分享'), findsOneWidget);
    expect(_dot('share'), findsNothing);
    expect(_kept(await phonePrefs()), isEmpty);

    b.setOnline(true);
    await settle(tester);
    expect(_dot('share'), findsOneWidget);
  });

  testWidgets('what arrives while 新功能 shows is read once 通知 does', (tester) async {
    final b = _asStaff();
    await pumpApp(tester, b, whatsNew: _fixture);
    await _openList(tester);
    await _switchTo(tester, '新功能');
    final at = testNow.subtract(const Duration(minutes: 1));
    b.addNotification(
      staffMei.uid,
      NotificationItem(
        id: 'late',
        churchId: 'grace',
        kind: NotificationKind.reminder,
        title: '恩典堂',
        body: '這週的服事',
        link: '/home',
        at: at,
      ),
    );
    await settle(tester);
    expect(b.users[staffMei.uid]!.notificationsSeen['grace'], isNot(at));

    await _switchTo(tester, '通知');
    expect(b.users[staffMei.uid]!.notificationsSeen['grace'], at);
  });

  /// [time] in Taipei on the day before 9/24, when [_privacy]'s is announced,
  /// or on it (day 24).
  DateTime taipei(int day, int hour, int minute) =>
      ChurchTimeZone.taipei.instantOf(DateTime.utc(2026, 9, day, hour, minute));

  // The church and the phone elsewhere too: the day is Taipei's, not theirs.
  for (final zone in [ChurchTimeZone.taipei, ChurchTimeZone.berlin, ChurchTimeZone.losAngeles]) {
    Future<void> open(WidgetTester tester, DateTime now) async {
      final b = seededChurch(as: staffMei, clock: () => now)
        ..addMember('grace', Member(uid: staffMei.uid, name: staffMei.name, zones: staffMei.zones));
      b.churches['grace'] = b.churches['grace']!.copyWith(timeZone: zone);
      await pumpApp(
        tester,
        b,
        whatsNew: _policyFixture,
        phoneTimeZone: zone,
        phoneOffset: zone.offsetAt(now),
      );
      await _openList(tester);
      await _switchTo(tester, '新功能');
    }

    testWidgets('the privacy policy waits for its day: 23:59 in Taipei the day before, in ${zone.id}', (tester) async {
      await open(tester, taipei(23, 23, 59));
      expect(findShown('分享'), findsOneWidget);
      expect(findShown('隱私權政策'), findsNothing);
      expect(_dot(privacyId), findsNothing);
      expect(_kept(await phonePrefs()), contains('share'));
      expect(_kept(await phonePrefs()), isNot(contains(privacyId)));
    });

    testWidgets('the privacy policy is listed from 00:00 in Taipei, in ${zone.id}', (tester) async {
      await open(tester, taipei(24, 0, 0));
      expect(findShown('隱私權政策'), findsOneWidget);
      expect(_dot(privacyId), findsOneWidget);
    });
  }

  for (final resumed in [false, true]) {
    testWidgets('left open over Taipei midnight${resumed ? ', asleep' : ''}, it is there with a dot', (tester) async {
      var now = taipei(23, 23, 59);
      final b = seededChurch(as: staffMei, clock: () => now)
        ..addMember('grace', Member(uid: staffMei.uid, name: staffMei.name, zones: staffMei.zones));
      await pumpApp(tester, b, whatsNew: _policyFixture);
      await _openList(tester);
      await _switchTo(tester, '新功能');
      await _back(tester);
      now = taipei(24, 0, 1);
      if (resumed) {
        // A timer stands still while the phone sleeps.
        for (final state in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
      } else {
        await tester.pump(const Duration(minutes: 2));
      }
      await settle(tester);
      await _openList(tester);
      expect(_tabDot, findsOneWidget);
      await _switchTo(tester, '新功能');
      expect(_dot(privacyId), findsOneWidget);
    });
  }

  // The shipped list and the privacy policy, on a 390- and a 320-wide phone:
  // a failing test on any overflow or cut text.
  for (final language in AppLanguage.values) {
    for (final (width, scale) in [(390, 1.0), (390, 2.0), (390, 3.0), (320, 2.0)]) {
      testWidgets('新功能 fits in ${language.label} at $scale× on $width', (tester) async {
        await pumpApp(
          tester,
          seededChurch(),
          deviceLocales: [language.locale],
          textScale: scale,
          whatsNew: whatsNewList(privacy: _privacy),
        );
        tester.view.physicalSize = Size(width * 3, 844 * 3);
        await _openList(tester);
        await tester.tap(find.byKey(const ValueKey('whats-new-tab')));
        await settle(tester);
        // Announced before the shipped items: at the end of the list.
        final list = find.byKey(const ValueKey('whats-new-list'));
        await tester.scrollUntilVisible(
          _chevron(lookupL10n(language.locale).privacyPolicy),
          300,
          scrollable: find.descendant(of: list, matching: find.byType(Scrollable)),
        );
        for (final text in tester.renderObjectList<RenderParagraph>(
          find.descendant(of: list, matching: find.byType(RichText)),
        )) {
          expect(text.didExceedMaxLines, isFalse, reason: text.text.toPlainText());
        }
        expect(tester.takeException(), isNull);
      });
    }
  }
}
