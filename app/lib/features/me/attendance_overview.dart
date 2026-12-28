import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/design/components.dart';
import '../../core/design/swipe_pager.dart';
import '../../core/design/tokens.dart';
import '../../domain/day.dart';
import '../../domain/export.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../l10n/app_localizations.dart';
import '../../state/attendance.dart';
import '../../state/attendance_actions.dart';
import '../../state/export.dart';
import '../../state/meeting_times.dart';
import '../../state/providers.dart';
import '../common/errors.dart';
import '../rosters/format.dart';
import '../common/saving_indicator.dart';
import 'attendance.dart';
import 'groups_screen.dart' show attendancePage;
import 'unread_page.dart';
import 'week_bar.dart';

/// 人數統計, for admins and 行政, and a service's 負責人 and 牧者, theirs
/// (#95). Once on, a week of 人數總覽 (#93), Sunday to Saturday, to copy
/// into the bulletin by eye: how many are still 未填, with one 提醒 for
/// them all, not added up, as people come to more than one; each service,
/// then its 小組, in the church's order, the 其他聚會 last, where admins
/// and 行政 add one, and 編輯 them all. A row opens its 填寫人數; its ⓘ, for
/// who manages the group, its 人數 page, to set who fills it in
/// (2026-12-06). Below, an admin turns it on (#85), from
/// today, or off: with it off, that is all there is.
class AttendanceOverviewScreen extends ConsumerStatefulWidget {
  const AttendanceOverviewScreen({super.key});

  @override
  ConsumerState<AttendanceOverviewScreen> createState() => _AttendanceOverviewScreenState();
}

class _AttendanceOverviewScreenState extends ConsumerState<AttendanceOverviewScreen> {
  /// The Sunday of the week turned to; null for the one it opens on.
  Day? _sunday;

  bool _exporting = false;

