import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/day.dart';
import '../domain/export.dart';
import '../domain/models.dart';
import '../domain/offering.dart';
import '../domain/stats_period.dart';
import 'attendance.dart';
import 'providers.dart';
import 'read.dart';

/// 奉獻統計 (#135): the types, the currency and who sees, read by every
/// member; null until an admin sets them.
final offeringSettingsProvider = StreamProvider.autoDispose<OfferingSettings?>((ref) {
  final on = ref.watch(churchProvider.select((c) => c.value?.offeringSince != null));
  return on ? openChurch(ref).offering.settings() : Stream.value(null);
});

/// Whether I see the amounts of any service (Member.seesAnyOffering).
final seesOfferingProvider = Provider.autoDispose<bool>((ref) {
  final me = ref.watch(meProvider).value;
  final access = ref.watch(offeringSettingsProvider.select((s) => s.value?.access)) ?? const OfferingAccess();
  final current = ref.watch(currentServiceIdsProvider);
  return me != null && me.seesAnyOffering(access, current);
});

/// Whether I see the amounts of service [serviceId] (Member.seesOffering).
final seesOfferingOfProvider = Provider.autoDispose.family<bool, String>((ref, serviceId) {
  final me = ref.watch(meProvider).value;
  final access = ref.watch(offeringSettingsProvider.select((s) => s.value?.access)) ?? const OfferingAccess();
  return me != null && me.seesOffering(access, serviceId);
});

/// Who fills in service [key]'s. One that cannot be read is an error, never
/// nobody: 負責回報 saved over it would take them all off.
final offeringFillersProvider = StreamProvider.autoDispose.family<List<String>, String>(
  (ref, key) => openChurch(ref).offering.fillers(key),
);

/// When service [key]'s own 奉獻統計 was off (#282). Not read is never taken
/// for never off: its days would be asked again, its switch written over.
final offeringPausesProvider = StreamProvider.autoDispose.family<List<AttendancePause>, String>(
  (ref, key) => openChurch(ref).offering.pauses(key),
);

/// The days of service [key] filled in, from [from] on, with no amount.
final offeringFilledProvider = StreamProvider.autoDispose.family<Map<Day, OfferingFilled>, (String, Day)>(
  (ref, a) => openChurch(ref).offering.filled(a.$1, from: a.$2),
);

/// The amounts of service [key]'s days, from [from] on; only while I see them.
final offeringDaysProvider = StreamProvider.autoDispose.family<Map<Day, OfferingDay>, (String, Day)>((ref, a) {
  if (!ref.watch(seesOfferingOfProvider(ChurchGroup.parse(a.$1)!.id))) return Stream.value(const {});
  return openChurch(ref).offering.days(a.$1, from: a.$2);
});

/// The services whose offerings I may fill in or see: those whose amounts
/// I see, all for 行政, else those that name me. Empty while it is off.
final offeringServicesProvider = Provider.autoDispose<List<Service>>((ref) {
  if (ref.watch(churchProvider.select((c) => c.value?.offeringSince)) == null) return const [];
  final services = ref.watch(servicesProvider).value?.services ?? const <Service>[];
  // 行政 fills in without seeing the amounts, whether the church lets them see or not.
  if (ref.watch(meProvider).value?.inGroup(Group.rosterEditors) ?? false) return services;
  final me = ref.watch(uidProvider);
  return [
    for (final s in services)
      if (ref.watch(seesOfferingOfProvider(s.id)) ||
          (ref.watch(offeringFillersProvider(ServiceGroup(s.id).key)).value?.contains(me) ?? false))
        s,
  ];
});

/// Whether I turn service [serviceId]'s 奉獻統計 off and on
/// (Member.switchesOffering).
final switchesOfferingProvider = Provider.autoDispose.family<bool, String>((ref, serviceId) {
  final me = ref.watch(meProvider).value;
  final access = ref.watch(offeringSettingsProvider.select((s) => s.value?.access)) ?? const OfferingAccess();
  return me != null && me.switchesOffering(access, serviceId);
});

/// Whether I oversee service [serviceId]'s 奉獻: see its amounts, or am an
/// admin or 行政, who may see whether it is filled in as far back as anyone
/// and ask its 負責回報 for it.
final offeringOverseesProvider = Provider.autoDispose.family<bool, String>(
  (ref, serviceId) =>
      ref.watch(meProvider.select((m) => m.value?.overseesAttendance ?? false)) ||
      ref.watch(seesOfferingOfProvider(serviceId)),
);

