/// 找人代／交換 (#92): what a member does with one of their own duties, and
/// the page of a request they were asked.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../data/backend.dart' show CoverCandidate, CoverCandidates, SwapCandidate, WarmUp;
import '../../domain/day.dart';
import '../../domain/models.dart';
import '../../domain/staff_order.dart';
import '../../domain/stand_in.dart';
import '../../domain/swap.dart';
import '../../l10n/app_localizations.dart';
import '../../state/providers.dart';
import '../common/errors.dart';
import 'format.dart';
import '../../state/session.dart';

/// Whether I may ask for a cover or a swap of my [duty] on [roster]: a
/// service's day, today or later, with me on it.
bool asksForMyDuty(Roster roster, String duty, String? me, Day today) =>
    me != null && !roster.isEvent && !roster.day.isBefore(today) && isOnDuty(roster, duty, me);

/// My request still open for [duty] on [roster], if any.
SwapRequest? myOpenAsk(WidgetRef ref, Roster roster, String duty) =>
    (ref.read(myOpenSwapRequestsProvider).value ?? const <SwapRequest>[])
        .where((r) => r.rosterId == roster.id && r.duty == duty)
        .firstOrNull;

/// How my open request [r] stands: no one has it yet, or, with nobody on
/// the list to ask, the leads and those serving that day were told.
String myOpenAskLabel(L10n l10n, SwapRequest r) => switch (r.kind) {
  SwapKind.cover when r.asked.isEmpty => l10n.swapToldCover,
  SwapKind.cover when r.chosen => l10n.swapPendingOne(r.toName ?? ''),
  SwapKind.cover => l10n.swapPendingCover,
  SwapKind.swap => l10n.swapPendingSwap(r.toName ?? ''),
};

/// [r] said at the end of my duty's row on its roster.
String myOpenAskTag(L10n l10n, SwapRequest r) => switch (r.kind) {
  SwapKind.cover when r.asked.isEmpty => l10n.swapOutTold,
  SwapKind.cover => l10n.swapOutCover,
  SwapKind.swap => l10n.swapOutSwap,
};

/// My duties with an ask or a 收回 on its way, as `rosterId/duty`: one
/// tap asks once, from the day's 你的服事 or the roster's menu alike.
final askingProvider = NotifierProvider<Asking, Set<String>>(Asking.new);

class Asking extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  /// Runs [call] for [key] unless one already is.
  Future<void> run(String key, Future<void> Function() call) async {
    if (state.contains(key)) return;
    state = {...state, key};
    try {
      await call();
    } finally {
      if (ref.mounted) state = {...state}..remove(key);
    }
  }
}

String _askKey(Roster roster, String duty) => '${roster.id}/$duty';

/// Whether an ask or a 收回 for my [duty] on [roster] is on its way.
bool askingFor(WidgetRef ref, Roster roster, String duty) => ref.watch(askingProvider).contains(_askKey(roster, duty));

/// 請人代 for my [duty] on [roster], picked from 我不行's menu, which says
/// what it does (no confirming again; 收回 undoes it): asks, and says how
/// many were asked, or that the leads and those serving that day were told
/// when nobody could be.
Future<void> askForCover(BuildContext context, WidgetRef ref, Roster roster, String duty) async {
  await _asking(context, ref, _askKey(roster, duty), () async {
    final telemetry = ref.read(telemetryProvider);
    final asked = await ref.churchData.askCover(roster, duty);
    telemetry.logEvent('swap_ask', {'kind': 'cover'});
    if (!context.mounted) return;
    final l10n = L10n.of(context);
    showToast(context, asked == 0 ? l10n.swapToldCover : l10n.swapAskedCover(asked));
  });
}

/// 收回 my open request [r].
Future<void> withdrawAsk(BuildContext context, WidgetRef ref, SwapRequest r) =>
    _asking(context, ref, '${r.rosterId}/${r.duty}', () async {
      await ref.churchData.withdrawSwap(r.id);
      if (context.mounted) showToast(context, L10n.of(context).swapWithdrawn);
    });

