import 'package:flutter/foundation.dart' show setEquals;

import 'day.dart';
import 'models.dart';
import 'staff_order.dart';
import 'stand_in.dart' show unavailableSpanOn;

/// Name → uid for members whose name is unique in the church.
///
/// Two members with the same name get no uid: picking one would be a guess
/// and could send the reminder to the wrong person. Unbound names remain
/// visible guests but never become a member's personal services/reminders.
Map<String, String> uniqueNameIds(Iterable<Member> members) {
  final ids = <String, String>{};
  final duplicates = <String>{};
  for (final m in members) {
    final name = m.name.trim();
    if (name.isEmpty) continue;
    if (ids.containsKey(name)) duplicates.add(name);
    ids[name] = m.uid;
  }
  return {
    for (final e in ids.entries)
      if (!duplicates.contains(e.key)) e.key: e.value,
  };
}

/// [roster] with [role]'s people set to [people], sorted by [order].
/// Existing assignments keep their identity; new exact unique member names
/// receive a uid unless explicitly picked as guests. Adds a missing duty.
/// [groupIds]: the 小組 picked, by name (服事交給小組); a 小組 already on
/// it stays one.
Roster withPeople(
  Roster roster,
  String role,
  List<String> people, {
  required Map<String, String> nameIds,
  required StaffOrder order,
  Set<String> guestNames = const {},
  Map<String, String> groupIds = const {},
  bool undecided = false,
}) {
  final previous = roster.duties.where((d) => d.role == role).firstOrNull;
  final cleaned = <String>[];
  for (final p in people) {
    final name = p.trim();
    if (name.isNotEmpty && !cleaned.contains(name)) cleaned.add(name);
  }
  final sorted = order.sort(role, cleaned);
  String? groupOf(String name) => groupIds[name] ?? (guestNames.contains(name) ? null : previous?.groupOf(name));
  final duty = Duty(
    role: role,
    people: sorted,
    uids: {
      for (final name in sorted)
        if (!guestNames.contains(name) && groupOf(name) == null)
          name: ?((previous?.people.contains(name) ?? false) ? previous!.uids[name] : nameIds[name]),
    },
    groups: {
      for (final name in sorted) name: ?groupOf(name),
    },
    // 先空著: 待定 on purpose, only while nobody is on it.
    undecided: undecided && sorted.isEmpty,
  );
  final exists = roster.duties.any((d) => d.role == role);
  return roster.copyWith(
    duties: exists ? [for (final d in roster.duties) d.role == role ? duty : d] : [...roster.duties, duty],
  );
}

Roster withoutDuty(Roster roster, String role) => roster.copyWith(
  duties: [
    for (final d in roster.duties)
      if (d.role != role) d,
  ],
);

/// The person in one duty on one day, a side of a swap.
class SwapSide {
  const SwapSide(this.roster, this.person);

  final Roster roster;

  /// Null for a day where nobody has the duty yet: the other person moves
  /// there.
  final String? person;
}

/// Swaps [a] and [b] in [role]. Both days are returned and must be written
/// together. People are re-sorted by [order], so the main person stays
/// first wherever they land (self-host swapped in place, which left them
/// second).
(Roster, Roster) swapPeople(
  String role,
  SwapSide a,
  SwapSide b, {
  required Map<String, String> nameIds,
  required StaffOrder order,
}) {
  List<String> replaced(Roster r, String? out, String? into) {
    final people = [
      for (final d in r.duties)
        if (d.role == role) ...d.people,
    ];
    final next = [
      for (final p in people)
        if (p != out) p,
    ];
    if (into != null && !next.contains(into)) next.add(into);
    return next;
  }

  Map<String, String> transferredIds(SwapSide source) {
    final ids = {...nameIds};
    final person = source.person;
    if (person == null) return ids;
    ids.remove(person);
    final duty = source.roster.duties.where((d) => d.role == role).firstOrNull;
    final uid = duty?.uids[person];
    if (uid != null) ids[person] = uid;
    return ids;
  }

  // A 小組 (服事交給小組) goes as itself.
  Map<String, String> transferredGroups(SwapSide source) {
    final person = source.person;
    final id = person == null ? null : source.roster.duties.where((d) => d.role == role).firstOrNull?.groupOf(person);
    return {?person: ?id};
  }

  final aNext = withPeople(
    a.roster,
    role,
    replaced(a.roster, a.person, b.person),
    nameIds: transferredIds(b),
    groupIds: transferredGroups(b),
    order: order,
  );
  final bNext = withPeople(
    b.roster,
    role,
    replaced(b.roster, b.person, a.person),
    nameIds: transferredIds(a),
    groupIds: transferredGroups(a),
    order: order,
  );
  return (aNext, bNext);
}

