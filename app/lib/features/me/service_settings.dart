import 'dart:async';

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../domain/day.dart';
import '../../domain/group_people.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../domain/name_order.dart';
import '../../domain/service_changes.dart';
import '../../domain/staff_order.dart';
import '../../l10n/app_localizations.dart';
import '../../state/church_writes.dart';
import '../../state/providers.dart';
import '../../state/roster_actions.dart';
import '../rosters/format.dart';
import '../rosters/duty_removal.dart';
import '../rosters/future_changes.dart';
import '../common/errors.dart';
import '../common/labels.dart';
import '../common/saving_indicator.dart';
import 'groups_screen.dart' show assignLead, leadRow;
import 'unread_page.dart';

// A service's settings (#94), on its page in 聚會與事工: what used to be
// 服事設定. IDs only ever grow: a deleted service's rosters stay saved
// under its ID, out of sight, and 復原 brings it back as it was.

/// 聚會 in 聚會與事工: every service, put in order by dragging, and
/// 新增聚會; each opens its page. Admins change them; 行政 only open them
/// (2026-12-13).
class ServiceListSection extends ConsumerWidget {
  const ServiceListSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final settings = ref.watch(servicesProvider).value;
    if (settings == null) return const SliverToBoxAdapter();
    final list = settings.services;
    ListRow open(Service s) => ListRow(
      title: s.name,
      subtitle: serviceTimeLabel(l10n, s),
      chevron: true,
      onTap: () => context.push('/me/groups/service/${s.id}'),
    );
    // Not the admin's: the list as it is, nothing to put in order or add.
    if (!(ref.watch(meProvider).value?.editsServiceSettings ?? false)) {
      return SliverToBoxAdapter(
        child: ListSection(header: l10n.servicesTitle, children: [for (final s in list) open(s)]),
      );
    }

    Future<void> save(List<Service> next) async {
      try {
        await ref.read(churchWritesProvider).serviceList(list, next).done;
      } catch (e) {
        if (context.mounted) showToast(context, saveErrorText(l10n, e));
      }
    }

    Future<void> add() async {
      final name = await promptText(context, title: l10n.serviceAdd, hint: l10n.serviceName);
      if (name == null) return;
      final id = newSettingsId('s', settings.ids);
      await save([
        ...list,
        Service(id: id, name: name, weekdays: [DateTime.sunday], color: readGroupColors(ref).nextColor()),
      ]);
      if (!context.mounted) return;
      settleChurchGroups(ref);
      await context.push('/me/groups/service/$id');
    }

    return ReorderableSection<Service>(
      header: l10n.servicesTitle,
      footer: list.length > 1 ? l10n.holdToReorder : null,
      items: list,
      keyOf: (s) => s.id,
      onReorder: save,
      row: open,
      after: [ListRow(title: l10n.serviceAdd, leading: const Icon(Symbols.add_rounded), chevron: false, onTap: add)],
    );
  }
}

/// A fresh ID for a service ([prefix] `s`) or a 事工 (`m`), never one of
/// [taken]: those this church has used, settings/services or
/// settings/ministries `ids`.
String newSettingsId(String prefix, List<String> taken) {
  final rng = Random();
  while (true) {
    final id =
        '$prefix${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}${rng.nextInt(1296).toRadixString(36)}';
    if (!taken.contains(id)) return id;
  }
}

/// The page of [duty] in service [serviceId].
String dutyPage(String serviceId, String duty) =>
    Uri(path: '/me/groups/duty', queryParameters: {'service': serviceId, 'name': duty}).toString();

/// Changes an admin makes to [service], each saved at once with 復原.
class ServiceEdits {
  ServiceEdits(this.context, this.ref, this.service);

  final BuildContext context;
  final WidgetRef ref;
  final Service service;

  L10n get _l10n => L10n.of(context);

  /// [service] changed to [next], saying [message] (已更新聚會);
  /// [dutyRename] moves the 同工's lists and staff order with a duty.
  Future<bool> save(Service next, {String? message, ({String from, String to})? dutyRename}) => saveWithUndo(
    context,
    message ?? _l10n.serviceSettingsSaved,
    (read) => read(churchWritesProvider).service(service, next, dutyRename: dutyRename),
  );