/// Runs [ask] for [key] unless one already is, saying why it failed.
Future<void> _asking(BuildContext context, WidgetRef ref, String key, Future<void> Function() ask) {
  final l10n = L10n.of(context);
  return ref.read(askingProvider.notifier).run(key, () async {
    try {
      await ask();
    } catch (e) {
      if (context.mounted) showToast(context, errorText(l10n, e));
    }
  });
}

/// 找人代／交換 for my [duty] on [roster]: 請有空的人代, 找一位同工代 or
/// 和別週交換, or, with a request of mine still open, how it stands and
/// 收回. The same for whoever arranges the roster: its row of mine there
/// picks people instead.
Future<void> showMyDutyMenu(BuildContext context, WidgetRef ref, Roster roster, String duty) async {
  // One on its way: this tap waits for it.
  if (ref.read(askingProvider).contains(_askKey(roster, duty))) return;
  final l10n = L10n.of(context);
  final today = ref.read(todayProvider);
  final service = ref.read(servicesProvider).value?.byId(roster.type)?.name ?? '';
  final open = myOpenAsk(ref, roster, duty);
  // Asking waits on the backend; it starts while I choose.
  if (open == null) ref.read(backendProvider).warmUp(WarmUp.swapAsk);
  final choice = await showAppSheet<String>(
    context,
    builder: (context) => SafeArea(
      child: ListSection(
        header: '${dayLabel(l10n, roster.day, today)} · $service $duty',
        children: open != null
            ? [
                ListRow(
                  title: myOpenAskLabel(l10n, open),
                  chevron: false,
                  trailing: RowButton(label: l10n.swapWithdraw, onPressed: () => Navigator.pop(context, 'withdraw')),
                ),
              ]
            : [
                ListRow(
                  leading: const Icon(Symbols.front_hand_rounded),
                  title: l10n.swapAskAnyone,
                  subtitle: l10n.swapAskCoverSub,
                  onTap: () => Navigator.pop(context, 'cover'),
                ),
                ListRow(
                  leading: const Icon(Symbols.person_rounded),
                  title: l10n.swapAskOne,
                  subtitle: l10n.swapAskOneSub,
                  onTap: () => Navigator.pop(context, 'one'),
                ),
                ListRow(
                  leading: const Icon(Symbols.swap_vert_rounded),
                  title: l10n.swapAskSwap,
                  subtitle: l10n.swapAskSwapSub,
                  onTap: () => Navigator.pop(context, 'swap'),
                ),
              ],
      ),
    ),
  );
  if (!context.mounted) return;
  switch (choice) {
    case 'withdraw':
      await withdrawAsk(context, ref, open!);
    case 'cover':
      await askForCover(context, ref, roster, duty);
    case 'one':
      await _askOne(context, ref, roster, duty);
    case 'swap':
      await _askSwap(context, ref, roster, duty);
  }
}

