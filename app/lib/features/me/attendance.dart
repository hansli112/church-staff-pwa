import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../data/backend.dart' show WarmUp;
import '../../domain/day.dart';
import '../../domain/export.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../domain/move_meeting.dart';
import '../../l10n/app_localizations.dart';
import '../../domain/text.dart' show matchesSearch;
import '../../state/attendance.dart';
import '../../state/meeting_times.dart';
import '../../state/providers.dart';
import '../common/errors.dart';
import '../common/labels.dart';
import '../rosters/format.dart';
import '../rosters/future_changes.dart' show runWithUndo;
import 'groups_screen.dart' show attendancePage;
import '../../state/session.dart';
import '../common/saving_indicator.dart';
import 'unread_page.dart';

/// 人數 on a group's page (回報人數, #85), one row since #95: its latest
/// meeting's, or when it next meets, opening its 人數 page. None with
/// 回報人數 off, or for who may not see them.
ListRow? groupAttendanceRow(BuildContext context, WidgetRef ref, AttendanceGroup group) {
  final l10n = L10n.of(context);
  final since = ref.watch(churchProvider.select((c) => c.value?.attendanceSince));
  final me = ref.watch(meProvider).value;
  if (since == null || me == null || !me.readsAttendance(group.group)) return null;
  final record = ref.watch(attendanceProvider(group.group.key)).value;
  if (record == null) return null;
  final today = ref.watch(todayProvider);
  final latest = latestAttendanceDay(group, since: since, record: record, today: today);
  return ListRow(
    title: l10n.attendanceHeader,
    value: latest == null ? null : attendanceValue(l10n, record.days[latest], attendanceGroupName(ref)),
    subtitle: switch (latest) {
      final day? => dayLabel(l10n, day, today),
      // A 小組's page says its 聚會時間 a row above.
      null when group.group is SmallGroup => null,
      null => attendanceNotYet(l10n, ref.watch(meetingTimeProvider(group.group))),
    },
    onTap: () => context.push(attendancePage(group.group)),
  );
}

/// 誰回報人數 on a 事工's page (#74): its 負責人 and who else it asked,
/// opening its 人數 page, where its 聚會時間 is set; with the 事工's own
/// 回報人數 off (the default), 回報人數 未開啟 there instead, where it is
/// turned on. None with the church's 回報人數 off, or for who may not see them: whoever sees its 人數, and who it
/// asked to fill them in, known from [AttendanceData.mine] before its doc,
/// which others may not read, is watched.
ListRow? ministryAttendanceRow(BuildContext context, WidgetRef ref, ChurchGroup group) {
  final l10n = L10n.of(context);
  final since = ref.watch(churchProvider.select((c) => c.value?.attendanceSince));
  final me = ref.watch(meProvider).value;
  if (since == null || me == null) return null;
  if (!me.readsAttendance(group) && !(ref.watch(myFillsProvider).value?.contains(group.key) ?? false)) return null;
  final record = ref.watch(attendanceProvider(group.key)).value;
  if (record == null) return null;
  // Off until its 聚會時間 is set (2026-12-08): the switch is on its page.
  if (!attendanceOn(group, record, ref.watch(todayProvider))) {
    // Its page has only the switch, which only who sets them sees.
    final manages = me.writesAttendance(group);
    return ListRow(
      title: l10n.attendance,
      value: l10n.attendanceOff,
      chevron: manages,
      onTap: manages ? () => context.push(attendancePage(group)) : null,
    );
  }
  final names = [
    ...attendanceLeads(ref, group).map((m) => m.name),
    ...attendanceFillerMembers(ref, record.fillers).map((m) => m.name),
  ];
  return ListRow(
    title: l10n.ministryAttendanceFillers,
    value: names.isEmpty ? l10n.meetsNotSet : names.join(l10n.listSeparator),
    onTap: () => context.push(attendancePage(group)),
  );
}

/// A group's 人數 page (#95), from its page, 人數總覽 or 填寫人數: its
/// 回報人數 switch (off for a break), 聚會時間 and 負責回報, which who sets
/// them changes here; its meetings from [attendanceWeeks] back, newest
/// first, each with what was filled in or 未填 (never 0). Who fills them
/// in taps one to fill it in or change it (補填), and fills in a day it
/// met off its 聚會時間. A 其他聚會's is all it has: its name, and 刪除.
class GroupAttendanceScreen extends ConsumerWidget {
  const GroupAttendanceScreen({super.key, required this.group});

