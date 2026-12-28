import 'package:flutter/foundation.dart';

import '../core/languages.dart';
import 'attendance_week.dart';
import 'day.dart';
import 'limits.dart';
import 'models.dart';
import 'stats_period.dart';
import 'text.dart';

/// 奉獻統計 (#135): what each meeting's 奉獻 came to, one total a type, no
/// names. Money is whole minor units (角分; 日圓、韓元 have none), a church
/// keeps one currency.

/// A currency the church may pick (settings/offering `currency`).
class OfferingCurrency {
  const OfferingCurrency(this.code, this.symbol, this.decimals);

  /// ISO 4217, as kept.
  final String code;
  final String symbol;

  /// Places after the point: 0 for 日圓 and 韓元, 2 for the rest.
  final int decimals;

  /// The choices, in this order.
  static const twd = OfferingCurrency('TWD', 'NT\$', 2);
  static const jpy = OfferingCurrency('JPY', '¥', 0);

  static const all = [
    twd,
    OfferingCurrency('CNY', '¥', 2),
    OfferingCurrency('USD', '\$', 2),
    jpy,
    OfferingCurrency('KRW', '₩', 0),
    OfferingCurrency('EUR', '€', 2),
    OfferingCurrency('BRL', 'R\$', 2),
    OfferingCurrency('HKD', 'HK\$', 2),
    OfferingCurrency('MYR', 'RM', 2),
  ];

  static OfferingCurrency? byCode(String? code) {
    for (final c in all) {
      if (c.code == code) return c;
    }
    return null;
  }

  /// The church's language says it until they pick one.
  static OfferingCurrency forLanguage(AppLanguage language) => byCode(switch (language) {
    AppLanguage.zhHant => 'TWD',
    AppLanguage.zhHans => 'CNY',
    AppLanguage.en => 'USD',
    AppLanguage.ja => 'JPY',
    AppLanguage.ko => 'KRW',
    AppLanguage.de || AppLanguage.es || AppLanguage.it || AppLanguage.ptPt => 'EUR',
  })!;

  int get _scale {
    var scale = 1;
    for (var i = 0; i < decimals; i++) {
      scale *= 10;
    }
    return scale;
  }

  /// [text] typed as an amount, in minor units; null when it is not one:
  /// empty, negative, more places than the currency has, or past
  /// [Limits.offeringAmount].
  int? parse(String text) {
    final match = RegExp(r'^(\d{1,3}(?:,\d{3})+|\d+)(?:\.(\d+))?$').firstMatch(text.trim());
    if (match == null) return null;
    final fraction = match[2] ?? '';
    if (fraction.length > decimals) return null;
    final whole = int.tryParse(match[1]!.replaceAll(',', ''));
    if (whole == null || whole > Limits.offeringAmount) return null;
    final minor = whole * _scale + (fraction.isEmpty ? 0 : int.parse(fraction.padRight(decimals, '0')));
    return minor > Limits.offeringAmount ? null : minor;
  }

  /// [text] as it is typed: digits, thousands apart as they come, and one
  /// point with no more places than the currency has, anything else left
  /// out. Null for what cannot go on to be an amount, so is not typed.
  String? typed(String text) {
    final parts = text.replaceAll(RegExp('[^0-9.]'), '').split('.');
    if (parts.length > 2 || parts.length == 2 && (decimals == 0 || parts[1].length > decimals)) return null;
    final whole = parts.first.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    if (whole.isEmpty && parts.length == 1) return '';
    final minor = whole.length > 15 ? null : int.parse(whole.isEmpty ? '0' : whole) * _scale;
    if (minor == null || minor > Limits.offeringAmount) return null;
    return [format(minor), ...parts.skip(1)].join('.');
  }

  /// [minor] for a person: thousands apart, and the places only when it has some.
  String format(int minor, {bool symbol = false}) {
    final fraction = minor % _scale;
    final digits = (minor ~/ _scale).toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
    final text = fraction == 0 ? digits : '$digits.${fraction.toString().padLeft(decimals, '0')}';
    return symbol ? '${this.symbol}$text' : text;
  }

  /// [minor] as a number alone, for a sheet: its places when it has some, no
  /// thousands apart, so Excel adds them up.
  String plain(int minor) {
    final fraction = minor % _scale;
    final whole = (minor ~/ _scale).toString();
    return fraction == 0 ? whole : '$whole.${fraction.toString().padLeft(decimals, '0')}';
  }

