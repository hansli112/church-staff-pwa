import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/offering.dart';

import '../support/harness.dart';
import '../support/seed.dart';

// One kind of 牧者 (2026-12-22): the 負責人 of every service but those an
// admin took off them on its page.

final hao = const Member(uid: 'ph', name: '林豪佳').withIdentities(const [PastorIdentity(null)]);

Future<void> go(WidgetTester tester, String path) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
  await settle(tester);
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await settle(tester);
}

Member memberIn(MemoryBackend b, String uid) => b.members['grace']![uid]!;

Finder rowOf(String name) => find.widgetWithText(ListRow, name);

Finder moveOutOf(String name) => find.descendant(of: rowOf(name), matching: find.text('移出'));

void main() {
  testWidgets('a service\'s page: a 牧者 is taken off it at once, given back by 復原 or as another 負責人', (tester) async {
    final b = seededChurch(extra: [hao]);
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/youth');
    expect(find.descendant(of: rowOf('林豪佳'), matching: find.text('牧者')), findsOneWidget);

    await tester.tap(moveOutOf('林豪佳'));
    await settle(tester);
    expect(memberIn(b, 'ph').pastorOff, ['youth']);
    expect(rowOf('林豪佳'), findsNothing);
    expect(find.text('已把林豪佳移出青年崇拜的負責人'), findsOneWidget);
    await tapText(tester, '復原');
    expect(memberIn(b, 'ph').pastorOff, isEmpty);
    expect(memberIn(b, 'ph').identities, const [PastorIdentity(null)]);
    expect(rowOf('林豪佳'), findsOneWidget);

    await tester.tap(moveOutOf('林豪佳'));
    await settle(tester);
    await tapText(tester, '指派負責人');
    await tapText(tester, '林豪佳');
    expect(memberIn(b, 'ph').pastorOff, isEmpty);
    expect(memberIn(b, 'ph').identities, const [PastorIdentity(null)], reason: 'its 牧者 again, no 負責人 besides');
    expect(find.text('已把林豪佳加回青年崇拜的負責人'), findsOneWidget);
    await tapText(tester, '復原');
    expect(memberIn(b, 'ph').pastorOff, ['youth']);
    expect(rowOf('林豪佳'), findsNothing);
  });

  testWidgets('復原 gives back a 負責人 身分 taken off with it', (tester) async {
    final b = seededChurch(
      extra: [
        hao.withIdentities(const [PastorIdentity(null), ServiceLead('youth')]),
      ],
    );
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/youth');
    await tester.tap(moveOutOf('林豪佳'));
    await settle(tester);
    expect(memberIn(b, 'ph').leadTypes, isEmpty);
    expect(rowOf('林豪佳'), findsNothing);
    await tapText(tester, '復原');
    expect(memberIn(b, 'ph').leadTypes, ['youth']);
    expect(memberIn(b, 'ph').pastorOff, isEmpty);
  });

  testWidgets('taken off at once, before the backend answers; back, and said, if it cannot be', (tester) async {
    final b = seededChurch(extra: [hao]);
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/youth');
    b.writeHeld = Completer();
    await tester.tap(moveOutOf('林豪佳'));
    await settle(tester);
    expect(rowOf('林豪佳'), findsNothing);
    b.writeHeld!.completeError(const CloudException(CloudErrorCode.unavailable));
    await settle(tester);
    expect(rowOf('林豪佳'), findsOneWidget);
    expect(findShownContaining('連不上網路'), findsOneWidget);
  });

  testWidgets('給牧者身分 asks no scope, and one made a 牧者 anew leads every service again', (tester) async {
    final b = seededChurch(
      extra: [
        hao.withIdentities(const []).copyWith(pastorOff: ['youth']),
      ],
    );
    await pumpApp(tester, b);
    await go(tester, '/me/members/ph');
    await tapText(tester, '新增身分');
    await tapText(tester, '牧者');
    expect(find.text('牧養範圍'), findsNothing);
    expect(memberIn(b, 'ph').identities, const [PastorIdentity(null)]);
    expect(memberIn(b, 'ph').pastorOff, isEmpty);
    expect(find.text('已加上「牧者」'), findsOneWidget);
    await tapText(tester, '復原');
    expect(memberIn(b, 'ph').identities, isEmpty);
    expect(memberIn(b, 'ph').pastorOff, ['youth']);
  });

  testWidgets('a 牧者 of given services is offered no 牧者 again: nothing makes the one kind of them here', (tester) async {
    final b = seededChurch(
      extra: [
        hao.withIdentities(const [
          PastorIdentity(['sunday']),
        ]),
      ],
    );
    await pumpApp(tester, b);
    await go(tester, '/me/members/ph');
    await tapText(tester, '新增身分');
    expect(find.text('行政'), findsOneWidget);
    expect(find.text('牧者'), findsOneWidget, reason: 'only the row held');
  });

  testWidgets('their page lists the services led under 牧者, 全教會 when all of them', (tester) async {
    final b = seededChurch(extra: [hao]);
    await pumpApp(tester, b);
    await go(tester, '/me/members/ph');
    ListRow row() => tester.widget<ListRow>(rowOf('牧者'));
    expect(row().subtitle, '全教會');
    b.members['grace']!['ph'] = hao.copyWith(pastorOff: ['youth']);
    b.notify();
    await settle(tester);
    expect(row().subtitle, '主日崇拜');
    b.members['grace']!['ph'] = hao.copyWith(pastorOff: ['youth', 'sunday']);
    b.notify();
    await settle(tester);
    expect(row().subtitle, isNull);
  });

  testWidgets('a 牧者 taken off a service is not listed it under 我負責的', (tester) async {
    final off = hao.copyWith(pastorOff: ['youth']);
    final b = seededChurch(extra: [off], as: off);
    await pumpApp(tester, b);
    await go(tester, '/me');
    expect(rowOf('主日崇拜'), findsOneWidget);
    expect(rowOf('青年崇拜'), findsNothing);
    expect(tester.widget<Text>(find.byKey(const ValueKey('identity-line'))).data, '牧者');
  });

  testWidgets('a 牧者 taken off a service sees 奉獻 of theirs alone, a deleted one they are off too', (tester) async {
    final off = hao.copyWith(pastorOff: ['youth', 'old']);
    final b = seededChurch(
      extra: [off],
      as: off,
      clock: () => ChurchTimeZone.taipei.instantOf(DateTime.utc(2026, 10, 4, 21, 30)),
    );
    b.services['grace'] = const ServiceSettings(
      services: [sundayService, youthService],
      ids: ['sunday', 'youth', 'old'],
    );
    b.churches['grace'] = b.churches['grace']!.copyWith(offeringSince: () => Day(2026, 9, 1));
    b.offeringSettings['grace'] = const OfferingSettings(
      categories: [OfferingCategory(id: 'tithe', name: '十一奉獻')],
      currency: OfferingCurrency.twd,
    );
    b.offeringDays['grace'] = {
      for (final (service, amount) in [('sunday', 100), ('youth', 2000), ('old', 30000)])
        'service:$service': {
          Day(2026, 9, 27): (OfferingDay(amounts: {'tithe': amount}), 'pastor'),
        },
    };
    await pumpApp(tester, b);
    await go(tester, '/me/offering');
    expect(find.text('主日崇拜'), findsOneWidget);
    expect(find.text('青年崇拜'), findsNothing);
    await go(tester, '/me/offering/stats');
    expect(findShownContaining(r'100'), findsWidgets, reason: 'read, not left loading');
    expect(findShownContaining('2,'), findsNothing);
    expect(findShownContaining('30,'), findsNothing);
  });

  testWidgets('回報人數 of a 牧者 taken off a service lists theirs alone', (tester) async {
    final off = hao.copyWith(pastorOff: ['youth']);
    final b = seededChurch(extra: [off], as: off);
    b.churches['grace'] = b.churches['grace']!.copyWith(attendanceSince: () => Day(2026, 9, 1));
    b.attendance['grace'] = {
      'service:sunday': const AttendanceRecord(time: MeetingTime()),
      'service:youth': const AttendanceRecord(time: MeetingTime()),
    };
    await pumpApp(tester, b);
    await go(tester, '/me/attendance');
    expect(find.text('主日崇拜'), findsWidgets);
    expect(find.text('青年崇拜'), findsNothing);
  });

  testWidgets('390 wide, a long service name: names are not cut, nor the row overflowing', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    const long = '兒童主日學暨青少年聯合崇拜聚會';
    final b = seededChurch(extra: [hao]);
    b.setServices('grace', [
      sundayService,
      const Service(id: 'youth', name: long, weekdays: [6]),
    ]);
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/youth');
    final name = tester.renderObject<RenderParagraph>(
      find.descendant(
        of: find.descendant(of: rowOf('林豪佳'), matching: find.text('林豪佳')),
        matching: find.byType(RichText),
      ),
    );
    expect(name.didExceedMaxLines, isFalse);
    await tester.tap(moveOutOf('林豪佳'));
    await settle(tester);
    // A long toast is shown with word joiners, to break where it reads well.
    final toast = find.byWidgetPredicate((w) => w is Text && w.data?.replaceAll('\u2060', '') == '已把林豪佳移出$long的負責人');
    expect(toast, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // An admin's powers ask nothing of what is taken off them; the pages still show it.
  for (final (shape, identity) in [
    ('the one kind', const PastorIdentity(null)),
    ('of given services, as an older app wrote them', const PastorIdentity(['sunday', 'youth'])),
  ]) {
    testWidgets('an admin who is a 牧者 ($shape) is taken off a service on its page, and given back', (tester) async {
      final both = const Member(uid: 'ph', name: '林豪佳', role: Role.admin).withIdentities([
        const AdminIdentity(),
        identity,
      ]);
      final b = seededChurch(extra: [both]);
      await pumpApp(tester, b);
      await go(tester, '/me/groups/service/youth');
      await tester.tap(moveOutOf('林豪佳'));
      await settle(tester);
      expect(rowOf('林豪佳'), findsNothing);
      expect(memberIn(b, 'ph').pastorOff, ['youth']);
      expect(memberIn(b, 'ph').isAdmin, isTrue);
      expect(memberIn(b, 'ph').leadsService('youth'), isTrue, reason: 'an admin leads every one all the same');

      await go(tester, '/me/members/ph');
      expect(tester.widget<ListRow>(rowOf('牧者')).subtitle, '主日崇拜');

      await go(tester, '/me/groups/service/youth');
      await tapText(tester, '指派負責人');
      await tapText(tester, '林豪佳');
      expect(memberIn(b, 'ph').pastorOff, isEmpty);
      expect(memberIn(b, 'ph').leadTypes, isEmpty, reason: 'its 牧者 again, no 負責人 besides');
      expect(find.descendant(of: rowOf('林豪佳'), matching: find.text('牧者')), findsOneWidget);
      await go(tester, '/me/members/ph');
      expect(tester.widget<ListRow>(rowOf('牧者')).subtitle, '全教會');
    });
  }

  testWidgets('390 wide, their page listing several long service names under 牧者: nothing is cut', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    const names = ['兒童主日學暨青少年聯合崇拜聚會', '青年崇拜暨大專生聯合敬拜聚會', '長青團契暨社區關懷聯合聚會'];
    final b = seededChurch(
      extra: [
        hao.copyWith(pastorOff: ['sunday']),
      ],
    );
    b.setServices('grace', [
      sundayService,
      for (final (i, name) in names.indexed) Service(id: 's$i', name: name, weekdays: const [6]),
    ]);
    await pumpApp(tester, b);
    await go(tester, '/me/members/ph');
    expect(tester.widget<ListRow>(rowOf('牧者')).subtitle, names.join('、'));
    // Word joiners and balanced line breaks aside, each text shown in full.
    bool shows(InlineSpan span, String text) => span.toPlainText().replaceAll(RegExp('[\u2060\n]'), '').contains(text);
    for (final text in ['林豪佳', '牧者', names.join('、')]) {
      final shown = tester.renderObjectList<RenderParagraph>(find.byType(RichText)).where((p) => shows(p.text, text));
      expect(shown, isNotEmpty, reason: text);
      for (final p in shown) {
        expect(p.didExceedMaxLines, isFalse, reason: text);
      }
    }
    expect(tester.takeException(), isNull);
  });
}
