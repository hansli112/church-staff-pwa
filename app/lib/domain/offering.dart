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

  @override
  bool operator ==(Object other) => other is OfferingCurrency && other.code == code;

  @override
  int get hashCode => code.hashCode;
}

/// A type of 奉獻 the church counts (什一, 感恩, 宣教…). Taking one away keeps
/// what was counted under it, shown by its name then.
@immutable
class OfferingCategory {
  const OfferingCategory({required this.id, required this.name, this.order = 0});

  final String id;
  final String name;
  final int order;

  @override
  bool operator ==(Object other) =>
      other is OfferingCategory && other.id == id && other.name == name && other.order == order;

  @override
  int get hashCode => Object.hash(id, name, order);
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

  final List<OfferingCategory> categories;
  final OfferingCurrency currency;
  final OfferingAccess access;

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