  /// 刪除聚會: off the church's list, with 復原; its rosters stay saved,
  /// out of sight. With days arranged from today on, asked first; none
  /// (one added to try it out), at once. True once deleted.
  Future<bool> delete({required VoidCallback leave}) async {
    // Tapped again while the rosters are read: once is enough.
    if (!_deleting.add(service.id)) return false;
    try {
      return await _delete(leave: leave);
    } finally {
      _deleting.remove(service.id);
    }
  }

  /// The services whose 刪除聚會 is under way.
  static final _deleting = <String>{};

  Future<bool> _delete({required VoidCallback leave}) async {
    final l10n = _l10n;
    final before = ref.read(servicesProvider).value?.services;
    if (before == null) return false;
    final List<Roster> rosters;
    // Listened to while waiting: unwatched, the provider is paused and
    // never answers.
    final kept = ref.listenManual(savedRostersProvider, (_, _) {});
    try {
      // Read already, nearly always: the 服事表 tab keeps them.
      rosters = ref.read(savedRostersProvider).value ?? await ref.read(savedRostersProvider.future);
    } catch (e) {
      if (context.mounted) showToast(context, errorText(l10n, e));
      return false;
    } finally {
      kept.close();
    }
    final arranged = rosters.where((r) => r.type == service.id && r.duties.any((d) => d.people.isNotEmpty)).length;
    if (!context.mounted) return false;
    if (arranged > 0) {
      final ok = await confirmDestructive(
        context,
        title: l10n.deleteServiceTitle(service.name),
        message: l10n.deleteServiceArranged(arranged),
        action: l10n.delete,
      );
      if (!ok || !context.mounted) return false;
    }
    final deleted = saveWithUndo(
      context,
      l10n.deletedName(service.name),
      (read) => read(churchWritesProvider).serviceList(before, [
        for (final s in before)
          if (s.id != service.id) s,
      ]),
    );
    leave();
    return deleted;
  }

  /// 顏色: ten dots in a sheet, one tap saves it and closes the sheet.
  Future<void> pickColor(int current) async {
    final picked = await showColorSheet(context, current: current);
    if (picked == null || picked == current || !context.mounted) return;
    await save(service.copyWith(color: picked), message: _l10n.saved);
  }

  /// 改名 for the service.
  Future<void> rename() async {
    final name = await promptText(context, title: _l10n.rename, hint: _l10n.serviceName, initial: service.name);
    if (name != null) await save(service.copyWith(name: name));
  }

  /// Its 聚會時間, picked in a sheet and saved once as it closes (not each
  /// tap, as MultiSelectRow does: taps quicker than a save would each
  /// compare with a service already changed).
  Future<void> pickTime() async {
    var picked = service;
    await showAppSheet<void>(
      context,
      builder: (_) => _ServiceTimeSheet(
        service: service,
        today: ref.read(todayProvider),
        onChanged: (next) => picked = next,
      ),
    );
    if (picked != service) await save(picked);
  }

  /// 新增服事項目: named, last on the list; its name once on it, or null.
  Future<String?> addDuty() async {
    final name = await promptText(context, title: _l10n.addDuty, hint: _l10n.dutyName);
    if (name == null) return null;
    if (service.duties.contains(name)) return name;
    return await save(service.withDuty(name)) ? name : null;
  }

  /// Duty [d] taken off the service; the lists keep it. With saved days
  /// after today still having it, asked first whether to take it off them
  /// too (#126). [leave] once it goes.
  Future<void> removeDuty(String d, {VoidCallback? leave}) async {
    // Swiped or tapped again before it is done: once is enough.
    final key = '${service.id}/$d';
    if (!_removing.add(key)) return;
    try {
      await _removeDuty(d, leave: leave);
    } finally {
      _removing.remove(key);
    }
  }

  /// The duties whose deletion is under way, by service and name.
  static final _removing = <String>{};

