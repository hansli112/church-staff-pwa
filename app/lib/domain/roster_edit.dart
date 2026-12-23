import 'package:flutter/foundation.dart' show setEquals;

import 'day.dart';
import 'models.dart';
import 'staff_order.dart';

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
  // Gone from the day's own order too: added again, it starts at the end.
  dutyOrder: [
    for (final o in roster.dutyOrder)
      if (o != role) o,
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
    personSwapTargets(role, from, person, to).where((s) => s.person == at).firstOrNull;

/// Every way [person], on [role] on [from], can land on [to], before
/// anyone's 不能服事的日子 is asked (SwapRule).
List<SwapSide> personSwapTargets(String role, Roster from, String person, Roster to) {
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

/// Takes duty [role] off the saved days of service [type] after today, its
/// people with it (#126); only those in [ids], when given. In day order.
FutureRosterPlan planDutyRemoval({
  required Iterable<Roster> saved,
  required String type,
  required String role,
  required Day today,
  Set<String>? ids,
}) {
  final days = [
    for (final r in saved)
      if (!r.isEvent &&
          r.type == type &&
          r.day.isAfter(today) &&
          (ids?.contains(r.id) ?? true) &&
          r.duties.any((d) => d.role == role))
        r,
  ]..sort((a, b) => a.day.compareTo(b.day));
  return FutureRosterPlan(
    before: {for (final r in days) r.id: r},
    after: {for (final r in days) r.id: withoutDuty(r, role)},
  );
}

/// The duties on [service]'s saved days after today, each with how many of
/// them: [gone], those the service no longer has, and [set], those it does,
/// in its order (移除服事項目).
({List<({String role, int days})> gone, List<({String role, int days})> set}) dutiesAhead({
  required Service service,
  required Iterable<Roster> saved,
  required Day today,
}) {
  final days = <String, int>{};
  for (final r in saved) {
    if (r.isEvent || r.type != service.id || !r.day.isAfter(today)) continue;
    for (final role in {for (final d in r.duties) d.role}) {
      days[role] = (days[role] ?? 0) + 1;
    }
  }
  List<({String role, int days})> counted(Iterable<String> roles) => [
    for (final role in roles)
      if (days[role] case final n?) (role: role, days: n),
  ];
  return (
    gone: counted(days.keys.where((role) => !service.duties.contains(role)).toList()..sort()),
    set: counted(service.duties),
  );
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
      // The day's own order keeps its place for the renamed duty.
      dutyOrder: [for (final o in r.dutyOrder) o == from ? to : o],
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
