import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/dates.dart';
import '../../core/languages.dart';
import '../../domain/holidays.dart';
import '../../l10n/app_localizations.dart';
import 'time_zones.dart';

/// [country]'s name; null is 其他.
String countryName(L10n l10n, HolidayCountry? country) => switch (country) {
  HolidayCountry.tw => l10n.countryTW,
  HolidayCountry.hk => l10n.countryHK,
  HolidayCountry.mo => l10n.countryMO,
  HolidayCountry.cn => l10n.countryCN,
  HolidayCountry.sg => l10n.countrySG,
  HolidayCountry.my => l10n.countryMY,
  HolidayCountry.us => l10n.countryUS,
  HolidayCountry.ca => l10n.countryCA,
  HolidayCountry.jp => l10n.countryJP,
  HolidayCountry.kr => l10n.countryKR,
  HolidayCountry.de => l10n.countryDE,
  HolidayCountry.gb => l10n.countryGB,
  HolidayCountry.au => l10n.countryAU,
  null => l10n.countryOther,
};

String feastName(L10n l10n, Feast feast) => switch (feast) {
  Feast.passover => l10n.feastPassover,
  Feast.unleavenedBread => l10n.feastUnleavenedBread,
  Feast.firstFruits => l10n.feastFirstFruits,
  Feast.pentecost => l10n.feastPentecost,
  Feast.trumpets => l10n.feastTrumpets,
  Feast.atonement => l10n.feastAtonement,
  Feast.tabernacles => l10n.feastTabernacles,
};

/// [h]'s name in the language shown.
String holidayName(BuildContext context, Holiday h) => switch (h) {
  NationalHoliday() => h.name(AppLanguage.shownIn(context).tag),
  FeastHoliday(:final feast) => feastName(L10n.of(context), feast),
};

/// [h]'s name where a day of the month grid has little room: 補假 for a day
/// off moved from a weekend.
String holidayShortName(BuildContext context, Holiday h) => switch (h) {
  NationalHoliday(observed: true) => L10n.of(context).holidayObserved,
  _ => holidayName(context, h),
};

/// Under [h]'s name in the calendar's list: 國定假日, or a feast's days from
/// sunset to sunset and 以色列節期.
String holidaySubtitle(L10n l10n, Holiday h) => switch (h) {
  NationalHoliday() => l10n.calNationalHoliday,
  FeastHoliday() => [
    l10n.feastSunsets(
      shortMonthDay(l10n).format(h.day.addDays(-1).midnight),
      shortMonthDay(l10n).format(h.lastDay.midnight),
    ),
    l10n.calFeasts,
  ].join(l10n.dotSeparator),
};

/// The country a church made on this phone starts in: the phone's region,
/// when the app has its holidays; else its own time zone's (a phone with no
/// region, as the web's `en`), not the church time zone it is saved as
/// (Macau's is saved as Taipei's).
Future<HolidayCountry?> deviceHolidayCountry(WidgetRef ref) async =>
    HolidayCountry.byCode(WidgetsBinding.instance.platformDispatcher.locales.firstOrNull?.countryCode) ??
    HolidayCountry.ofZoneId(await ref.read(deviceZoneIdProvider)());