  Future<void> _removeDuty(String d, {VoidCallback? leave}) async {
    final l10n = _l10n;
    final today = ref.read(todayProvider);
    final actions = ref.read(rosterActionsProvider);
    // Read already, nearly always: the 服事表 tab keeps them. Listened to
    // while waiting: unwatched, the provider is paused and never answers.
    final rosters = ref.listenManual(savedRostersProvider, (_, _) {});
    try {
      if (ref.read(savedRostersProvider).value == null) await ref.read(savedRostersProvider.future);
    } catch (e) {
      rosters.close();
      if (context.mounted) showToast(context, errorText(l10n, e));
      return;
    }
    if (!context.mounted) return;
    rosters.close();
    final preview = actions.previewDutyRemoval(service.id, d);
    var daysToo = false;
    if (!preview.plan.isEmpty) {
      final picked = await showDutyDeleteSheet(context, duty: d, plan: preview.plan, today: today);
      if (picked == null || !context.mounted) return;
      daysToo = picked;
    }
    // Sent before leaving: it takes the page's context with it.
    final saving = daysToo
        ? runWithUndo(
            context,
            l10n.dutyRemovedFromDays(d, preview.plan.before.length),
            () => actions.removeServiceDuty(service, d, preview),
            undoError: (e) => e is DaysChangedSince ? l10n.dutyRemoveUndoChanged : null,
          )
        : save(service.withoutDuty(d), message: l10n.deletedName(d));
    leave?.call();
    await saving;
  }

  /// 多人服事 for duty [d]: set for every duty of the service at once,
  /// the others as they stood.
  Future<bool> setMany(String d, bool many) =>
      save(service.withMany(d, many, now: ref.read(rosterActionsProvider).manyDuties(service)));

  /// 改名 for duty [from]: its new name once saved, and then 同步未來服事表
  /// offered; null if not.
  Future<String?> renameDuty(String from) async {
    final to = await promptText(context, title: _l10n.rename, hint: _l10n.dutyName, initial: from);
    if (to == null || to == from || service.duties.contains(to)) return null;
    final saved = await save(service.withDutyRenamed(from, to), dutyRename: (from: from, to: to));
    if (!saved || !context.mounted) return null;
    await synchronize(to, from: from);
    return to;
  }