/// 找一位同工代: whom, among those [askCover] would ask (only the backend
/// knows them: the list and who is away), in the order 選人 lists them
/// ([StandIns.suggest]), then asked alone.
Future<void> _askOne(BuildContext context, WidgetRef ref, Roster roster, String duty) async {
  final l10n = L10n.of(context);
  CoverCandidates? people;
  await _asking(context, ref, _askKey(roster, duty), () async {
    final found = await ref.churchData.coverCandidates(roster, duty);
    // Its 同工排序, read once unless already on hand; without it, by name.
    final order =
        ref.read(staffOrderProvider(roster.type)).value ??
        await ref.churchData.staffOrder(roster.type).first.catchError((_) => StaffOrder());
    final standIns = StandIns(roster: roster, duty: duty, order: order);
    people = (people: standIns.suggest(found.people), others: standIns.listOrder(found.others, (p) => p.name));
  });
  final found = people;
  if (found == null || !context.mounted) return;
  final picked = await showAppSheet<CoverCandidate>(
    context,
    expand: found.people.length + found.others.length > 6,
    builder: (context) => SafeArea(
      child: found.people.isEmpty && found.others.isEmpty
          ? SizedBox(height: 200, child: EmptyState(message: l10n.swapNoOne))
          : ListView(
              shrinkWrap: true,
              children: [
                if (found.people.isNotEmpty)
                  ListSection(
                    header: l10n.swapPickCoverListed(duty),
                    children: [
                      for (final p in found.people) ListRow(title: p.name, onTap: () => Navigator.pop(context, p)),
                    ],
                  ),
                if (found.others.isNotEmpty)
                  ListSection(
                    header: l10n.pickerOthers,
                    children: [
                      for (final p in found.others) ListRow(title: p.name, onTap: () => Navigator.pop(context, p)),
                    ],
                  ),
              ],
            ),
    ),
  );
  if (picked == null || !context.mounted) return;
  await _asking(context, ref, _askKey(roster, duty), () async {
    await ref.churchData.askCover(roster, duty, to: picked.uid);
    ref.read(telemetryProvider).logEvent('swap_ask', {'kind': 'one'});
    if (context.mounted) showToast(context, l10n.swapAskedOne(picked.name));
  });
}

/// 和別週交換: whom, among those on [duty] on the service's later days
/// (only the backend knows who of them, or I, is away: [swapPartners]),
/// then asked.
Future<void> _askSwap(BuildContext context, WidgetRef ref, Roster roster, String duty) async {
  final l10n = L10n.of(context);
  final today = ref.read(todayProvider);
  List<SwapCandidate>? found;
  await _asking(context, ref, _askKey(roster, duty), () async {
    found = await ref.churchData.swapCandidates(roster, duty);
  });
  final people = found;
  if (people == null || !context.mounted) return;
  final picked = await showAppSheet<SwapCandidate>(
    context,
    expand: people.length > 6,
    builder: (context) => SafeArea(
      child: people.isEmpty
          ? SizedBox(height: 200, child: EmptyState(message: l10n.swapNoDays))
          : ListView(
              shrinkWrap: true,
              children: [
                ListSection(
                  header: l10n.swapPickTitle(duty),
                  children: [
                    for (final p in people)
                      ListRow(
                        title: p.name,
                        value: dayLabel(l10n, p.day, today),
                        onTap: () => Navigator.pop(context, p),
                      ),
                  ],
                ),
              ],
            ),
    ),
  );
  if (picked == null || !context.mounted) return;
  await _asking(context, ref, _askKey(roster, duty), () async {
    await ref.churchData.askSwap(roster, duty, Roster(type: roster.type, day: picked.day), picked.uid);
    ref.read(telemetryProvider).logEvent('swap_ask', {'kind': 'swap'});
    if (context.mounted) showToast(context, l10n.swapAskedSwap(picked.name));
  });
}

/// 我來／接受 ([yes]) or 不方便 for [r], asked of me. Taken, it goes to the
/// day I now serve on, with 復原.
Future<void> answerAsk(BuildContext context, WidgetRef ref, SwapRequest r, {required bool yes}) async {
  final l10n = L10n.of(context);
  final data = ref.churchData;
  final telemetry = ref.read(telemetryProvider);
  final router = GoRouter.of(context);
  final toasts = Navigator.of(context, rootNavigator: true).context;
  try {
    await data.answerSwap(r.id, yes: yes);
    telemetry.logEvent('swap_answer', {'kind': r.kind.name, 'result': yes ? 'yes' : 'no'});
    if (!yes) {
      if (context.mounted) showToast(context, l10n.swapDeclined);
      return;
    }
    // To the day I now serve on: theirs, either way.
    router.go('/rosters/${r.serviceId}/${r.day.key}');
    if (toasts.mounted) {
      showToast(
        toasts,
        r.kind == SwapKind.cover ? l10n.swapTook : l10n.swapTraded,
        onUndo: () => data.undoSwap(r.id),
      );
    }
  } catch (e) {
    if (context.mounted) showToast(context, errorText(l10n, e));
  }
}