  /// 匯出: every meeting it lists, from 人數統計 came on, as 聚會人數.csv,
  /// to keep or send on (the share sheet, or a download on the web).
  Future<void> _export() async {
    final l10n = L10n.of(context);
    final saver = ref.read(fileSaverProvider);
    setState(() => _exporting = true);
    try {
      final lines = await loadAttendanceLines(ref);
      if (lines == null || !mounted) return;
      final words = attendanceCsvWords(l10n);
      await saver.save(words.fileName, utf8.encode(attendanceCsv(lines, words)), 'text/csv');
    } catch (e) {
      if (mounted) showToast(context, errorText(l10n, e));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  /// 填寫其他日期, from the week [shown]: one of [groups], a day, its
  /// 填寫人數; then that day's week.
  Future<void> _fillOtherDay(List<AttendanceGroup> groups, Day shown) async {
    final l10n = L10n.of(context);
    final group = await pickIfMany(context, title: l10n.attendanceOtherDay, options: groups, label: (g) => g.name);
    if (group == null || !mounted) return;
    final today = ref.read(todayProvider);
    final history = attendanceHistoryProvider(group.group.key);
    // Listened to from here, to be read by the time a day is picked: the
    // sheet starts from what the day has, however far back.
    final listening = ref.listenManual(history, (_, _) {});
    try {
      final day = await pickPastDay(context, title: group.name, today: today);
      if (day == null || !mounted) return;
      final AttendanceRecord record;
      try {
        record = await ref.read(history.future);
      } catch (e) {
        if (mounted) showToast(context, errorText(l10n, e));
        return;
      }
      if (!mounted) return;
      final after = afterFilling(day, shown: shown, today: today);
      await fillAttendance(
        context,
        ref,
        group,
        day,
        record.days[day],
        sayDay: after.sayDay,
        onSaving: () => setState(() => _sunday = after.sunday),
      );
    } finally {
      listening.close();
    }
  }

  /// With nobody to report any of [week]'s 未填 (負責人, 小組長, by name or on
  /// a 服事項目): those of them I may set who does; else none.
  List<AttendanceGroup> _unassigned(WidgetRef ref, AttendanceWeek week) {
    final members = ref.watch(membersProvider);
    // Who the 負責人 are is not known: nothing said of them.
    if (!ref.watch(readsMembersProvider) || !members.hasValue || members.hasError) return const [];
    final fillersOf = ref.watch(attendanceFillersProvider);
    final mine = <String, AttendanceGroup>{};
    for (final r in week.rows) {
      final day = r.day;
      if (day == null || r.off || day == week.today || r.value != null) continue;
      final key = r.group.group.key;
      final record = ref.watch(attendanceProvider(key)).value;
      if (record == null) return const [];
      final fills = fillersOf(r.group.group, record);
      if (members.value!.any((m) => m.remindedOf(key, record.fillers, record.leadsOff) || fills.onDutyOn(m.uid, day))) {
        return const [];
      }
      if (ref.watch(meProvider).value?.writesAttendance(r.group.group) ?? false) mine[key] = r.group;
    }
    return mine.values.toList();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final today = ref.watch(todayProvider);
    final church = ref.watch(churchProvider).value;
    final on = church?.attendanceSince != null;
    final admin = ref.watch(meProvider).value?.isAdmin ?? false;
    final range = ref.watch(attendanceOverviewWeeksProvider);
    final sunday = _sunday ?? range?.opens;
    final week = sunday == null ? null : ref.watch(attendanceOverviewProvider(sunday));
    final nameOf = attendanceGroupName(ref);
    final groups = ref.watch(attendanceGroupsProvider) ?? const <AttendanceGroup>[];
    final oversees = ref.watch(meProvider).value?.overseesAttendance ?? false;
    final me = ref.watch(meProvider).value;
    // Those I manage: whose other days I fill in from here.
    final others = attendanceByService([
      for (final g in ref.watch(attendanceStatsGroupsProvider) ?? const <AttendanceGroup>[])
        if (me?.writesAttendance(g.group) ?? false) g,
    ]);
    final otherDay = others.isEmpty || week == null ? null : () => _fillOtherDay(others, week.sunday);
    // Just turned on: this week, with nothing in it and none before.
    final nothingYet =
        otherDay != null &&
        range != null &&
        range.first == range.last &&
        (ref.watch(attendanceOverviewProvider(range.last))?.rows.isEmpty ?? false);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.attendance),
        actions: savingActions([
          if (on && range != null)
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.5,
              child: TextButton(
                onPressed: _exporting ? null : _export,
                child: Text(l10n.attendanceExport),
              ),
            ),
        ]),
      ),
      body: church == null
          ? switch (failedRead(ref, [churchProvider])) {
              final failed? => ErrorRetry(message: l10n.loadFailed, onRetry: () => ref.invalidate(failed)),
              null => const SizedBox.shrink(),
            }
          : ListView(
              padding: const EdgeInsets.only(bottom: Space.xl),
              children: [
                if (on && range != null && week != null) ...[
                  ListSection(
                    children: [ListRow(title: l10n.offeringStats, onTap: () => context.push('/me/attendance/stats'))],
                  ),
                  WeekBar(
                    sunday: week.sunday,
                    today: today,
                    onShift: (by) => setState(() => _sunday = week.sunday.addDays(7 * by)),
                    earlier: week.sunday.isAfter(range.first),
                    later: week.sunday.isBefore(range.last),
                  ),
                  SwipePager<Day>(
                    page: week.sunday,
                    step: (sunday, by) {
                      final to = sunday.addDays(7 * by);
                      return to.isBefore(range.first) || to.isAfter(range.last) ? null : to;
                    },
                    onChanged: (sunday) => setState(() => _sunday = sunday),
                    // Its own Consumer: the week beside, as it turns, read here.
                    builder: (context, sunday) => Consumer(
                      builder: (context, ref, _) => switch (ref.watch(attendanceOverviewProvider(sunday))) {
                        final week? => _week(
                          context,
                          ref,
                          week,
                          today,
                          groups,
                          oversees,
                          nameOf,
                          onNothingYet: nothingYet ? otherDay : null,
                        ),
                        null => const SizedBox.shrink(),
                      },
                    ),
                  ),
                ],
                if (on && range != null && !nothingYet)
                  if (otherDay != null) OtherDayRow(onTap: otherDay),
                // Set once, so below the week: with it off, alone on the page.
                if (admin)
                  ListSection(
                    footer: l10n.attendanceSub,
                    children: [
                      SwitchRow(
                        title: l10n.attendance,
                        value: on,
                        onChanged: (on) async {
                          try {
                            await ref.read(attendanceActionsProvider).turnChurch(on: on);
                          } catch (e) {
                            if (context.mounted) showToast(context, saveErrorText(l10n, e));
                          }
                        },
                      ),
                    ],
                  ),
              ],
            ),
    );
  }

  /// [week]'s part of the page, turned with ‹ › or a swipe: what is 未填
  /// and 提醒, then its meetings.
  Widget _week(
    BuildContext context,
    WidgetRef ref,
    AttendanceWeek week,
    Day today,
    List<AttendanceGroup> groups,
    bool oversees,
    String Function(String key) nameOf, {
    required VoidCallback? onNothingYet,
  }) {
    final l10n = L10n.of(context);
    final unassigned = _unassigned(ref, week);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (week.met)
          WeekMissing(
            missing: week.missing,
            waiting: week.waiting,
            remind: () => ref.read(attendanceActionsProvider).remind(week),
            setupPage: attendancePage,
            setUp: unassigned.isEmpty
                ? null
                : () async {
                    final group = await pickIfMany(
                      context,
                      title: l10n.attendanceSetFillers,
                      options: unassigned,
                      label: (g) => g.name,
                    );
                    if (group != null && context.mounted) await context.push(attendancePage(group.group));
                  },
          ),
        if (week.rows.isEmpty)
          onNothingYet != null
              ? NothingYet(onFill: onNothingYet)
              : ListSection(children: [ListRow(title: l10n.attendanceNoDays, chevron: false)]),
        for (final section in _sections(week.sections(groups), gatherings: oversees))
          ListSection(
            header: switch (section) {
              (service: ministriesSection, rows: _, named: _) => l10n.ministries,
              (service: final id?, rows: _, :final named) when named => nameOf('service:$id'),
              (service: null, rows: _, named: _) => l10n.gatherings,
              _ => null,
            },
            // All of them, the week listing only those that meet in it.
            headerAction: section.service == null && oversees
                ? (label: l10n.edit, onPressed: () => context.push('/me/attendance/gatherings'))
                : null,
            children: [
              for (final r in section.rows) _row(context, r, week.sunday, today, nameOf),
              if (section.service == null && oversees) _addGatheringRow(context, ref),
            ],
          ),
      ],
    );
  }

  /// [sections] as listed: a service with its 小組 under its name; those
  /// with no 小組 that week together, the row saying the name already. The
  /// 其他聚會 too when none meets that week, for [gatherings]: whoever sets
  /// them, to add one.
  List<({String? service, List<AttendanceRow> rows, bool named})> _sections(
    List<({String? service, List<AttendanceRow> rows})> sections, {
    required bool gatherings,
  }) {
    final out = <({String? service, List<AttendanceRow> rows, bool named})>[];
    for (final s in sections) {
      final named = s.service == null || s.rows.any((r) => r.group.group is! ServiceGroup);
      if (!named && out.isNotEmpty && !out.last.named && out.last.service != null) {
        out.last.rows.addAll(s.rows);
      } else {
        out.add((service: s.service, rows: [...s.rows], named: named));
      }
    }
    if (gatherings && !out.any((s) => s.service == null)) {
      final at = out.indexWhere((s) => s.service == ministriesSection);
      out.insert(at < 0 ? out.length : at, (service: null, rows: [], named: true));
    }
    // 未填 first, the oldest first, today's too: what is left to do, not
    // under the rest (2026-11-24). Then the rest as they were.
    bool missing(AttendanceRow r) => r.day != null && !r.off && r.value == null;
    return [
      for (final s in out)
        (
          service: s.service,
          rows: [
            // Same day: as they were (sort is not stable).
            ...([
                  for (final (i, r) in s.rows.indexed)
                    if (missing(r)) (i, r),
                ]..sort(
                  (a, b) => switch (a.$2.day!.compareTo(b.$2.day!)) {
                    0 => a.$1.compareTo(b.$1),
                    final c => c,
                  },
                ))
                .map((x) => x.$2),
            ...s.rows.where((r) => !missing(r)),
          ],
          named: s.named,
        ),
    ];
  }

  Widget _addGatheringRow(BuildContext context, WidgetRef ref) => ListRow(
    title: L10n.of(context).addGathering,
    leading: const Icon(Symbols.add_rounded),
    chevron: false,
    onTap: () => addGathering(context, ref),
  );

  /// A meeting of [week]: its 人數, 未填, or the day it next meets.
  Widget _row(BuildContext context, AttendanceRow r, Day sunday, Day today, String Function(String key) nameOf) {
    final l10n = L10n.of(context);
    final day = r.day;
    // A whole church's 牧者 sees a 其他聚會's 人數, and fills in none.
    final fills =
        day != null && !r.off && ref.watch(fillsAttendanceOnProvider((group: r.group.group, day: day))) == true;
    void fillIn() {
      // Filled in, the week stays, though the page would open on another now.
      setState(() => _sunday = sunday);
      fillAttendance(context, ref, r.group, day!, r.value);
    }

    final button = fills && r.value == null ? FillButton(name: r.group.name, onPressed: fillIn) : null;
    return ListRow(
      title: r.group.name,
      dimmed: r.off || (r.value?.none ?? false),
      tight: button != null,
      subtitle: switch (day) {
        final day? => [
          dayLabel(l10n, day, today),
          ?attendanceExtrasText(l10n, r.value),
          ?attendanceTogetherText(l10n, r.value, nameOf),
          // Said where the value was, the button being there.
          if (button != null && r.nobodyOn.isNotEmpty) attendanceValue(l10n, null, nameOf, nobodyOn: r.nobodyOn),
        ].join(l10n.dotSeparator),
        // The day, as the meetings already met say theirs; the rule is for
        // where it is set.
        null => switch (r.next) {
          final next? => dayLabel(l10n, next, today),
          null => attendanceNotYet(l10n, ref.watch(meetingTimeProvider(r.group.group))),
        },
      },
      note: day == null ? null : attendanceNoteText(r.value),
      value: day == null || button != null
          ? null
          : r.off
          ? l10n.noService
          : attendanceValue(l10n, r.value, nameOf, nobodyOn: r.nobodyOn),
      // ⓘ for who manages it: its 人數 page, where 負責回報 is set, as the
      // 提醒's 設定 goes. The rest of the row fills in.
      trailing: rowTrailing(
        button,
        day != null && !r.off && (ref.watch(meProvider).value?.writesAttendance(r.group.group) ?? false)
            ? RowInfoButton(
                label: l10n.attendanceInfoLabel(r.group.name),
                onPressed: () => context.push(attendancePage(r.group.group)),
              )
            : null,
      ),
      // 沒有聚會: nothing to fill in.
      onTap: day == null
          ? () => context.push(attendancePage(r.group.group))
          : fills
          ? fillIn
          : null,
    );
  }
}