  final ChurchGroup group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final since = ref.watch(churchProvider.select((c) => c.value?.attendanceSince));
    final me = ref.watch(meProvider).value;
    final group = ref.watch(attendanceGroupsProvider).where((g) => g.group.key == this.group.key).firstOrNull;
    final record = group == null ? null : ref.watch(attendanceHistoryProvider(group.group.key)).value;
    // Who fills it in: on a 服事項目 it names, some day, reads it and fills
    // in those days.
    final fillersOf = ref.watch(attendanceFillersProvider);
    final fills = group == null || record == null ? null : fillersOf(group.group, record);
    if (since == null || me == null || group == null || record == null || !(fills?.showsAsMine(me) ?? false)) {
      return unreadPage(context, ref, [
        churchProvider,
        meProvider,
        if (group != null) attendanceHistoryProvider(group.group.key),
      ]);
    }
    final fillsAll = fills!.fillsEveryDay(me);
    final writes = fills.fillsSomeDay(me);
    bool fillsOn(Day day) => fills.fillsOn(me, day);
    final manages = me.writesAttendance(group.group);
    final gathering = switch (group.group) {
      GatheringGroup(:final id) => ref.watch(gatheringsProvider).value?.where((g) => g.id == id).firstOrNull,
      _ => null,
    };
    // A 小組's 聚會時間 is set as its page sets it, its 小組長 too.
    final schedules = me.schedules(group.group);
    final today = ref.watch(todayProvider);
    final days = attendanceDays(group, since: since, record: record, today: today);
    final on = attendanceOn(group.group, record, today);
    // A 事工 off asks for nothing more than the switch.
    final shown = on || group.group is! MinistryGroup;
    final nameOf = attendanceGroupName(ref);
    final time = ref.watch(meetingTimeProvider(group.group));
    final fillers = [
      ...attendanceLeads(ref, group.group).map((m) => m.name),
      ...attendanceFillerMembers(ref, record.fillers).map((m) => m.name),
      ...record.fillerDuties,
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l10n.attendanceOf(group.name)), actions: const [SavingIndicator()]),
      body: ListView(
        padding: const EdgeInsets.only(bottom: Space.xl),
        children: [
          ListSection(
            children: [
              // Off for a while (a break, 暑假): asks for nothing, and the
              // weeks it was off stay so once on again.
              if (manages)
                SwitchRow(
                  title: l10n.attendance,
                  value: on,
                  onChanged: (v) => _save(context, () => _turn(context, ref, group.group, record, today, on: v)),
                ),
              if (gathering != null && manages)
                ListRow(
                  title: l10n.gatheringName,
                  value: gathering.name,
                  onTap: () => _renameGathering(context, ref, gathering),
                ),
              // A service's is when it meets, set on its own page.
              if (shown && group.group is! ServiceGroup)
                ListRow(
                  title: l10n.smallGroupMeets,
                  value: meetingTimeLabel(l10n, time.time),
                  chevron: schedules,
                  onTap: schedules ? () => changeMeetingTime(context, ref, group.group) : null,
                ),
              if (shown)
                ListRow(
                  title: l10n.attendanceFillers,
                  value: fillers.isEmpty ? l10n.meetsNotSet : fillers.join(l10n.listSeparator),
                  chevron: manages,
                  onTap: manages ? () => _pickFillers(context, ref, group, record) : null,
                ),
            ],
          ),
          if (days.isNotEmpty || (writes && shown))
            ListSection(
              children: [
                for (final day in days)
                  ListRow(
                    title: dayLabel(l10n, day, today),
                    dimmed: record.days[day]?.none ?? false,
                    value: attendanceValue(
                      l10n,
                      record.days[day],
                      nameOf,
                      nobodyOn: record.days[day] == null ? fills.nobodyOn(day) : const [],
                    ),
                    subtitle: switch ([
                      ?attendanceExtrasText(l10n, record.days[day]),
                      ?attendanceTogetherText(l10n, record.days[day], nameOf),
                    ]) {
                      [] => null,
                      final parts => parts.join(l10n.dotSeparator),
                    },
                    note: attendanceNoteText(record.days[day]),
                    onTap: fillsOn(day) ? () => fillAttendance(context, ref, group, day, record.days[day]) : null,
                  ),
                // A day it met though not on its 聚會時間, or before 回報人數 was on.
                if (fillsAll && shown)
                  ListRow(
                    title: l10n.attendanceOtherDay,
                    leading: const Icon(Symbols.edit_calendar_rounded),
                    onTap: () => _otherDay(context, ref, group, record, today),
                  ),
              ],
            ),
          // 改到別天 (#93): one meeting on another day, the others as they
          // are; a service's moves on its roster.
          if (manages && shown && group.group is! ServiceGroup)
            ListSection(
              children: [
                for (final MapEntry(key: from, value: to)
                    in record.moves.entries.toList()..sort((a, b) => a.key.compareTo(b.key)))
                  if (!from.isBefore(today) && !to.isBefore(today))
                    ListRow(
                      title: l10n.movedDays(
                        DateFormat.MMMd().format(from.midnight),
                        DateFormat.MMMd().format(to.midnight),
                      ),
                      value: l10n.moveBack,
                      onTap: () => _moveBack(context, ref, group, record, from),
                    ),
                ListRow(
                  title: l10n.moveDay,
                  leading: const Icon(Symbols.event_repeat_rounded),
                  onTap: () => _moveMeeting(context, ref, group, record, since, today),
                ),
              ],
            ),
          if (gathering != null && manages)
            ListSection(
              children: [
                ListRow(
                  title: l10n.deleteGathering,
                  destructive: true,
                  chevron: false,
                  onTap: () => _deleteGathering(context, ref, gathering),
                ),
              ],
            ),
        ],
      ),
    );
  }

  /// Turns [group]'s 回報人數 [on] or off. A 事工 with no 聚會時間 asks for
  /// it first, and stays off if none is picked: on without one asks for
  /// nothing. Its 聚會時間 stays through an off and on.
  Future<void> _turn(
    BuildContext context,
    WidgetRef ref,
    ChurchGroup group,
    AttendanceRecord record,
    Day today, {
    required bool on,
  }) async {
    if (on && group is MinistryGroup && record.time?.weekday == null) {
      final picked = await pickMeetingTime(context, time: record.time, today: today);
      if (picked?.time?.weekday == null || !context.mounted) return;
      await ref.read(meetingTimesProvider).set(group, picked!.time);
      if (record.pauseOn(today) == null) return;
    }
    await ref.churchData.attendance.savePauses(group.key, pausesTurned(record, on: on, today: today));
  }

  Future<void> _pickFillers(
    BuildContext context,
    WidgetRef ref,
    AttendanceGroup group,
    AttendanceRecord record,
  ) async {
    final leads = attendanceLeads(ref, group.group);
    // A service's 服事項目; the others have none.
    final roles = switch (group.group) {
      ServiceGroup(:final id) => ref.read(servicesProvider).value?.byId(id)?.duties ?? const <String>[],
      _ => const <String>[],
    };
    final picked = await showAppSheet<_Fillers>(
      context,
      expand: true,
      builder: (_) => _FillersSheet(
        group: group,
        leads: leads,
        picked: record.fillers,
        roles: {...roles, ...record.fillerDuties}.toList(),
        pickedRoles: record.fillerDuties,
      ),
    );
    if (picked == null ||
        (listEquals(picked.people, record.fillers) && listEquals(picked.duties, record.fillerDuties)) ||
        !context.mounted) {
      return;
    }
    final attendance = ref.churchData.attendance;
    await _save(context, () => attendance.saveFillers(group.group.key, picked.people, duties: picked.duties));
  }

  Future<void> _renameGathering(BuildContext context, WidgetRef ref, Gathering gathering) async {
    final l10n = L10n.of(context);
    final name = await promptText(
      context,
      title: l10n.gatheringName,
      hint: l10n.gatheringName,
      initial: gathering.name,
      maxLength: TextLimits.profileName,
    );
    if (name == null || name == gathering.name || !context.mounted) return;
    final attendance = ref.churchData.attendance;
    await _save(context, () => attendance.saveGathering(gathering.copyWith(name: name)));
  }

  /// Deletes it, with 復原: its 人數 and who fills them in stay. Back at
  /// once, off the list while the backend deletes it.
  void _deleteGathering(BuildContext context, WidgetRef ref, Gathering gathering) {
    final attendance = ref.churchData.attendance;
    final message = L10n.of(context).gatheringDeleted(gathering.name);
    final navigator = Navigator.of(context).context;
    context.pop();
    // Once the page under this one shows again: it brings its 其他聚會 up
    // to date as it does, which riverpod refuses while it builds.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!navigator.mounted) return;
      unawaited(
        runWithUndo(
          navigator,
          message,
          () => (
            done: attendance.deleteGathering(gathering.id),
            undo: () => attendance.saveGathering(gathering).then((_) {}),
          ),
        ),
      );
    });
  }

  Future<void> _save(BuildContext context, Future<void> Function() save) async {
    try {
      await save();
    } catch (e) {
      if (context.mounted) showToast(context, saveErrorText(L10n.of(context), e));
    }
  }

  /// 改到別天: which of its next meetings, then the day it moves to, from
  /// today on; a day it meets on, or one moved to or from, refused. 復原
  /// moves it back.
  Future<void> _moveMeeting(
    BuildContext context,
    WidgetRef ref,
    AttendanceGroup group,
    AttendanceRecord record,
    Day since,
    Day today,
  ) async {
    final l10n = L10n.of(context);
    final from = await pickOne<Day>(
      context,
      title: l10n.moveWhich,
      options: movableMeetings(group, since: since, record: record, today: today),
      label: (d) => DateFormat.MMMEd().format(d.midnight),
    );
    if (from == null || !context.mounted) return;
    final picked = await pickDay(
      context,
      title: l10n.moveDay,
      initial: from.addDays(1).midnight,
      first: today.midnight,
      last: DateTime.utc(today.year + 1, today.month, today.day),
    );
    if (picked == null || !context.mounted) return;
    final to = Day(picked.year, picked.month, picked.day);
    switch (groupMoveRefused(group, since: since, record: record, from: from, to: to, today: today)) {
      case MoveRefused.taken:
        showToast(context, l10n.moveDayTaken(DateFormat.MMMd().format(to.midnight)));
        return;
      case MoveRefused.paused:
        showToast(context, l10n.moveDayPaused(DateFormat.MMMd().format(to.midnight)));
        return;
      case MoveRefused.day:
        return;
      case null:
    }
    await _saveMoves(
      context,
      ref,
      group,
      record.moves,
      movesWith(record.moves, from, to, today: today),
      l10n.movedTo(DateFormat.MMMd().format(to.midnight)),
    );
  }

  /// 改回: the meeting moved from [from] back on it, with 復原.
  Future<void> _moveBack(
    BuildContext context,
    WidgetRef ref,
    AttendanceGroup group,
    AttendanceRecord record,
    Day from,
  ) => _saveMoves(
    context,
    ref,
    group,
    record.moves,
    {...record.moves}..remove(from),
    L10n.of(context).movedBack(DateFormat.MMMd().format(from.midnight)),
  );

  Future<void> _saveMoves(
    BuildContext context,
    WidgetRef ref,
    AttendanceGroup group,
    Map<Day, Day> before,
    Map<Day, Day> after,
    String message,
  ) async {
    final attendance = ref.churchData.attendance;
    final key = group.group.key;
    await runWithUndo(
      context,
      message,
      () => (done: attendance.saveMoves(key, after), undo: () => attendance.saveMoves(key, before)),
    );
  }

  /// 新增一次聚會: a day picked, back to a year ago, then 填寫人數 for it.
  Future<void> _otherDay(
    BuildContext context,
    WidgetRef ref,
    AttendanceGroup group,
    AttendanceRecord record,
    Day today,
  ) async {
    final picked = await pickDay(
      context,
      title: L10n.of(context).attendanceOtherDay,
      initial: today.midnight,
      first: today.addDays(-366).midnight,
      last: today.midnight,
    );
    if (picked == null || !context.mounted) return;
    final day = Day(picked.year, picked.month, picked.day);
    await fillAttendance(context, ref, group, day, record.days[day]);
  }
}

