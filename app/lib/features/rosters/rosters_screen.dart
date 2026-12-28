import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../domain/day.dart';
import '../../domain/models.dart';
import '../../l10n/app_localizations.dart';
import '../../state/providers.dart';
import 'day_block.dart';
import 'format.dart';
import 'roster_card.dart';
import 'service_switcher.dart';

/// Remembers which service tab was open, per device.
class SelectedService extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String id) => state = id;
}

final selectedServiceProvider = NotifierProvider<SelectedService, String?>(
  SelectedService.new,
);

/// A day of [service] to bring into view when 服事表 shows it: the first
/// day an import wrote. Cleared once it is there.
class RosterScrollRequest extends Notifier<({String service, Day day})?> {
  @override
  ({String service, Day day})? build() => null;

  void request(String service, Day day) => state = (service: service, day: day);

  void clear() => state = null;
}

final rosterScrollRequestProvider = NotifierProvider<RosterScrollRequest, ({String service, Day day})?>(
  RosterScrollRequest.new,
);

/// The one spinner 服事表 shows while it waits for its services, my member
/// doc, then a service's days: moved from one wait to the next, it keeps
/// counting the same second.
final _waiting = GlobalKey();

/// The 服事表 tab: upcoming days of one service at a time, with a switch
/// between services when it shows more than one. A member sees the
/// services they are a 同工 of; admins and roster editors see every
/// service.
///
/// Self-host collapsed every day into an expansion tile and had a separate
/// edit mode. Here every day shows its people at once; tapping a day opens
/// it, where editors edit.
class RostersScreen extends ConsumerWidget {
  const RostersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final settings = ref.watch(servicesProvider);
    final meValue = ref.watch(meProvider);
    final me = meValue.value;
    final mine = me?.rosterServices(settings.value?.services ?? const []) ?? const <Service>[];
    final selectedId = ref.watch(selectedServiceProvider);
    final shown = mine.where((s) => s.id == selectedId).firstOrNull ?? mine.firstOrNull;
    final canImport = shown != null && ref.watch(arrangesProvider(shown.id)).any;
    void select(String id) => ref.read(selectedServiceProvider.notifier).select(id);
    // In words: what an arranger opens every month. Photo import, used when
    // starting out, is in its menu and on an empty service. Arranging none
    // of it: the same table, to look at.
    final label = canImport ? l10n.planWeeksAction : l10n.rosterTable;
    // Grows with the text only so far, like the bar's own buttons, so the
    // title beside it keeps its room.
    Widget? action(Widget words) => shown == null
        ? null
        : MediaQuery.withClampedTextScaling(
            maxScaleFactor: _actionMaxScale,
            child: TextButton(
              onPressed: () => context.push('/rosters/${canImport ? 'plan' : 'table'}/${shown.id}'),
              child: words,
            ),
          );
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth - MediaQuery.paddingOf(context).horizontal;
        // The names do not fit a segmented control: the one shown is the
        // title, in the middle, either side of it as wide as the button.
        final titled = ServiceTitle.replaces(context, mine, width);
        var side = 0.0;
        double? barHeight;
        if (titled) {
          final style = Theme.of(context).textButtonTheme.style?.textStyle?.resolve({});
          final words = textSize(context, label, style, maxScale: _actionMaxScale).width;
          side = (words + _actionPadding).clamp(kMinInteractiveDimension, _sideMax);
          barHeight = ServiceTitle.barHeight(context, shown!.name, width - 2 * side);
        }
        return Scaffold(
          appBar: titled
              ? AppBar(
                  centerTitle: true,
                  titleSpacing: 0,
                  toolbarHeight: barHeight,
                  automaticallyImplyLeading: false,
                  leadingWidth: side,
                  leading: const SizedBox.shrink(),
                  title: ServiceTitle(services: mine, selected: shown!, onSelected: select),
                  actions: [
                    SizedBox(
                      width: side,
                      child: Align(
                        alignment: Alignment.centerRight,
                        // Smaller where they would take the title's room,
                        // the button still its full size to tap.
                        child: action(FittedBox(fit: BoxFit.scaleDown, child: Text(label))),
                      ),
                    ),
                  ],
                )
              : AppBar(title: Text(l10n.tabRosters), actions: [?action(Text(label))]),
          body: settings.when(
            loading: () => DelayedSpinner(key: _waiting),
            error: (_, _) => ErrorRetry(
              message: l10n.loadFailed,
              onRetry: () => ref.invalidate(servicesProvider),
            ),
            data: (settings) {
              if (settings.services.isEmpty) {
                return EmptyState(
                  icon: Symbols.view_agenda_rounded,
                  message: l10n.noServicesConfigured,
                  actionLabel: (me?.isAdmin ?? false) ? l10n.setUpServices : null,
                  onAction: () => context.push('/me/groups'),
                );
              }
              // Which services are mine waits for my member doc.
              if (meValue.hasError) {
                return ErrorRetry(message: l10n.loadFailed, onRetry: () => ref.invalidate(meProvider));
              }
              if (me == null) return DelayedSpinner(key: _waiting);
              if (shown == null) return EmptyState(icon: Symbols.group_rounded, message: l10n.noZoneYet);
              return Column(
                children: [
                  if (mine.length > 1 && !titled)
                    ServiceSegments(services: mine, selected: shown.id, onSelected: select),
                  Expanded(child: ServiceRosterList(service: shown)),
                ],
              );
            },
          ),
        );
      },
    );
  }

  static const _actionMaxScale = 1.5;

  /// A TextButton's own, both sides.
  static const _actionPadding = 24.0;

  /// The most the button takes, and as much again left empty the other side.
  static const _sideMax = 112.0;
}

