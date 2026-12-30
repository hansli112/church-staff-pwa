import 'dart:async';
import 'dart:async' as async show Zone;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'data/memory/demo_scenes.dart' show demoSceneStart;
import 'deep_link.dart';
import 'deferred_pages.dart';
import 'domain/getting_started.dart';
import 'domain/models.dart';
import 'env.dart';
import 'features/auth/login_screen.dart';
import 'features/calendar/calendar_screen.dart';
import 'features/calendar/taken_over_toast.dart';
import 'features/church/add_to_home.dart';
import 'features/church/church_entry_screen.dart';
import 'features/church/closed_screen.dart';
import 'features/church/heard_from.dart';
import 'features/church/get_the_app.dart';
import 'features/church/join_screen.dart';
import 'features/church/welcome_screen.dart';
import 'features/dev/component_gallery.dart';
import 'features/home/getting_started.dart';
import 'features/home/all_services_screen.dart';
import 'features/home/open_covers.dart';
import 'features/home/home_screen.dart';
import 'features/home/notification_list_screen.dart';
import 'features/me/about_screen.dart';
import 'features/me/account_screen.dart';
import 'features/me/attendance.dart' show GroupAttendanceScreen;
import 'features/me/attendance_overview.dart';
import 'features/me/attendance_stats.dart';
import 'features/me/offering.dart';
import 'features/me/offering_settings.dart';
import 'features/me/offering_stats.dart';
import 'features/me/church_link_screen.dart';
import 'features/me/groups_screen.dart';
import 'features/me/invites_screen.dart';
import 'features/me/me_screen.dart';
import 'features/me/member_editor_screen.dart';
import 'features/me/members_screen.dart';
import 'features/me/notifications_screen.dart';
import 'features/me/family_screen.dart';
import 'features/me/phone_calendar_screen.dart';
import 'features/me/unavailable_screen.dart';
import 'features/rosters/swap_asking.dart';
import 'features/me/profile_screen.dart';
import 'features/me/service_offering.dart';
import 'features/me/service_settings.dart';
import 'features/me/sign_in_methods_screen.dart';
import 'features/me/support_screen.dart';
import 'features/me/time_zone_screen.dart';
import 'features/me/country_screen.dart';
import 'features/me/turn_on_notifications.dart';
import 'features/me/webhook_screen.dart';
import 'features/rosters/event_roster_screen.dart';
import 'features/rosters/plan_weeks_screen.dart';
import 'features/rosters/roster_day_screen.dart';
import 'features/rosters/rosters_screen.dart';
import 'data/backend.dart' show WarmUp;
import 'features/common/warm_up.dart';
import 'features/shell/shell.dart';
import 'state/app_build.dart';
import 'state/notifications.dart';
import 'state/providers.dart';
import 'state/session.dart';
import 'state/shared_import.dart';
import 'state/start_link.dart';
import 'state/app_update.dart';