/// What still waits on me of [asks] (swapRequestsToMeProvider): not over,
/// and not one I said 不方便 to.
List<SwapRequest> waitingOnMe(List<SwapRequest> asks, String? me, Day today) => [
  for (final r in asks)
    if (me != null && !r.passed.contains(me) && !r.day.isBefore(today)) r,
];

/// A request I was asked (or asked myself), from its push or the 通知列表:
/// what it asks, and 我來／接受 or 不方便 while it is open.
class SwapRequestScreen extends ConsumerStatefulWidget {
  const SwapRequestScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<SwapRequestScreen> createState() => _SwapRequestScreenState();
}

class _SwapRequestScreenState extends ConsumerState<SwapRequestScreen> {
  bool _busy = false;

  Future<void> _answer(SwapRequest r, {required bool yes}) async {
    setState(() => _busy = true);
    try {
      await answerAsk(context, ref, r, yes: yes);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final today = ref.watch(todayProvider);
    final me = ref.watch(uidProvider);
    final request = ref.watch(swapRequestProvider(widget.id));
    final r = request.value;
    final service = r == null ? '' : ref.watch(servicesProvider).value?.byId(r.serviceId)?.name ?? '';
    Widget body;
    if (request.hasError && r == null) {
      body = ErrorRetry(
        message: errorText(l10n, request.error!),
        onRetry: () => ref.invalidate(swapRequestProvider(widget.id)),
      );
    } else if (r == null) {
      body = request.isLoading ? const SizedBox.shrink() : EmptyState(message: l10n.errSwapClosed);
    } else {
      final cover = r.kind == SwapKind.cover;
      final answering = r.isOpen && me != null && r.canAnswer(me) && !r.passed.contains(me);
      final status = switch (r.status) {
        SwapStatus.open when me != null && r.passed.contains(me) => l10n.swapStatusDeclined,
        SwapStatus.open => null,
        SwapStatus.taken => r.taker == me ? l10n.swapStatusMine : l10n.swapStatusTaken(r.takerName ?? ''),
        SwapStatus.declined => l10n.swapStatusDeclined,
        SwapStatus.withdrawn => l10n.swapStatusWithdrawn(r.fromName),
        SwapStatus.voided => l10n.swapStatusVoided,
      };
      body = ListView(
        padding: const EdgeInsets.only(bottom: Space.xl),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.m, Space.m, Space.m, 0),
            child: Text(
              cover ? l10n.swapCoverAsks(r.fromName) : l10n.swapSwapAsks(r.fromName),
              style: AppText.title2,
            ),
          ),
          ListSection(
            header: '$service ${r.duty}',
            children: cover
                ? [ListRow(title: dayLabel(l10n, r.day, today), chevron: false)]
                : [
                    ListRow(title: l10n.swapYouGet, value: dayLabel(l10n, r.day, today), chevron: false),
                    ListRow(
                      title: l10n.swapTheyGet(r.fromName),
                      value: dayLabel(l10n, r.toDay!, today),
                      chevron: false,
                    ),
                  ],
          ),
          if (status != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.m),
              child: Text(status, style: AppText.body.copyWith(color: c.secondaryLabel)),
            ),
          if (answering)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.m),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PrimaryButton(
                    label: cover ? l10n.swapTake : l10n.swapAccept,
                    busy: _busy,
                    onPressed: _busy ? null : () => _answer(r, yes: true),
                  ),
                  const SizedBox(height: Space.s),
                  SecondaryButton(
                    label: l10n.swapDecline,
                    expand: true,
                    onPressed: _busy ? null : () => _answer(r, yes: false),
                  ),
                ],
              ),
            ),
        ],
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(l10n.swapRequestTitle)),
      body: body,
    );
  }
}

/// On a day's page, first: my duties there, each with 我不行, or how my
/// request stands with 收回; then what others ask me for that day, a cover
/// with 我來 (#92). Nothing on an event's roster, or a day gone.
class DayAsks extends ConsumerStatefulWidget {
  const DayAsks({super.key, required this.roster});

