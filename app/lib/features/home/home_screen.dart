import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design/components.dart';
import '../../core/perf.dart';
import '../../core/design/tokens.dart';
import '../../domain/family.dart';
import '../../domain/getting_started.dart';
import '../../domain/models.dart';
import '../../domain/swap.dart';
import '../../l10n/app_localizations.dart';
import '../../state/attendance.dart';
import '../../state/calendar.dart';
import '../../state/providers.dart';
import '../church/add_to_home.dart';
import '../church/church_logo.dart';
import '../church/claims.dart';
import '../calendar/calendar_screen.dart';
import '../calendar/event_sheet.dart';
import '../me/attendance.dart';
import '../me/no_account_picker.dart';
import '../common/errors.dart';
import '../common/saving_indicator.dart';
import '../me/turn_on_notifications.dart';
import '../common/calendar_read_notice.dart';
import 'church_link_card.dart';
import 'getting_started.dart';
import 'notification_list_screen.dart';
import '../rosters/format.dart';
import '../../domain/upcoming_events.dart';
import '../rosters/day_block.dart';
import '../rosters/event_roster_screen.dart';
import '../rosters/rosters_screen.dart';
import '../rosters/swap_asking.dart';

/// For admins: how many members are a 同工 of no service yet, so their
/// 服事表 tab is empty.
final _waitingForZoneProvider = Provider.autoDispose<int>((ref) {
  if (!(ref.watch(meProvider).value?.isAdmin ?? false)) return 0;
  final members = ref.watch(membersProvider).value ?? const [];
  final services = ref.watch(servicesProvider).value?.services ?? const [];
  return members.where((m) => m.waitsForZone(services)).length;
});

/// The events I serve at, by the rosters ahead, for 首頁's 活動: worked
/// out when those change, not on every build of 首頁. Not
/// servedAtProvider: watched by 首頁, it rebuilt during a church switch's
/// build (church_url_test).
final _homeServedAtProvider = Provider.autoDispose<Set<String>>((ref) {
  final uid = ref.watch(uidProvider);
  if (uid == null) return const {};
  final myGroups = ref.watch(mySmallGroupsProvider);
  return {
    for (final r in ref.watch(savedRostersProvider).value ?? const <Roster>[])
      if (r.forEvent case final e? when r.duties.any((d) => holds(d, uid, myGroups))) e.eventId,
  };
});

/// Whether what the rows above my days come from has been read, so 首頁
/// shows them together with my days. Each started listening only once my
/// days were shown, so on every open 填不能服事的日子 and the like came a
/// moment later and pushed my days down. Read from this phone's copy, so
/// not long to wait; one that cannot be read does not hold up the page.
/// Not what is fetched over the network each time (首頁連結's text, 認領).
final _homeReadProvider = Provider.autoDispose<bool>((ref) {
  bool read(AsyncValue<Object?> v) => (v.hasValue || v.hasError) && !v.isReloading;
  final me = ref.watch(meProvider).value;
  // Watched all at once, so they are read side by side.
  final reads = [
    ref.watch(swapRequestsToMeProvider),
    ref.watch(familyAskingProvider),
    ref.watch(unavailableAskedProvider),
    ref.watch(servicesProvider),
    ref.watch(churchLinkProvider),
    if (me?.isAdmin ?? false) ref.watch(membersProvider),
  ];
  // 填寫人數, and 回報人數's 未填 for admins and 行政.
  final attendance = ref.watch(attendanceHomeReadProvider);
  return reads.every(read) && attendance;
});

