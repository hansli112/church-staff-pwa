import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/day.dart';
import '../domain/export.dart';
import '../domain/models.dart';
import '../domain/offering.dart';
import 'attendance.dart';
import 'providers.dart';

/// 奉獻統計 (#135): the types, the currency and who sees, read by every
/// member; null until an admin sets them.
final offeringSettingsProvider = StreamProvider.autoDispose<OfferingSettings?>((ref) {
  final on = ref.watch(churchProvider.select((c) => c.value?.offeringSince != null));
  return on ? openChurch(ref).offering.settings() : Stream.value(null);
});

/// Whether I see the amounts (Member.seesOffering).
final seesOfferingProvider = Provider.autoDispose<bool>((ref) {
  final me = ref.watch(meProvider).value;
  final access = ref.watch(offeringSettingsProvider.select((s) => s.value?.access)) ?? const OfferingAccess();
  return me != null && me.seesOffering(access);
});

/// Who fills in service [key]'s. Refused to one who neither sees the
/// amounts nor fills in: empty for them.
final offeringFillersProvider = StreamProvider.autoDispose.family<List<String>, String>(
  (ref, key) => openChurch(ref).offering.fillers(key).handleError((_) {}),
);

/// The days of service [key] filled in, from [from] on, with no amount.
final offeringFilledProvider = StreamProvider.autoDispose.family<Map<Day, OfferingFilled>, (String, Day)>(
  (ref, a) => openChurch(ref).offering.filled(a.$1, from: a.$2),
);

/// The amounts of service [key]'s days, from [from] on; only while I see them.
final offeringDaysProvider = StreamProvider.autoDispose.family<Map<Day, OfferingDay>, (String, Day)>((ref, a) {
  if (!ref.watch(seesOfferingProvider)) return Stream.value(const {});
  return openChurch(ref).offering.days(a.$1, from: a.$2);
});

/// The services whose offerings I may fill in or see: all of them for who
/// see the amounts and for 行政, else those that name me. Empty while it is off.
final offeringServicesProvider = Provider.autoDispose<List<Service>>((ref) {
  if (ref.watch(churchProvider.select((c) => c.value?.offeringSince)) == null) return const [];
  final services = ref.watch(servicesProvider).value?.services ?? const <Service>[];
  if (ref.watch(seesOfferingProvider) || ref.watch(_officeFillsProvider)) return services;
  final me = ref.watch(uidProvider);
  return [
    for (final s in services)
      if (ref.watch(offeringFillersProvider(ServiceGroup(s.id).key)).value?.contains(me) ?? false) s,
  ];
});

/// Whether I am 行政, who fills in without seeing the amounts, whether the
/// church lets them see or not (Member.writesOffering).
final _officeFillsProvider = Provider.autoDispose<bool>((ref) {
  final me = ref.watch(meProvider).value;
  final access = ref.watch(offeringSettingsProvider.select((s) => s.value?.access)) ?? const OfferingAccess();
  return me != null && me.writesOffering(access, const []);
});

/// How far back a page lists the meetings of a service for who see the
/// amounts; a filler is listed only [offeringFillerDays] days.
const offeringWeeks = 4;

/// The days service [serviceId] met, from today back as far as I may change
/// or see them, latest first, and so asked for its 奉獻: as the reminder
/// asks (attendanceDue, since 奉獻統計 came on, no pauses). Null until 奉獻統計
/// is on.
final offeringMeetingsProvider = Provider.autoDispose.family<List<Day>?, String>((ref, serviceId) {
  final since = ref.watch(churchProvider.select((c) => c.value?.offeringSince));
  if (since == null) return null;
  final today = ref.watch(todayProvider);
  final group = ref.watch(attendanceGroupsProvider).where((g) => g.group == ServiceGroup(serviceId)).firstOrNull;
  if (group == null) return const [];
  final time = ref.watch(attendanceProvider(ServiceGroup(serviceId).key)).value?.time;
  final sees = ref.watch(seesOfferingProvider);
  final span = sees ? offeringWeeks * 7 : offeringFillerDays;
  // Who merely fills in is listed the days that are hers: empty, or filled by her (mayChangeOffering).
  final me = ref.watch(uidProvider);
  final filled = sees
      ? null
      : ref.watch(offeringFilledProvider((ServiceGroup(serviceId).key, today.addDays(1 - offeringFillerDays)))).value;
  return [
    for (var i = 0; i < span; i++)
      if (attendanceDue(
            group.meetsOn(today.addDays(-i), time: time),
            since: since,
            day: today.addDays(-i),
          ) &&
          (filled?[today.addDays(-i)]?.by ?? me) == me)
        today.addDays(-i),
  ];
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
final offeringDueProvider = Provider.autoDispose<List<OfferingDue>>((ref) {
  final since = ref.watch(churchProvider.select((c) => c.value?.offeringSince));
  if (since == null) return const [];
  final today = ref.watch(todayProvider);
  final me = ref.watch(uidProvider);
  final services = ref.watch(servicesProvider).value?.services ?? const <Service>[];
  final out = <OfferingDue>[];
  for (final s in services) {
    final key = ServiceGroup(s.id).key;
    if (!(ref.watch(offeringFillersProvider(key)).value?.contains(me) ?? false)) continue;
    // Not until what is filled is known: no flash of what is done.
    final filled = ref.watch(offeringFilledProvider((key, today.addDays(1 - offeringFillerDays)))).value;
    if (filled == null) continue;
    for (final day in ref.watch(offeringMeetingsProvider(s.id)) ?? const <Day>[]) {
      if (day.daysUntil(today) < offeringFillerDays && !filled.containsKey(day)) out.add((service: s, day: day));
    }
  }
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
/// one's too, for who see the amounts; null while they are read.
final offeringStatsProvider = Provider.autoDispose.family<OfferingStats?, OfferingPeriod>((ref, period) {
  if (!ref.watch(seesOfferingProvider)) return null;
  final today = ref.watch(todayProvider);
  final from = offeringStatsFrom(today, period);
  final services = ref.watch(servicesProvider).value?.services;
  final deleted = ref.watch(deletedOfferingServicesProvider);
  if (services == null || deleted == null) return null;
  final days = <(Day, OfferingDay)>[];
  for (final id in [for (final s in services) s.id, ...deleted]) {
    final read = ref.watch(offeringDaysProvider((ServiceGroup(id).key, from))).value;
    if (read == null) return null;
    for (final MapEntry(:key, :value) in read.entries) {
      days.add((key, value));
    }
  }
  return offeringStats(days, today, period);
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
  final groups = [
    for (final s in settingsOf.services) (id: s.id, name: s.name),
    for (final id in settingsOf.ids)
      if (settingsOf.byId(id) == null) (id: id, name: deletedName),
  ];
  final settings = await ref.read(offeringSettingsProvider.future);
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
