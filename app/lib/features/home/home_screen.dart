import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design/components.dart';
import '../../core/perf.dart';
import '../../core/design/tokens.dart';
import '../../domain/family.dart';
import '../../domain/models.dart';
import '../../domain/swap.dart';
import '../../l10n/app_localizations.dart';
import '../../state/calendar.dart';
import '../../state/calendar_filter.dart';
import '../../state/providers.dart';
import '../church/add_to_home.dart';
import '../church/church_logo.dart';
import '../church/claims.dart';
import '../calendar/event_sheet.dart';
import '../me/attendance.dart';
import '../me/offering_fill.dart' show OfferingDueCard;
import '../me/no_account_picker.dart';
import '../calendar/calendar_prompt.dart';
import '../common/errors.dart';
import '../common/refresh_button.dart';
import '../common/saving_indicator.dart';
import '../me/turn_on_notifications.dart';
import '../common/calendar_read_notice.dart';
import 'all_services_screen.dart';
import 'church_link_card.dart';
import 'home_rows.dart';
import 'getting_started.dart';
import 'notification_list_screen.dart';
import 'open_covers.dart';
import '../rosters/format.dart';
import '../../domain/upcoming_events.dart';
import '../rosters/day_block.dart';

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
    final addToHomeShown = ref.watch(addToHomeShownProvider);
    final turnOnShown = ref.watch(turnOnNotificationsShownProvider);
    final allRows = ref.watch(homeRowsProvider);
    final today = ref.watch(todayProvider);
    final settingsRead = ref.watch(calendarSettingsReadProvider);
    final activityMonths = settingsRead
        ? [monthKey(DateTime.utc(today.year, today.month)), monthKey(DateTime.utc(today.year, today.month + 1))]
        : const <String>[];
    final activityStates = [for (final month in activityMonths) ref.watch(calendarEventsProvider(month))];
    final activityReadStatus = {
      for (final month in activityMonths) month: ref.watch(calendarReadStatusProvider(month)),
    };
    final now = ref.watch(churchTimeZoneProvider).clock(ref.watch(clockProvider)());
    // Only mine, as 行事曆's 跟我有關的: a church with many groups' events
    // would fill it otherwise.
    // Only with events to show.
    final isMine = settingsRead ? ref.watch(homeMineEventProvider) : (CalendarEvent _) => false;
    // Not those already among my days above (2026-12-06).
    final shownEvents = {
      for (final s in mine.value?.take(homeServicesShown) ?? const <FamilyServing>[])
        if (s.service.roster.forEvent case final e?) e.eventId,
    };
    final activities = [
      for (final e in upcomingEvents([
        for (final state in activityStates)
          if (!state.hasError) state.value ?? const <CalendarEvent>[],
      ], now: now))
        if (isMine(e) && !shownEvents.contains(e.id)) e,
    ];
    // Pulled down, the events ahead are read from the calendar again; the
    // rest of 首頁 is live already.
    Future<void> refresh() => Future.wait([
      for (final month in activityMonths)
        ref.refresh(calendarEventsProvider(month).future).catchError((_) => <CalendarEvent>[]),
    ]);
    final activityError = activityStates.any((state) => state.hasError);
    final activityLoading = activityStates.any((state) => state.isLoading);
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        titleSpacing: Space.m,
        title: church == null ? null : ChurchTitle(church: church),
        actions: savingActions([
          if (church != null) ...[RefreshButton(onRefresh: refresh), const NotificationBell()],
        ]),
      ),
      body: mine.when(
        skipLoadingOnReload: true,
        loading: () => const DelayedSpinner(),
        error: (_, _) => ErrorRetry(
          message: l10n.loadFailed,
          onRetry: () => ref.invalidate(savedRostersProvider),
        ),
        data: (list) {
          if (allRows == null) return const DelayedSpinner();
          final rows = [
            for (final r in allRows)
              if (switch (r) {
                FirstRosterAskRow() => list.isNotEmpty,
                AddToHomeRow() => addToHomeShown,
                TurnOnNotificationsRow() => turnOnShown,
                _ => true,
              })
                r,
          ];
          perfMark('home-visible');
          ref.watch(countStartsProvider);
          final hasFamily = ref.watch(familyProvider).any((p) => !p.asked);
          // What must be finished (選日曆), the church link, then 認領, then what is mine to do.
          final widgets = [for (final row in rows) _homeRow(context, ref, row, church: church, list: list)];
          final upcoming = activities.isNotEmpty || activityError || activityLoading;
          if (list.isEmpty && rows.isEmpty && !upcoming) {
            // Scrolls, so it can be pulled down too.
            return RefreshIndicator.adaptive(
              onRefresh: refresh,
              child: LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: SizedBox(height: box.maxHeight, child: const _NoUpcoming()),
                ),
              ),
            );
          }
          return RefreshIndicator.adaptive(
            onRefresh: refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                ...widgets,
                if (list.isEmpty && rows.any((r) => r is WelcomeWaitRow))
                  const SizedBox.shrink()
                else if (list.isEmpty)
                  const _NoUpcoming()
                else
                  ListSection(
                    header: hasFamily ? l10n.myFamilyServicesTitle : l10n.myServicesTitle,
                    headerAction: list.length > homeServicesShown
                        ? (label: l10n.homeServicesViewAll, onPressed: () => context.push('/home/services'))
                        : null,
                    children: [
                      for (final serving in list.take(homeServicesShown)) MyServiceRow(serving),
                    ],
                  ),
                if (upcoming)
                  ListSection(
                    header: l10n.homeUpcomingEvents,
                    children: [
                      for (final entry in activityReadStatus.entries)
                        if (entry.value.cached &&
                            activities.take(homeActivitiesShown).any((event) => event.months.contains(entry.key)))
                          CalendarReadNotice(status: entry.value, month: entry.key),
                      for (final (event, underway) in [
                        for (final event in activities.take(homeActivitiesShown)) (event, event.day.isBefore(today)),
                      ])
                        ListRow(
                          // One already under way is on today, without the time it
                          // started: that would read as today's.
                          // No event color here: the calendar page has them.
                          leading: dayBlock(underway ? today : event.day, today),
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
            ),
          );
        },
      ),
    );
  }
}