/// 首頁: the days I serve next. That is what most people open the app for.
/// Above them, 加入主畫面 on a phone's browser, 開啟通知 elsewhere until
/// they are on, the church link when the admin has set one, 開始使用 for
/// a 身分 with something still to start, and for admins the members still
/// a 同工 of no service.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final church = ref.watch(churchProvider).value;
    final mine = ref.watch(servingWithFamilyProvider);
    final services = ref.watch(servicesProvider).value;
    final ministries = ref.watch(ministriesProvider).value ?? const MinistrySettings();
    final today = ref.watch(todayProvider);
    final link = ref.watch(shownChurchLinkProvider);
    // A sourced link with nothing for today says so; it never falls back.
    final sourceMissing =
        link == null &&
        ref.watch(churchLinkProvider).value?.source != null &&
        !ref.watch(linkContentProvider).isLoading;
    final calendarReady = ref.watch(calendarSettingsProvider).value?.ready ?? false;
    final activityMonths = calendarReady
        ? [monthKey(DateTime.utc(today.year, today.month)), monthKey(DateTime.utc(today.year, today.month + 1))]
        : const <String>[];
    final activityStates = [for (final month in activityMonths) ref.watch(calendarEventsProvider(month))];
    final activityReadStatus = {
      for (final month in activityMonths) month: ref.watch(calendarReadStatusProvider(month)),
    };
    final now = ref.watch(churchTimeZoneProvider).clock(ref.watch(clockProvider)());
    // Only mine, as 行事曆's 跟我有關的: a church with many groups' events
    // would fill it otherwise.
    final me = ref.watch(meProvider).value;
    // Only with events to show.
    final servedAt = calendarReady ? ref.watch(_homeServedAtProvider) : const <String>{};
    final activities = [
      for (final e in upcomingEvents([
        for (final state in activityStates)
          if (!state.hasError) state.value ?? const <CalendarEvent>[],
      ], now: now))
        if (calendarShows('mine', e, me, servedAt)) e,
    ];
    final activityError = activityStates.any((state) => state.hasError);
    final activityLoading = activityStates.any((state) => state.isLoading);
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        titleSpacing: Space.m,
        title: church == null ? null : ChurchTitle(church: church),
        actions: savingActions([if (church != null) const NotificationBell()]),
      ),
      body: mine.when(
        skipLoadingOnReload: true,
        loading: () => const DelayedSpinner(),
        error: (_, _) => ErrorRetry(
          message: l10n.loadFailed,
          onRetry: () => ref.invalidate(savedRostersProvider),
        ),
        data: (list) {
          if (!ref.watch(_homeReadProvider)) return const DelayedSpinner();
          perfMark('home-visible');
          final claims = ref.watch(pendingClaimsProvider).value ?? const [];
          final gettingStarted = ref.watch(gettingStartedProvider);
          ref.watch(countStartsProvider);
          // 開始使用 putting 同工 in a service says the same.
          final waiting =
              gettingStarted.any(
                (g) => g.steps.any((s) => s.step == StartStep.addStaff && s.state != StartState.done),
              )
              ? 0
              : ref.watch(_waitingForZoneProvider);
          // Just joined, in no service yet: nothing of theirs to show until
          // an admin puts them in one, so the page says that instead.
          final welcome = ref.watch(
            meProvider.select(
              (m) => m.value != null && !m.value!.isAdmin && m.value!.waitsForZone(services?.services ?? const []),
            ),
          );
          final addToHome = AddToHomeCard.shown(ref);
          final notifications = TurnOnNotificationsCard.shown(ref);
          final attendance = AttendanceDueCard.shown(ref);
          final missing = AttendanceMissingRow.shown(ref);
          // 找人代／交換 asking me (#92): first among what is mine to do.
          // Not of a deleted service's day.
          final asks = waitingOnMe(
            ref.watch(swapRequestsToMeProvider).value ?? const [],
            ref.watch(uidProvider),
            today,
          ).where((r) => services == null || services.byId(r.serviceId) != null).toList();
          // 家人 asking me into their family.
          final familyAsks = ref.watch(familyAskingProvider).value ?? const [];
          final hasFamily = ref.watch(familyProvider).any((p) => !p.asked);
          // 通知同工填 (#91) asking me, until I send mine.
          final asked = ref.watch(unavailableAskedProvider).value;
          // Each a section of its own above my days, and the calendar's below.
          final above = <Widget>[
            // 首頁連結 (每日靈糧): the top of the page, above what is mine to do.
            if (link != null) ChurchLinkCard(title: link.title, body: link.body, url: link.url),
            if (sourceMissing) ChurchLinkSourceStatus(key: ValueKey(ref.watch(churchDataProvider)?.churchId)),
          ];
          final mineToDo = <Widget>[
            if (welcome) WelcomeWaitCard(churchName: church?.name ?? ''),
            if (addToHome) const AddToHomeCard(),
            if (notifications) const TurnOnNotificationsCard(),
            // 填寫人數 (#85): what a lead is asked, first among their own things.
            if (asks.isNotEmpty || familyAsks.isNotEmpty)
              ListSection(
                header: l10n.swapWaitingForYou,
                children: [
                  for (final h in familyAsks) _FamilyAskRow(h),
                  for (final r in asks)
                    ListRow(
                      leading: dayBlock(r.day, today),
                      title: r.kind == SwapKind.cover ? l10n.swapCoverAsks(r.fromName) : l10n.swapSwapAsks(r.fromName),
                      subtitle: [
                        dayBesideBlock(l10n, r.day, today),
                        '${services?.byId(r.serviceId)?.name ?? ''} ${r.duty}'.trim(),
                      ].where((t) => t.isNotEmpty).join(' · '),
                      onTap: () => context.push('/rosters/request/${r.id}'),
                    ),
                ],
              ),
            if (asked != null && asked.waitingOn(today))
              ListSection(
                children: [
                  ListRow(
                    leading: const Icon(Symbols.event_busy_rounded),
                    title: l10n.homeUnavailableAsked,
                    value: monthsLabel(l10n, asked.from, asked.to),
                    onTap: () => context.push('/me/unavailable'),
                  ),
                ],
              ),
            if (attendance) const AttendanceDueCard(),
            if (missing) const AttendanceMissingRow(),
            for (final start in gettingStarted) GettingStartedSection(start),
            if (waiting > 0)
              ListSection(
                children: [
                  ListRow(
                    title: l10n.waitingForZone(waiting),
                    leading: const Icon(Symbols.manage_accounts_rounded),
                    onTap: () => context.push('/me/members'),
                  ),
                ],
              ),
          ];
          final upcoming = activities.isNotEmpty || activityError || activityLoading;
          if (list.isEmpty && above.isEmpty && claims.isEmpty && mineToDo.isEmpty && !upcoming) {
            return const _NoUpcoming();
          }
          return ListView(
            children: [
              ...above,
              const PendingClaimsCard(),
              ...mineToDo,
              if (list.isEmpty && welcome)
                const SizedBox.shrink()
              else if (list.isEmpty)
                const _NoUpcoming()
              else
                ListSection(
                  header: hasFamily ? l10n.myFamilyServicesTitle : l10n.myServicesTitle,
                  children: [
                    for (final (:service, :who) in list.take(20))
                      ListRow(
                        leading: dayBlock(service.roster.day, today),
                        trailing: who == null ? null : _FamilyName(who.name),
                        chevron: true,
                        title: service.roster.forEvent?.title ?? services?.byId(service.roster.type)?.name ?? '',
                        subtitle: [
                          // An event over several days says both; the block shows the first.
                          service.roster.isEvent && service.roster.lastDay != service.roster.day
                              ? eventDaysLabel(l10n, service.roster, today)
                              : dayBesideBlock(l10n, service.roster.day, today),
                          service.duties.join(l10n.listSeparator),
                        ].where((t) => t.isNotEmpty).join(' · '),
                        onTap: () {
                          if (service.roster.forEvent case final e?) {
                            context.push('/rosters/event/${e.eventId}');
                            return;
                          }
                          ref.read(selectedServiceProvider.notifier).select(service.roster.type);
                          context.push(
                            '/rosters/${service.roster.type}/${service.roster.day.key}',
                          );
                        },
                      ),
                  ],
                ),
              if (upcoming)
                ListSection(
                  header: l10n.homeUpcomingEvents,
                  children: [
                    for (final entry in activityReadStatus.entries)
                      if (entry.value.cached && activities.take(3).any((event) => event.months.contains(entry.key)))
                        CalendarReadNotice(status: entry.value, month: entry.key),
                    for (final (event, underway) in [
                      for (final event in activities.take(3)) (event, event.day.isBefore(today)),
                    ])
                      ListRow(
                        // One already under way is on today, without the time it
                        // started: that would read as today's.
                        leading: dayBlock(
                          underway ? today : event.day,
                          today,
                          color: ministries.colorOfGroup(event.group),
                        ),
                        title: event.title,
                        subtitle: [
                          dayBesideBlock(l10n, underway ? today : event.day, today),
                          if (!event.allDay && !underway) DateFormat.Hm().format(event.start),
                        ].join(' · '),
                        // A new one opens once saved, with its roster.
                        onTap: event.id == null ? null : () => showEventDetail(context, event),
                      ),
                    if (activityError)
                      ErrorRetry(
                        message: l10n.loadFailed,
                        onRetry: () {
                          for (final month in activityMonths) {
                            ref.invalidate(calendarEventsProvider(month));
                          }
                        },
                      )
                    else if (activityLoading && activities.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(Space.m),
                        child: Center(child: CircularProgressIndicator.adaptive()),
                      ),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }
}

/// One asking me into their family (家人), on 首頁 under 等你回覆: 不要 or
/// 接受, at once. Both wait while the answer is on its way.
class _FamilyAskRow extends ConsumerStatefulWidget {
  const _FamilyAskRow(this.household);

  final Household household;

  @override
  ConsumerState<_FamilyAskRow> createState() => _FamilyAskRowState();
}

class _FamilyAskRowState extends ConsumerState<_FamilyAskRow> {
  bool _busy = false;

  Household get household => widget.household;

  Future<void> _answer({required bool yes}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.churchData.answerFamily(household.id, yes: yes);
    } catch (e) {
      if (mounted) showToast(context, errorText(L10n.of(context), e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final name = household.askerOf(ref.watch(uidProvider) ?? '');
    return ListRow(
      leading: const Icon(Symbols.family_restroom_rounded),
      title: l10n.familyAsksYou(name),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: Space.s,
        children: [
          RowButton(
            label: l10n.familyDecline,
            semanticsLabel: l10n.familyDeclineLabel(name),
            onPressed: _busy ? null : () => _answer(yes: false),
          ),
          RowButton(
            label: l10n.swapAccept,
            semanticsLabel: l10n.familyAcceptLabel(name),
            prominent: true,
            onPressed: _busy ? null : () => _answer(yes: true),
          ),
        ],
      ),
    );
  }
}

/// Whose a day of my family's is, on 首頁: their name in a tinted pill.
class _FamilyName extends StatelessWidget {
  const _FamilyName(this.name);

  final String name;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Space.s, vertical: 2),
      decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(Radii.m)),
      child: Text(
        name,
        style: AppText.subheadline.copyWith(color: c.accent, fontWeight: FontWeight.w500),
      ),
    );
  }
}

/// No days of mine ahead: to 服事表.
class _NoUpcoming extends StatelessWidget {
  const _NoUpcoming();

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: Symbols.event_available_rounded,
    message: L10n.of(context).noUpcomingServices,
    actionLabel: L10n.of(context).viewRosters,
    onAction: () => context.go('/rosters'),
  );
}

