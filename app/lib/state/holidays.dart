import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/day.dart';
import '../domain/holidays.dart';
import 'providers.dart';

/// Which holidays the calendar shows, each person's own, remembered on this
/// phone: the church country's national holidays (on at first) and the
/// feasts (off at first). Neither is a filter.
class HolidaysShown extends Notifier<({bool national, bool feasts})> {
  static const _nationalKey = 'calendar_national_holidays';
  static const _feastsKey = 'calendar_feasts';

  @override
  ({bool national, bool feasts}) build() {
    final prefs = ref.read(prefsProvider);
    return (national: prefs.getBool(_nationalKey) ?? true, feasts: prefs.getBool(_feastsKey) ?? false);
  }

  void setNational(bool on) {
    state = (national: on, feasts: state.feasts);
    ref.read(prefsProvider).setBool(_nationalKey, on);
  }

  void setFeasts(bool on) {
    state = (national: state.national, feasts: on);
    ref.read(prefsProvider).setBool(_feastsKey, on);
  }
}

final holidaysShownProvider = NotifierProvider<HolidaysShown, ({bool national, bool feasts})>(HolidaysShown.new);

/// Whose national holidays the church's calendar can show: its country's,
/// or its time zone's; null for none (no 國定假日 in the menu).
final holidayCountryProvider = Provider<HolidayCountry?>(
  (ref) => ref.watch(churchProvider.select((c) => c.value?.holidayCountry)),
);

/// The holidays the calendar shows in [month] (any day of it).
final shownHolidaysProvider = Provider.family<List<Holiday>, Day>((ref, month) {
  final shown = ref.watch(holidaysShownProvider);
  final country = ref.watch(holidayCountryProvider);
  return holidaysWithin(
    month.firstOfMonth,
    month.lastOfMonth,
    country: shown.national ? country : null,
    feasts: shown.feasts,
  );
});