/// [row] as the widget it is.
Widget _homeRow(
  BuildContext context,
  WidgetRef ref,
  HomeRow row, {
  required Church? church,
  required List<FamilyServing> list,
}) {
  final l10n = L10n.of(context);
  final today = ref.watch(todayProvider);
  final services = ref.watch(servicesProvider).value;
  return switch (row) {
    ChurchLinkRow() => ChurchLinkCard(title: row.title, body: row.body, url: row.url),
    PendingClaimsRow() => const PendingClaimsCard(),
    WelcomeWaitRow() => WelcomeWaitCard(churchName: church?.name ?? ''),
    CalendarPickRow() => const CalendarPromptCard(CalendarPrompt.pick),
    AddToHomeRow() => const AddToHomeCard(),
    TurnOnNotificationsRow() => const TurnOnNotificationsCard(),
    FirstRosterAskRow() => const FirstRosterAsk(),
    AsksRow() => ListSection(
      header: l10n.swapWaitingForYou,
      children: [
        for (final h in row.families) _FamilyAskRow(h),
        for (final r in row.swaps)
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
    OpenCoversRow() => ListSection(
      header: l10n.homeOpenCovers,
      headerAction: row.covers.length > homeOpenCoversShown
          ? (label: l10n.homeServicesViewAll, onPressed: () => context.push('/home/covers'))
          : null,
      children: openCoverRows(context, ref, row.covers.take(homeOpenCoversShown).toList()),
    ),
    UnavailableAskedRow() => ListSection(
      children: [
        ListRow(
          leading: const Icon(Symbols.event_busy_rounded),
          title: l10n.homeUnavailableAsked,
          value: row.asked.partlySentOn(today)
              ? l10n.unavailableHomeLeft(row.asked.unsentOn(today).length)
              : monthsLabel(l10n, row.asked.from, row.asked.to),
          onTap: () => context.push('/me/unavailable'),
        ),
      ],
    ),
    AttendanceDueRow() => AttendanceDueCard(row.due),
    OfferingDueRow() => OfferingDueCard(row.due),
    WeeksMissingRow() => WeeksMissingCard(attendance: row.attendance, offering: row.offering),
    GettingStartedRow() => GettingStartedSection(row.start),
    WaitingForZoneRow() => ListSection(
      children: [
        ListRow(
          title: l10n.waitingForZone(row.count),
          leading: const Icon(Symbols.manage_accounts_rounded),
          onTap: () => context.push('/me/members'),
        ),
      ],
    ),
  };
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
