import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../deep_link.dart';
import '../../domain/models.dart';
import '../../l10n/app_localizations.dart';
import '../../state/church_writes.dart';
import '../../state/notifications.dart';
import '../../state/providers.dart';
import '../../state/session.dart';
import '../../state/whats_new.dart';
import '../common/church_toast.dart';
import '../common/errors.dart';
import '../common/time_zones.dart';
import '../me/turn_on_notifications.dart';
import 'whats_new_list_view.dart';

/// The bell on 首頁: opens the 通知列表, with a dot while this church's has
/// something unread.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    // Worked out here, not in a provider of its own: one that is paused on
    // a tab out of sight and resumes as the tab comes back, mid-build,
    // cannot rebuild the providers watching it then.
    final cid = ref.watch(currentChurchIdProvider);
    final seen = ref.watch(profileProvider.select((p) => p.value?.notificationsSeen[cid]));
    final unread =
        cid != null &&
        ref.watch(
          myNotificationsProvider.select((list) => NotificationList(cid, list.value ?? const [], seen).unread > 0),
        );
    return IconButton(
      tooltip: unread ? l10n.notifUnreadLabel : l10n.notifications,
      onPressed: () => context.push('/home/notifications'),
      icon: Badge(
        isLabelVisible: unread,
        smallSize: 9,
        backgroundColor: AppColors.of(context).destructive,
        child: const Icon(Symbols.notifications_rounded),
      ),
    );
  }
}

/// 通知列表 (#89): what was sent to me in this church over the last 30 days,
/// newest first, the kinds I muted too. Opening it reads them all, here and
/// on the app icon; those unread when it opened keep a dot while it is open,
/// until opened themselves. Each opens the page its push opens. Swiped
/// left it is deleted, with 復原; swiped right it is read (its dot goes).
///
/// Its second tab is 新功能 (#317); it always opens on the first, and only
/// there is anything read.
class NotificationListScreen extends ConsumerStatefulWidget {
  const NotificationListScreen({super.key});

  @override
  ConsumerState<NotificationListScreen> createState() => _NotificationListScreenState();
}

class _NotificationListScreenState extends ConsumerState<NotificationListScreen> {
  /// How far this church's list was seen before it opened.
  DateTime? _seenBefore;

  /// Opened from here: no dot when back.
  final _opened = <String>{};

  var _whatsNew = false;

  /// The 新功能 that were new as the tab showed: their dots stay while the
  /// page is open.
  final _fresh = <String>{};

  /// 新功能 is showing [unseen]: seen from now on.
  void _seeWhatsNew(Set<String> unseen) {
    if (unseen.isEmpty) return;
    _fresh.addAll(unseen);
    // Not during the build this is called from.
    scheduleMicrotask(() {
      if (!mounted) return;
      ref.read(whatsNewViewedProvider.notifier).add([for (final i in ref.read(listedWhatsNewProvider)) i.id]);
    });
  }

  @override
  void initState() {
    super.initState();
    final cid = ref.read(currentChurchIdProvider);
    _seenBefore = ref.read(profileProvider).value?.notificationsSeen[cid];
    // Seen as they show, the ones arriving while it is open too.
    ref.listenManual(churchNotificationListProvider, (_, next) {
      if (!_whatsNew) _markSeen(next?.value);
    }, fireImmediately: true);
  }

  void _markSeen(NotificationList? list) {
    final uid = ref.read(uidProvider);
    final newest = list?.seenOnOpening;
    if (list == null || newest == null || uid == null) return;
    // Queued offline like any write; a refusal leaves them unread, no more.
    ref.read(backendProvider).profiles.markNotificationsSeen(uid, list.churchId, newest).catchError((Object _) {});
  }

  /// [n] read: its dot goes. Opening the list has read them all already.
  void _markRead(Iterable<NotificationItem> items) => setState(() => _opened.addAll([for (final n in items) n.id]));