/// Re-runs the router's redirect whenever the app stage changes.
class _StageListenable extends ChangeNotifier {
  _StageListenable(Ref ref) {
    ref.listen(appStageProvider, (_, _) => notifyListeners());
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final appZone = async.Zone.current;
  final refresh = _StageListenable(ref);
  ref.onDispose(refresh.dispose);

  /// [fade]: a stage of the app (loading, signing in, the tabs), which
  /// fades in instead of sliding in like a page opened from another.
  GoRoute page(
    String path,
    Widget Function(GoRouterState s) build, {
    List<RouteBase> routes = const [],
    bool fade = false,
    GoRouterRedirect? redirect,
  }) {
    Widget guarded(GoRouterState s) {
      var child = build(s);
      // Opened from 開始使用: the step after it, once it is done.
      if (StartStep.values.asNameMap()[s.uri.queryParameters['start']] case final step?) {
        child = StartNext(step: step, page: s.uri.path, child: child);
      }
      return isUpdateEditorRoute(s.matchedLocation) ? UpdateEditGuard(child: child) : child;
    }

    return GoRoute(
      path: path,
      builder: fade ? null : (_, s) => guarded(s),
      pageBuilder: fade ? (_, s) => fadeInPage(s, guarded(s)) : null,
      routes: routes,
      redirect: redirect,
    );
  }

  // Newer than the page the phone says the app was started on, so it wins.
  final askedPage = ref.read(startLinkProvider)?.take();
  final router = GoRouter(
    initialLocation: askedPage ?? demoSceneStart ?? Env.current.startRoute,
    overridePlatformDefaultLocation: askedPage != null,
    refreshListenable: refresh,
    // A link to a page this app does not have (`from=/app` after signing
    // in, `/zh-TW`, the error page's own 首頁 at `/`): home, not an error.
    onException: (_, _, router) => router.go('/home'),
    // Run in the app's zone, not go_router's: a provider first built in
    // there (the memberships, while the email is unverified) completed its
    // `future` in go_router's zone, and a refusal awaited on another page
    // (刪除帳號) closed the app as a redirect error.
    redirect: (context, state) => appZone.run(() {
      // Done here, before any page is built, so the shell is never pushed
      // twice when a church URL switches church.
      final target = resolveLink(
        ref.read(appStageProvider),
        ref.read(membershipsProvider).value ?? const [],
        state.uri,
      );
      final church = target.church;
      if (church != null) {
        // After this redirect: changing the church now would rebuild the
        // app stage twice in one frame.
        scheduleMicrotask(() => ref.read(selectedChurchProvider.notifier).select(church));
        final notification = target.notification;
        if (notification != null) unawaited(markTappedSeen(ref, church, notification));
      }
      // In a phone's browser, before signing in, a church's link offers
      // the app first.
      return getAppFirst(state.uri, target.location, offerApp: ref.read(storeToOfferProvider) != null);
    }),
    routes: [
      page('/loading', (_) => const LoadingScreen(), fade: true),
      page(
        '/login',
        (s) => LoginScreen(from: s.uri.queryParameters['from'], email: s.uri.queryParameters.containsKey('email')),
        fade: true,
      ),
      // Before signing in, the app first for a church's link in a phone's
      // browser (getAppFirst).
      page(
        '/get-app',
        (s) => GetTheAppFirst(
          link: s.uri.queryParameters['from'],
          signingIn: true,
          child: LoginScreen(from: s.uri.queryParameters['from']),
        ),
        fade: true,
      ),
      page('/verify', (_) => const VerifyEmailScreen(), fade: true),
      page(
        '/welcome',
        (_) => const WelcomeScreen(),
        fade: true,
        routes: [
          // An invite link from before they were under /c/.
          page(
            'join/:code',
            (s) => WarmUpOnOpen(WarmUp.joinChurch, child: JoinScreen(code: s.pathParameters['code']!)),
          ),
          page('paste', (_) => const PasteInviteScreen()),
          page('create', (_) => const WarmUpOnOpen(WarmUp.createChurch, child: CreateChurchScreen())),
          page('move', (_) => const DeferredPage.move()),
        ],
      ),
      page(
        '/c/:churchId',
        (s) => GetTheAppFirst(
          link: s.uri.path,
          child: WarmUpOnOpen(WarmUp.askToJoin, child: ChurchEntryScreen(churchId: s.pathParameters['churchId']!)),
        ),
        fade: true,
        // An invite link. The code decides the church, not the URL.
        routes: [
          // Opened from the link itself, not from a page here.
          page(
            'join/:code',
            (s) => GetTheAppFirst(
              link: s.uri.path,
              child: WarmUpOnOpen(WarmUp.joinChurch, child: JoinScreen(code: s.pathParameters['code']!)),
            ),
            fade: true,
          ),
        ],
      ),
      page('/closed', (_) => const ClosedScreen(), fade: true),
      // Images shared from another app: no tab's page, as they come up
      // over whatever was open. None any more (signed in past their time,
      // or left): home.
      page(
        '/import',
        (_) => WarmUpOnOpen(
          WarmUp.photoImport,
          when: appStageProvider.select((s) => s == AppStage.ready),
          child: const DeferredPage.sharedImport(),
        ),
        redirect: (_, _) => ref.read(sharedImportProvider) == null ? '/home' : null,
      ),
      page('/add-to-home', (_) => const AddToHomeScreen()),
      page(
        '/heard-from',
        (s) => WarmUpOnOpen(WarmUp.heardFrom, child: HeardFromScreen(churchId: s.uri.queryParameters['church'] ?? '')),
        fade: true,
      ),
      page('/turn-on-notifications', (_) => const TurnOnNotificationsScreen(), fade: true),
      page('/account', (_) => const AccountScreen(), routes: [page('sign-in', (_) => const SignInMethodsScreen())]),
      page(
        '/admin',
        (_) => const WarmUpOnOpen(WarmUp.backOffice, child: DeferredPage.admin()),
        routes: [
          page('stats', (_) => const DeferredPage.adminStats()),
          page(
            'funding',
            (_) => const DeferredPage.adminFunding(),
            routes: [page('records', (_) => const DeferredPage.adminSupportRecords())],
          ),
        ],
      ),
      if (Env.current.isDevelopment) page('/dev/components', (_) => const ComponentGallery()),
      StatefulShellRoute.indexedStack(
        pageBuilder: (context, state, shell) => fadeInPage(state, AppShell(shell: shell)),
        branches: [
          StatefulShellBranch(
            routes: [
              page(
                '/home',
                // A 人數統計 reminder opens its meeting's 填寫人數 (#93).
                (s) => FillFromLink(
                  fill: s.uri.queryParameters['fill'],
                  day: s.uri.queryParameters['day'],
                  child: const HomeScreen(),
                ),
                routes: [
                  page('notifications', (_) => const NotificationListScreen()),
                  page('services', (_) => const AllServicesScreen()),
                  page('covers', (_) => const OpenCoversScreen()),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              page(
                '/rosters',
                (_) => const RostersScreen(),
                routes: [
                  page(
                    'import/:type',
                    (s) => WarmUpOnOpen(
                      WarmUp.photoImport,
                      child: DeferredPage.rosterImport(serviceType: s.pathParameters['type']!),
                    ),
                  ),
                  // These before :type/:day, which would take them for a service.
                  page(
                    'plan/:type',
                    (s) => WarmUpOnOpen(
                      WarmUp.planWeeks,
                      child: WarmUpOnOpen(
                        WarmUp.notificationsOff,
                        when: showNotificationsOffProvider,
                        child: _ledDutiesWarm(PlanWeeksScreen(serviceType: s.pathParameters['type']!)),
                      ),
                    ),
                  ),
                  page(
                    'table/:type',
                    (s) => PlanWeeksScreen(serviceType: s.pathParameters['type']!, readOnly: true),
                  ),
                  page(
                    'request/:id',
                    (s) => WarmUpOnOpen(WarmUp.swapAnswer, child: SwapRequestScreen(id: s.pathParameters['id']!)),
                  ),
                  page(
                    'event/:id',
                    (s) => _ledDutiesWarm(
                      EventRosterScreen(eventId: s.pathParameters['id']!, event: s.extra as CalendarEvent?),
                    ),
                  ),
                  page(
                    ':type/:day',
                    (s) => _ledDutiesWarm(
                      RosterDayScreen(
                        serviceType: s.pathParameters['type']!,
                        dayKey: s.pathParameters['day']!,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              page(
                '/calendar',
                // An event's notification opens its day (#338).
                (s) => DayFromLink(day: s.uri.queryParameters['day'], child: const CalendarScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              page(
                '/me',
                (_) => const SettingsScreen(),
                routes: [
                  page(
                    'profile',
                    (_) => const ProfileScreen(),
                    routes: [
                      page('name', (_) => const NameScreen()),
                      page('calendar', (_) => const DeferredPage.myCalendarConnection()),
                    ],
                  ),
                  page('about', (_) => const AboutScreen()),
                  // Store apps only: the web build has no support page at all.
                  if (!ref.read(isWebProvider))
                    page('support', (_) => const SupportScreen(), routes: [page('icon', (_) => const AppIconScreen())]),
                  page('language', (_) => const LanguageScreen()),
                  if (!ref.read(isWebProvider)) page('icon', (_) => const AppIconScreen(back: '/me')),
                  page('church', (_) => const DeferredPage.churchInfo()),
                  page('timezone', (_) => const WarmUpOnOpen(WarmUp.timeZone, child: TimeZoneScreen())),
                  page('country', (_) => const CountryScreen()),
                  page('link', (_) => const ChurchLinkScreen()),
                  page(
                    'webhook',
                    (_) => const WebhookScreen(),
                    routes: [
                      page('weekly', (_) => const WeeklyRosterScreen()),
                      page('events', (_) => const WebhookEventsScreen()),
                    ],
                  ),
                  page(
                    'calendar',
                    (s) => WarmUpOnOpen(
                      WarmUp.calendarSettings,
                      child: TakenOverToast(
                        s.uri.queryParameters['result'],
                        child: DeferredPage.calendarSettings(result: s.uri.queryParameters['result']),
                      ),
                    ),
                    routes: [
                      page(
                        'connect',
                        (s) => WarmUpOnOpen(
                          WarmUp.calendarSettings,
                          child: DeferredPage.calendarConnect(fromSettings: s.extra == true),
                        ),
                      ),
                      page(
                        'take-over',
                        (s) => WarmUpOnOpen(
                          WarmUp.calendarSettings,
                          child: DeferredPage.calendarTakeOver(
                            result: s.uri.queryParameters['result'],
                            removing: s.uri.queryParameters['removing'],
                          ),
                        ),
                      ),
                    ],
                  ),
                  page(
                    'offering',
                    // A 奉獻 reminder opens its meeting's 填寫奉獻 (#282).
                    (s) => OfferingFillFromLink(
                      fill: s.uri.queryParameters['fill'],
                      day: s.uri.queryParameters['day'],
                      child: const WarmUpOnOpen(WarmUp.offeringRemind, child: OfferingScreen()),
                    ),
                    routes: [
                      page('settings', (_) => const OfferingSettingsScreen()),
                      page('stats', (_) => const OfferingStatsScreen()),
                      page('service/:id', (s) => ServiceOfferingScreen(serviceId: s.pathParameters['id']!)),
                    ],
                  ),
                  page('notifications', (_) => const NotificationsScreen()),
                  page('unavailable', (_) => const UnavailableScreen()),
                  page(
                    'phone-calendar',
                    (_) => const PhoneCalendarScreen(),
                    routes: [page('google', (_) => const GoogleCalendarStepsScreen())],
                  ),
                  page('family', (_) => const FamilyScreen()),
                  page(
                    'attendance',
                    (_) => const WarmUpOnOpen(WarmUp.attendanceRemind, child: AttendanceOverviewScreen()),
                    routes: [
                      page('stats', (_) => const AttendanceStatsScreen()),
                      page('gatherings', (_) => const GatheringsScreen()),
                      page(
                        'gathering/:id',
                        (s) => GroupAttendanceScreen(group: GatheringGroup(s.pathParameters['id']!)),
                      ),
                    ],
                  ),
                  page('invites', (_) => const InvitesScreen()),
                  page(
                    'groups',
                    (_) => const GroupsScreen(),
                    routes: [
                      page(
                        'service/:id',
                        (s) => WarmUpOnOpen(
                          WarmUp.serviceEdit,
                          child: GroupScreen(group: ServiceGroup(s.pathParameters['id']!)),
                        ),
                        routes: [
                          page(
                            'attendance',
                            (s) => GroupAttendanceScreen(group: ServiceGroup(s.pathParameters['id']!)),
                          ),
                          page(
                            'staff',
                            (s) => WarmUpOnOpen(
                              WarmUp.groupStaff,
                              child: GroupStaffScreen(group: ServiceGroup(s.pathParameters['id']!)),
                            ),
                          ),
                          for (final part in ServicePart.values)
                            page(
                              part.path,
                              (s) => WarmUpOnOpen(
                                WarmUp.serviceEdit,
                                child: ServicePartScreen(serviceId: s.pathParameters['id']!, part: part),
                              ),
                            ),
                        ],
                      ),
                      // Not under the service's page, which a 事工's 負責人
                      // opening it from a link may not see.
                      page(
                        'duty',
                        (s) => WarmUpOnOpen(
                          WarmUp.dutyList,
                          child: DutyScreen(
                            serviceId: s.uri.queryParameters['service'] ?? '',
                            duty: s.uri.queryParameters['name'] ?? '',
                          ),
                        ),
                      ),
                      page(
                        'ministry/:id',
                        (s) => GroupScreen(group: MinistryGroup(s.pathParameters['id']!)),
                        routes: [
                          page(
                            'attendance',
                            (s) => GroupAttendanceScreen(group: MinistryGroup(s.pathParameters['id']!)),
                          ),
                        ],
                      ),
                      page(
                        'small/:id',
                        (s) => WarmUpOnOpen(
                          WarmUp.smallGroupEdit,
                          child: GroupScreen(group: SmallGroup(s.pathParameters['id']!)),
                        ),
                        routes: [
                          page('attendance', (s) => GroupAttendanceScreen(group: SmallGroup(s.pathParameters['id']!))),
                        ],
                      ),
                    ],
                  ),
                  page(
                    'members',
                    (_) => WarmUpOnOpen(
                      WarmUp.joinAnswer,
                      when: joinRequestsProvider.select((r) => r.value?.isNotEmpty ?? false),
                      child: WarmUpOnOpen(WarmUp.mergePending, when: _anyPending, child: const MembersScreen()),
                    ),
                    routes: [
                      page(
                        ':uid',
                        (s) => WarmUpOnOpen(
                          WarmUp.mergePending,
                          when: _anyPending,
                          child: TakenOverToast(
                            s.uri.queryParameters['result'],
                            child: MemberEditorScreen(uid: s.pathParameters['uid']!),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );

  // Each page once as it comes up, for which pages are used (GA4).
  var shown = '';
  void track() {
    final screen = screenName(router.routerDelegate.currentConfiguration);
    if (screen.isEmpty || screen == shown) return;
    shown = screen;
    ref.read(telemetryProvider).logScreen(screen);
  }

  router.routerDelegate.addListener(track);
  ref.onDispose(() => router.routerDelegate.removeListener(track));
  return router;
});

/// The page shown, by its route's pattern (`/c/:churchId/join/:code`), never
/// the IDs or invite codes in its address; a page pushed over another by its
/// own.
String screenName(RouteMatchList matches) => switch (matches.lastOrNull) {
  ImperativeRouteMatch(matches: final pushed) => screenName(pushed),
  _ => matches.fullPath,
};

/// Shown for the moment before the first auth state arrives. Just the
/// background: no full-screen spinner.
class LoadingScreen extends StatelessWidget {
  const LoadingScreen({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(body: SizedBox.expand());
}

/// [child] fading in over what showed before, as a launch screen gives way
/// to the app; at once when the phone asks for less motion. A page opened
/// over it moves it aside as the platform does (iOS slides it left).
Page<void> fadeInPage(GoRouterState state, Widget child) => CustomTransitionPage<void>(
  key: state.pageKey,
  child: child,
  transitionDuration: const Duration(milliseconds: 250),
  reverseTransitionDuration: const Duration(milliseconds: 200),
  transitionsBuilder: (context, animation, secondaryAnimation, child) {
    final route = ModalRoute.of(context);
    final covered = route is PageRoute<void>
        ? Theme.of(context).pageTransitionsTheme.buildTransitions(
            route,
            context,
            kAlwaysCompleteAnimation,
            secondaryAnimation,
            child,
          )
        : child;
    if (MediaQuery.disableAnimationsOf(context)) return covered;
    return FadeTransition(
      opacity: CurveTween(curve: Curves.easeOut).animate(animation),
      child: covered,
    );
  },
);

/// [page], where a duty's 負責人 arranges, warming up the backend's check
/// of their changes; not for an admin, whose are written outright.
/// Whichever service the page goes on to.
Widget _ledDutiesWarm(Widget page) => WarmUpOnOpen(
  WarmUp.ledDuties,
  when: meProvider.select((m) => m.value != null && !m.value!.isAdmin && m.value!.leadDuties.isNotEmpty),
  child: page,
);

/// Whether there are 同工 without an account, whom 同工 offers to merge.
final _anyPending = pendingMembersProvider.select((p) => p.value?.isNotEmpty ?? false);