  /// Brings the rosters after today in line with option [target]: [from],
  /// or one picked of [stale], renamed to it.
  Future<void> synchronize(String target, {String? from, List<String> stale = const [], bool event = false}) async {
    final original =
        from ??
        await showAppSheet<String>(
          context,
          builder: (context) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              children: [
                ListSection(
                  header: event ? L10n.of(context).serviceSyncOriginalEvent : L10n.of(context).serviceSyncOriginalDuty,
                  children: [
                    for (final name in stale) ListRow(title: name, onTap: () => Navigator.pop(context, name)),
                  ],
                ),
              ],
            ),
          ),
        );
    if (original == null || !context.mounted) return;
    final actions = ref.read(rosterActionsProvider);
    final preview = event
        ? actions.previewEventRename(service.id, original, target)
        : actions.previewDutyRename(service.id, original, target);
    if (preview.plan.isEmpty && preview.plan.conflicts.isEmpty) return;
    final apply = await showFutureRosterPreview(
      context,
      title: L10n.of(context).serviceFutureSyncTitle(original, target),
      preview: preview,
      today: ref.read(todayProvider),
    );
    if (!apply || !context.mounted) return;
    await runWithUndo(
      context,
      L10n.of(context).serviceFutureSyncSaved(preview.plan.before.length),
      () => actions.applyFuturePreview(preview),
    );
  }

  /// 新增特別活動: named, in the next color.
  Future<void> addEvent() async {
    final name = await promptText(context, title: _l10n.customEvent, hint: _l10n.eventName);
    if (name != null && !service.events.any((e) => e.name == name)) await save(service.withEvent(name));
  }

  /// 常用特別活動 [e] taken off; arranged days keep it.
  Future<void> removeEvent(EventTag e) => save(service.withoutEvent(e.name), message: _l10n.deletedName(e.name));

  /// Tapping a 常用特別活動: its name atop, tapped to rename it; its colors,
  /// one tapped to give it that; bringing the rosters after today in line
  /// ([stale]: the names still on them); removing it.
  Future<void> eventActions(EventTag e, List<String> stale) async {
    final l10n = _l10n;
    final choice = await showAppSheet<Object>(
      context,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.xl),
                child: DefaultTextStyle.merge(
                  style: AppText.headline,
                  child: NameTitle(name: e.name, centred: false, onTap: () => Navigator.pop(context, 'rename')),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.l),
                child: ColorDots(selected: e.color, onPick: (i) => Navigator.pop(context, i)),
              ),
              ListSection(
                children: [
                  if (stale.isNotEmpty)
                    ListRow(
                      title: l10n.serviceSyncFutureRosters,
                      leading: const Icon(Symbols.event_repeat_rounded),
                      onTap: () => Navigator.pop(context, 'synchronize'),
                    ),
                  ListRow(
                    title: l10n.remove,
                    destructive: true,
                    leading: const Icon(Symbols.delete_rounded),
                    onTap: () => Navigator.pop(context, 'remove'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (!context.mounted) return;
    switch (choice) {
      case 'rename':
        await _renameEvent(e);
      case final int color when color != e.color:
        await save(service.withEventColor(e.name, color));
      case 'synchronize':
        await synchronize(e.name, stale: stale, event: true);
      case 'remove':
        await removeEvent(e);
    }
  }

  Future<void> _renameEvent(EventTag from) async {
    final to = await promptText(context, title: _l10n.rename, hint: _l10n.eventName, initial: from.name);
    if (to == null || to == from.name || service.events.any((e) => e.name == to)) return;
    final saved = await save(service.withEventRenamed(from.name, to));
    if (!saved || !context.mounted) return;
    await synchronize(to, from: from.name, event: true);
  }
}

/// The top of a service's page: its name and 聚會時間; an admin changes
/// them, anyone else reads them.
Widget serviceBasicsSection(
  BuildContext context,
  WidgetRef ref,
  Service service, {
  required bool admin,
  bool pickColor = false,
}) {
  final l10n = L10n.of(context);
  final edits = ServiceEdits(context, ref, service);
  final color = watchGroupColors(ref).colorOfService(service.id) ?? 0;
  return ListSection(
    children: [
      ListRow(
        title: l10n.serviceName,
        value: service.name,
        chevron: admin,
        onTap: admin ? edits.rename : null,
      ),
      ListRow(
        title: l10n.smallGroupMeets,
        value: serviceTimeLabel(l10n, service),
        chevron: admin,
        onTap: admin ? edits.pickTime : null,
      ),
      // Its 負責人 and admins pick the color its events and its 小組's show.
      if (pickColor)
        ListRow(
          title: l10n.eventColor,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ColorSwatchDot(color),
              const SizedBox(width: Space.s),
              Text(
                eventColorName(l10n, color),
                style: AppText.body.copyWith(color: AppColors.of(context).secondaryLabel),
              ),
            ],
          ),
          chevron: true,
          onTap: () => edits.pickColor(color),
        ),
    ],
  );
}