/// Swap targets for [person] in [role] on [from]: every other day's people
/// in that duty, plus days where the duty is empty. People already serving
/// [role] on [from] are left out (swapping with them changes nothing).
List<SwapSide> swapTargets(
  Iterable<Roster> days,
  Roster from,
  String role,
  String person,
) {
  final here = {
    for (final d in from.duties)
      if (d.role == role) ...d.people,
  };
  final result = <SwapSide>[];
  for (final r in days) {
    if (r.day == from.day) continue;
    final duty = r.duties.where((d) => d.role == role).firstOrNull;
    if (duty == null) continue;
    final others = [
      for (final p in duty.people)
        if (p != person && !here.contains(p)) p,
    ];
    if (duty.people.contains(person)) continue;
    if (duty.people.isEmpty) {
      result.add(SwapSide(r, null));
    } else {
      for (final p in others) {
        result.add(SwapSide(r, p));
      }
    }
  }
  return result;
}

/// Where [person], on [role] on [from], lands when dragged onto [to] (#90):
/// trading with [at], someone on it there, or, with nobody there, moving
/// there. Null where they cannot go: [at] is already on it on [from], or
/// [person] on [to]; the same day; a day with no meeting.
SwapSide? personSwapOn(String role, Roster from, String person, Roster to, {String? at}) =>
    _personTargets(role, from, person, to).where((s) => s.person == at).firstOrNull;

/// Whether [person], on [role] on [from], can land anywhere on [to]
/// ([personSwapOn]): with [unavailable] known, somewhere that sends nobody
/// to a day they cannot serve ([personSwapAway], #169).
bool canSwapPersonTo(
  String role,
  Roster from,
  String person,
  Roster to, {
  Map<String, UnavailableDays> unavailable = const {},
}) => _personTargets(
  role,
  from,
  person,
  to,
).any((s) => personSwapAway(role, SwapSide(from, person), s, unavailable).isEmpty);

/// One a trade would put on a day they marked as one they cannot serve
/// (#169): [name] on [day], with the reason they gave, if any.
typedef SwapAway = ({String name, Day day, String note});

/// Who [role]'s trade of [from] with [to] puts on a day they cannot
/// serve: [from]'s person on [to]'s day, then [to]'s on [from]'s. Only
/// members count: a name typed in has no 不能服事的日子. The same rule as
/// 選人's 這天不行 (unavailableSpanOn).
List<SwapAway> personSwapAway(String role, SwapSide from, SwapSide to, Map<String, UnavailableDays> unavailable) => [
  ?_away(role, from.roster, from.person, to.roster, unavailable),
  ?_away(role, to.roster, to.person, from.roster, unavailable),
];

/// [personSwapAway] for trading the whole of [role] (withDutySwapped):
/// everyone on it on [a] on [b]'s day, then everyone on [b] on [a]'s.
List<SwapAway> dutySwapAway(String role, Roster a, Roster b, Map<String, UnavailableDays> unavailable) {
  List<String> on(Roster r) => r.duties.where((d) => d.role == role).firstOrNull?.people ?? const [];
  return [
    for (final p in on(a)) ?_away(role, a, p, b, unavailable),
    for (final p in on(b)) ?_away(role, b, p, a, unavailable),
  ];
}

SwapAway? _away(String role, Roster here, String? person, Roster there, Map<String, UnavailableDays> unavailable) {
  if (person == null) return null;
  final uid = here.duties.where((d) => d.role == role).firstOrNull?.uids[person];
  if (uid == null) return null;
  final span = unavailableSpanOn(there, uid, unavailable);
  return span == null ? null : (name: person, day: there.day, note: span.note);
}

List<SwapSide> _personTargets(String role, Roster from, String person, Roster to) {
  if (from.noService || to.noService) return const [];
  final here = from.duties.where((d) => d.role == role).firstOrNull;
  if (here == null || !here.people.contains(person)) return const [];
  return swapTargets([to], from, role, person);
}

/// Whether [role] on [from] can be traded with [to] (#90): another day
/// that has the duty, with other people on it, or nobody.
bool canSwapDuty(String role, Roster from, Roster to) {
  if (from.day == to.day || from.noService || to.noService) return false;
  final a = from.duties.where((d) => d.role == role).firstOrNull;
  final b = to.duties.where((d) => d.role == role).firstOrNull;
  return a != null && b != null && !setEquals(a.people.toSet(), b.people.toSet());
}

/// [a] and [b] with whoever is on [role] traded, as they are (names, and
/// the members among them): moved there when the other has nobody. Both
/// have the duty (canSwapDuty), and are written together.
(Roster, Roster) withDutySwapped(String role, Roster a, Roster b) {
  Duty of(Roster r) => r.duties.firstWhere((d) => d.role == role);
  Roster put(Roster r, Duty from) => r.copyWith(
    duties: [for (final d in r.duties) d.role == role ? from : d],
  );
  return (put(a, of(b)), put(b, of(a)));
}