  /// [items] deleted: out of the list at once, written once 復原 is gone.
  void _delete(List<NotificationItem> items) {
    final uid = ref.read(uidProvider);
    if (items.isEmpty || uid == null) return;
    final ids = [for (final n in items) n.id];
    final l10n = L10n.of(context);
    final profiles = ref.read(backendProvider).profiles;
    final hidden = ref.read(hiddenNotificationsProvider.notifier);
    final scope = ref.read(churchWritesProvider).scope();
    hidden.hide(ids);
    showChurchDeferredUndo(
      scope,
      context,
      l10n.deleted,
      commit: () async {
        await profiles.deleteNotifications(uid, ids);
        hidden.show(ids);
      },
      onUndo: () => hidden.show(ids),
      onError: (e) {
        if (mounted) showToast(context, errorText(l10n, e));
      },
    );
  }

  void _open(NotificationItem n) {
    setState(() => _opened.add(n.id));
    countNotificationTap(ref.read(telemetryProvider), n.kind, from: 'list');
    final location = appLocation(n.link);
    if (location == null || location == '/home') {
      context.pop();
    } else {
      context.push(location);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final clock = ChurchClock.of(context, ref);
    final now = ref.watch(clockProvider)();
    final churchName = ref.watch(churchProvider).value?.name;
    final turnOn = TurnOnNotificationsCard.shown(ref);
    final all = ref.watch(churchNotificationListProvider)?.value;
    final seen = all?.seenAt(_seenBefore);
    final hasUnread = seen != null && all!.items.any((n) => seen.isUnread(n) && !_opened.contains(n.id));
    final unseen = watchUnseenWhatsNew(ref);
    if (_whatsNew) _seeWhatsNew(unseen);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.notifications),
        // 通知's own buttons.
        actions: [
          if (!_whatsNew && all != null && all.items.isNotEmpty)
            PopupMenuButton<String>(
              tooltip: MaterialLocalizations.of(context).moreButtonTooltip,
              icon: const Icon(Symbols.more_horiz_rounded),
              onSelected: (v) => switch (v) {
                'read' => _markRead(all.items),
                'delete' => _delete(all.items),
                _ => null,
              },
              itemBuilder: (_) => [
                // Greyed with nothing unread, not gone: it is there each time.
                PopupMenuItem(value: 'read', enabled: hasUnread, child: Text(l10n.notifMarkAllRead)),
                PopupMenuItem(value: 'delete', child: Text(l10n.notifDeleteAll)),
              ],
            ),
          if (!_whatsNew)
            IconButton(
              tooltip: l10n.notifSettings,
              icon: const Icon(Symbols.tune_rounded),
              onPressed: () => context.push('/me/notifications'),
            ),
        ],
      ),
      body: Column(
        children: [
          _tabs(l10n, c, dot: !_whatsNew && unseen.isNotEmpty),
          Expanded(
            child: _whatsNew
                ? WhatsNewListView(fresh: _fresh)
                : _notifications(l10n, c, clock, now, turnOn, churchName),
          ),
        ],
      ),
    );
  }

  Widget _tabs(L10n l10n, AppColors c, {required bool dot}) {
    // Scaled down, never cut or broken mid-word: a long language or large text.
    Widget label(String text, {Key? key, bool dot = false}) => FittedBox(
      key: key,
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: Space.xs,
        children: [
          Text(text, maxLines: 1),
          if (dot) UnreadDot(key: const ValueKey('whats-new-tab-dot'), label: l10n.notifUnread),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.s),
      child: SizedBox(
        width: double.infinity,
        child: SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: false, label: label(l10n.notifications)),
            ButtonSegment(
              value: true,
              label: label(l10n.whatsNewTab, key: const ValueKey('whats-new-tab'), dot: dot),
            ),
          ],
          selected: {_whatsNew},
          onSelectionChanged: (v) {
            setState(() => _whatsNew = v.first);
            // Those that arrived while 新功能 showed.
            if (!_whatsNew) _markSeen(ref.read(churchNotificationListProvider)?.value);
          },
        ),
      ),
    );
  }

  Widget _notifications(L10n l10n, AppColors c, ChurchClock clock, DateTime now, bool turnOn, String? churchName) =>
      (ref.watch(churchNotificationListProvider) ?? const AsyncLoading<NotificationList>()).when(
        skipLoadingOnReload: true,
        loading: () => const SizedBox.shrink(),
        error: (_, _) => ErrorRetry(
          message: l10n.loadFailed,
          onRetry: () => ref.invalidate(storedNotificationsProvider),
        ),
        data: (list) {
          // Those unread when it opened keep their dot while it is open.
          final opened = list.seenAt(_seenBefore);
          return ListView(
            children: [
              if (turnOn) const TurnOnNotificationsCard(),
              if (list.items.isEmpty)
                EmptyState(icon: Symbols.notifications_rounded, message: l10n.notifListEmpty)
              else
                ListSection(
                  children: [
                    for (final n in list.items)
                      _swipeable(
                        l10n,
                        n,
                        unread: opened.isUnread(n) && !_opened.contains(n.id),
                        child: _row(
                          l10n,
                          c,
                          n,
                          // Most pushes are headed with the church's name,
                          // which this list is already about.
                          headline: n.title.isEmpty || n.title == churchName ? n.body : n.title,
                          when: clock.ago(n.at, now),
                          unread: opened.isUnread(n) && !_opened.contains(n.id),
                        ),
                      ),
                  ],
                ),
            ],
          );
        },
      );

  /// [child] swiped left to delete, right to read when [unread].
  Widget _swipeable(L10n l10n, NotificationItem n, {required bool unread, required Widget child}) => SwipeAction(
    key: ValueKey(n.id),
    onAction: () => _delete([n]),
    onStartAction: unread ? () => _markRead([n]) : null,
    startLabel: l10n.notifRead,
    child: child,
  );

  ListRow _row(
    L10n l10n,
    AppColors c,
    NotificationItem n, {
    required String headline,
    required String when,
    required bool unread,
  }) => ListRow(
    leading: Icon(notificationIcon(n)),
    title: headline,
    subtitle: [if (headline != n.body) n.body, when].join('\n'),
    trailing: unread ? UnreadDot(label: l10n.notifUnread) : null,
    chevron: true,
    onTap: () => _open(n),
  );
}