/// For a group with no meeting to fill in yet: its 聚會時間 ([meetingTimeProvider]), or that it is
/// not set.
String attendanceNotYet(L10n l10n, GroupMeetingTime of) => of.serviceWeekdays == null && of.time?.weekday == null
    ? l10n.attendanceNoMeets
    : meetingTimeLabel(l10n, of.time, serviceWeekdays: of.serviceWeekdays, serviceWeeks: of.serviceWeeks);

/// The name of the group a key names, for 和○○一起.
String Function(String key) attendanceGroupName(WidgetRef ref) {
  final groups = ref.watch(churchGroupsProvider);
  return (key) => groups?.byKey(key)?.name ?? key.split(':').last;
}

/// What a meeting has, as its row says it: 120 人, 沒聚會, 和珍珠小組一起
/// (聯合小組, #93), or 未填, never 0.
/// Not filled in, with nobody on the 服事項目 it asks ([nobodyOn]): 這天沒排招待.
String attendanceValue(
  L10n l10n,
  AttendanceDay? d,
  String Function(String key) nameOf, {
  List<String> nobodyOn = const [],
}) => switch (d) {
  AttendanceDay(withGroup: final host?) => l10n.attendanceWith(nameOf(host)),
  AttendanceDay(none: true) => l10n.attendanceNone,
  AttendanceDay(:final count?) => l10n.attendanceCount(count),
  _ when nobodyOn.isNotEmpty => l10n.attendanceNoDuty(nobodyOn.join(l10n.listSeparator)),
  _ => l10n.attendanceMissing,
};

