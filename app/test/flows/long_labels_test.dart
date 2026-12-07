import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/core/languages.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/l10n/app_localizations.dart';

import '../support/harness.dart';
import '../support/seed.dart';

// The longest labels the Latin languages have, on a 390-wide phone: a button
// beside a title in a row, a trailing button under a long email. A widget
// test fails on any overflow; the words must also all show, not be cut to a
// "…" (German and Portuguese run longest).
const _latin = [AppLanguage.it, AppLanguage.de, AppLanguage.es, AppLanguage.ptPt];

Future<void> go(WidgetTester tester, String location) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
  await settle(tester);
}

bool _cut(WidgetTester tester, Finder text) {
  final paragraph = tester.renderObject<RenderParagraph>(
    find.descendant(of: text.first, matching: find.byType(RichText)).first,
  );
  return paragraph.didExceedMaxLines;
}

void main() {
  for (final language in _latin) {
    testWidgets('the 回報人數 sheet keeps its title and the whole of its "no meeting" button in ${language.label}', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390 * 3, 852 * 3);
      final b = seededChurch(
        as: staffHao,
        clock: () => ChurchTimeZone.taipei.instantOf(DateTime.utc(2026, 10, 9, 21, 30)),
      );
      b.churches['grace'] = b.churches['grace']!.copyWith(attendanceSince: () => Day(2026, 10, 1));
      b.smallGroups['grace'] = {
        'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday', weekday: DateTime.friday),
      };
      b.members['grace']!['hao'] = staffHao.withIdentities(const [SmallGroupLead('joy')]);
      await pumpApp(tester, b, deviceLocales: [language.locale]);
      await go(tester, '/home');
      await tester.tap(find.text('喜樂小組').first);
      await settle(tester);

      expect(tester.takeException(), isNull);
      final button = find.text(lookupL10n(language.locale).attendanceNoMeeting);
      expect(button, findsOneWidget);
      expect(_cut(tester, button), isFalse, reason: 'the button says it all');
      expect(tester.getRect(button).right, lessThanOrEqualTo(390));
    });

    testWidgets(
      'a long email under 登入方式 shows whole beside ${lookupL10n(language.locale).unlink} in ${language.label}',
      (tester) async {
        tester.view.physicalSize = const Size(390 * 3, 852 * 3);
        const email = 'mei.chen.longname@example-church.org';
        final b = MemoryBackend(clock: testClock)..auth.offersApple = true;
        await b.auth.registerWithEmail('美玉', email, 'secret123', AppLanguage.zhHant);
        b.auth.verify(email);
        await b.auth.reload();
        b.auth.appleAccount = 'mei@icloud.com';
        await b.auth.linkApple();
        await pumpApp(tester, b, deviceLocales: [language.locale]);
        await go(tester, '/account/sign-in');

        expect(tester.takeException(), isNull);
        expect(find.text(lookupL10n(language.locale).unlink), findsWidgets);
        expect(_cut(tester, find.text(email)), isFalse, reason: 'the whole address shows');
      },
    );
  }
}
