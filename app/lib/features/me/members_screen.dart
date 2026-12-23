import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../domain/models.dart';
import '../../domain/name_order.dart';
import '../../domain/text.dart';
import '../../l10n/app_localizations.dart';
import '../../state/church_writes.dart';
import '../../state/providers.dart';
import '../common/errors.dart';
import '../common/saving_indicator.dart';
import '../common/time_zones.dart';
import '../common/labels.dart';
import 'member_editor_screen.dart';
import 'no_account_picker.dart';
import '../../state/session.dart';
import '../common/church_toast.dart';

/// Members, and requests to join turned down, hidden while it can still be
/// undone.
class PendingRemovals extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  void add(String uid) => state = {...state, uid};
  void remove(String uid) => state = {...state}..remove(uid);
}

final pendingRemovalsProvider = NotifierProvider<PendingRemovals, Set<String>>(
  PendingRemovals.new,
);

/// The church's members, searchable. Admins tap one to edit; roster
/// editors can look.
class MembersScreen extends ConsumerStatefulWidget {
  const MembersScreen({super.key});

  @override
  ConsumerState<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends ConsumerState<MembersScreen> {
  String _query = '';

  /// Requests to join being answered, by uid.
  final _answering = <String>{};

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final members = ref.watch(membersProvider);
    final services = ref.watch(servicesProvider).value;
    final ministries = ref.watch(ministriesProvider).value;
    final loadedGroups = ref.watch(smallGroupsProvider).value;
    final smallGroups = loadedGroups ?? const <SmallGroupDetails>[];
    final serviceList = services?.services ?? const <Service>[];
    // A member's 小組 (#85).
    String? memberSmallGroups(Member m) => [
      for (final g in smallGroups)
        if (m.smallGroups.contains(g.id)) g.name,
    ].join(l10n.listSeparator).ifEmpty(null);
    // One without an account's: the names their move kept
    // (zones[].smallGroups), and those they were put in here.
    List<String> smallGroupLabels(PendingMember p) => [
      for (final zone in p.zones)
        if ({
              ...zone.smallGroups,
              for (final g in smallGroups)
                if (g.service == zone.serviceType && p.smallGroups.contains(g.id)) g.name,
            }
            case final names when names.isNotEmpty)
          l10n.labelValue(
            services?.byId(zone.serviceType)?.name ?? zone.serviceType,
            names.join(l10n.listSeparator),
          ),
    ];
    final hidden = ref.watch(pendingRemovalsProvider);
    final uid = ref.watch(uidProvider);
    final (:isAdmin, :opensAdmin, :opensOthers) = ref.watch(
      meProvider.select(
        (m) => (
          isAdmin: m.value?.isAdmin ?? false,
          opensAdmin: m.value?.editsMember(Role.admin) ?? false,
          opensOthers: m.value?.editsMember(Role.member) ?? false,
        ),
      ),
    );
    // Whose page opens, to change their name and services.
    bool opens(Role role) => role == Role.admin ? opensAdmin : opensOthers;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.members), actions: const [SavingIndicator()]),
      body: members.when(
        skipLoadingOnReload: true,
        loading: () => const SizedBox.shrink(),
        error: (_, _) => ErrorRetry(
          message: l10n.loadFailed,
          onRetry: () => ref.invalidate(membersProvider),
        ),
        data: (all) {
          final pending = [
            for (final p in ref.watch(pendingMembersProvider).value ?? const <PendingMember>[])
              if (matchesSearch(p.name, _query) || matchesSearch(p.email, _query)) p,
          ]..sort((a, b) => compareNames(a.name, b.name));
          final list =
              [
                for (final m in all)
                  if (!hidden.contains(m.uid) && matchesSearch(m.name, _query)) m,
              ]..sort((a, b) {
                // Who is in no 聚會 yet first (just joined, mostly: the
                // admins' push opens here), then admins, whoever holds a
                // 身分, everyone else.
                int rank(Member m) => switch (m) {
                  _ when !m.isAdmin && m.identities.isEmpty && m.waitsForZone(serviceList) => 0,
                  _ when m.isAdmin => 1,
                  _ when m.identities.isNotEmpty => 2,
                  _ => 3,
                };
                final ra = rank(a).compareTo(rank(b));
                return ra != 0 ? ra : compareNames(a.name, b.name);
              });
          // Someone who joined under a name still on the pending list (no
          // email to claim it with, say): offered to the admin to merge.
          final staff = isAdmin ? ref.watch(staffProvider).value : null;
          PendingMember? sameNamePending(Member m) => staff?.waitingToMerge(m);
          // 申請加入 (#88), on top: someone is waiting. Not anyone in already.
          final joined = {for (final m in all) m.uid};
          final requests = [
            for (final r in ref.watch(joinRequestsProvider).value ?? const <JoinRequest>[])
              if (!joined.contains(r.uid) &&
                  !hidden.contains(r.uid) &&
                  (matchesSearch(r.name, _query) || matchesSearch(r.email, _query)))
                r,
          ];
          final head = requests.isEmpty ? 0 : requests.length + 1;
          // 認領申請, under them: someone in says they are one without an
          // account. Only while both still are.
          final pendingNow = {
            for (final p in ref.watch(pendingMembersProvider).value ?? const <PendingMember>[]) p.id: p,
          };
          final asks = [
            for (final a in ref.watch(claimAsksProvider).value ?? const <ClaimAsk>[])
              if (joined.contains(a.uid) &&
                  !hidden.contains(a.uid) &&
                  pendingNow.containsKey(a.pendingId) &&
                  (matchesSearch(a.name, _query) || matchesSearch(a.pendingName, _query)))
                a,
          ];
          final askHead = asks.isEmpty ? 0 : asks.length + 1;
          final clock = ChurchClock.of(context, ref);
          final takesRequests = ref.watch(churchProvider.select((c) => c.value?.takesJoinRequests ?? true));
          // Nobody else has joined: the next step is inviting them.
          final alone = isAdmin && _query.isEmpty && list.length <= 1 && pending.isEmpty && requests.isEmpty;
          final extra = alone ? 1 : (pending.isEmpty ? 0 : pending.length + 1);
          final count = _query.isEmpty ? 1 : 0;
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.m,
                  0,
                  Space.m,
                  Space.s,
                ),
                child: SearchField(
                  hint: l10n.searchMembers,
                  onChanged: (q) => setState(() => _query = q),
                ),
              ),
              Expanded(
                child: list.isEmpty && pending.isEmpty && requests.isEmpty && asks.isEmpty
                    ? EmptyState(message: l10n.noMembersFound)
                    : ListView.builder(
                        itemCount: head + askHead + count + list.length + extra,
                        itemExtent: null,
                        itemBuilder: (context, i) {
                          if (i < head) return _request(c, clock, requests, i, takesRequests: takesRequests);
                          i -= head;
                          if (i < askHead) {
                            return _ask(c, asks, i, pending: pendingNow, members: {for (final m in all) m.uid: m});
                          }
                          i -= askHead;
                          // Under the requests, so it heads the members it counts.
                          if (count == 1 && i == 0) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: Space.l, vertical: Space.xs),
                              child: Text(
                                l10n.memberCount(all.length - hidden.where(joined.contains).length),
                                style: AppText.footnote.copyWith(color: c.secondaryLabel),
                              ),
                            );
                          }
                          i -= count;
                          if (alone && i == list.length) {
                            return Padding(
                              padding: const EdgeInsets.fromLTRB(Space.l, Space.l, Space.l, Space.s),
                              child: Column(
                                children: [
                                  BalancedText(
                                    l10n.membersOnlyYou,
                                    style: AppText.body.copyWith(color: c.secondaryLabel),
                                  ),
                                  SecondaryButton(
                                    label: l10n.inviteMembers,
                                    onPressed: () => context.push('/me/invites'),
                                  ),
                                ],
                              ),
                            );
                          }
                          if (i < list.length) {
                            final m = list[i];
                            final samePending = m.uid == uid ? null : sameNamePending(m);
                            final details = [
                              identitiesLine(
                                l10n,
                                m,
                                services: services,
                                ministries: ministries,
                                smallGroups: loadedGroups,
                              ).ifEmpty(null),
                              if (m.waitsForZone(serviceList)) l10n.waitsForZone,
                              memberSmallGroups(m),
                            ].nonNulls.join(l10n.dotSeparator).ifEmpty(null);
                            return _grouped(
                              c,
                              first: i == 0,
                              last: i == list.length - 1,
                              child: ListRow(
                                title: m.uid == uid ? l10n.nameIsYou(m.name) : m.name,
                                subtitle: [
                                  details,
                                  if (samePending != null) l10n.mergeSuggestion,
                                ].nonNulls.join('\n').ifEmpty(null),
                                trailing: samePending == null
                                    ? null
                                    : RowButton(
                                        label: l10n.mergePendingAction,
                                        semanticsLabel: l10n.mergeSuggestionLabel(m.name),
                                        onPressed: () => mergePendingInto(context, ref, samePending, m),
                                      ),
                                onTap: opens(m.role) ? () => _open(m) : null,
                              ),
                            );
                          }
                          if (i == list.length) {
                            return Padding(
                              padding: const EdgeInsets.fromLTRB(Space.l, Space.l, Space.l, Space.s),
                              child: Text(
                                l10n.noAccountCount(pending.length),
                                style: AppText.footnote.copyWith(color: c.secondaryLabel),
                              ),
                            );
                          }
                          final j = i - list.length - 1;
                          final p = pending[j];
                          return _grouped(
                            c,
                            first: j == 0,
                            last: j == pending.length - 1,
                            child: ListRow(
                              title: p.name.isEmpty ? p.email : p.name,
                              // Under 「N 位沒有帳號」, which says it for them all.
                              subtitle: [
                                if (p.email.isNotEmpty && p.name.isNotEmpty) p.email,
                                ...smallGroupLabels(p),
                              ].join(l10n.dotSeparator).ifEmpty(null),
                              value: p.role == Role.admin ? l10n.roleAdmin : null,
                              onTap: opens(p.role) ? () => context.push('/me/members/${p.id}') : null,
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Row [i] of the requests to join: their count, then each with 允許
  /// and 拒絕.
  Widget _request(AppColors c, ChurchClock clock, List<JoinRequest> requests, int i, {required bool takesRequests}) {
    final l10n = L10n.of(context);
    if (i == 0) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.l, Space.s),
        child: Text(
          l10n.joinRequestsCount(requests.length),
          style: AppText.footnote.copyWith(color: c.secondaryLabel),
        ),
      );
    }
    final r = requests[i - 1];
    final name = r.name.isEmpty ? r.email : r.name;
    final busy = _answering.contains(r.uid);
    return Padding(
      padding: EdgeInsets.only(bottom: i == requests.length ? Space.l : 0),
      child: _grouped(
        c,
        first: i == 1,
        last: i == requests.length,
        child: ListRow(
          title: name,
          // A line each, so the date is not broken beside the buttons.
          subtitle: [
            if (r.note.isNotEmpty) r.note,
            if (r.name.isNotEmpty) r.email,
            l10n.joinRequestAskedOn(clock.day(r.createdAt)),
          ].join('\n'),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              RowButton(
                label: l10n.declineJoin,
                semanticsLabel: l10n.declineJoinLabel(name),
                onPressed: busy ? null : () => _decline(r, name),
              ),
              // While the church takes none, only turning down (#88).
              if (takesRequests) ...[
                const SizedBox(width: Space.xs),
                RowButton(
                  label: l10n.allowJoin,
                  semanticsLabel: l10n.allowJoinLabel(name),
                  onPressed: busy ? null : () => _allow(r, name),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Row [i] of the 認領申請: their count, then each with 不是 and 確認.
  Widget _ask(
    AppColors c,
    List<ClaimAsk> asks,
    int i, {
    required Map<String, PendingMember> pending,
    required Map<String, Member> members,
  }) {
    final l10n = L10n.of(context);
    if (i == 0) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.l, Space.s),
        child: Text(l10n.claimAsksCount(asks.length), style: AppText.footnote.copyWith(color: c.secondaryLabel)),
      );
    }
    final a = asks[i - 1];
    final p = pending[a.pendingId]!;
    final details = noAccountDetails(
      l10n,
      p,
      ref.watch(servicesProvider).value,
      ref.watch(smallGroupsProvider).value ?? const [],
    );
    final busy = _answering.contains(a.uid);
    return Padding(
      padding: EdgeInsets.only(bottom: i == asks.length ? Space.l : 0),
      child: _grouped(
        c,
        first: i == 1,
        last: i == asks.length,
        child: ListRow(
          title: a.name,
          subtitle: [l10n.claimAskSays(p.name), if (details.isNotEmpty) details].join('\n'),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              RowButton(
                label: l10n.claimByNameNo,
                semanticsLabel: l10n.claimAskDenyLabel(a.name),
                onPressed: busy ? null : () => _answerAsk(a, allow: false),
              ),
              const SizedBox(width: Space.xs),
              RowButton(
                label: l10n.claimAskConfirm,
                semanticsLabel: l10n.claimAskConfirmLabel(a.name),
                onPressed: busy ? null : () => _confirmAsk(a, p, members[a.uid]!),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmAsk(ClaimAsk a, PendingMember p, Member m) async {
    if (!await confirmMerge(context, ref, p, m.name) || !mounted) return;
    await _answerAsk(a, allow: true);
  }

  Future<void> _answerAsk(ClaimAsk a, {required bool allow}) async {
    final l10n = L10n.of(context);
    setState(() => _answering.add(a.uid));
    try {
      await ref.churchData.answerClaim(a.uid, allow: allow);
      if (mounted) showToast(context, allow ? l10n.merged : l10n.claimAskDenied);
    } catch (e) {
      if (mounted) showToast(context, errorText(l10n, e));
    } finally {
      if (mounted) setState(() => _answering.remove(a.uid));
    }
  }

  Future<void> _allow(JoinRequest r, String name) async {
    final l10n = L10n.of(context);
    setState(() => _answering.add(r.uid));
    try {
      await ref.churchData.answerJoinRequest(r.uid, allow: true);
      ref.read(telemetryProvider).logEvent('join_request_answer', {'result': 'allow'});
      if (mounted) showToast(context, l10n.joinAllowedToast(name));
    } catch (e) {
      if (mounted) showToast(context, errorText(l10n, e));
    } finally {
      if (mounted) setState(() => _answering.remove(r.uid));
    }
  }

  /// Turning down cannot be taken back once written, so it waits out 復原
  /// as removing a member does.
  void _decline(JoinRequest r, String name) {
    final l10n = L10n.of(context);
    final hidden = ref.read(pendingRemovalsProvider.notifier);
    final scope = ref.read(churchWritesProvider).scope();
    final data = scope.data;
    final telemetry = ref.read(telemetryProvider);
    hidden.add(r.uid);
    showChurchDeferredUndo(
      scope,
      context,
      l10n.joinDeclinedToast(name),
      commit: () async {
        await data.answerJoinRequest(r.uid, allow: false);
        telemetry.logEvent('join_request_answer', {'result': 'decline'});
        hidden.remove(r.uid);
      },
      onUndo: () => hidden.remove(r.uid),
      onError: (e) {
        if (mounted) showToast(context, errorText(l10n, e));
      },
    );
  }

  /// One row of a rounded group.
  Widget _grouped(AppColors c, {required bool first, required bool last, required Widget child}) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: Space.m),
    child: Material(
      color: c.surface,
      borderRadius: BorderRadius.vertical(
        top: first ? const Radius.circular(Radii.m) : Radius.zero,
        bottom: last ? const Radius.circular(Radii.m) : Radius.zero,
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    ),
  );

  void _open(Member m) => unawaited(context.push<void>('/me/members/${m.uid}'));
}

/// Takes [m] out of the church once the 復原 said over [feedback]'s page was
/// let go by; off the list at once.
void removeWithUndo(WidgetRef ref, BuildContext feedback, Member m) {
  final l10n = L10n.of(feedback);
  final pending = ref.read(pendingRemovalsProvider.notifier);
  final scope = ref.read(churchWritesProvider).scope();
  final data = scope.data;
  pending.add(m.uid);
  showChurchDeferredUndo(
    scope,
    feedback,
    l10n.memberRemoved(m.name),
    commit: () async {
      await data.removeMember(m.uid);
      pending.remove(m.uid);
    },
    onUndo: () => pending.remove(m.uid),
    onError: (e) {
      if (feedback.mounted) showToast(feedback, errorText(l10n, e));
    },
  );
}

extension on String {
  String? ifEmpty(String? fallback) => isEmpty ? fallback : this;
}