/// The days of one service. Rebuilds only when the set of days changes;
/// each card watches its own day.
class ServiceRosterList extends ConsumerStatefulWidget {
  const ServiceRosterList({super.key, required this.service});

  final Service service;

  @override
  ConsumerState<ServiceRosterList> createState() => _ServiceRosterListState();
}

class _ServiceRosterListState extends ConsumerState<ServiceRosterList> {
  final _controller = ScrollController();
  var _tries = 0;
  var _queued = false;

  Service get service => widget.service;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // Kept per roster: a GlobalObjectKey of a new string would not be found again.
  final _keys = <String, GlobalKey>{};

  GlobalKey _scrollKey(String id) => _keys.putIfAbsent(id, GlobalKey.new);

  /// Brings the requested day into view: the list builds only what is on
  /// screen, so it goes down a page at a time until the day is built.
  void _scrollToRequested() {
    _queued = false;
    if (!mounted) return;
    final request = ref.read(rosterScrollRequestProvider);
    if (request == null || request.service != service.id || !_controller.hasClients) {
      _tries = 0;
      return;
    }
    final notifier = ref.read(rosterScrollRequestProvider.notifier);
    final context = _scrollKey(Roster.idFor(service.id, request.day)).currentContext;
    if (context != null) {
      _tries = 0;
      notifier.clear();
      Scrollable.ensureVisible(context);
      return;
    }
    final position = _controller.position;
    if (_tries++ > 40 || position.pixels >= position.maxScrollExtent) {
      _tries = 0;
      notifier.clear();
      return;
    }
    _controller.jumpTo(math.min(position.pixels + position.viewportDimension * 0.8, position.maxScrollExtent));
    _queueScroll();
  }