/// 新朋友 3 · 決志 1, after the date on a row: only those told, more than 0;
/// null if none.
String? attendanceExtrasText(L10n l10n, AttendanceDay? d) {
  final parts = [
    if ((d?.newcomers ?? 0) > 0) l10n.attendanceNewcomers(d!.newcomers!),
    if ((d?.decisions ?? 0) > 0) l10n.attendanceDecisions(d!.decisions!),
  ];
  return parts.isEmpty ? null : parts.join(l10n.dotSeparator);
}

/// 聚會人數.csv in [l10n]'s words, its 人數 as the rows say them.
AttendanceCsvWords attendanceCsvWords(L10n l10n) => AttendanceCsvWords(
  fileName: l10n.attendanceCsvFile,
  date: l10n.exportCsvDate,
  group: l10n.attendanceCsvGroup,
  count: l10n.attendanceCsvCount,
  note: l10n.attendanceCsvNote,
  none: l10n.attendanceNone,
  missing: l10n.attendanceMissing,
  withGroup: l10n.attendanceWith,
);

/// Under it: the 小組 it met with (和喜樂小組、平安小組一起), or nothing.
String? attendanceTogetherText(L10n l10n, AttendanceDay? d, String Function(String key) nameOf) =>
    d == null || d.together.isEmpty ? null : l10n.attendanceWith(d.together.map(nameOf).join(l10n.listSeparator));

/// Its note, for [ListRow.note]: lines of their own under the row's
/// subtitle, as it may be lines of 代禱事項 (2026-11-27); whole in 填寫人數.
String? attendanceNoteText(AttendanceDay? d) => d == null || d.note.isEmpty ? null : d.note;

/// Fills in [group]'s 人數 of [day], [was] what it had: how many came and a
/// note, or 這次沒聚會; a 小組, with the others of its service meeting that
/// day it met with (聯合小組, #93). Only that: the 人數 page is reached from
/// the ⓘ on 人數總覽's row, for who manages the group (2026-12-06).
Future<void> fillAttendance(
  BuildContext context,
  WidgetRef ref,
  AttendanceGroup group,
  Day day,
  AttendanceDay? was,
) async {
  final l10n = L10n.of(context);
  final since = ref.read(churchProvider).value?.attendanceSince;
  // 改到別天 (#93): another 小組's meeting moved off or onto [day]; read
  // only where I may, a refused listener never listening again.
  Future<Map<Day, Day>> movesOf(SmallGroupDetails g) async {
    if (ref.read(fillsAttendanceProvider(g.group)) != true) return const {};
    try {
      final record = await ref.churchData.attendance
          .watch(g.group.key, from: day)
          .first
          .timeout(const Duration(seconds: 3));
      return record.moves;
    } catch (_) {
      return const {};
    }
  }

  final others = switch (group.group) {
    SmallGroup(:final id, :final service?) when since != null => [
      for (final g in ref.read(smallGroupsProvider).value ?? const <SmallGroupDetails>[])
        if (g.id != id &&
            g.service == service &&
            attendanceDue(g.meets, since: since, moves: await movesOf(g), day: day))
          (key: g.group.key, name: g.name),
    ],
    _ => const <({String key, String name})>[],
  };
  if (!context.mounted) return;
  // Filled in together through the backend; it starts while they type.
  if (others.isNotEmpty || (was?.together.isNotEmpty ?? false)) {
    ref.read(backendProvider).warmUp(WarmUp.attendanceTogether);
  }
  final title = [group.name, dayLabel(l10n, day, ref.read(todayProvider))].join(l10n.dotSeparator);
  final value = await showAppSheet<AttendanceDay>(
    context,
    builder: (_) => _FillSheet(
      title: title,
      was: was,
      others: others,
    ),
  );
  if (!context.mounted) return;
  if (value == null) return;
  final attendance = ref.churchData.attendance;
  final telemetry = ref.read(telemetryProvider);
  try {
    if (value.together.isNotEmpty || (was?.together.isNotEmpty ?? false)) {
      await attendance.saveTogether(group.group.key, day, value);
    } else {
      await attendance.save(group.group.key, day, value);
    }
    telemetry.logEvent('attendance_report');
    if (context.mounted) showToast(context, l10n.saved);
  } catch (e) {
    if (context.mounted) showToast(context, saveErrorText(l10n, e));
  }
}

