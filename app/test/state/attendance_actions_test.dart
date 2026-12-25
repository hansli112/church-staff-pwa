import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/move_meeting.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/state/attendance.dart';
import 'package:martha/state/attendance_actions.dart';
import 'package:martha/state/church_writes.dart';
import 'package:martha/state/providers.dart';
import 'package:martha/state/session.dart';

import '../support/harness.dart';
import '../support/seed.dart';
import '../support/telemetry.dart';

// 人數統計's writes (#104c): what the 人數 page and 人數總覽 ask, without a
// screen. 喜樂小組 and 平安小組 of 主日崇拜 meet on Fridays; it is Sunday
// 10/4 evening, 人數統計 on since 10/1.

const _joy = SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday', weekday: DateTime.friday);
const _peace = SmallGroupDetails(id: 'peace', name: '平安小組', service: 'sunday', weekday: DateTime.friday);

final _friday = Day(2026, 10, 9);

DateTime _evening() => ChurchTimeZone.taipei.instantOf(DateTime.utc(2026, 10, 4, 21, 30));

/// [leads]: the 小組 hao leads.
MemoryBackend _church({List<String> leads = const ['joy', 'peace'], Member? as}) {
  final b = seededChurch(as: as ?? staffHao, clock: _evening);
  b.churches['grace'] = b.churches['grace']!.copyWith(attendanceSince: () => Day(2026, 10, 1));
  b.smallGroups['grace'] = {'joy': _joy, 'peace': _peace};
  b.members['grace']!['hao'] = staffHao.withIdentities([for (final l in leads) SmallGroupLead(l)]);
  return b;
}

Future<(ProviderContainer, AttendanceActions)> _open(MemoryBackend b, {RecordingTelemetry? telemetry}) async {
  final container = ProviderContainer(
    overrides: [
      ...await testOverrides(b),
      if (telemetry != null) telemetryProvider.overrideWithValue(telemetry),
    ],
  );
  addTearDown(container.dispose);
  container.listen(appStageProvider, (_, _) {});
  container.listen(churchProvider, (_, _) {});
  container.listen(smallGroupsProvider, (_, _) {});
  container.listen(meProvider, (_, _) {});
  container.listen(myFillsProvider, (_, _) {});
  container.listen(attendanceGroupsProvider, (_, _) {});
  for (final g in [_joy.group, _peace.group]) {
    container.listen(fillsAttendanceProvider(g), (_, _) {});
  }
  await pumpEventQueue();
  return (container, container.read(attendanceActionsProvider));
}

/// The group [key] names, as 人數總覽 lists it.
AttendanceGroup _group(ProviderContainer c, String key) =>
    c.read(attendanceGroupsProvider)!.firstWhere((g) => g.group.key == key);

AttendanceRecord _record(MemoryBackend b, String key) => b.attendance['grace']?[key] ?? const AttendanceRecord();

