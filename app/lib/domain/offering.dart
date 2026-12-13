import 'package:flutter/foundation.dart';

import '../core/languages.dart';
import 'day.dart';
import 'limits.dart';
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
    AppLanguage.de || AppLanguage.es || AppLanguage.it => 'EUR',
    AppLanguage.ptPt => 'BRL',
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

/// How many weeks 統計 turns over.
const offeringStatsWeeks = 6;

/// The Monday [offeringStatsWeeks] weeks to the one [today] is in start on.
Day offeringStatsFrom(Day today) => today.addDays(1 - today.weekday - 7 * (offeringStatsWeeks - 1));

/// One week of 統計, from its Monday, and what its meetings came to.
@immutable
class OfferingWeek {
  const OfferingWeek(this.start, this.total);

  final Day start;
  final int total;
}

/// 統計 (#135): the last [offeringStatsWeeks] weeks, a total each, and a
/// total a type over all of them.
class OfferingStats {
  const OfferingStats({required this.weeks, required this.byType});

  final List<OfferingWeek> weeks;
  final Map<String, int> byType;

  int get total => byType.values.fold(0, (a, b) => a + b);

  /// [type]'s part of [total], 0 to 1; 0 while nothing is counted.
  double share(String type) => total == 0 ? 0 : (byType[type] ?? 0) / total;
}

/// [days] (every meeting's, of every service) over the weeks to the one
/// [today] is in; a day before them counts for nothing.
OfferingStats offeringStats(Iterable<(Day, OfferingDay)> days, Day today) {
  final from = offeringStatsFrom(today);
  final totals = List<int>.filled(offeringStatsWeeks, 0);
  final byType = <String, int>{};
  for (final (day, value) in days) {
    if (day.isBefore(from) || day.isAfter(today)) continue;
    totals[from.daysUntil(day) ~/ 7] += value.total;
    for (final MapEntry(:key, value: amount) in value.amounts.entries) {
      byType[key] = (byType[key] ?? 0) + amount;
    }
  }
  return OfferingStats(
    weeks: [for (var i = 0; i < offeringStatsWeeks; i++) OfferingWeek(from.addDays(7 * i), totals[i])],
    byType: byType,
  );
}