/// A service's 服事項目 (#94), one level, in the order its rosters have
/// them: each with who is on its list, opening its page. An admin, or
/// the service's 負責人 or 牧者 ([admin]), drags them in order, swipes one
/// away and adds one (serviceDutyEditing).
Widget serviceDutiesSliver(BuildContext context, WidgetRef ref, Service service, {required bool admin}) {
  final l10n = L10n.of(context);
  final members = ref.watch(staffProvider).value?.all ?? const <Member>[];
  // Who leads each: 「何宗婷 負責」 under it.
  String? leads(String d) {
    final names = [for (final m in dutyLeads(service.id, d, members)) m.name];
    return names.isEmpty ? null : l10n.dutyLeadsLine(names.join(l10n.listSeparator));
  }

  // How many are on each's list, beside its row; who they are is a tap away
  // (Apple HIG 〈Lists and tables〉: titles in the list, the content in a
  // detail view). Null while nobody is on it.
  String? count(String d) {
    final order = ref.watch(staffOrderProvider(service.id)).value ?? StaffOrder();
    final people = dutyPeople(members, service.id, d, order);
    return people.isEmpty ? null : l10n.dutyPeopleCount(people.length);
  }

  ListRow row(String d) => ListRow(
    title: d,
    subtitle: leads(d),
    value: count(d),
    chevron: true,
    onTap: () => context.push(dutyPage(service.id, d)),
  );
  if (!admin) {
    return SliverToBoxAdapter(
      child: ListSection(
        children: [for (final d in service.duties) row(d)],
      ),
    );
  }
  final edits = ServiceEdits(context, ref, service);
  return ReorderableSection<String>(
    footer: switch (service.duties.length) {
      0 => null,
      1 => l10n.swipeToDelete,
      _ => l10n.holdToMoveSwipeToDelete,
    },
    items: service.duties,
    keyOf: (d) => 'duty/$d',
    onReorder: (next) => edits.save(service.copyWith(duties: next)),
    row: (d) => SwipeAction(
      key: ValueKey('duty/$d'),
      onAction: () => unawaited(edits.removeDuty(d)),
      child: row(d),
    ),
    after: [
      ListRow(title: l10n.addDuty, leading: const Icon(Symbols.add_rounded), chevron: false, onTap: edits.addDuty),
    ],
  );
}

/// A service's 常用特別活動: an admin's to change; anyone else reads them.
Widget serviceEventsSliver(BuildContext context, WidgetRef ref, Service service, {required bool admin}) {
  final l10n = L10n.of(context);
  if (!admin) {
    return SliverToBoxAdapter(
      child: service.events.isEmpty
          ? const SizedBox.shrink()
          : ListSection(
              children: [
                for (final e in service.events)
                  ListRow(title: e.name, leading: Tag.event(context, ' ', e.color), chevron: false),
              ],
            ),
    );
  }
  final edits = ServiceEdits(context, ref, service);
  final stale = staleOnRosters(
    service,
    ref.watch(savedRostersProvider).value ?? const [],
    ref.watch(todayProvider),
  ).events;
  return ReorderableSection<EventTag>(
    footer: switch (service.events.length) {
      0 => null,
      1 => l10n.swipeToDelete,
      _ => l10n.holdToMoveSwipeToDelete,
    },
    items: service.events,
    keyOf: (e) => 'event/${e.name}',
    onReorder: (next) => edits.save(service.copyWith(events: next)),
    row: (e) => SwipeAction(
      key: ValueKey('event/${e.name}'),
      onAction: () => unawaited(edits.removeEvent(e)),
      child: ListRow(
        title: e.name,
        leading: Tag.event(context, ' ', e.color),
        onTap: () => edits.eventActions(e, stale),
      ),
    ),
    after: [
      ListRow(title: l10n.addEvent, leading: const Icon(Symbols.add_rounded), chevron: false, onTap: edits.addEvent),
    ],
  );
}

/// One 服事項目's page (#94): its 事工's 負責人, whom an admin assigns
/// here; who is on its list, ticked on and off by whoever edits it
/// (Member.editsDutyList), the service's 同工 first; and, for an admin,
/// its name, its 事工, bringing the rosters after today in line, and
/// deleting it.
class DutyScreen extends ConsumerStatefulWidget {
  const DutyScreen({super.key, required this.serviceId, required this.duty});

  final String serviceId;

  /// As the page's link names it.
  final String duty;

  @override
  ConsumerState<DutyScreen> createState() => _DutyScreenState();
}

class _DutyScreenState extends ConsumerState<DutyScreen> {
  /// The duty as renamed here; the link keeps the name it opened with.
  late String _duty = widget.duty;

  /// The service's 同工 as the page opened: someone ticked under 其他人
  /// becomes one, and stays in place there rather than jumping up.
  Set<String>? _staffAtOpen;