/// 其他聚會, from 人數統計's 編輯, for admins and 行政: each opens its 人數 page
/// to set when it meets and who fills it in; dragged in order, and added.
/// One may not meet this week, so not only on the week's list.
class GatheringsScreen extends ConsumerWidget {
  const GatheringsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final gatherings = ref.watch(gatheringsProvider).value ?? const <Gathering>[];
    // Kept up to date here, the 人數統計 below being out of sight: a new
    // one's page, opened from here, reads them, and would otherwise bring
    // them up to date while it builds, which riverpod refuses.
    ref.watch(attendanceGroupsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.gatherings), actions: const [SavingIndicator()]),
      body: CustomScrollView(
        slivers: [
          ReorderableSection<Gathering>(
            items: gatherings,
            footer: gatherings.length > 1 ? l10n.holdToReorder : null,
            keyOf: (g) => g.id,
            row: (g) => ListRow(
              title: g.name,
              value: meetingTimeLabel(l10n, g.time),
              chevron: true,
              onTap: () => context.push(attendancePage(GatheringGroup(g.id))),
            ),
            onReorder: (next) async {
              try {
                await ref.read(attendanceActionsProvider).orderGatherings([for (final g in next) g.id]);
              } catch (e) {
                if (context.mounted) showToast(context, saveErrorText(l10n, e));
              }
            },
            after: [
              ListRow(
                title: l10n.addGathering,
                leading: const Icon(Symbols.add_rounded),
                chevron: false,
                onTap: () => addGathering(context, ref),
              ),
            ],
          ),
          const SliverPadding(padding: EdgeInsets.only(bottom: Space.xl)),
        ],
      ),
    );
  }
}