  @override
  bool operator ==(Object other) => other is OfferingCurrency && other.code == code;

  @override
  int get hashCode => code.hashCode;
}

/// A type of 奉獻 the church counts (什一, 感恩, 宣教…). Taking one away keeps
/// what was counted under it, shown by its name then.
@immutable
class OfferingCategory {
  const OfferingCategory({required this.id, required this.name, this.order = 0, this.removed = false});

  final String id;
  final String name;
  final int order;

  /// Taken away: no new amount, but what was counted under it still reads.
  final bool removed;

  OfferingCategory copyWith({String? name, int? order, bool? removed}) =>
      OfferingCategory(id: id, name: name ?? this.name, order: order ?? this.order, removed: removed ?? this.removed);

  @override
  bool operator ==(Object other) =>
      other is OfferingCategory &&
      other.id == id &&
      other.name == name &&
      other.order == order &&
      other.removed == removed;

  @override
  int get hashCode => Object.hash(id, name, order, removed);
}

/// Who the church lets see the amounts besides admins and 牧者
/// (settings/offering): its 財務, by uid, and whether 行政 do (off until
/// the admin turns it on).
@immutable
class OfferingAccess {
  const OfferingAccess({this.finance = const [], this.officeSees = false});

  final List<String> finance;
  final bool officeSees;

  @override
  bool operator ==(Object other) =>
      other is OfferingAccess && other.officeSees == officeSees && listEquals(other.finance, finance);

  @override
  int get hashCode => Object.hash(officeSees, Object.hashAll(finance));
}

/// settings/offering: the types, the currency and who sees.
@immutable
class OfferingSettings {
  const OfferingSettings({required this.categories, required this.currency, this.access = const OfferingAccess()});

  /// All of them, those taken away ([OfferingCategory.removed]) too.
  final List<OfferingCategory> categories;
  final OfferingCurrency currency;
  final OfferingAccess access;

  /// The types an amount may be given under now, in order.
  List<OfferingCategory> get active => [
    for (final c in categories)
      if (!c.removed) c,
  ];

  /// Whether more types are in use than may be ([Limits.offeringCategories]).
  bool get overfull => active.length > Limits.offeringCategories;

  /// These with type [id] taken away, or given back.
  OfferingSettings withRemoved(String id, {required bool removed}) =>
      copyWith(categories: [for (final c in categories) c.id == id ? c.copyWith(removed: removed) : c]);

  OfferingSettings copyWith({List<OfferingCategory>? categories, OfferingCurrency? currency, OfferingAccess? access}) =>
      OfferingSettings(
        categories: categories ?? this.categories,
        currency: currency ?? this.currency,
        access: access ?? this.access,
      );

  @override
  bool operator ==(Object other) =>
      other is OfferingSettings &&
      other.currency == currency &&
      other.access == access &&
      listEquals(other.categories, categories);

  @override
  int get hashCode => Object.hash(currency, access, Object.hashAll(categories));
}

/// One meeting's 奉獻: an amount per type, in minor units, or none (這次沒收奉獻).
/// [confirmedBy] is who counted it with them, free text and optional.
@immutable
class OfferingDay {
  const OfferingDay({this.amounts = const {}, this.none = false, this.confirmedBy = ''});

  const OfferingDay.none() : this(none: true);

  final Map<String, int> amounts;
  final bool none;
  final String confirmedBy;

  int get total => amounts.values.fold(0, (a, b) => a + b);

  OfferingDay copyWith({Map<String, int>? amounts, bool? none, String? confirmedBy}) => OfferingDay(
    amounts: amounts ?? this.amounts,
    none: none ?? this.none,
    confirmedBy: confirmedBy ?? this.confirmedBy,
  );

  @override
  bool operator ==(Object other) =>
      other is OfferingDay &&
      other.none == none &&
      other.confirmedBy == confirmedBy &&
      mapEquals(other.amounts, amounts);

  @override
  int get hashCode =>
      Object.hash(none, confirmedBy, Object.hashAll(amounts.entries.map((e) => Object.hash(e.key, e.value))));
}

/// Whether [day] may be kept, with the types the church has ([typeIds]):
/// none alone, or amounts of those types, none negative nor past
/// [Limits.offeringAmount], at least one, and a short [OfferingDay.confirmedBy].
bool validOfferingDay(OfferingDay day, Set<String> typeIds) {
  if (characterCount(day.confirmedBy) > TextLimits.offeringConfirmedBy) return false;
  if (day.none) return day.amounts.isEmpty;
  if (day.amounts.isEmpty) return false;
  return day.amounts.entries.every((e) => typeIds.contains(e.key) && e.value >= 0 && e.value <= Limits.offeringAmount);
}