/// 「歡迎加入〈恩典堂〉」 for someone in no service yet: an admin puts them
/// in one, and they may ask for it. Under it, 服事表上已經有你了嗎？ to say
/// which of the 同工 without an account they are, or, said, that an admin
/// is to confirm it.
class WelcomeWaitCard extends ConsumerStatefulWidget {
  const WelcomeWaitCard({super.key, required this.churchName});

  final String churchName;

  @override
  ConsumerState<WelcomeWaitCard> createState() => _WelcomeWaitCardState();
}

class _WelcomeWaitCardState extends ConsumerState<WelcomeWaitCard> {
  /// While an ask or its 取消 is on its way: the card's button waits.
  bool _busy = false;

  String get churchName => widget.churchName;

  Future<void> _ask(List<ClaimCandidate> candidates) async {
    final me = ref.read(meProvider).value;
    final picked = await showAppSheet<ClaimCandidate>(
      context,
      expand: candidates.length > 6,
      builder: (context) => NoAccountPicker<ClaimCandidate>(
        title: L10n.of(context).claimAskPick,
        name: me?.name ?? '',
        people: candidates,
        nameOf: (c) => c.name,
        details: (c) => candidateDetails(L10n.of(context), c),
        searched: (c) => [c.name],
      ),
    );
    if (picked == null || !mounted) return;
    final l10n = L10n.of(context);
    final details = candidateDetails(l10n, picked);
    final ok = await askChoice(
      context,
      title: l10n.claimAskTitle(picked.name),
      message: [if (details.isNotEmpty) details, l10n.claimAskBody(picked.name)].join('\n\n'),
      yes: l10n.claimAskSend,
      no: l10n.cancel,
    );
    if (ok != true || !mounted) return;
    await _send(picked.pendingId);
  }