  @override
  void didUpdateWidget(DutyScreen old) {
    super.didUpdateWidget(old);
    // Another duty's link, onto this page kept in its tab.
    if (old.duty != widget.duty || old.serviceId != widget.serviceId) {
      _duty = widget.duty;
      _staffAtOpen = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final me = ref.watch(meProvider).value;
    final service = ref.watch(servicesProvider).value?.byId(widget.serviceId);
    final members = ref.watch(staffProvider).value?.all;
    // Renamed back by 復原: the name it opened with again.
    final duty = service == null || service.duties.contains(_duty) ? _duty : widget.duty;
    if (me == null || service == null || members == null || !service.duties.contains(duty)) {
      return unreadPage(context, ref, [meProvider, servicesProvider, staffProvider]);
    }
    // Its name, 多人服事 and deleting it: admins, and the service's 負責人
    // and 牧者 (serviceDutyEditing).
    final admin = me.editsServiceDuties(service.id);
    // What 多人服事 shows until it is set.
    if (admin) ref.watch(recentRostersProvider);
    final edits = me.editsDutyList(service.id, duty);
    final lead = DutyLead(service.id, duty);
    final leaders = dutyLeads(service.id, duty, members);
    final serving = dutyPeople(
      members,
      service.id,
      duty,
      ref.watch(staffOrderProvider(service.id)).value ?? StaffOrder(),
    );
    final byName = [...members]..sort((a, b) => compareNames(a.name, b.name));
    final staff = _staffAtOpen ??= {
      for (final m in members)
        if (m.zoneTypes.contains(service.id)) m.uid,
    };
    final stale = admin
        ? staleOnRosters(service, ref.watch(savedRostersProvider).value ?? const [], ref.watch(todayProvider)).duties
        : const <String>[];
    final serviceEdits = ServiceEdits(context, ref, service);

    ListRow person(Member m) => ListRow(
      title: m.name,
      selected: m.serves(service.id, duty),
      onTap: () => _toggle(m, service.id, duty),
    );

    return Scaffold(
      appBar: AppBar(title: Text(duty), actions: const [SavingIndicator()]),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          if (me.isAdmin || leaders.isNotEmpty) _leads(service, lead, members, leaders, admin: me.isAdmin),
          if (edits) ...[
            ListSection(
              header: l10n.zoneSwitch(service.name),
              children: [
                for (final m in byName)
                  if (staff.contains(m.uid)) person(m),
              ],
            ),
            if (byName.any((m) => !staff.contains(m.uid)))
              ListSection(
                header: l10n.dutyOthers,
                children: [
                  for (final m in byName)
                    if (!staff.contains(m.uid)) person(m),
                ],
              ),
          ] else
            ListSection(
              footer: serving.isEmpty ? l10n.nobodyYet : null,
              children: [for (final m in serving) ListRow(title: m.name, chevron: false)],
            ),
          ListSection(
            children: [
              if (admin)
                ListRow(
                  title: l10n.dutyName,
                  value: duty,
                  onTap: () async {
                    final to = await serviceEdits.renameDuty(duty);
                    if (to != null && mounted) setState(() => _duty = to);
                  },
                ),
              if (admin)
                SwitchRow(
                  title: l10n.dutyTakesMany,
                  value: ref.read(rosterActionsProvider).manyDuties(service).contains(duty),
                  onChanged: (on) => serviceEdits.setMany(duty, on),
                ),
              if (admin && stale.isNotEmpty)
                ListRow(
                  title: l10n.serviceSyncFutureRosters,
                  onTap: () => serviceEdits.synchronize(duty, stale: stale),
                ),
            ],
          ),
          if (admin)
            ListSection(
              children: [
                ListRow(
                  title: l10n.delete,
                  destructive: true,
                  chevron: false,
                  // Back at once, off the list while the backend has it.
                  onTap: () => unawaited(serviceEdits.removeDuty(duty, leave: context.pop)),
                ),
              ],
            ),
        ],
      ),
    );
  }

  /// Who leads the duty, and what they can do; an admin assigns one here.
  Widget _leads(Service service, DutyLead lead, List<Member> members, List<Member> leaders, {required bool admin}) {
    final l10n = L10n.of(context);
    final identity = l10n.identityLeadOf(l10n.dutyLeadName(service.name, lead.duty));
    return ListSection(
      header: l10n.leads,
      footer: leaders.isEmpty
          ? l10n.dutyOnceLeads(service.name, lead.duty)
          : l10n.dutyLeadsCan(
              leaders.length,
              leaders.map((m) => m.name).join(l10n.listSeparator),
              service.name,
              lead.duty,
            ),
      children: [
        for (final m in leaders) leadRow(context, ref, m, lead, identity, admin: admin),
        if (admin)
          ListRow(
            title: leaders.isEmpty ? l10n.assignLead : l10n.addAnotherLead,
            leading: const Icon(Symbols.add_rounded),
            chevron: false,
            onTap: () => assignLead(
              context,
              ref,
              lead,
              identity,
              [
                for (final m in members)
                  if (!leaders.contains(m)) m,
              ],
              another: leaders.isNotEmpty,
            ),
          ),
      ],
    );
  }

  /// [m] put on the list or taken off it; one of the service's 同工 now, if
  /// they were not.
  Future<void> _toggle(Member m, String serviceId, String duty) async {
    final data = ref.churchData;
    try {
      await (m.serves(serviceId, duty) ? data.revokeDuty : data.grantDuty)(m.uid, serviceId, duty);
    } catch (e) {
      if (mounted) showToast(context, saveErrorText(L10n.of(context), e));
    }
  }
}

