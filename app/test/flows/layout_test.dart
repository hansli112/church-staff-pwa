import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/core/languages.dart';
import 'package:martha/domain/models.dart';

import '../support/harness.dart';
import '../support/seed.dart';

// Other languages run longer than Chinese: every main page, as an admin who sees all of it, on a phone in each
// language, must lay out without overflowing (a widget test fails on any
// overflow).
const _pages = [
  '/home',
  '/home/notifications',
  '/turn-on-notifications',
  '/rosters',
  '/rosters/sunday/2026-10-04',
  '/rosters/plan/sunday',
  '/calendar',
  '/me',
  '/me/profile',
  '/me/profile/name',
  '/me/about',
  '/me/language',
  '/me/church',
  '/me/timezone',
  '/me/link',
  '/me/webhook',
  '/me/calendar',
  '/me/calendar/connect',
  '/me/calendar?result=scopes',
  '/me/calendar/take-over',
  '/me/profile/calendar',
  '/me/notifications',
  '/me/support',
  '/me/invites',
  '/me/members',
  '/me/members/mei',
  '/me/groups',
  '/me/groups/service/sunday',
  '/me/groups/service/sunday/staff',
  '/me/groups/service/sunday/duties',
  '/me/groups/service/sunday/events',
  '/me/groups/service/sunday/small-groups',
  '/me/groups/duty?service=sunday&name=%E5%8F%B8%E7%90%B4',
  '/me/groups/ministry/worship',
  '/account',
];

void main() {
  for (final language in AppLanguage.values) {
    for (final textScale in [1.0, 1.3]) {
      testWidgets('the main pages fit in ${language.label}, text at $textScale×', (tester) async {
        final b = seededChurch()
          ..ministries['grace'] = const MinistrySettings(
            ministries: [
              Ministry(id: 'worship', name: '敬拜團'),
              Ministry(id: 'media', name: '多媒體與直播技術支援小組的同工們'),
            ],
            ids: ['worship', 'media'],
          );
        await pumpApp(tester, b, deviceLocales: [language.locale], textScale: textScale);
        for (final page in _pages) {
          GoRouter.of(tester.element(find.byType(Scaffold).first)).go(page);
          await settle(tester);
          expect(tester.takeException(), isNull, reason: page);
          if (language != AppLanguage.zhHant) expect(find.text('行事曆'), findsNothing, reason: page);
        }
        // Google Calendar connected with none picked, picked, and refused.
        for (final change in [
          () => b.connectCalendar('grace'),
          () => b.connectCalendar('grace', calendarName: '教會行事曆', calendarId: 'cal-1'),
          () => b.breakCalendar('grace'),
        ]) {
          change();
          for (final page in ['/home', '/calendar', '/me/calendar']) {
            GoRouter.of(tester.element(find.byType(Scaffold).first)).go(page);
            await settle(tester);
            expect(tester.takeException(), isNull, reason: page);
          }
        }
        // Connected by another admin, taken over; by me; and gone with them.
        for (final (change, pages) in [
          (
            () => b.connectCalendar('grace', calendarName: '教會行事曆', calendarId: 'cal-1', by: 'mei'),
            [
              '/me/calendar',
              '/me/calendar/take-over',
              '/me/calendar/take-over?result=readonly&removing=mei',
              '/me/calendar/take-over?result=scopes',
            ],
          ),
          (
            () => b.connectCalendar('grace', calendarName: '教會行事曆', calendarId: 'cal-1', by: pastor.uid),
            ['/me/calendar', '/me/profile/calendar', '/account'],
          ),
          (() => b.loseCalendarConnector('grace', gone: ConnectorGone.withdrew), ['/home', '/me/calendar/connect']),
        ]) {
          change();
          for (final page in pages) {
            GoRouter.of(tester.element(find.byType(Scaffold).first)).go(page);
            await settle(tester);
            expect(tester.takeException(), isNull, reason: page);
          }
        }
      });
    }
  }
}
