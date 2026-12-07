import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/domain/models.dart';

import '../support/harness.dart';
import '../support/seed.dart';

Future<void> openSettings(WidgetTester tester) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me');
  await settle(tester);
}

/// The lines the subtitle under [name] is laid out in, as read (no joiners).
List<String> subtitleLines(WidgetTester tester, String first) {
  final finder = find.byWidgetPredicate(
    (w) => w is RichText && w.text.toPlainText().replaceAll('\u2060', '').contains(first),
  );
  final paragraph = tester.renderObject<RenderParagraph>(finder.first);
  final text = paragraph.text.toPlainText();
  final painter = TextPainter(
    text: paragraph.text,
    textDirection: TextDirection.ltr,
    textScaler: paragraph.textScaler,
  )..layout(maxWidth: paragraph.size.width);
  final ends = lineEnds(painter);
  final lines = [
    for (var i = 0; i < ends.length; i++)
      text
          .substring(i == 0 ? 0 : ends[i - 1], ends[i])
          .replaceAll('\u2060', '')
          .replaceAll('\u00A0', ' ')
          .replaceAll('\n', '')
          .trim(),
  ];
  return lines.where((l) => l.isNotEmpty).toList();
}

void main() {
  testWidgets('settings: a 身分 is one line under the name', (tester) async {
    final b = seededChurch(
      extra: [
        staffMei.withIdentities(const [AdminIdentity(), ServiceLead('sunday')]),
      ],
      as: staffMei,
    );
    await pumpApp(tester, b);
    await openSettings(tester);

    expect(subtitleLines(tester, '管理員'), ['管理員、主日崇拜 負責人', 'mei@example.com']);
  });

  testWidgets('settings: a plain 同工 has only the email under the name', (tester) async {
    final b = seededChurch(as: staffMei);
    await pumpApp(tester, b);
    await openSettings(tester);

    expect(find.text('mei@example.com'), findsOneWidget);
    expect(find.textContaining('負責人'), findsNothing);
    expect(find.text('管理員'), findsNothing);
  });

  testWidgets('settings: the 小組長 of a 小組 that went with its service shows no id', (tester) async {
    final b = seededChurch(
      extra: [
        staffMei.withIdentities(const [ServiceLead('sunday'), SmallGroupLead('joy')]),
      ],
      as: staffMei,
    );
    b.smallGroups['grace'] = {'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'gone')};
    await pumpApp(tester, b);
    await openSettings(tester);

    expect(subtitleLines(tester, '主日崇拜'), ['主日崇拜 負責人', 'mei@example.com']);
    expect(find.textContaining('小組長', skipOffstage: false), findsNothing);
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
    testWidgets('settings: many 身分, $name, wrap between them and the email stays last', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 852 * 3);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final b = seededChurch(extra: [staffMei.withIdentities(many)], as: staffMei);
      await pumpApp(tester, b);
      await openSettings(tester);

      expect(find.text('李美玉'), findsOneWidget);
      final title = tester.renderObject<RenderParagraph>(
        find.descendant(of: find.text('李美玉'), matching: find.byType(RichText)).first,
      );
      expect(title.didExceedMaxLines, isFalse);
      expect(title.text.toPlainText(), '李美玉');

      final lines = subtitleLines(tester, '管理員');
      expect(lines.last, 'mei@example.com');
      final identityLines = lines.sublist(0, lines.length - 1);
      expect(identityLines.length, greaterThan(1), reason: 'wraps: $lines');
      for (final line in identityLines) {
        for (final part in line.split('、').where((p) => p.isNotEmpty)) {
          expect(labels, contains(part), reason: 'a 身分 broken apart in $lines');
        }
      }
      expect(identityLines.join('、').replaceAll('、、', '、'), contains('行政'));
      expect(tester.takeException(), isNull);
    });
  }
}