/// A service's 聚會時間 as its page says it: 週日, 週一到週五, 隔週三, 每月第
/// 1、3 個週五.
String serviceTimeLabel(L10n l10n, Service s) {
  final w = weekdaysLabel(l10n, s.weekdays);
  if (s.monthWeeks.isNotEmpty) return l10n.meetsMonthly(s.monthWeeks.join(l10n.listSeparator), w);
  if (s.every == 2) return l10n.meetsBiweekly(w);
  return w;
}

/// How a service's 聚會時間 repeats, as [_ServiceTimeSheet] picks it.
enum _Repeat { weekly, biweekly, monthly }

/// 聚會時間 of [service]: every week on the weekdays ticked; or on one,
/// every other week, from this week or the next; or on some weeks of each
/// month. Each tap is [onChanged], the last one ticked staying.
class _ServiceTimeSheet extends StatefulWidget {
  const _ServiceTimeSheet({required this.service, required this.today, required this.onChanged});

  final Service service;
  final Day today;
  final ValueChanged<Service> onChanged;

  @override
  State<_ServiceTimeSheet> createState() => _ServiceTimeSheetState();
}

class _ServiceTimeSheetState extends State<_ServiceTimeSheet> {
  late var _repeat = switch (widget.service) {
    Service(:final monthWeeks) when monthWeeks.isNotEmpty => _Repeat.monthly,
    Service(every: 2) => _Repeat.biweekly,
    _ => _Repeat.weekly,
  };
  late final _ticked = {...widget.service.weekdays};

  /// Every other week: whether from the later of its next two days.
  late var _later = widget.service.every == 2 && !widget.service.meetsOn(_first(widget.service.weekdays.first));
  late final _weeks = {...widget.service.monthWeeks};

  /// The one weekday it meets on every other week or each month.
  int get _weekday => (_ticked.toList()..sort()).first;

  /// The next day from today on that is [weekday].
  Day _first(int weekday) => widget.today.nextOnOrAfter(weekday);

  /// The service as picked.
  Service get _picked {
    final s = widget.service;
    switch (_repeat) {
      case _Repeat.weekly:
        return s.meetingOn(_ticked.toList()..sort());
      case _Repeat.monthly:
        return s.meetingOn([_weekday], monthWeeks: _weeks.toList()..sort());
      case _Repeat.biweekly:
        final day = _first(_weekday).addDays(_later ? 7 : 0);
        final next = s.meetingOn([_weekday], every: 2, startsOn: day);
        // On the weeks it met on: counted from where it was.
        final kept = s.meetingOn([_weekday], every: 2, startsOn: s.startsOn);
        return kept.every == 2 && kept.meetsOn(day) ? kept : next;
    }
  }