  Future<void> _send(String? pendingId) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.churchData.askClaim(pendingId);
    } catch (e) {
      if (mounted) showToast(context, errorText(L10n.of(context), e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final ask = ref.watch(myClaimAskProvider).value;
    final candidates = ask == null ? ref.watch(claimCandidatesProvider).value ?? const [] : const <ClaimCandidate>[];
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.m, Space.s),
      child: Material(
        color: c.surface,
        borderRadius: BorderRadius.circular(Radii.m),
        child: Padding(
          padding: const EdgeInsets.all(Space.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BalancedText(l10n.welcomeWaitTitle(churchName), textAlign: TextAlign.start, style: AppText.headline),
              const SizedBox(height: Space.s),
              BalancedText(
                ask == null ? l10n.welcomeWaitBody : l10n.claimAskWaiting(ask.pendingName),
                textAlign: TextAlign.start,
                style: AppText.subheadline.copyWith(color: c.secondaryLabel),
              ),
              if (ask != null) ...[
                const SizedBox(height: Space.m),
                SecondaryButton(label: l10n.cancel, expand: true, onPressed: _busy ? null : () => _send(null)),
              ] else if (candidates.isNotEmpty) ...[
                const SizedBox(height: Space.m),
                SecondaryButton(
                  label: l10n.claimAskEntry,
                  expand: true,
                  onPressed: _busy ? null : () => _ask(candidates),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