/// A meeting of a service, and whether it was filled in: what a filler sees
/// of it (no amount), kept in `filled/{day}` (the backend writes it with
/// the amounts).
@immutable
class OfferingFilled {
  const OfferingFilled({required this.day, this.none = false, this.by = ''});

  final Day day;
  final bool none;
  final String by;

  @override
  bool operator ==(Object other) => other is OfferingFilled && other.day == day && other.none == none && other.by == by;

  @override
  int get hashCode => Object.hash(day, none, by);
}

/// One bucket of 統計, from its first day, and what its meetings came to.
@immutable
class OfferingBucket {
  const OfferingBucket(this.start, this.total);

  final Day start;
  final int total;
}

/// 統計 (#135): the last weeks, months or years, a total each, and a
/// total a type over all of them.
class OfferingStats {
  const OfferingStats({required this.buckets, required this.byType});

  final List<OfferingBucket> buckets;
  final Map<String, int> byType;

  int get total => byType.values.fold(0, (a, b) => a + b);

  /// [type]'s part of [total], 0 to 1; 0 while nothing is counted.
  double share(String type) => total == 0 ? 0 : (byType[type] ?? 0) / total;
}

/// [days] (every meeting's, of every service) over the [period] to the one
/// [today] is in; a day before them counts for nothing.
OfferingStats offeringStats(
  Iterable<(Day, OfferingDay)> days,
  Day today, [
  StatsPeriod period = StatsPeriod.weeks,
]) {
  final buckets = statsBuckets(days, today, period);
  final byType = <String, int>{};
  for (final day in buckets.expand((b) => b.values)) {
    for (final MapEntry(:key, :value) in day.amounts.entries) {
      byType[key] = (byType[key] ?? 0) + value;
    }
  }
  return OfferingStats(
    buckets: [for (final b in buckets) OfferingBucket(b.start, b.values.fold(0, (a, d) => a + d.total))],
    byType: byType,
  );
}

/// How many days, today's the first, one who merely fills in may fill in
/// (testdata/church_rules.json, offeringChange; the rules say 7 too).
const offeringFillerDays = 7;

/// Whether [uid] may change, or read, [day] of a service's 奉獻 ([today] being
/// the church's). One who [sees] the amounts any; one who merely fills in, a
/// day of the last 7 that nobody filled ([wasBy] null) or she did
/// (testdata/church_rules.json, offeringChange).
bool mayChangeOffering({
  required bool sees,
  required Day today,
  required Day day,
  String? wasBy,
  required String uid,
}) {
  if (sees) return true;
  final back = day.daysUntil(today);
  return back >= 0 && back < offeringFillerDays && (wasBy == null || wasBy == uid);
}

/// What 提醒 for one meeting came to: how many [people] it told; with none,
/// [late] when some are named to fill it in but may no longer.
typedef Reminded = ({int people, bool late});

/// Whether 提醒 for [day] may find someone to tell: within the last
/// [offeringFillerDays] always (with nobody named, it says so), further back
/// only one of [fillers], not [me], who [sees] the amounts.
bool mayRemindOffering({
  required Day today,
  required Day day,
  required String me,
  required Iterable<String> fillers,
  required bool Function(String uid) sees,
}) => day.daysUntil(today) < offeringFillerDays || fillers.any((uid) => uid != me && sees(uid));

/// The days of [listed] (latest first, [today] the church's) within the last
/// [offeringFillerDays] nobody filled in ([filled]): what 首頁 asks.
List<Day> offeringDueDays(List<Day> listed, {required Day today, required Map<Day, OfferingFilled> filled}) => [
  for (final day in listed)
    if (day.daysUntil(today) < offeringFillerDays && !filled.containsKey(day)) day,
];