/// 新增其他聚會: named, then its 人數 page, to set when it meets and who fills it in.
Future<void> addGathering(BuildContext context, WidgetRef ref) async {
  final l10n = L10n.of(context);
  final name = await promptText(
    context,
    title: l10n.addGathering,
    hint: l10n.gatheringName,
    maxLength: TextLimits.profileName,
    action: l10n.add,
  );
  if (name == null || !context.mounted) return;
  try {
    final id = await ref.read(attendanceActionsProvider).addGathering(name);
    if (context.mounted) unawaited(context.push(attendancePage(GatheringGroup(id))));
  } catch (e) {
    if (context.mounted) showToast(context, saveErrorText(l10n, e));
  }
}

/// Opens 填寫人數 for group [fill]'s meeting on [day], from a reminder's
/// link (`/home?fill=service:sunday&day=2026-11-01`, functions/src/attendance.ts
/// fillLink), once the group and its 人數 are read; for who fills them in.
class FillFromLink extends ConsumerStatefulWidget {
  const FillFromLink({super.key, required this.fill, required this.day, required this.child});

  final String? fill;
  final String? day;
  final Widget child;

  @override
  ConsumerState<FillFromLink> createState() => _FillFromLinkState();
}

class _FillFromLinkState extends ConsumerState<FillFromLink> {
  /// The link last opened, so a rebuild opens it once.
  String? _opened;

  @override
  Widget build(BuildContext context) {
    final key = widget.fill;
    final day = Day.tryParse(widget.day);
    final link = '$key ${widget.day}';
    if (key == null || day == null) {
      _opened = null;
    } else if (_opened != link) {
      final group = ref.watch(attendanceGroupsProvider)?.where((g) => g.group.key == key).firstOrNull;
      final me = ref.watch(meProvider).value;
      final fills = group == null ? null : ref.watch(fillsAttendanceProvider(group.group));
      final record = me != null && (fills ?? false) ? ref.watch(attendanceHistoryProvider(key)).value : null;
      if (group != null && record != null) {
        _opened = link;
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!mounted) return;
          await fillAttendance(context, ref, group, day, record.days[day]);
          // The same link again, from another reminder, opens it again.
          if (context.mounted) context.go('/home');
        });
      }
    }
    return widget.child;
  }
}