  void _queueScroll() {
    if (_queued) return;
    _queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToRequested());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    if (ref.watch(rosterScrollRequestProvider)?.service == service.id) _queueScroll();
    final ids = ref.watch(
      serviceRostersProvider(
        service.id,
      ).select((v) => v.whenData((l) => [for (final r in l) r.id].join('|'))),
    );
    // A new church, or one nobody has arranged ahead yet: every day reads
    // 待定. Those who may arrange it get one way in, to the first day.
    final nobodyArranged =
        ref.watch(meProvider.select((m) => m.value?.canEditRosters(service.id) ?? false)) &&
        ref.watch(
          serviceRostersProvider(service.id).select(
            (v) => v.value?.every((r) => r.duties.every((d) => d.people.isEmpty)) ?? false,
          ),
        );
    return ids.when(
      skipLoadingOnReload: true,
      loading: () => DelayedSpinner(key: _waiting),
      error: (_, _) => ErrorRetry(
        message: l10n.loadFailed,
        onRetry: () => ref.invalidate(savedRostersProvider),
      ),
      data: (joined) {
        final list = joined.isEmpty ? const <String>[] : joined.split('|');
        // Past days come before, one more each time they ask; a service
        // paused for now has only those.
        final earlier = ref.watch(earlierRostersProvider(service.id));
        if (list.isEmpty && earlier.rosters.isEmpty) {
          return Column(
            children: [
              _ShowEarlier(serviceType: service.id, earlier: earlier),
              Expanded(
                child: EmptyState(icon: Symbols.view_agenda_rounded, message: l10n.noRostersAhead),
              ),
            ],
          );
        }
        void open(String id) => context.push('/rosters/${service.id}/${id.split('_').first}');
        final pastRows = 1 + earlier.rosters.length;
        final top = pastRows + (nobodyArranged ? 1 : 0);
        return ListView.builder(
          key: PageStorageKey('rosters-${service.id}'),
          controller: _controller,
          padding: const EdgeInsets.only(bottom: Space.l),
          itemCount: top + list.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) return _ShowEarlier(serviceType: service.id, earlier: earlier);
            if (index < pastRows) {
              final roster = earlier.rosters[index - 1];
              return _PastCard(key: ValueKey(roster.id), roster: roster, onTap: () => open(roster.id));
            }
            if (index < top) {
              return _StartArranging(
                onStart: () => open(list.first),
                onImport: () => context.push('/rosters/import/${service.id}'),
              );
            }
            final i = index - top;
            if (i == list.length) {
              return Padding(
                padding: const EdgeInsets.all(Space.m),
                child: SecondaryButton(
                  label: l10n.rosterShowMore,
                  onPressed: () => ref.read(rosterWeeksProvider(service.id).notifier).showMore(),
                ),
              );
            }
            final id = list[i];
            return KeyedSubtree(
              key: _scrollKey(id),
              child: RosterCard(
                key: ValueKey(id),
                serviceType: service.id,
                rosterId: id,
                onTap: () => open(id),
              ),
            );
          },
        );
      },
    );
  }
}

/// Over the days ahead: the saved day before the ones shown. Once there
/// are none, says so, as tall as the button so nothing below moves.
class _ShowEarlier extends ConsumerWidget {
  const _ShowEarlier({required this.serviceType, required this.earlier});

  final String serviceType;
  final EarlierDays earlier;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(Space.xs, 0, Space.m, Space.xs),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: earlier.reachedStart
            ? ConstrainedBox(
                constraints: const BoxConstraints(minHeight: kMinInteractiveDimension),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.s),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: 1,
                    child: Text(l10n.rosterNoEarlier, style: AppText.footnote.copyWith(color: c.secondaryLabel)),
                  ),
                ),
              )
            : TextButton.icon(
                onPressed: earlier.loading
                    ? null
                    : () async {
                        try {
                          await ref.read(earlierRostersProvider(serviceType).notifier).showOneMore();
                        } catch (_) {
                          if (context.mounted) showToast(context, l10n.loadFailed);
                        }
                      },
                icon: const Icon(Symbols.keyboard_arrow_up_rounded),
                label: Text(l10n.rosterShowPrevious),
              ),
      ),
    );
  }
}

/// A day gone, as it was saved: greyed, opened only to look at.
class _PastCard extends ConsumerWidget {
  const _PastCard({super.key, required this.roster, required this.onTap});

  final Roster roster;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    return RosterDayView(
      roster: roster,
      leading: dayBlock(roster.day, today),
      title: dayBesideBlock(L10n.of(context), roster.day, today),
      highlightUid: ref.watch(uidProvider),
      onTap: onTap,
      past: true,
      noted: ref.watch(rosterNotedProvider(roster.id)),
    );
  }
}

/// One sentence above a service nobody is arranged in yet, and two ways
/// to start: by hand from the first day, or from a photo of a paper roster.
class _StartArranging extends StatelessWidget {
  const _StartArranging({required this.onStart, required this.onImport});

  final VoidCallback onStart;

  /// A roster already on paper needs no typing: read from a photo of it.
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.l, Space.s),
      child: Column(
        children: [
          BalancedText(l10n.rostersNobodyArranged, style: AppText.body.copyWith(color: c.secondaryLabel)),
          SecondaryButton(label: l10n.rostersStartArranging, onPressed: onStart),
          TextButton(onPressed: onImport, child: Text(l10n.rostersImportPhoto)),
        ],
      ),
    );
  }
}