  void _change(VoidCallback fn) {
    setState(fn);
    widget.onChanged(_picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final single = _repeat != _Repeat.weekly;
    final weekday = _weekday;
    final first = _first(weekday);
    String whichWeek(Day day) => switch (widget.today.weekStart.daysUntil(day.weekStart) ~/ 7) {
      0 => l10n.thisWeek,
      1 => l10n.nextWeek,
      _ => l10n.weekAfterNext,
    };
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetBar(
            title: l10n.smallGroupMeets,
            cancel: false,
            actions: [SecondaryButton(label: l10n.done, onPressed: () => Navigator.pop(context))],
          ),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(Space.m),
                    child: SegmentedButton<_Repeat>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(value: _Repeat.weekly, label: Text(l10n.meetsEveryWeek)),
                        ButtonSegment(value: _Repeat.biweekly, label: Text(l10n.meetsEveryOtherWeek)),
                        ButtonSegment(value: _Repeat.monthly, label: Text(l10n.meetsEveryMonth)),
                      ],
                      selected: {_repeat},
                      onSelectionChanged: (v) => _change(() {
                        _repeat = v.first;
                        if (_repeat == _Repeat.weekly) return;
                        // On one day: the first of those ticked.
                        _ticked.retainAll({weekday});
                        if (_repeat == _Repeat.monthly && _weeks.isEmpty) {
                          _weeks.add(min(weekOfMonth(first), Limits.monthWeeks));
                        }
                      }),
                    ),
                  ),
                  ListSection(
                    children: [
                      for (var d = 1; d <= 7; d++)
                        ListRow(
                          title: weekdayLabel(l10n, d),
                          selected: _ticked.contains(d),
                          onTap: () => _change(() {
                            if (single) {
                              _ticked
                                ..clear()
                                ..add(d);
                            } else if (!_ticked.remove(d) || _ticked.isEmpty) {
                              _ticked.add(d);
                            }
                          }),
                        ),
                    ],
                  ),
                  if (_repeat == _Repeat.biweekly)
                    ListSection(
                      header: l10n.serviceStartWeek,
                      children: [
                        for (final later in [false, true])
                          if (first.addDays(later ? 7 : 0) case final day)
                            ListRow(
                              title: dayLabel(l10n, day, widget.today),
                              titleParts: switch (dayLabelParts(l10n, day, widget.today)) {
                                final parts? => _DateThenWeekday(
                                  parts,
                                  dates: [
                                    for (final d in [first, first.addDays(7)])
                                      if (dayLabelParts(l10n, d, widget.today) case final p?) p.date,
                                  ],
                                ),
                                null => null,
                              },
                              value: whichWeek(day),
                              selected: _later == later,
                              onTap: () => _change(() => _later = later),
                            ),
                      ],
                    ),
                  if (_repeat == _Repeat.monthly)
                    ListSection(
                      children: [
                        for (var n = 1; n <= Limits.monthWeeks; n++)
                          ListRow(
                            title: l10n.meetsWeekOfMonth(n, weekdayLabel(l10n, weekday)),
                            selected: _weeks.contains(n),
                            onTap: () => _change(() {
                              if (!_weeks.remove(n) || _weeks.isEmpty) _weeks.add(n);
                            }),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 「10月3日 週六」 over 「10月10日 週六」: the date as wide as the widest
/// of [dates], the rows' dates, so the weekday after it lines up.
class _DateThenWeekday extends StatelessWidget {
  const _DateThenWeekday(this.parts, {required this.dates});

  final ({String date, String weekday}) parts;
  final List<String> dates;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.baseline,
    textBaseline: TextBaseline.alphabetic,
    children: [
      Flexible(
        child: Stack(
          children: [
            for (final d in dates.toSet())
              Visibility(
                visible: d == parts.date,
                maintainSize: true,
                maintainAnimation: true,
                maintainState: true,
                child: Text(d),
              ),
          ],
        ),
      ),
      const SizedBox(width: Space.xs),
      Text(parts.weekday),
    ],
  );
}