/// The icon of [n] in the list: by its kind, but a 同工退出 told to who
/// oversees the rosters (rosterOversight, opening 同工, or a page marked
/// `?left`) as 同工退出 is.
IconData notificationIcon(NotificationItem n) =>
    n.kind == NotificationKind.rosterOversight &&
        (n.link == '/me/members' || (Uri.tryParse(n.link)?.queryParameters.containsKey('left') ?? false))
    ? Symbols.person_remove_rounded
    : _icons[n.kind] ?? Symbols.notifications_rounded;

const _icons = {
  NotificationKind.reminder: Symbols.event_upcoming_rounded,
  NotificationKind.rosterChange: Symbols.edit_calendar_rounded,
  NotificationKind.memberJoined: Symbols.person_add_rounded,
  NotificationKind.memberLeft: Symbols.person_remove_rounded,
  NotificationKind.attendance: Symbols.groups_rounded,
  NotificationKind.joinRequest: Symbols.person_add_rounded,
  NotificationKind.identity: Symbols.badge_rounded,
  NotificationKind.swap: Symbols.swap_horiz_rounded,
  NotificationKind.family: Symbols.family_restroom_rounded,
  NotificationKind.rosterOversight: Symbols.edit_calendar_rounded,
  NotificationKind.event: Symbols.event_rounded,
  NotificationKind.calendar: Symbols.event_busy_rounded,
  NotificationKind.offering: Symbols.volunteer_activism_rounded,
};