  final Roster roster;

  @override
  ConsumerState<DayAsks> createState() => _DayAsksState();
}

class _DayAsksState extends ConsumerState<DayAsks> {
  /// Requests to me with an answer on its way: one tap does it once. My
  /// own duties' asks are in [askingProvider].
  final _busy = <String>{};
  final _warm = <WarmUp>{};

  Future<void> _run(String key, Future<void> Function() call) async {
    setState(() => _busy.add(key));
    try {
      await call();
    } finally {
      if (mounted) setState(() => _busy.remove(key));
    }
  }

  void _warmUp(WarmUp what) {
    if (_warm.add(what)) ref.read(backendProvider).warmUp(what);
  }

  /// The row's action, said at its end; grey while it runs.
  Widget _action(String label, {required bool busy}) {
    final c = AppColors.of(context);
    return Text(label, style: AppText.body.copyWith(color: busy ? c.tertiaryLabel : c.accent));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final roster = widget.roster;
    final me = ref.watch(uidProvider);
    final today = ref.watch(todayProvider);
    // Given to a 小組 I am in (服事交給小組): mine too, its name under it,
    // and not mine alone to find a cover for.
    final byGroup = me == null || roster.isEvent || roster.day.isBefore(today)
        ? const <String, String>{}
        : roster.groupDutiesOf(uid: me, smallGroups: ref.watch(mySmallGroupsProvider));
    final mine = [
      for (final d in roster.duties)
        if (asksForMyDuty(roster, d.role, me, today) || byGroup.containsKey(d.role)) d.role,
    ];
    final open = {
      for (final r in ref.watch(myOpenSwapRequestsProvider).value ?? const <SwapRequest>[])
        if (r.rosterId == roster.id) r.duty: r,
    };
    final asked = roster.isEvent
        ? const <SwapRequest>[]
        : [
            for (final r in waitingOnMe(ref.watch(swapRequestsToMeProvider).value ?? const [], me, today))
              if (r.rosterId == roster.id) r,
          ];
    // Asking and answering wait on the backend; they start while I look.
    if (mine.any((d) => !open.containsKey(d) && !byGroup.containsKey(d))) _warmUp(WarmUp.swapAsk);
    if (asked.isNotEmpty) _warmUp(WarmUp.swapAnswer);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (mine.isNotEmpty)
          ListSection(
            header: l10n.myDutyHere,
            children: [
              for (final duty in mine)
                if (byGroup[duty] case final group?)
                  ListRow(title: duty, subtitle: group, chevron: false)
                else if (open[duty] case final r?)
                  ListRow(
                    title: duty,
                    subtitle: myOpenAskLabel(l10n, r),
                    chevron: false,
                    trailing: _action(l10n.swapWithdraw, busy: askingFor(ref, roster, duty)),
                    onTap: askingFor(ref, roster, duty) ? null : () => withdrawAsk(context, ref, r),
                  )
                else
                  ListRow(
                    title: duty,
                    chevron: false,
                    trailing: _action(l10n.swapAskCover, busy: askingFor(ref, roster, duty)),
                    onTap: askingFor(ref, roster, duty) ? null : () => showMyDutyMenu(context, ref, roster, duty),
                  ),
            ],
          ),
        if (asked.isNotEmpty)
          ListSection(
            header: l10n.swapWaitingForYou,
            children: [
              for (final r in asked)
                if (r.kind == SwapKind.cover)
                  ListRow(
                    title: r.duty,
                    subtitle: l10n.swapCoverAsks(r.fromName),
                    chevron: false,
                    trailing: _action(l10n.swapTake, busy: _busy.contains(r.id)),
                    onTap: _busy.contains(r.id) ? null : () => _run(r.id, () => answerAsk(context, ref, r, yes: true)),
                  )
                else
                  ListRow(
                    title: r.duty,
                    subtitle: l10n.swapSwapAsks(r.fromName),
                    onTap: () => context.push('/rosters/request/${r.id}'),
                  ),
            ],
          ),
      ],
    );
  }
}