/// The first day 奉獻統計 reads of service [serviceId] for me: as far back as
/// a page lists for who oversee it ([attendanceFrom], one query for all of
/// them); for who merely fill in, the days they may.
final offeringFromProvider = Provider.autoDispose.family<Day, String>((ref, serviceId) {
  final today = ref.watch(todayProvider);
  return ref.watch(offeringOverseesProvider(serviceId)) ? attendanceFrom(today) : today.addDays(1 - offeringFillerDays);
});

/// Which of service [serviceId]'s days are filled in, as far back as I am
/// listed them.
final offeringFilledDaysProvider = Provider.autoDispose.family<AsyncValue<Map<Day, OfferingFilled>>, String>(
  (ref, serviceId) =>
      ref.watch(offeringFilledProvider((ServiceGroup(serviceId).key, ref.watch(offeringFromProvider(serviceId))))),
);

/// The amounts of service [serviceId], as far back as I am listed them.
final offeringAmountsProvider = Provider.autoDispose.family<AsyncValue<Map<Day, OfferingDay>>, String>(
  (ref, serviceId) =>
      ref.watch(offeringDaysProvider((ServiceGroup(serviceId).key, ref.watch(offeringFromProvider(serviceId))))),
);

/// The days service [serviceId] met, from today back as far as I may see
/// them, latest first, and so asked for its 奉獻 ([offeringAsked]). None
/// while 奉獻統計 is off, and none from when its own was ([offeringPausesProvider]).
/// Null until what it is made of is read: the groups and the time it meets,
/// who sees the amounts, when it was off and what is filled in; null too
/// when those cannot be read, not to take what is filled in for 未填.
final offeringMeetingsProvider = Provider.autoDispose.family<List<Day>?, String>((ref, serviceId) {
  final church = ref.watch(churchProvider);
  final since = church.value?.offeringSince;
  if (since == null) return isRead(church) ? const [] : null;
  final meState = ref.watch(meProvider);
  final settings = ref.watch(offeringSettingsProvider);
  final groups = ref.watch(attendanceGroupsProvider);
  final time = ref.watch(attendanceProvider(ServiceGroup(serviceId).key));
  final filled = ref.watch(offeringFilledDaysProvider(serviceId));
  if (!isRead(meState) || !isRead(settings) || groups == null) return null;
  final group = groups.where((g) => g.group == ServiceGroup(serviceId)).firstOrNull;
  if (group == null) return const [];
  final pauses = ref.watch(offeringPausesProvider(ServiceGroup(serviceId).key));
  if (!isRead(time) || !filled.hasValue || filled.isReloading || !pauses.hasValue || pauses.isReloading) return null;
  return offeringAsked(
    meetsOn: (day) => group.meetsOn(day, time: time.value?.time),
    since: since,
    today: ref.watch(todayProvider),
    oversees: ref.watch(offeringOverseesProvider(serviceId)),
    me: ref.watch(uidProvider) ?? '',
    filled: filled.value!,
    pauses: pauses.value!,
  );
});

final _pausesOf = Provider.autoDispose.family<AsyncValue<List<AttendancePause>>, String>(
  (ref, serviceId) => ref.watch(offeringPausesProvider(ServiceGroup(serviceId).key)),
);

bool _unreadable(AsyncValue<Object?> v) => v.hasError && !v.hasValue;

/// The services 奉獻統計 lists for me ([offeringServicesProvider]) with
/// their days. Null until all are read; one that cannot be read is left
/// out, and does not hold it up.
final _offeringRecordsProvider = Provider.autoDispose<List<OfferingOf>?>((ref) {
  final servicesState = ref.watch(servicesProvider);
  var pending = !isRead(servicesState);
  final out = <OfferingOf>[];
  for (final s in ref.watch(offeringServicesProvider)) {
    final days = ref.watch(offeringMeetingsProvider(s.id));
    final filled = ref.watch(offeringFilledDaysProvider(s.id));
    if (days != null) {
      out.add((
        service: s,
        days: days,
        filled: filled.value ?? const {},
        oversees: ref.watch(offeringOverseesProvider(s.id)),
      ));
    } else if ((!filled.hasError || filled.hasValue) && !_unreadable(ref.watch(_pausesOf(s.id)))) {
      pending = true;
    }
  }
  return pending ? null : out;
});

/// The weeks 奉獻統計 turns through ([offeringWeeks]); null until read.
final offeringWeeksProvider = Provider.autoDispose<({Day first, Day last, Day opens})?>((ref) {
  final since = ref.watch(churchProvider.select((c) => c.value?.offeringSince));
  final records = ref.watch(_offeringRecordsProvider);
  if (since == null || records == null) return null;
  return offeringWeeks(records, since: since, today: ref.watch(todayProvider));
});

