import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/export.dart';
import '../domain/day.dart';
import '../domain/models.dart';
import '../domain/offering.dart';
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
/// see the amounts, else those that name me. Empty while it is off.
final offeringServicesProvider = Provider.autoDispose<List<Service>>((ref) {
  if (ref.watch(churchProvider.select((c) => c.value?.offeringSince)) == null) return const [];
  final services = ref.watch(servicesProvider).value?.services ?? const <Service>[];
  if (ref.watch(seesOfferingProvider)) return services;
  final me = ref.watch(uidProvider);
  return [
    for (final s in services)
      if (ref.watch(offeringFillersProvider('service:${s.id}')).value?.contains(me) ?? false) s,
  ];
});

/// How far back a page lists a service's meetings.
const offeringWeeks = 4;

/// The days service [service] met in the [offeringWeeks] weeks to [today],
/// latest first: each of its weekdays.
List<Day> offeringDaysOf(Service service, Day today) => [
  for (var i = 0; i < offeringWeeks * 7; i++)
    if (service.weekdays.contains(today.addDays(-i).weekday)) today.addDays(-i),
];

/// Whether a service names me to fill in its 奉獻.
final offeringFillerProvider = Provider.autoDispose<bool>((ref) {
  final me = ref.watch(uidProvider);
  final services = ref.watch(servicesProvider).value?.services ?? const <Service>[];
  return services.any((s) => ref.watch(offeringFillersProvider('service:${s.id}')).value?.contains(me) ?? false);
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
    final key = 'service:${s.id}';
    if (!(ref.watch(offeringFillersProvider(key)).value?.contains(me) ?? false)) continue;
    // Not until what is filled is known: no flash of what is done.
    final filled = ref.watch(offeringFilledProvider((key, today.addDays(-6)))).value;
    if (filled == null) continue;
    for (final day in offeringDaysOf(s, today)) {
      if (day.daysUntil(today) < 7 && !day.isBefore(since) && !filled.containsKey(day)) out.add((service: s, day: day));
    }
  }
  out.sort((a, b) => b.day.compareTo(a.day));
  return out;
});

/// 統計 (#135): the last [offeringStatsWeeks] weeks of every service, for
/// who see the amounts; null while they are read.
final offeringStatsProvider = Provider.autoDispose<OfferingStats?>((ref) {
  if (!ref.watch(seesOfferingProvider)) return null;
  final today = ref.watch(todayProvider);
  final from = offeringStatsFrom(today);
  final services = ref.watch(servicesProvider).value?.services;
  if (services == null) return null;
  final days = <(Day, OfferingDay)>[];
  for (final s in services) {
    final read = ref.watch(offeringDaysProvider(('service:${s.id}', from))).value;
    if (read == null) return null;
    for (final MapEntry(:key, :value) in read.entries) {
      days.add((key, value));
    }
  }
  return offeringStats(days, today);
});

/// Reads, once, every meeting 奉獻統計 has, as [OfferingLine]s, oldest first,
/// a service's order within a day. For who see the amounts.
Future<List<OfferingLine>> loadOfferingLines(WidgetRef ref) async {
  final data = ref.churchData;
  final services = (await ref.read(servicesProvider.future)).services;
  final settings = await ref.read(offeringSettingsProvider.future);
  final people = ref.read(membersProvider).value ?? const <Member>[];
  String name(String uid) => people.where((m) => m.uid == uid).map((m) => m.name).firstOrNull ?? '';
  final types = settings?.categories ?? const <OfferingCategory>[];
  final currency = settings?.currency ?? OfferingCurrency.twd;
  final lines = <OfferingLine>[];
  final reads = await Future.wait([
    for (final s in services)
      Future.wait([data.offering.days('service:${s.id}').first, data.offering.filled('service:${s.id}').first]),
  ]);
  for (var i = 0; i < services.length; i++) {
    final (days, filled) = (reads[i][0] as Map<Day, OfferingDay>, reads[i][1] as Map<Day, OfferingFilled>);
    for (final MapEntry(key: day, value: value) in days.entries) {
      final by = name(filled[day]?.by ?? '');
      if (value.none || value.amounts.isEmpty) {
        lines.add((day: day, group: services[i].name, type: null, amount: null, by: by));
        continue;
      }
      // The church's order of types, then any a church no longer lists.
      final ids = [...types.map((t) => t.id), ...value.amounts.keys.where((k) => !types.any((t) => t.id == k))];
      for (final id in ids) {
        final amount = value.amounts[id];
        if (amount == null) continue;
        lines.add((
          day: day,
          group: services[i].name,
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