/// The days a service that meets as [meetsOn] says is asked for its 奉獻,
/// latest first, [today] the church's: those it met on, as the reminder
/// asks (attendanceDue, since 奉獻統計 came on, not while its own 奉獻統計
/// was off, [pauses]). For one who
/// [oversees] it (sees the amounts, or 行政), of the last [attendanceWeeks]
/// weeks, with those [filled] in on another day; for one who merely fills
/// in, of the last [offeringFillerDays] days, only those [me] may change
/// ([mayChangeOffering]).
List<Day> offeringAsked({
  required Meets Function(Day day) meetsOn,
  required Day since,
  required Day today,
  required bool oversees,
  required String me,
  required Map<Day, OfferingFilled> filled,
  List<AttendancePause> pauses = const [],
}) => [
  for (var i = 0; i < (oversees ? attendanceWeeks * 7 : offeringFillerDays); i++)
    if (today.addDays(-i) case final day
        when (attendanceDue(meetsOn(day), since: since, pauses: pauses, day: day) ||
                oversees && filled.containsKey(day)) &&
            mayChangeOffering(sees: oversees, today: today, day: day, wasBy: filled[day]?.by, uid: me))
      day,
];

/// A service, the days of it I am listed ([offeringAsked]), which of them are
/// filled in, and whether I oversee it: may ask its 負責回報 for it (提醒).
typedef OfferingOf = ({Service service, List<Day> days, Map<Day, OfferingFilled> filled, bool oversees});

/// A row of 奉獻統計: a service's meeting on [day], and whether it was filled
/// in (null: 未填).
typedef OfferingRow = ({Service service, Day day, OfferingFilled? filled, bool oversees});

/// One week of 奉獻統計, from [sunday], as [AttendanceWeek] is of 人數統計.
@immutable
class OfferingWeek {
  const OfferingWeek(this.sunday, this.rows, {required this.today});

  final Day sunday;

  /// 未填 first, the oldest first; the rest by day, a day's in the church's
  /// order.
  final List<OfferingRow> rows;

  /// Its meetings today are not yet 未填.
  final Day today;

  /// How many of its meetings are 未填: not today's, still to fill in.
  int get missing => rows.where((r) => r.day != today && r.filled == null).length;

  /// Whether a meeting today is still to fill in.
  bool get waiting => rows.any((r) => r.day == today && r.filled == null);

  /// Whether a meeting of it was filled in or is 未填: not only 沒收奉獻,
  /// nor only today's still to fill in.
  bool get reported => rows.any((r) => r.filled == null ? r.day != today : !r.filled!.none);
}

/// The week of [records] (in the church's order) from [sunday].
OfferingWeek offeringWeek(List<OfferingOf> records, {required Day sunday, required Day today}) {
  final rows = <(int, OfferingRow)>[
    for (final (i, r) in records.indexed)
      for (final day in r.days)
        if (weekOf(day) == sunday) (i, (service: r.service, day: day, filled: r.filled[day], oversees: r.oversees)),
  ];
  int rank(OfferingRow r) => r.filled == null ? 0 : 1;
  rows.sort((a, b) {
    for (final c in [rank(a.$2).compareTo(rank(b.$2)), a.$2.day.compareTo(b.$2.day)]) {
      if (c != 0) return c;
    }
    return a.$1.compareTo(b.$1);
  });
  return OfferingWeek(sunday, [for (final (_, r) in rows) r], today: today);
}

/// The weeks 奉獻統計 turns through, by their Sundays, and the one it opens
/// on, as 人數統計's (attendanceOverviewWeeks): for who oversees some of
/// [records], from the earlier of the one 奉獻統計 came on in ([since]) and
/// the earliest filled in, at most [attendanceWeeks] back, though it never
/// opens on one before [since]'s: those are only turned back to. For who
/// oversees none, only those with a day she is asked.
({Day first, Day last, Day opens}) offeringWeeks(
  List<OfferingOf> records, {
  required Day since,
  required Day today,
}) {
  final last = weekOf(today);
  final back = last.addDays(-7 * (attendanceWeeks - 1));
  Day later(Day a, Day b) => a.isBefore(b) ? b : a;
  Day earliestWeek(Day from) => records.expand((r) => r.days).map(weekOf).fold(from, (a, w) => w.isBefore(a) ? w : a);
  final oversees = records.any((r) => r.oversees);
  // Its days before [since] are those filled in ([offeringAsked]).
  final first = oversees ? later(earliestWeek(weekOf(since)), back) : earliestWeek(last);
  final opensFrom = oversees ? later(weekOf(since), back) : first;
  OfferingWeek at(Day sunday) => offeringWeek(records, sunday: sunday, today: today);
  for (var w = last; !w.isBefore(opensFrom); w = w.addDays(-7)) {
    final week = at(w);
    if (week.reported || w == last && week.waiting && at(w.addDays(-7)).missing == 0) {
      return (first: first, last: last, opens: w);
    }
  }
  return (first: first, last: last, opens: last);
}