/// The week of 奉獻統計 from [sunday]; null until read.
final offeringWeekProvider = Provider.autoDispose.family<OfferingWeek?, Day>((ref, sunday) {
  final records = ref.watch(_offeringRecordsProvider);
  return records == null ? null : offeringWeek(records, sunday: sunday, today: ref.watch(todayProvider));
});

/// Whether 提醒 has anyone to tell for the week of 奉獻統計 from [sunday]
/// ([mayRemindOffering]): not once every meeting 未填 is so far back that
/// nobody named may fill it in. Not before that is read; one who may not
/// read the 同工 to tell (財務) may ask, and the backend answers.
final offeringRemindsProvider = Provider.autoDispose.family<bool, Day>((ref, sunday) {
  final week = ref.watch(offeringWeekProvider(sunday));
  if (week == null) return false;
  final access = ref.watch(offeringSettingsProvider.select((s) => s.value?.access)) ?? const OfferingAccess();
  final members = ref.watch(membersProvider);
  final unknown = !ref.watch(readsMembersProvider) || members.hasError;
  bool sees(String uid, String serviceId) =>
      unknown || (members.value?.any((m) => m.uid == uid && m.seesOffering(access, serviceId)) ?? false);
  return week.rows.any(
    (r) =>
        r.oversees &&
        r.filled == null &&
        r.day != week.today &&
        mayRemindOffering(
          today: week.today,
          day: r.day,
          me: ref.watch(uidProvider) ?? '',
          fillers: ref.watch(offeringFillersProvider(ServiceGroup(r.service.id).key)).value ?? const [],
          sees: (uid) => sees(uid, r.service.id),
        ),
  );
});

/// For admins and 行政 on 首頁: the week 奉獻統計 opens on, as
/// [attendanceHomeWeekProvider] is of 人數統計. Data null for whoever else,
/// and with it off; loading until read.
final offeringHomeWeekProvider = Provider.autoDispose<AsyncValue<OfferingWeek?>>((ref) {
  final meState = ref.watch(meProvider);
  final church = ref.watch(churchProvider);
  final me = meState.value;
  if (me == null || church.value?.offeringSince == null) {
    return isRead(meState) && isRead(church) ? const AsyncData(null) : const AsyncLoading();
  }
  if (!me.overseesAttendance) return const AsyncData(null);
  final weeks = ref.watch(offeringWeeksProvider);
  return weeks == null ? const AsyncLoading() : AsyncData(ref.watch(offeringWeekProvider(weeks.opens)));
});

/// Whether a service names me to fill in its 奉獻.
final offeringFillerProvider = Provider.autoDispose<bool>((ref) {
  final me = ref.watch(uidProvider);
  final services = ref.watch(servicesProvider).value?.services ?? const <Service>[];
  return services.any((s) => ref.watch(offeringFillersProvider(ServiceGroup(s.id).key)).value?.contains(me) ?? false);
});

/// A meeting of the last week of a service that names me, not yet filled in.
typedef OfferingDue = ({Service service, Day day});

/// What 首頁 asks me to fill in, latest first: each meeting of the last week
/// (the days a filler may) of a service that names me, since 奉獻統計 came on.
/// Null until what it takes is read, so 首頁 shows it with my days, not a
/// moment after: who fills in each service and, for those that name me, what
/// is filled in and the days it met ([offeringMeetingsProvider]).
final offeringDueProvider = Provider.autoDispose<List<OfferingDue>?>((ref) {
  final church = ref.watch(churchProvider);
  final since = church.value?.offeringSince;
  if (since == null) return isRead(church) ? const [] : null;
  final today = ref.watch(todayProvider);
  final me = ref.watch(uidProvider);
  final servicesRead = ref.watch(servicesProvider);
  var pending = !isRead(servicesRead);
  final out = <OfferingDue>[];
  for (final s in servicesRead.value?.services ?? const <Service>[]) {
    final key = ServiceGroup(s.id).key;
    final fillers = ref.watch(offeringFillersProvider(key));
    if (!isRead(fillers)) {
      pending = true;
      continue;
    }
    if (!(fillers.value?.contains(me) ?? false)) continue;
    final filled = ref.watch(offeringFilledDaysProvider(s.id));
    final listed = ref.watch(offeringMeetingsProvider(s.id));
    // One that cannot be read does not hold it up.
    if (!isRead(filled) || listed == null && filled.hasValue && !_unreadable(ref.watch(_pausesOf(s.id)))) {
      pending = true;
    }
    // Not until what is filled is known: no flash of what is done.
    if (filled.value case final done? when listed != null) {
      for (final day in offeringDueDays(listed, today: today, filled: done)) {
        out.add((service: s, day: day));
      }
    }
  }
  if (pending) return null;
  out.sort((a, b) => b.day.compareTo(a.day));
  return out;
});

