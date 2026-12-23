import 'day.dart';
import 'models.dart';
import 'roster_edit.dart';
import 'stand_in.dart' show unavailableSpanOn;

/// One a trade would put on a day they marked as one they cannot serve
/// (#169): [name] on [day], with the reason they gave, if any.
typedef SwapAway = ({String name, Day day, String note});

/// A trade that [SwapRule] does not allow, said by who it would send where.
class SwapRefused implements Exception {
  SwapRefused(this.away);

  final List<SwapAway> away;

  @override
  String toString() => 'SwapRefused(${[for (final a in away) '${a.name} ${a.day}'].join(', ')})';
}

/// Where a person dragged onto a day lands, and who that sends to a day
/// they cannot serve.
typedef SwapDrop = ({SwapSide side, List<SwapAway> away});

/// The one rule for trading places in 安排服事 (#169): a trade never puts
/// anyone on a day they marked as one they cannot serve. The ways of
/// trading ask it (和別週交換, 先選一位, 拖曳) and so does the write
/// (RosterActions), so no way round it is left.
///
/// Only members count: a name typed in has no 不能服事的日子. It is the
/// same rule as 選人's 這天不行 (unavailableSpanOn), though 選人 only says
/// so and a trade is not made.
class SwapRule {
  const SwapRule(this.unavailable);

  /// Everyone's 不能服事的日子 known, by uid. None known (not loaded yet)
  /// allows everything, as 選人 does.
  final Map<String, UnavailableDays> unavailable;

  /// Who [role]'s trade of [from] with [to] puts on a day they cannot
  /// serve: [from]'s person on [to]'s day, then [to]'s on [from]'s.
  List<SwapAway> awayOnPerson(String role, SwapSide from, SwapSide to) => [
    ?_away(role, from.roster, from.person, to.roster),
    ?_away(role, to.roster, to.person, from.roster),
  ];

  /// [awayOnPerson] for trading the whole of [role] (withDutySwapped):
  /// everyone on it on [a] on [b]'s day, then everyone on [b] on [a]'s.
  List<SwapAway> awayOnDuty(String role, Roster a, Roster b) {
    List<String> on(Roster r) => r.duties.where((d) => d.role == role).firstOrNull?.people ?? const [];
    return [
      for (final p in on(a)) ?_away(role, a, p, b),
      for (final p in on(b)) ?_away(role, b, p, a),
    ];
  }

  /// Whether [person], on [role] on [from], can land anywhere on [to]
  /// (personSwapOn) that sends nobody to a day they cannot serve.
  bool canPersonSwapTo(String role, Roster from, String person, Roster to) => personSwapTargets(
    role,
    from,
    person,
    to,
  ).any((s) => awayOnPerson(role, SwapSide(from, person), s).isEmpty);

  /// Where [person] dragged from [from] onto [to] lands (personSwapOn),
  /// with who that sends to a day they cannot serve. Null where they
  /// cannot go at all.
  SwapDrop? drop(String role, Roster from, String person, Roster to, {String? at}) {
    final side = personSwapOn(role, from, person, to, at: at);
    return side == null ? null : (side: side, away: awayOnPerson(role, SwapSide(from, person), side));
  }

  /// Throws [SwapRefused] when the trade of [from] with [to] is one this
  /// rule does not allow.
  void checkPerson(String role, SwapSide from, SwapSide to) {
    final away = awayOnPerson(role, from, to);
    if (away.isNotEmpty) throw SwapRefused(away);
  }

  /// [checkPerson] for trading the whole of [role].
  void checkDuty(String role, Roster a, Roster b) {
    final away = awayOnDuty(role, a, b);
    if (away.isNotEmpty) throw SwapRefused(away);
  }

  SwapAway? _away(String role, Roster here, String? person, Roster there) {
    if (person == null) return null;
    final uid = here.duties.where((d) => d.role == role).firstOrNull?.uids[person];
    if (uid == null) return null;
    final span = unavailableSpanOn(there, uid, unavailable);
    // As cannotServeOn: a duty they ticked is one they can still serve.
    return span == null || span.allows(there, role) ? null : (name: person, day: there.day, note: span.note);
  }
}
