import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/day.dart';
import '../domain/event_roster.dart';
import '../domain/models.dart';
import '../domain/roster_edit.dart';
import '../domain/schedule.dart';
import 'providers.dart';

/// What a service's day shows (RosterDayScreen): its [roster], and what I
/// may change on it.
@immutable
class RosterDay {
  const RosterDay({
    required this.roster,
    required this.past,
    required this.arranges,
    required this.addable,
    this.addsOwn = false,
    this.ownDuties = const [],
  });

  /// The roster shown: saved, or the one it starts from.
  final Roster roster;

  /// A day gone by: only looked at, by everyone, so nobody is told of
  /// changes to it.
  final bool past;

  /// What I arrange on it (a 事工's 負責人 only the duties it leads, #82).
  final Arranges arranges;

  /// The service's duties I may add to it.
  final List<String> addable;

  /// Whether I may add a duty of my own to this day, and lead it: a 事工's
  /// 負責人 who does not arrange the whole of it (those who do add duties as
  /// they always could), on a day ahead.
  final bool addsOwn;

  /// The duties the church has used, for [addsOwn] to pick from: not on the
  /// day, nor any of its service's own.
  final List<String> ownDuties;

  /// Whether I change anything on it: a day ahead I arrange some of.
  bool get canEdit => !past && arranges.any;

  /// Whether I change the whole day: its 特別活動, and any duty typed in.
  bool get wholeDay => arranges.all;
}

/// [RosterDay] of a service (its ID) on a day; null when the church has no
/// such service. A day ahead is the one saved, or the service's duties
/// when none is, once the saved ones are read; a day gone by, as it was saved, from the list when it is
/// there or else read, and with no duties when nobody was arranged on it.
final rosterDayProvider = Provider.autoDispose.family<AsyncValue<RosterDay>?, (String, Day)>((ref, key) {
  final (serviceType, day) = key;
  final service = ref.watch(servicesProvider.select((s) => s.value?.byId(serviceType)));
  if (service == null) return null;
  final past = day.isBefore(ref.watch(todayProvider));

  /// The roster shown: saved, or the one it starts from.
  final Roster roster;
  if (past) {
    final listed = ref.watch(
      earlierRostersProvider(serviceType).select((e) => e.rosters.where((r) => r.day == day).firstOrNull),
    );
    if (listed != null) {
      roster = listed;
    } else {
      final saved = ref.watch(pastRosterProvider((serviceType, day)));
      if (!saved.hasValue) {
        return saved.hasError ? AsyncError(saved.error!, saved.stackTrace ?? StackTrace.current) : const AsyncLoading();
      }
      roster = saved.value ?? Roster(type: serviceType, day: day);
    }
  } else {
    // Not the service's empty duties until the saved ones are read: that
    // would say nobody serves.
    final saved = ref.watch(serviceRostersProvider(serviceType));
    if (!saved.hasValue) {
      return saved.hasError ? AsyncError(saved.error!, saved.stackTrace ?? StackTrace.current) : const AsyncLoading();
    }
    roster = saved.requireValue.where((r) => r.day == day).firstOrNull ?? draftRoster(service, day);
  }
  final arranges = ref.watch(arrangesProvider(serviceType));
  final addsOwn =
      !past &&
      !arranges.all &&
      !roster.noService &&
      ref.watch(meProvider.select((m) => m.value?.leadMinistries.isNotEmpty ?? false));
  final taken = {for (final d in roster.duties) d.role, ...service.duties};
  return AsyncData(
    RosterDay(
      roster: roster,
      past: past,
      arranges: arranges,
      addable: addableDuties(roster, service.duties, arranges),
      addsOwn: addsOwn,
      ownDuties: addsOwn
          ? [
              for (final d in eventDutySuggestions(ref.watch(servicesProvider).value?.services ?? const []))
                if (!taken.contains(d)) d,
            ]
          : const [],
    ),
  );
});

/// The day a service's day page was last turned to (‹ › or a swipe), for
/// 安排服事 to come back on its month; null until one is.
class DayPageShown extends Notifier<Day?> {
  DayPageShown(this.serviceType);

  final String serviceType;

  @override
  Day? build() => null;

  void show(Day day) => state = day;
}

final dayPageShownProvider = NotifierProvider.family<DayPageShown, Day?, String>(DayPageShown.new);
