import 'church_time.dart';
import 'day.dart';
import 'holiday_data.dart';

/// Where a church keeps its national holidays: the countries the app has
/// holidays for, in the order the picker lists them.
enum HolidayCountry {
  tw('TW'),
  hk('HK'),
  mo('MO'),
  cn('CN'),
  sg('SG'),
  my('MY'),
  us('US'),
  ca('CA'),
  jp('JP'),
  kr('KR'),
  de('DE'),
  gb('GB'),
  au('AU');

  const HolidayCountry(this.code);

  /// ISO 3166-1 alpha-2, as the church's `country` stores it.
  final String code;

  /// What a church stores when its country is none of these.
  static const other = 'other';

  static HolidayCountry? byCode(String? code) {
    for (final c in values) {
      if (c.code == code) return c;
    }
    return null;
  }

  /// The country a church in [zone] most likely is in, or null when the
  /// zone is in none of [values].
  static HolidayCountry? ofTimeZone(ChurchTimeZone zone) => switch (zone) {
    ChurchTimeZone.taipei => tw,
    ChurchTimeZone.hongKong => hk,
    ChurchTimeZone.beijing => cn,
    ChurchTimeZone.singapore => sg,
    ChurchTimeZone.kualaLumpur => my,
    ChurchTimeZone.tokyo => jp,
    ChurchTimeZone.seoul => kr,
    ChurchTimeZone.berlin => de,
    ChurchTimeZone.london => gb,
    ChurchTimeZone.sydney || ChurchTimeZone.melbourne || ChurchTimeZone.brisbane || ChurchTimeZone.perth => au,
    ChurchTimeZone.newYork ||
    ChurchTimeZone.chicago ||
    ChurchTimeZone.denver ||
    ChurchTimeZone.losAngeles ||
    ChurchTimeZone.phoenix ||
    ChurchTimeZone.honolulu => us,
    ChurchTimeZone.toronto || ChurchTimeZone.vancouver => ca,
    _ => null,
  };
}

/// The feasts of Leviticus 23.
enum Feast { passover, unleavenedBread, firstFruits, pentecost, trumpets, atonement, tabernacles }

/// A day or run of days the calendar marks, not an event anyone made.
sealed class Holiday {
  const Holiday(this.day, this.lastDay);

  final Day day;
  final Day lastDay;

  bool covers(Day d) => !d.isBefore(day) && !d.isAfter(lastDay);

  ({Day first, Day last})? daysWithin(Day from, Day to) {
    if (day.isAfter(to) || lastDay.isBefore(from)) return null;
    return (first: day.isBefore(from) ? from : day, last: lastDay.isAfter(to) ? to : lastDay);
  }
}

final class NationalHoliday extends Holiday {
  const NationalHoliday(super.day, super.lastDay, {required this.names, required this.observed});

  /// By AppLanguage tag; English is always there.
  final Map<String, String> names;

  /// A day off for a holiday that fell on a weekend (補假).
  final bool observed;

  /// The name in [language] (an AppLanguage tag), else in the other
  /// Chinese script, else in English.
  String name(String language) =>
      names[language] ??
      switch (language) {
        'zh-Hant' => names['zh-Hans'],
        'zh-Hans' => names['zh-Hant'],
        _ => null,
      } ??
      names['en'] ??
      names.values.first;
}

final class FeastHoliday extends Holiday {
  const FeastHoliday(super.day, super.lastDay, this.feast);

  final Feast feast;
}

/// The holidays touching [from]..[to]: [country]'s national ones and, if
/// [feasts], the feasts. Sorted by first day.
List<Holiday> holidaysWithin(Day from, Day to, {HolidayCountry? country, bool feasts = false}) {
  final out = <Holiday>[
    if (country != null)
      for (final h in _national[country]!)
        if (h.daysWithin(from, to) != null) h,
    if (feasts)
      for (final h in _feasts)
        if (h.daysWithin(from, to) != null) h,
  ];
  // National ones before the feasts on the same day.
  return out..sort((a, b) {
    final byDay = a.day.compareTo(b.day);
    if (byDay != 0) return byDay;
    return (a is FeastHoliday ? 1 : 0).compareTo(b is FeastHoliday ? 1 : 0);
  });
}

final Map<HolidayCountry, List<NationalHoliday>> _national = {
  for (final c in HolidayCountry.values)
    c: [
      for (final (first, last, observed, names)
          in nationalHolidayData[c.code] ?? const <(String, String, bool, Map<String, String>)>[])
        NationalHoliday(Day.tryParse(first)!, Day.tryParse(last)!, names: names, observed: observed),
    ],
};

final List<FeastHoliday> _feasts = [
  for (final (feast, first, last) in feastData)
    FeastHoliday(Day.tryParse(first)!, Day.tryParse(last)!, Feast.values.byName(feast)),
];