/// The exact saved documents shown before a future bulk change. Neither
/// planning nor extending the draft horizon writes any document.
class FutureRosterPlan {
  FutureRosterPlan({
    required Map<String, Roster?> before,
    required Map<String, Roster?> after,
    List<Roster> conflicts = const [],
  }) : before = Map.unmodifiable(before),
       after = Map.unmodifiable(after),
       conflicts = List.unmodifiable(conflicts);

  final Map<String, Roster?> before;
  final Map<String, Roster?> after;
  final List<Roster> conflicts;
  bool get isEmpty => before.isEmpty;
}

/// Removes only an exact unbound guest from this duty after today. The
/// same text bound to a member, another duty/service, today and history stay.
FutureRosterPlan planGuestRemoval({
  required Iterable<Roster> saved,
  required String type,
  required String role,
  required String name,
  required Day today,
}) {
  final before = <String, Roster?>{};
  final after = <String, Roster?>{};
  for (final r in saved) {
    if (r.isEvent || r.type != type || !r.day.isAfter(today)) continue;
    final duty = r.duties.where((d) => d.role == role).firstOrNull;
    if (duty == null || !duty.people.contains(name) || duty.uids.containsKey(name) || duty.groups.containsKey(name)) {
      continue;
    }
    before[r.id] = r;
    after[r.id] = r.copyWith(
      duties: [
        for (final d in r.duties)
          if (d.role == role)
            d.copyWith(
              people: [
                for (final p in d.people)
                  if (p != name) p,
              ],
            )
          else
            d,
      ],
    );
  }
  return FutureRosterPlan(before: before, after: after);
}

/// Explicitly updates wording only on saved future services. A destination
/// duty already present is a conflict, not an invitation to merge identities.
FutureRosterPlan planDutyRename({
  required Iterable<Roster> saved,
  required String type,
  required String from,
  required String to,
  required Day today,
}) {
  final before = <String, Roster?>{};
  final after = <String, Roster?>{};
  final conflicts = <Roster>[];
  if (from == to) return FutureRosterPlan(before: before, after: after);
  for (final r in saved) {
    if (r.isEvent || r.type != type || !r.day.isAfter(today) || !r.duties.any((d) => d.role == from)) continue;
    if (r.duties.any((d) => d.role == to)) {
      conflicts.add(r);
      continue;
    }
    before[r.id] = r;
    after[r.id] = r.copyWith(
      duties: [
        for (final d in r.duties) d.role == from ? d.copyWith(role: to) : d,
      ],
    );
  }
  return FutureRosterPlan(before: before, after: after, conflicts: conflicts);
}

/// Renames only future saved tags, keeping each day's chosen color. A
/// same-name destination is a conflict rather than silently dropping a tag.
FutureRosterPlan planEventRename({
  required Iterable<Roster> saved,
  required String type,
  required String from,
  required String to,
  required Day today,
}) {
  final before = <String, Roster?>{};
  final after = <String, Roster?>{};
  final conflicts = <Roster>[];
  if (from == to) return FutureRosterPlan(before: before, after: after);
  for (final r in saved) {
    if (r.isEvent || r.type != type || !r.day.isAfter(today) || !r.events.any((e) => e.name == from)) continue;
    if (r.events.any((e) => e.name == to)) {
      conflicts.add(r);
      continue;
    }
    before[r.id] = r;
    after[r.id] = r.copyWith(
      events: [
        for (final e in r.events) e.name == from ? EventTag(name: to, color: e.color) : e,
      ],
    );
  }
  return FutureRosterPlan(before: before, after: after, conflicts: conflicts);
}

/// [candidates] not on [roster] yet; only those [arranges] lets them
/// add (a 事工's 負責人, those it leads).
List<String> addableDuties(Roster roster, Iterable<String> candidates, Arranges arranges) {
  final present = {for (final d in roster.duties) d.role};
  return [
    for (final d in candidates)
      if (!present.contains(d) && arranges.has(d)) d,
  ];
}

/// Whether picking [people] for [duty] (with [guestNames] kept as names,
/// not members) changes who is on it: someone put on or taken off, or a
/// member now a guest of the same name, or a name now the 小組 of that
/// name ([groupIds], 服事交給小組) or no longer. Order is the staff
/// order's, not the pick's.
bool pickChanges(
  Duty duty,
  List<String> people, {
  Set<String> guestNames = const {},
  Map<String, String> groupIds = const {},
}) =>
    !setEquals(people.toSet(), duty.people.toSet()) ||
    guestNames.any(duty.uids.containsKey) ||
    guestNames.any(duty.groups.containsKey) ||
    groupIds.entries.any((e) => duty.groupOf(e.key) != e.value);