class _FillSheet extends StatefulWidget {
  const _FillSheet({
    required this.title,
    required this.was,
    required this.others,
  });

  final String title;
  final AttendanceDay? was;

  /// The 小組 it may have met with, by key.
  final List<({String key, String name})> others;

  @override
  State<_FillSheet> createState() => _FillSheetState();
}

class _FillSheetState extends State<_FillSheet> {
  late final _count = TextEditingController(text: widget.was?.count?.toString() ?? '');
  late final _note = TextEditingController(text: widget.was?.note ?? '');
  late final _newcomers = TextEditingController(text: widget.was?.newcomers?.toString() ?? '');
  late final _decisions = TextEditingController(text: widget.was?.decisions?.toString() ?? '');
  late final _together = {...?widget.was?.together};

  @override
  void dispose() {
    _count.dispose();
    _note.dispose();
    _newcomers.dispose();
    _decisions.dispose();
    super.dispose();
  }

  /// A number of [field], null if left empty.
  int? _extra(TextEditingController field) => int.tryParse(field.text.trim());

  /// Whether [field] has more than the count: 新朋友 and 決志 are of those who came.
  bool _over(TextEditingController field) {
    final (n, count) = (_extra(field), _value);
    return n != null && count != null && n > count;
  }

  int? get _value => switch (int.tryParse(_count.text.trim())) {
    final n? when n >= 0 && n <= Limits.attendanceCount => n,
    _ => null,
  };

  Widget _extraFields(BuildContext context, List<(TextEditingController, String)> fields, L10n l10n) {
    Widget field((TextEditingController, String) f) => TextField(
      controller: f.$1,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
      decoration: InputDecoration(
        labelText: f.$2,
        errorText: _over(f.$1) ? l10n.attendanceExtrasOver : null,
        errorMaxLines: 2,
      ),
      onChanged: (_) => setState(() {}),
    );
    final stacked = MediaQuery.textScalerOf(context).scale(16) > 28;
    return stacked
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, f) in fields.indexed) ...[if (i > 0) const SizedBox(height: Space.s), field(f)],
            ],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, f) in fields.indexed) ...[
                if (i > 0) const SizedBox(width: Space.s),
                Expanded(child: field(f)),
              ],
            ],
          );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final count = _value;
    return UnsavedChanges(
      changed: () =>
          _count.text.trim() != (widget.was?.count?.toString() ?? '') ||
          _note.text.trim() != (widget.was?.note ?? '') ||
          _extra(_newcomers) != widget.was?.newcomers ||
          _extra(_decisions) != widget.was?.decisions ||
          !setEquals(_together, {...?widget.was?.together}),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetBar(
              title: l10n.attendanceFill,
              actions: [
                SecondaryButton(
                  label: l10n.save,
                  onPressed: count == null || _over(_newcomers) || _over(_decisions)
                      ? null
                      : () => Navigator.pop(
                          context,
                          AttendanceDay.count(
                            count,
                            note: _note.text.trim(),
                            together: [..._together],
                            newcomers: _extra(_newcomers),
                            decisions: _extra(_decisions),
                          ),
                        ),
                ),
              ],
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom + Space.l),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Space.m),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 這次沒聚會 by the date: below, the keyboard the
                          // count opens with covers it (2026-11-23).
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  widget.title,
                                  style: AppText.footnote.copyWith(color: AppColors.of(context).secondaryLabel),
                                ),
                              ),
                              // Met with nobody, then: those it named are cleared.
                              SecondaryButton(
                                label: l10n.attendanceNoMeeting,
                                onPressed: () => Navigator.pop(context, const AttendanceDay.none()),
                              ),
                            ],
                          ),
                          const SizedBox(height: Space.s),
                          TextField(
                            controller: _count,
                            autofocus: true,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(6),
                            ],
                            decoration: InputDecoration(labelText: l10n.attendanceCountField),
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: Space.s),
                          // 新朋友 and 決志: optional, of the count; side by side
                          // while they fit, one above the other at the largest
                          // type.
                          _extraFields(
                            context,
                            [
                              (_newcomers, l10n.attendanceNewcomersField),
                              (_decisions, l10n.attendanceDecisionsField),
                            ],
                            l10n,
                          ),
                        ],
                      ),
                    ),
                    // 聯合小組 (#93): the count is theirs too.
                    if (widget.others.isNotEmpty)
                      ListSection(
                        header: l10n.attendanceTogether,
                        children: [
                          for (final g in widget.others)
                            ListRow(
                              title: g.name,
                              selected: _together.contains(g.key),
                              onTap: () => setState(
                                () => _together.contains(g.key) ? _together.remove(g.key) : _together.add(g.key),
                              ),
                            ),
                        ],
                      )
                    else
                      const SizedBox(height: Space.s),
                    // The note last: what it says is for anyone to add. Lines
                    // of it, as a 小組's 代禱事項 are (2026-11-27); past 8 it
                    // scrolls in its box.
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Space.m),
                      child: TextField(
                        controller: _note,
                        minLines: 4,
                        maxLines: 8,
                        keyboardType: TextInputType.multiline,
                        textInputAction: TextInputAction.newline,
                        maxLength: TextLimits.attendanceNote,
                        buildCounter: nearLimitCounter,
                        decoration: InputDecoration(labelText: l10n.attendanceNote),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 回報人數 on 首頁, for admins and 行政: how many meetings of the week it
/// opens on are still 未填, or that today's is still to fill in, opening
/// it, named as the page it opens.
class AttendanceMissingRow extends ConsumerWidget {
  const AttendanceMissingRow({super.key});

  /// Whether it has anything to show.
  static bool shown(WidgetRef ref) => switch (ref.watch(attendanceHomeWeekProvider)) {
    final week? => week.missing > 0 || week.waiting,
    null => false,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final week = ref.watch(attendanceHomeWeekProvider);
    if (week == null || (week.missing == 0 && !week.waiting)) return const SizedBox.shrink();
    return ListSection(
      children: [
        ListRow(
          leading: const Icon(Symbols.groups_rounded),
          title: l10n.attendance,
          value: week.missing > 0 ? l10n.attendanceOverviewMissing(week.missing) : l10n.attendanceTodayWaiting,
          onTap: () => context.push('/me/attendance'),
        ),
      ],
    );
  }
}

/// 填寫人數 on 首頁: each meeting of the last two weeks of a group I lead,
/// or that asked me to fill theirs in, still waiting for its 人數.
class AttendanceDueCard extends ConsumerWidget {
  const AttendanceDueCard({super.key});

  /// Whether it has anything to show.
  static bool shown(WidgetRef ref) => ref.watch(attendanceDueProvider).isNotEmpty;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final due = ref.watch(attendanceDueProvider);
    final today = ref.watch(todayProvider);
    if (due.isEmpty) return const SizedBox.shrink();
    return ListSection(
      header: l10n.attendanceFill,
      children: [
        for (final d in due)
          ListRow(
            leading: const Icon(Symbols.groups_rounded),
            title: d.group.name,
            subtitle: dayLabel(l10n, d.day, today),
            onTap: () => fillAttendance(context, ref, d.group, d.day, null),
          ),
      ],
    );
  }
}

