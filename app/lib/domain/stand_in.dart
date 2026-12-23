/// 能接的人: for one duty on one day, who on the duty's list could take it,
/// how each stands that day, and in what order they are suggested. 選人's
/// 建議 (PickList), 找一位同工代, and whom 請人代 asks (coverAsked) all read
/// it, so they never disagree on who is free or on the order.
library;

import 'event_roster.dart' show servesAnywhere;
import 'models.dart';
import 'name_order.dart';
import 'staff_order.dart';

/// How one stands for a duty on a day, in the order suggested: the free
/// first, then those on another duty at the same service (同一場), those
/// who cannot serve the day (這天不行, #91) last.
enum Standing { free, sameService, cannotServe }

/// The stretch of [uid]'s 不能服事的日子 in [unavailable] that falls on
/// [roster]'s days; null when they can serve it.
UnavailableSpan? unavailableSpanOn(Roster roster, String uid, Map<String, UnavailableDays> unavailable) =>
    unavailable[uid]?.during(roster.day, roster.lastDay);

/// Whether [uid], by their 不能服事的日子 in [unavailable], cannot serve
/// [duty] on [roster]'s days: away, and it is not one they ticked as still
/// possible (這天還可以做).
bool cannotServeOn(Roster roster, String uid, Map<String, UnavailableDays> unavailable, String duty) {
  final span = unavailableSpanOn(roster, uid, unavailable);
  return span != null && !span.allows(roster, duty);
}

/// 能接的人 for [duty] on [roster].
class StandIns {
  /// [order]: the service's 同工排序; without it, by name. [unavailable]:
  /// everyone's 不能服事的日子 known, by uid. [here]: each one's duties at
  /// [roster], by uid, when the caller has them at hand
  /// ([ServingAround.here]); otherwise read from [roster], which says the
  /// same.
  StandIns({
    required this.roster,
    required this.duty,
    StaffOrder? order,
    this._unavailable = const {},
    this._here,
  }) : _ranking = (order ?? StaffOrder()).rankingOf(duty);

  final Roster roster;
  final String duty;
  final List<String> _ranking;
  final Map<String, UnavailableDays> _unavailable;
  final Map<String, List<String>>? _here;

  late final _rank = {for (var i = _ranking.length - 1; i >= 0; i--) _ranking[i]: i};

  /// Whether [m] is on the duty's list: serves it at [roster]'s service; an
  /// event's roster, at any.
  bool lists(Member m) => roster.isEvent ? servesAnywhere(m, duty) : m.serves(roster.type, duty);

  /// How [uid] stands: 這天不行 over 同一場.
  Standing standingOf(String uid) {
    if (cannotServeOn(roster, uid, _unavailable, duty)) return Standing.cannotServe;
    final here = _here == null ? roster.dutiesOf(uid: uid) : _here[uid] ?? const <String>[];
    return here.any((d) => d != duty) ? Standing.sameService : Standing.free;
  }

  /// [people] in the duty's 同工排序, those it does not rank after by name;
  /// names read with the spaces around them left off. Ties keep [people]'s
  /// order.
  List<T> listOrder<T>(Iterable<T> people, String Function(T) nameOf) {
    final keyed = [
      for (final (i, p) in people.indexed)
        (p: p, at: i, name: nameOf(p).trim(), rank: _rank[nameOf(p).trim()] ?? _ranking.length),
    ];
    keyed.sort((a, b) {
      if (a.rank != b.rank) return a.rank.compareTo(b.rank);
      final byName = compareNames(a.name, b.name);
      return byName != 0 ? byName : a.at.compareTo(b.at);
    });
    return [for (final k in keyed) k.p];
  }

  /// [ordered] as suggested: by [Standing], each keeping [ordered]'s order.
  static List<T> bySection<T>(Iterable<T> ordered, Standing Function(T) standingOf) {
    final standing = [for (final p in ordered) (p: p, s: standingOf(p))];
    return [
      for (final s in Standing.values)
        for (final e in standing)
          if (e.s == s) e.p,
    ];
  }

  /// [people] as 選人 suggests them ([listOrder], then [bySection]): what
  /// 找一位同工代 lists.
  List<({String uid, String name})> suggest(Iterable<({String uid, String name})> people) =>
      bySection(listOrder(people, (p) => p.name), (p) => standingOf(p.uid));
}
