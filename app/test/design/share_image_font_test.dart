import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/features/rosters/no_service.dart';
import 'package:martha/features/rosters/roster_image.dart';

import '../support/harness.dart';

// 分享成圖片 draws in the app's font: on Android its Latin and digits in
// Martha Latin, not Roboto; on iOS the system's text font.

void main() {
  final picture = RosterImage(
    church: '恩典堂',
    title: '主日崇拜 2026年10月',
    duties: const ['司會', '司琴'],
    days: [
      Roster(
        type: 'sunday',
        day: Day(2026, 10, 4),
        events: const [EventTag(name: 'Joy 喜樂', color: null)],
        duties: const [
          Duty(role: '司會', people: ['John Chen']),
          Duty(role: '司琴', people: ['李美玉']),
        ],
      ),
      Roster(
        type: 'sunday',
        day: Day(2026, 10, 11),
        duties: const [Duty(role: '司會')],
        noService: true,
        noServiceReason: 'Joint 2',
      ),
    ],
  );

  /// The family each text in [of] is drawn in.
  Set<String?> familiesIn(WidgetTester tester, Finder of) => {
    for (final p in tester.renderObjectList<RenderParagraph>(
      find.descendant(of: of, matching: find.byType(RichText)),
    ))
      p.text.style?.fontFamily,
  };

  Future<void> pumpOn(WidgetTester tester, TargetPlatform platform) async {
    debugDefaultTargetPlatformOverride = platform;
    await pumpWidgetInApp(
      tester,
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SingleChildScrollView(child: picture),
      ),
      platform: platform,
    );
  }

  testWidgets('on Android, in Martha Latin: names, the 主題, 沒有聚會', (tester) async {
    await pumpOn(tester, TargetPlatform.android);
    final name = tester.renderObject<RenderParagraph>(find.text('John Chen'));
    expect(name.text.style?.fontFamily, 'Martha Latin');
    expect(find.text('Joy 喜樂'), findsOneWidget);
    expect(familiesIn(tester, find.byType(RosterImage)), {'Martha Latin'});
    expect(familiesIn(tester, find.byType(NoServiceBlock)), {'Martha Latin'});
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('on iOS, in the system’s font', (tester) async {
    await pumpOn(tester, TargetPlatform.iOS);
    final name = tester.renderObject<RenderParagraph>(find.text('John Chen'));
    expect(name.text.style?.fontFamily, isNotNull);
    expect(familiesIn(tester, find.byType(RosterImage)), {name.text.style?.fontFamily});
    debugDefaultTargetPlatformOverride = null;
  });
}
