import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:martha/domain/models.dart';

import '../support/harness.dart';
import '../support/seed.dart';

Future<void> openSettings(WidgetTester tester) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me');
  await settle(tester);
}

final identityLine = find.byKey(const ValueKey('identity-line'));

String identityText(WidgetTester tester) => tester.widget<Text>(identityLine).data!;

void main() {
  testWidgets('settings card: the 身分 on one line, no email', (tester) async {
    final b = seededChurch(
      extra: [
        staffMei.withIdentities(const [AdminIdentity(), ServiceLead('sunday')]),
      ],
      as: staffMei,
    );
    await pumpApp(tester, b);
    await openSettings(tester);

    expect(identityText(tester), '管理員、主日崇拜 負責人');
    expect(find.text('mei@example.com'), findsNothing);
  });

  testWidgets('settings card: a plain 同工 has the name only', (tester) async {
    final b = seededChurch(as: staffMei);
    await pumpApp(tester, b);
    await openSettings(tester);

    expect(find.text('李美玉'), findsOneWidget);
    expect(identityLine, findsNothing);
    expect(find.text('mei@example.com'), findsNothing);
  });

  testWidgets('settings card: the 小組長 of a 小組 that went with its service shows no id', (tester) async {
    final b = seededChurch(
      extra: [
        staffMei.withIdentities(const [ServiceLead('sunday'), SmallGroupLead('joy')]),
      ],
      as: staffMei,
    );
    b.smallGroups['grace'] = {'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'gone')};
    await pumpApp(tester, b);
    await openSettings(tester);

    expect(identityText(tester), '主日崇拜 負責人');
    expect(find.textContaining('joy', skipOffstage: false), findsNothing);
  });

  const many = [
    AdminIdentity(),
    PastorIdentity(null),
    ServiceLead('sunday'),
    ServiceLead('youth'),
    OfficeIdentity(),
  ];
  const labels = {'管理員', '全教會 牧者', '主日崇拜 負責人', '青年崇拜 負責人', '行政'};

  for (final (name, scale) in [('390 wide', 1.0), ('390 wide, large text', 1.6)]) {
    testWidgets('settings card: many 身分, $name, one line, whole labels and +N', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 852 * 3);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final b = seededChurch(extra: [staffMei.withIdentities(many)], as: staffMei);
      await pumpApp(tester, b);
      await openSettings(tester);

      final title = tester.renderObject<RenderParagraph>(
        find.descendant(of: find.text('李美玉'), matching: find.byType(RichText)).first,
      );
      expect(title.didExceedMaxLines, isFalse);
      final line = tester.renderObject<RenderParagraph>(
        find.descendant(of: identityLine, matching: find.byType(RichText)).first,
      );
      expect(line.didExceedMaxLines, isFalse);

      final text = identityText(tester);
      final m = RegExp(r'^(.*?)(?: \+(\d+))?$').firstMatch(text)!;
      final shown = m.group(1)!.split('、');
      for (final part in shown) {
        expect(labels, contains(part), reason: 'cut in $text');
      }
      expect(shown.length + int.parse(m.group(2) ?? '0'), 5);
      if (scale > 1) expect(m.group(2), isNotNull);
      expect(tester.takeException(), isNull);
    });
  }

  group('帳號 page 身分 section', () {
    Future<void> openAccount(WidgetTester tester) async {
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me/profile');
      await settle(tester);
    }

    const seven = [
      ServiceLead('sunday'),
      ServiceLead('youth'),
      SmallGroupLead('joy'),
      SmallGroupLead('peace'),
      SmallGroupLead('faith'),
      MinistryLead('worship'),
      DutyLead('sunday', '音控'),
    ];

    testWidgets('lists every 身分 on its own row at 390 wide, names whole', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 852 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final b = seededChurch(extra: [staffMei.withIdentities(seven)], as: staffMei);
      b.ministries['grace'] = const MinistrySettings(
        ministries: [Ministry(id: 'worship', name: '敬拜團')],
        ids: ['worship'],
      );
      b.smallGroups['grace'] = {
        'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday'),
        'peace': const SmallGroupDetails(id: 'peace', name: '平安小組', service: 'sunday'),
        'faith': const SmallGroupDetails(id: 'faith', name: '信心小組', service: 'sunday'),
      };
      await pumpApp(tester, b);
      await openAccount(tester);

      expect(find.text('身分'), findsOneWidget);
      for (final label in [
        '主日崇拜 負責人',
        '青年崇拜 負責人',
        '喜樂小組 小組長',
        '平安小組 小組長',
        '信心小組 小組長',
        '敬拜團 負責人',
        '主日崇拜音控 負責人',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      for (final label in ['主日崇拜 負責人', '喜樂小組 小組長']) {
        final p = tester.renderObject<RenderParagraph>(
          find.descendant(of: find.text(label), matching: find.byType(RichText)).first,
        );
        expect(p.didExceedMaxLines, isFalse, reason: label);
      }
      // Order: 身分 sits between the name card and 登入方式.
      expect(tester.getTopLeft(find.text('身分')).dy, greaterThan(tester.getTopLeft(find.text('Email')).dy));
      expect(tester.getTopLeft(find.text('身分')).dy, lessThan(tester.getTopLeft(find.text('登入方式')).dy));
      // Not tappable, no chevron.
      expect(find.byIcon(Symbols.chevron_right_rounded), findsNWidgets(2), reason: 'only 名字 and 登入方式');
      expect(tester.takeException(), isNull);
    });

    testWidgets('a plain 同工 has no 身分 section', (tester) async {
      final b = seededChurch(as: staffMei);
      await pumpApp(tester, b);
      await openAccount(tester);

      expect(find.text('登入方式'), findsOneWidget);
      expect(find.text('身分'), findsNothing);
    });
  });
}