void main() {
  test("a 事工's first 聚會時間 kept as I go to another church: its 人數統計 comes on there, not here", () async {
    const media = MinistrySettings(
      ministries: [Ministry(id: 'media', name: '多媒體')],
      ids: ['media'],
    );
    const group = MinistryGroup('media');
    final off = [AttendancePause.off(Day(2026, 10, 1))];
    final b = seededChurch(id: 'north', clock: _evening);
    seededChurch(into: b, clock: _evening);
    for (final id in ['grace', 'north']) {
      b.churches[id] = b.churches[id]!.copyWith(attendanceSince: () => Day(2026, 10, 1));
      b.ministries[id] = media;
      b.attendance[id] = {group.key: AttendanceRecord(pauses: off)};
    }
    final (container, actions) = await _open(b);
    container.read(selectedChurchProvider.notifier).select('grace');
    container.listen(attendanceProvider(group.key), (_, _) {});
    await pumpEventQueue();
    final record = container.read(attendanceProvider(group.key)).value!;

    final held = b.writeHeld = Completer<void>();
    final turned = actions.turn(group, record, on: true, picked: const MeetingTime(weekday: DateTime.friday));
    container.read(selectedChurchProvider.notifier).select('north');
    held.complete();
    await turned;
    expect(b.attendance['north']![group.key]!.pauses, off);
    expect(b.attendance['grace']![group.key]!.pauseOn(Day(2026, 10, 4)), isNull);
  });

  test('a 小組 offers the others of its service meeting that day, and warms up the backend', () async {
    final b = _church();
    final (c, actions) = await _open(b);
    final options = await actions.togetherOptions(_group(c, 'small:joy'), _friday);
    expect(options, [(key: 'small:peace', name: '平安小組')]);
    expect(b.warmedUp, contains(WarmUp.attendanceTogether));
  });

  test('one already together warms up though none is left to offer, and a day it does not meet offers none', () async {
    final b = _church();
    final (c, actions) = await _open(b);
    final none = await actions.togetherOptions(
      _group(c, 'small:joy'),
      Day(2026, 10, 10),
      was: const AttendanceDay.count(5),
    );
    expect(none, isEmpty);
    expect(b.warmedUp, isEmpty);
    await actions.togetherOptions(
      _group(c, 'small:joy'),
      Day(2026, 10, 10),
      was: const AttendanceDay.count(5, together: ['small:peace']),
    );
    expect(b.warmedUp, [WarmUp.attendanceTogether]);
  });

  test('a service offers no one to fill in together', () async {
    final b = _church();
    final (c, actions) = await _open(b);
    expect(await actions.togetherOptions(_group(c, 'service:sunday'), Day(2026, 10, 11)), isEmpty);
  });

  test('a meeting moved off that day is not offered, where its record is readable', () async {
    final b = _church();
    b.attendance['grace'] = {
      'small:peace': AttendanceRecord(moves: {_friday: Day(2026, 10, 10)}),
    };
    final (c, actions) = await _open(b);
    expect(await actions.togetherOptions(_group(c, 'small:joy'), _friday), isEmpty);
  });

  test("another 小組's moves not readable count as none: it is still offered", () async {
    final b = _church(leads: ['joy']);
    b.attendance['grace'] = {
      'small:peace': AttendanceRecord(moves: {_friday: Day(2026, 10, 10)}),
    };
    final (c, actions) = await _open(b);
    expect(await actions.togetherOptions(_group(c, 'small:joy'), _friday), [(key: 'small:peace', name: '平安小組')]);
  });

  test('filling in together writes the others too; plain fills in only its own, and each is counted', () async {
    final b = _church();
    final telemetry = RecordingTelemetry();
    final (c, actions) = await _open(b, telemetry: telemetry);
    await actions.fill(_group(c, 'small:joy'), _friday, const AttendanceDay.count(30, together: ['small:peace']));
    expect(_record(b, 'small:joy').days[_friday], const AttendanceDay.count(30, together: ['small:peace']));
    expect(_record(b, 'small:peace').days[_friday], const AttendanceDay.joined('small:joy'));
    expect(telemetry.named('attendance_report'), hasLength(1));

    await actions.fill(_group(c, 'small:joy'), Day(2026, 10, 2), const AttendanceDay.count(8));
    expect(_record(b, 'small:joy').days[Day(2026, 10, 2)], const AttendanceDay.count(8));
    expect(_record(b, 'small:peace').days.containsKey(Day(2026, 10, 2)), isFalse);
    expect(telemetry.named('attendance_report'), hasLength(2));
  });

  test('one that was together and is now alone still goes together, clearing the other', () async {
    final b = _church();
    final (c, actions) = await _open(b);
    const was = AttendanceDay.count(30, together: ['small:peace']);
    await actions.fill(_group(c, 'small:joy'), _friday, was);
    await actions.fill(_group(c, 'small:joy'), _friday, const AttendanceDay.count(25), was: was);
    expect(_record(b, 'small:joy').days[_friday], const AttendanceDay.count(25));
    expect(_record(b, 'small:peace').days.containsKey(_friday), isFalse, reason: 'no longer met with');
  });

  test('a failed write is not counted', () async {
    final b = _church();
    b.attendance['grace'] = {
      'small:peace': AttendanceRecord(days: {_friday: const AttendanceDay.count(12)}),
    };
    final telemetry = RecordingTelemetry();
    final (c, actions) = await _open(b, telemetry: telemetry);
    await expectLater(
      actions.fill(_group(c, 'small:joy'), _friday, const AttendanceDay.count(30, together: ['small:peace'])),
      throwsA(isA<CloudException>()),
    );
    expect(telemetry.named('attendance_report'), isEmpty);
  });

  test('a meeting moved to another day is refused on a day it meets, and moves back with 復原', () async {
    final b = _church();
    final (c, actions) = await _open(b);
    const record = AttendanceRecord();
    expect(actions.moveRefused(_group(c, 'small:joy'), record, _friday, Day(2026, 10, 16)), MoveRefused.taken);
    expect(actions.moveRefused(_group(c, 'small:joy'), record, _friday, Day(2026, 10, 3)), MoveRefused.day);
    expect(actions.moveRefused(_group(c, 'small:joy'), record, _friday, Day(2026, 10, 10)), isNull);
    expect(actions.movable(_group(c, 'small:joy'), record), contains(_friday));

    final write = actions.moveMeeting(_group(c, 'small:joy'), record, _friday, Day(2026, 10, 10));
    await write.done;
    expect(_record(b, 'small:joy').moves, {_friday: Day(2026, 10, 10)});
    await write.undo();
    expect(_record(b, 'small:joy').moves, isEmpty);
  });

  test('改回 takes the move away, and 復原 puts it back', () async {
    final b = _church();
    final moved = AttendanceRecord(moves: {_friday: Day(2026, 10, 10)});
    b.attendance['grace'] = {'small:joy': moved};
    final (c, actions) = await _open(b);
    final write = actions.moveBack(_group(c, 'small:joy'), moved, _friday);
    await write.done;
    expect(_record(b, 'small:joy').moves, isEmpty);
    await write.undo();
    expect(_record(b, 'small:joy').moves, {_friday: Day(2026, 10, 10)});
  });

  group('another meeting of the group moved by someone else meanwhile', () {
    final nextFriday = Day(2026, 10, 16);
    final theirs = {nextFriday: Day(2026, 10, 17)};
    final conflict = throwsA(isA<CloudException>().having((e) => e.code, 'code', CloudErrorCode.conflict));

    test('改到別天 tried again as it was shown is refused, theirs kept', () async {
      final b = _church();
      final (c, actions) = await _open(b);
      final group = _group(c, 'small:joy');
      ChurchWrite write() => actions.moveMeeting(group, const AttendanceRecord(), _friday, Day(2026, 10, 10));
      b.failNextWrite = const CloudException(CloudErrorCode.unavailable);
      await expectLater(write().done, throwsA(isA<CloudException>()));
      b.attendance['grace'] = {'small:joy': AttendanceRecord(moves: theirs)};
      await expectLater(write().done, conflict);
      expect(_record(b, 'small:joy').moves, theirs);
    });

    test('復原 is refused, theirs kept', () async {
      final b = _church();
      final (c, actions) = await _open(b);
      final write = actions.moveMeeting(
        _group(c, 'small:joy'),
        const AttendanceRecord(),
        _friday,
        Day(2026, 10, 10),
      );
      await write.done;
      final both = {..._record(b, 'small:joy').moves, ...theirs};
      b.attendance['grace'] = {'small:joy': AttendanceRecord(moves: both)};
      await expectLater(write.undo(), conflict);
      expect(_record(b, 'small:joy').moves, both);
    });
  });

  test('改到別天 tried again once it was saved, its answer lost, is saved', () async {
    final b = _church();
    final (c, actions) = await _open(b);
    final group = _group(c, 'small:joy');
    await actions.moveMeeting(group, const AttendanceRecord(), _friday, Day(2026, 10, 10)).done;
    await actions.moveMeeting(group, const AttendanceRecord(), _friday, Day(2026, 10, 10)).done;
    expect(_record(b, 'small:joy').moves, {_friday: Day(2026, 10, 10)});
  });

  group('改到別天 twice, the first not saved', () {
    final nextFriday = Day(2026, 10, 16);
    final unavailable = throwsA(isA<CloudException>().having((e) => e.code, 'code', CloudErrorCode.unavailable));

    final noRetry = throwsA(
      isA<CloudException>()
          .having((e) => e.code, 'code', CloudErrorCode.unavailable)
          .having((e) => e.canRetry, 'canRetry', isFalse),
    );

    test('the second, made over it, fails as it did, and never could be saved: nobody else moved anything', () async {
      final b = _church();
      final (c, actions) = await _open(b);
      final group = _group(c, 'small:joy');
      c.listen(attendanceProvider('small:joy'), (_, _) {});
      await pumpEventQueue();
      AttendanceRecord shown() => c.read(attendanceProvider('small:joy')).value!;

      final held = b.writeHeld = Completer<void>();
      b.failNextWrite = const CloudException(CloudErrorCode.unavailable);
      final first = expectLater(actions.moveMeeting(group, shown(), _friday, Day(2026, 10, 10)).done, unavailable);
      await pumpEventQueue();
      final over = shown();
      expect(over.moves, isNotEmpty, reason: 'the first shows already');
      final second = expectLater(actions.moveMeeting(group, over, nextFriday, Day(2026, 10, 17)).done, noRetry);
      b.writeHeld = null;
      held.complete();
      await (first, second).wait;
      // Picked while the first showed, sent once it had failed.
      await expectLater(actions.moveMeeting(group, over, nextFriday, Day(2026, 10, 17)).done, noRetry);
      expect(_record(b, 'small:joy').moves, isEmpty);
    });

    test('the second is saved when the first was after all, its answer lost', () async {
      final b = _church();
      final (c, actions) = await _open(b);
      final group = _group(c, 'small:joy');
      final moved = {_friday: Day(2026, 10, 10)};
      b.failNextWrite = const CloudException(CloudErrorCode.unavailable);
      await expectLater(
        actions.moveMeeting(group, const AttendanceRecord(), _friday, Day(2026, 10, 10)).done,
        unavailable,
      );
      b.attendance['grace'] = {'small:joy': AttendanceRecord(moves: moved)};
      await actions.moveMeeting(group, AttendanceRecord(moves: moved), nextFriday, Day(2026, 10, 17)).done;
      expect(_record(b, 'small:joy').moves, {...moved, nextFriday: Day(2026, 10, 17)});
    });
  });

  test('a 事工 with no 聚會時間 stays off until one is picked', () async {
    final b = _church(as: pastor);
    final (c, actions) = await _open(b);
    const worship = MinistryGroup('worship');
    const off = AttendanceRecord();
    expect(actions.turnNeedsTime(worship, off, on: true), isTrue);
    expect(actions.turnNeedsTime(worship, off, on: false), isFalse);
    await actions.turn(worship, off, on: true);
    expect(_record(b, 'ministry:worship').pauses, isEmpty);
    expect(_record(b, 'ministry:worship').time, isNull);

    const sunday = MeetingTime(weekday: DateTime.sunday);
    await actions.turn(worship, off, on: true, picked: sunday);
    expect(_record(b, 'ministry:worship').time, sunday);
  });

  test('a group turned off and on again goes by its pauses, keeping its 聚會時間', () async {
    final b = _church(as: pastor);
    const worship = MinistryGroup('worship');
    const time = MeetingTime(weekday: DateTime.sunday);
    b.attendance['grace'] = {'ministry:worship': const AttendanceRecord(time: time)};
    final (c, actions) = await _open(b);
    await actions.turn(worship, _record(b, 'ministry:worship'), on: false);
    final off = _record(b, 'ministry:worship');
    expect(off.pauseOn(Day(2026, 10, 4)), isNotNull);
    expect(off.time, time);
    await actions.turn(worship, off, on: true);
    expect(_record(b, 'ministry:worship').pauseOn(Day(2026, 10, 4)), isNull);
    expect(_record(b, 'ministry:worship').time, time);
  });

  test('fillers, renaming and deleting a 其他聚會, and its 復原', () async {
    final b = _church(as: pastor);
    b.gatherings['grace'] = {'prayer': const Gathering(id: 'prayer', name: '禱告會')};
    final (c, actions) = await _open(b);
    await actions.saveFillers(const SmallGroup('joy', service: 'sunday'), ['hao']);
    expect(_record(b, 'small:joy').fillers, ['hao']);

    await actions.renameGathering(const Gathering(id: 'prayer', name: '禱告會'), '早禱會');
    expect(b.gatherings['grace']!['prayer']!.name, '早禱會');

    final write = actions.deleteGathering(b.gatherings['grace']!['prayer']!);
    await write.done;
    expect(b.gatherings['grace'], isEmpty);
    await write.undo();
    expect(b.gatherings['grace']!.values.map((g) => g.name), ['早禱會']);
  });

  group('提醒 a week', () {
    final sunday = Day(2026, 9, 27);
    final thursday = Day(2026, 10, 1);
    final friday = Day(2026, 10, 2);
    const meal = Gathering(
      id: 'meal',
      name: '長者共餐',
      time: MeetingTime(weekday: DateTime.thursday),
    );

    AttendanceRow row(ProviderContainer c, String key, Day? day, {AttendanceDay? value, bool off = false}) =>
        (group: _group(c, key), day: day, value: value, next: null, nobodyOn: const [], off: off);

    MemoryBackend church({Member? as}) {
      final b = _church(as: as);
      b.gatherings['grace'] = {'meal': meal};
      return b;
    }

    test("asks each group's latest 未填 meeting, not today's, filled or off; each told is sent", () async {
      final b = church(as: pastor);
      final (c, actions) = await _open(b);
      final week = AttendanceWeek(sunday, [
        row(c, 'small:joy', friday),
        row(c, 'small:peace', friday, value: const AttendanceDay.count(9)),
        row(c, 'service:sunday', Day(2026, 10, 4)),
        row(c, 'service:sunday', sunday, off: true),
      ], today: Day(2026, 10, 4));
      final outcome = await actions.remind(week);
      expect(outcome.sent, isTrue);
      expect(outcome.nobody, isEmpty);
      expect(outcome.failed, isEmpty);
      expect(outcome.setup, isNull);
      expect(b.attendanceReminders['grace']!.keys, ['small:joy']);
      expect(b.attendanceReminders['grace']!['small:joy']!.told, ['hao']);
    });

    test('of two 未填 meetings in a group, only the later is asked about', () async {
      final b = church(as: pastor);
      final (c, actions) = await _open(b);
      final week = AttendanceWeek(sunday, [
        row(c, 'small:joy', friday),
        row(c, 'small:joy', thursday),
      ], today: Day(2026, 10, 4));
      final outcome = await actions.remind(week);
      expect(outcome.sent, isTrue);
      expect(b.attendanceReminders['grace']!['small:joy']!.day, Day(2026, 10, 2));
    });

    test('a group with nobody to ask by name is named, and with only it, is the one to set up', () async {
      final b = church(as: pastor);
      final (c, actions) = await _open(b);
      final week = AttendanceWeek(sunday, [row(c, 'gathering:meal', thursday)], today: Day(2026, 10, 4));
      final outcome = await actions.remind(week);
      expect(outcome.sent, isFalse);
      expect(outcome.nobody.map((n) => n.name), ['長者共餐']);
      expect(outcome.setup?.group, const GatheringGroup('meal'));
    });

    test('one already reminded today does not stop the rest, and is said to have failed', () async {
      final b = church(as: pastor);
      b.attendanceReminders['grace'] = {
        'small:peace': (on: Day(2026, 10, 4), day: friday, told: const ['hao']),
      };
      final (c, actions) = await _open(b);
      final week = AttendanceWeek(sunday, [
        row(c, 'small:joy', friday),
        row(c, 'small:peace', friday),
        row(c, 'gathering:meal', thursday),
      ], today: Day(2026, 10, 4));
      final outcome = await actions.remind(week);
      expect(outcome.sent, isTrue);
      expect(outcome.failed, [isA<CloudException>()]);
      expect(outcome.nobody.map((n) => n.name), ['長者共餐']);
      expect(outcome.setup?.group, const GatheringGroup('meal'));
    });

    test('a failure with none sent sets nothing up; only the groups I fill in are asked', () async {
      final b = church(as: pastor);
      b.attendanceReminders['grace'] = {
        'small:peace': (on: Day(2026, 10, 4), day: friday, told: const ['hao']),
      };
      final (c, actions) = await _open(b);
      final failed = await actions.remind(
        AttendanceWeek(sunday, [
          row(c, 'small:peace', friday),
          row(c, 'gathering:meal', thursday),
        ], today: Day(2026, 10, 4)),
      );
      expect(failed.sent, isFalse);
      expect(failed.failed, hasLength(1));
      expect(failed.setup, isNull);

      final lead = church(as: staffHao);
      final (c2, leads) = await _open(lead);
      final none = await leads.remind(
        AttendanceWeek(sunday, [row(c2, 'gathering:meal', thursday)], today: Day(2026, 10, 4)),
      );
      expect(none.sent, isFalse);
      expect(none.nobody, isEmpty);
      expect(none.failed, isEmpty);
      expect(lead.attendanceReminders['grace'], isNull);
    });
  });
}
