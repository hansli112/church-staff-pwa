import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/day.dart';
import '../domain/models.dart';
import 'attendance.dart';
import 'church_writes.dart';
import 'providers.dart';

/// A group's 聚會時間 as the church keeps it: a 小組's and a 其他聚會's on
/// it ([time]); a service's, every time it meets (serviceMeets), on its
/// weekdays ([serviceWeekdays]), and on its weeks when not every one
/// ([serviceWeeks]: every other, or some of each month). A 事工's on its
/// 回報人數 (AttendanceRecord.time, #74), for who reads it.
typedef GroupMeetingTime = ({MeetingTime? time, List<int>? serviceWeekdays, MeetingWeeks? serviceWeeks});

/// [GroupMeetingTime] of a group.
final meetingTimeProvider = Provider.autoDispose.family<GroupMeetingTime, ChurchGroup>(
  (ref, group) => switch (group) {
    SmallGroup(:final id) => (
      time: ref.watch(smallGroupsProvider).value?.byId(id)?.time,
      serviceWeekdays: null,
      serviceWeeks: null,
    ),
    GatheringGroup(:final id) => (
      time: ref.watch(gatheringsProvider).value?.where((g) => g.id == id).firstOrNull?.time,
      serviceWeekdays: null,
      serviceWeeks: null,
    ),
    ServiceGroup(:final id) => switch (ref.watch(servicesProvider).value?.byId(id)) {
      final s => (
        time: null,
        serviceWeekdays: s?.weekdays,
        serviceWeeks: s != null && s.repeats ? s.weeks : null,
      ),
    },
    MinistryGroup() => (
      time: ref.watch(attendanceProvider(group.key)).value?.time,
      serviceWeekdays: null,
      serviceWeeks: null,
    ),
  },
);

/// Setting a group's 聚會時間, wherever the church keeps it; who may is
/// Member.schedules.
class MeetingTimes {
  MeetingTimes(this._ref);

  final Ref _ref;

  /// Sets a 小組's, a 其他聚會's or a 事工's 聚會時間 to [time], null for
  /// not set.
  /// Nothing is written when it is so already.
  Future<void> set(ChurchGroup group, MeetingTime? time) async {
    switch (group) {
      case SmallGroup(:final id):
        final small = _ref.read(smallGroupsProvider).value?.byId(id);
        final next = time ?? const MeetingTime();
        if (small == null || small.time == next) return;
        await _ref.read(churchWritesProvider).smallGroup(small, small.withTime(next)).done;
      case GatheringGroup(:final id):
        final gathering = _ref.read(gatheringsProvider).value?.where((g) => g.id == id).firstOrNull;
        final next = time ?? const MeetingTime();
        if (gathering == null || gathering.time == next) return;
        await _ref.churchData.attendance.saveGathering(gathering.copyWith(time: next));
      case ServiceGroup():
        throw ArgumentError.value(group, 'group', "a service's is when it meets, set on the service");
      case MinistryGroup():
        final next = time ?? const MeetingTime();
        if (_ref.read(attendanceProvider(group.key)).value?.time == next) return;
        await _ref.churchData.attendance.saveMeetingTime(group.key, next);
    }
  }
}

/// [MeetingTimes] of the current church.
final meetingTimesProvider = Provider<MeetingTimes>(MeetingTimes.new);