/// The IDs of the services the church deleted, whose 奉獻 stays counted
/// (ServiceSettings.ids, every one ever configured).
final deletedOfferingServicesProvider = Provider.autoDispose<List<String>?>((ref) {
  final settings = ref.watch(servicesProvider).value;
  if (settings == null) return null;
  return [
    for (final id in settings.ids)
      if (settings.byId(id) == null) id,
  ];
});

/// 統計 (#135): the last weeks, months or years of every service, a deleted
/// one's too, for who see the amounts; loading for whoever else.
final offeringStatsProvider = Provider.autoDispose.family<AsyncValue<OfferingStats>, StatsPeriod>((ref, period) {
  if (!ref.watch(seesOfferingProvider)) return const AsyncLoading();
  final today = ref.watch(todayProvider);
  final services = ref.watch(servicesProvider);
  final deleted = ref.watch(deletedOfferingServicesProvider);
  if (services.error case final e? when !services.hasValue) return AsyncError(e, services.stackTrace!);
  if (services.value == null || deleted == null) return const AsyncLoading();
  final days = <(Day, OfferingDay)>[];
  var pending = false;
  // Not those I was taken off, deleted ones too: refused, never read.
  for (final id in [for (final s in services.value!.services) s.id, ...deleted]) {
    if (!ref.watch(seesOfferingOfProvider(id))) continue;
    final read = period == StatsPeriod.weeks
        ? ref.watch(offeringAmountsProvider(id))
        : ref.watch(offeringDaysProvider((ServiceGroup(id).key, statsFrom(today, period))));
    if (read.error case final e? when !read.hasValue) return AsyncError(e, read.stackTrace!);
    if (!read.hasValue) pending = true;
    for (final MapEntry(:key, :value) in (read.value ?? const <Day, OfferingDay>{}).entries) {
      days.add((key, value));
    }
  }
  return pending ? const AsyncLoading() : AsyncData(offeringStats(days, today, period));
});

/// Reads, once, every meeting 奉獻統計 has, as [OfferingLine]s, oldest first,
/// a service's order within a day, the services deleted last, under
/// [deletedName]. For who see the amounts.
Future<List<OfferingLine>> loadOfferingLines(
  WidgetRef ref, {
  required String deletedName,
  required OfferingCurrency fallbackCurrency,
}) async {
  final data = ref.churchData;
  final settingsOf = await ref.read(servicesProvider.future);
  final settings = await ref.read(offeringSettingsProvider.future);
  final groups = [
    for (final s in settingsOf.services) (id: s.id, name: s.name),
    for (final id in settingsOf.ids)
      if (settingsOf.byId(id) == null) (id: id, name: deletedName),
  ].where((g) => ref.read(seesOfferingOfProvider(g.id))).toList();
  final people = ref.read(membersProvider).value ?? const <Member>[];
  String name(String uid) => people.where((m) => m.uid == uid).map((m) => m.name).firstOrNull ?? '';
  final types = settings?.categories ?? const <OfferingCategory>[];
  final currency = settings?.currency ?? fallbackCurrency;
  final lines = <OfferingLine>[];
  final reads = await Future.wait([
    for (final g in groups)
      Future.wait([
        data.offering.days(ServiceGroup(g.id).key).first,
        data.offering.filled(ServiceGroup(g.id).key).first,
      ]),
  ]);
  for (var i = 0; i < groups.length; i++) {
    final (days, filled) = (reads[i][0] as Map<Day, OfferingDay>, reads[i][1] as Map<Day, OfferingFilled>);
    for (final MapEntry(key: day, value: value) in days.entries) {
      final by = name(filled[day]?.by ?? '');
      if (value.none || value.amounts.isEmpty) {
        lines.add((day: day, group: groups[i].name, type: null, amount: null, by: by));
        continue;
      }
      // The church's order of types, then any a church no longer lists.
      final ids = [...types.map((t) => t.id), ...value.amounts.keys.where((k) => !types.any((t) => t.id == k))];
      for (final id in ids) {
        final amount = value.amounts[id];
        if (amount == null) continue;
        lines.add((
          day: day,
          group: groups[i].name,
          type: types.where((t) => t.id == id).map((t) => t.name).firstOrNull ?? id,
          amount: currency.plain(amount),
          by: by,
        ));
      }
    }
  }
  // Stable: the day, then the services' order they were read in.
  final order = {for (var i = 0; i < lines.length; i++) lines[i]: i};
  lines.sort((a, b) {
    final c = a.day.compareTo(b.day);
    return c != 0 ? c : order[a]!.compareTo(order[b]!);
  });
  return lines;
}