/// Who is always asked to fill in [group]'s 人數, by 身分 (Member.remindedAttendance): a
/// service's or a 事工's 負責人, a 小組's 小組長; a 其他聚會 has none.
List<Member> attendanceLeads(WidgetRef ref, ChurchGroup group) => [
  for (final m in ref.watch(membersProvider).value ?? const <Member>[])
    if (m.remindedAttendance.contains(group.key)) m,
]..sort((a, b) => a.name.compareTo(b.name));

/// The members [uids] name, in that order; one gone is left out.
List<Member> attendanceFillerMembers(WidgetRef ref, List<String> uids) {
  final byUid = {for (final m in ref.watch(membersProvider).value ?? const <Member>[]) m.uid: m};
  return [for (final u in uids) ?byUid[u]];
}

/// What 負責回報 holds: [people] by uid, and a service's 服事項目 [duties].
typedef _Fillers = ({List<String> people, List<String> duties});

/// 負責回報: anyone in the church ticked, besides [leads], who always are.
/// A service's 服事項目 ([roles]) can be ticked too: whoever is on one that
/// day fills in that day's.
/// Who is asked comes first, the leads fixed in; then the group's 同工,
/// whom it asks most; anyone else by searching. With no 同工 to the group
/// (a 其他聚會), or too few people to search, everyone else is listed after.
class _FillersSheet extends ConsumerStatefulWidget {
  const _FillersSheet({
    required this.group,
    required this.leads,
    required this.picked,
    required this.roles,
    required this.pickedRoles,
  });

  final AttendanceGroup group;
  final List<Member> leads;
  final List<String> picked;
  final List<String> roles;
  final List<String> pickedRoles;

  @override
  ConsumerState<_FillersSheet> createState() => _FillersSheetState();
}

class _FillersSheetState extends ConsumerState<_FillersSheet> {
  late final _picked = [...widget.picked];
  late final _pickedRoles = [...widget.pickedRoles];
  var _query = '';

