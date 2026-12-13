import 'package:flutter_riverpod/flutter_riverpod.dart';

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