  /// More than this many to pick from, and there is a search field.
  static const _searchFrom = 8;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final leads = {for (final m in widget.leads) m.uid};
    final everyone = [
      for (final m in ref.watch(membersProvider).value ?? const <Member>[])
        if (!leads.contains(m.uid)) m,
    ]..sort((a, b) => a.name.compareTo(b.name));
    final searches = everyone.length > _searchFrom;
    final staff = [
      for (final m in everyone)
        if (!widget.picked.contains(m.uid) && m.isIn(widget.group.group)) m,
    ];
    // Everyone else is listed too with too few to search, or no 同工 to list.
    final others = searches && staff.isNotEmpty
        ? const <Member>[]
        : [
            for (final m in everyone)
              if (!widget.picked.contains(m.uid) && !staff.contains(m)) m,
          ];
    // Asked when it opened, or ticked from a search: they stay, ticked or not.
    final asked = [
      for (final m in everyone)
        if (widget.picked.contains(m.uid) || _picked.contains(m.uid) && !staff.contains(m) && !others.contains(m)) m,
    ];
    final found = [
      for (final m in everyone)
        if (matchesSearch(m.name, _query)) m,
    ];
    final full = _picked.length >= Limits.attendanceFillers;
    final rolesFull = _pickedRoles.length >= Limits.attendanceFillerDuties;
    Widget row(Member m) => ListRow(
      title: m.name,
      selected: _picked.contains(m.uid),
      onTap: !_picked.contains(m.uid) && full
          ? null
          : () => setState(() => _picked.contains(m.uid) ? _picked.remove(m.uid) : _picked.add(m.uid)),
    );
    return UnsavedChanges(
      changed: () => !listEquals(_picked, widget.picked) || !listEquals(_pickedRoles, widget.pickedRoles),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetBar(
              title: l10n.attendanceFillers,
              actions: [
                SecondaryButton(
                  label: l10n.done,
                  onPressed: () => Navigator.pop<_Fillers>(context, (people: _picked, duties: _pickedRoles)),
                ),
              ],
            ),
            if (searches)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.m),
                child: SearchField(hint: l10n.searchMembers, onChanged: (q) => setState(() => _query = q.trim())),
              ),
            Expanded(
              child: ListView(
                children: [
                  if (_query.isNotEmpty)
                    ListSection(children: [for (final m in found) row(m)])
                  else ...[
                    if (widget.leads.isNotEmpty || asked.isNotEmpty)
                      ListSection(
                        children: [
                          for (final m in widget.leads)
                            ListRow(
                              title: m.name,
                              value: _leadOf(l10n, m),
                              selected: true,
                              dimmed: true,
                              chevron: false,
                            ),
                          for (final m in asked) row(m),
                        ],
                      ),
                    if (widget.roles.isNotEmpty)
                      ListSection(
                        header: l10n.templateDuties,
                        children: [
                          for (final role in widget.roles)
                            ListRow(
                              title: role,
                              selected: _pickedRoles.contains(role),
                              onTap: !_pickedRoles.contains(role) && rolesFull
                                  ? null
                                  : () => setState(
                                      () => _pickedRoles.contains(role)
                                          ? _pickedRoles.remove(role)
                                          : _pickedRoles.add(role),
                                    ),
                            ),
                        ],
                      ),
                    if (staff.isNotEmpty)
                      ListSection(
                        header: l10n.groupStaffTitle(widget.group.name),
                        children: [for (final m in staff) row(m)],
                      ),
                    if (others.isNotEmpty) ListSection(children: [for (final m in others) row(m)]),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _leadOf(L10n l10n, Member m) =>
      m.identities.any((i) => i is SmallGroupLead) ? l10n.identitySmallGroupLead : l10n.identityLead;
}

/// A 聚會時間 as a page says it: 每週五, 隔週五, 每月第 1、3 個週五, or
/// 未設定; a service's, every time it meets, on its [serviceWeekdays] and
/// its weeks ([serviceWeeks]): 每週日, 隔週三.
String meetingTimeLabel(L10n l10n, MeetingTime? time, {List<int>? serviceWeekdays, MeetingWeeks? serviceWeeks}) {
  if (serviceWeekdays != null) {
    final w = weekdaysLabel(l10n, serviceWeekdays);
    if (serviceWeeks == null) return l10n.meetsWeekly(w);
    return serviceWeeks.monthWeeks.isNotEmpty
        ? l10n.meetsMonthly(serviceWeeks.monthWeeks.join(l10n.listSeparator), w)
        : l10n.meetsBiweekly(w);
  }
  final weekday = time?.weekday;
  if (time == null || weekday == null) return l10n.meetsNotSet;
  final w = weekdayLabel(l10n, weekday);
  return switch (time) {
    MeetingTime(:final monthWeeks) when monthWeeks.isNotEmpty => l10n.meetsMonthly(
      monthWeeks.join(l10n.listSeparator),
      w,
    ),
    MeetingTime(every: 2) => l10n.meetsBiweekly(w),
    _ => l10n.meetsWeekly(w),
  };
}

/// When a 小組 meets, as its page says it: 每週五, 隔週五, or 未設定.
String smallGroupMeetsLabel(L10n l10n, SmallGroupDetails g) => meetingTimeLabel(l10n, g.time);

/// Picks [group]'s 聚會時間 and sets it (Member.schedules); a refusal is
/// said.
Future<void> changeMeetingTime(BuildContext context, WidgetRef ref, ChurchGroup group) async {
  final now = ref.read(meetingTimeProvider(group));
  final picked = await pickMeetingTime(context, time: now.time, today: ref.read(todayProvider));
  if (picked == null || !context.mounted) return;
  final l10n = L10n.of(context);
  try {
    await ref.read(meetingTimesProvider).set(group, picked.time);
  } catch (e) {
    if (context.mounted) showToast(context, saveErrorText(l10n, e));
  }
}

/// Picks a 小組's or a 其他聚會's 聚會時間: every week or every other, or
/// those weeks of each month, on which weekday, and, every other week, the
/// next day it meets. Null when cancelled.
Future<({MeetingTime? time})?> pickMeetingTime(
  BuildContext context, {
  required MeetingTime? time,
  required Day today,
}) => showAppSheet<({MeetingTime? time})>(
  context,
  builder: (_) => _MeetsSheet(time: time, today: today),
);

/// How a 聚會時間 repeats, as the sheet picks it.
enum _Repeat { weekly, biweekly, monthly }

class _MeetsSheet extends StatefulWidget {
  const _MeetsSheet({required this.time, required this.today});

  final MeetingTime? time;
  final Day today;

  @override
  State<_MeetsSheet> createState() => _MeetsSheetState();
}

class _MeetsSheetState extends State<_MeetsSheet> {
  late var _repeat = switch (widget.time) {
    MeetingTime(:final monthWeeks) when monthWeeks.isNotEmpty => _Repeat.monthly,
    MeetingTime(every: 2) => _Repeat.biweekly,
    _ => _Repeat.weekly,
  };
  late int? _weekday = widget.time?.weekday;

  /// The first day from today on it meets, on [weekday].
  Day _firstOn(int weekday) => widget.today.nextOnOrAfter(weekday);

  late final _weeks = {...?widget.time?.monthWeeks};

  /// Whether anything was tapped: only then may closing lose something.
  var _touched = false;

  @override
  void setState(VoidCallback fn) => super.setState(() {
    _touched = true;
    fn();
  });

  /// The next day it meets every other week, today or later: as it has
  /// met so far, or, on a day it did not meet on, the first such day.
  late Day? _next = switch ((widget.time?.startsOn, _weekday, widget.time?.every)) {
    (final start?, final w?, 2) when start.weekday == w => _upcoming(start, 2),
    _ => null,
  };

  /// The first of [start], [every] weeks apart, that is today or later.
  Day _upcoming(Day start, int every) {
    var d = start;
    while (d.isBefore(widget.today)) {
      d = d.addDays(7 * every);
    }
    return d;
  }

  /// The first day from today on that is the [weeks] of its month's [weekday].
  Day _firstMonthly(int weekday, Set<int> weeks) {
    var d = widget.today.nextOnOrAfter(weekday);
    while (!weeks.contains(weekOfMonth(d))) {
      d = d.addDays(7);
    }
    return d;
  }

  /// What was picked; null while it is not whole (no weekday, no week of
  /// the month).
  ({MeetingTime? time})? get _picked {
    final weekday = _weekday;
    if (weekday == null || (_repeat == _Repeat.monthly && _weeks.isEmpty)) return null;
    final had = widget.time;
    final first = _firstOn(weekday);
    // As it was while it still meets so: the weeks it met keep asking.
    bool same(MeetingTime t) =>
        had != null &&
        had.weekday == t.weekday &&
        had.every == t.every &&
        setEquals({...had.monthWeeks}, {...t.monthWeeks}) &&
        // (not from a day off its weekday: that one is picked again)
        (had.startsOn == null || (had.startsOn!.weekday == weekday && !had.startsOn!.isAfter(t.startsOn ?? first)));
    final MeetingTime picked = switch (_repeat) {
      _Repeat.monthly => MeetingTime(
        weekday: weekday,
        monthWeeks: [..._weeks]..sort(),
        startsOn: _firstMonthly(weekday, _weeks),
      ),
      _Repeat.biweekly => MeetingTime(
        weekday: weekday,
        every: 2,
        startsOn: _next != null && _next!.weekday == weekday ? _next : first,
      ),
      _ => MeetingTime(weekday: weekday, startsOn: first),
    };
    final kept = same(picked)
        ? MeetingTime(weekday: weekday, every: picked.every, monthWeeks: picked.monthWeeks, startsOn: had!.startsOn)
        : picked;
    return (time: kept);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final weekday = _weekday;
    final first = weekday == null ? null : _firstOn(weekday);
    final next = first == null ? null : (_next != null && _next!.weekday == weekday ? _next! : first);
    final picked = _picked;
    return UnsavedChanges(
      changed: () => _touched && picked?.time != widget.time,
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetBar(
              title: l10n.smallGroupMeets,
              actions: [
                SecondaryButton(
                  label: l10n.save,
                  onPressed: picked == null ? null : () => Navigator.pop(context, picked),
                ),
              ],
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
                        onSelectionChanged: (v) => setState(() => _repeat = v.first),
                      ),
                    ),
                    ListSection(
                      children: [
                        for (var w = 1; w <= 7; w++)
                          ListRow(
                            title: weekdayLabel(l10n, w),
                            selected: weekday == w,
                            onTap: () => setState(() {
                              _weekday = w;
                              _next = widget.today.nextOnOrAfter(w);
                            }),
                          ),
                      ],
                    ),
                    if (_repeat == _Repeat.biweekly && next != null)
                      ListSection(
                        children: [
                          ListRow(
                            title: l10n.nextMeeting,
                            value: dayLabel(l10n, next, widget.today),
                            // The week after, for one that meets the other week.
                            onTap: () => setState(() => _next = next == first ? first!.addDays(7) : first),
                          ),
                        ],
                      ),
                    if (_repeat == _Repeat.monthly && weekday != null)
                      ListSection(
                        children: [
                          for (var n = 1; n <= Limits.monthWeeks; n++)
                            ListRow(
                              title: l10n.meetsWeekOfMonth(n, weekdayLabel(l10n, weekday)),
                              selected: _weeks.contains(n),
                              onTap: () => setState(() => _weeks.contains(n) ? _weeks.remove(n) : _weeks.add(n)),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
