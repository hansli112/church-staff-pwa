import 'models.dart';
import 'name_order.dart';
import 'staff_order.dart';

// Who is in a group, who leads it, and who may be added to it: what the
// pages of 聚會與事工 list, worked out from the 同工 and the rosters.

/// Someone who served [ServiceGroup]'s duties without being one of its
/// 同工: each duty and how many times.
typedef Candidate = ({Member member, Map<String, int> served});

/// A group's 同工 by name, who may be added to it by name, and for a
/// service who served it without being one, those who may be added.
typedef GroupPeople = ({List<Member> staff, List<Member> addable, List<Candidate> candidates});

int _byName(Member a, Member b) => compareNames(a.name, b.name);

/// Who served service [group] on [rosters] and is not one of its 同工,
/// most served first.
List<Candidate> groupCandidates(ServiceGroup group, List<Roster> rosters, List<Member> members) {
  final byUid = {for (final m in members) m.uid: m};
  final served = <String, Map<String, int>>{};
  for (final r in rosters) {
    if (r.forEvent?.cancelled ?? false) continue;
    for (final d in r.duties) {
      if (r.isEvent || r.type != group.id) continue;
      for (final uid in {for (final name in d.people) ?d.uids[name]}) {
        final m = byUid[uid];
        if (m == null || m.isIn(group)) continue;
        final mine = served[uid] ??= {};
        mine[d.role] = (mine[d.role] ?? 0) + 1;
      }
    }
  }
  int total(Map<String, int> s) => s.values.fold(0, (a, b) => a + b);
  return [
    for (final e in served.entries) (member: byUid[e.key]!, served: e.value),
  ]..sort((a, b) {
    final t = total(b.served).compareTo(total(a.served));
    return t != 0 ? t : compareNames(a.member.name, b.member.name);
  });
}

/// [group]'s 同工 by name, who [me] may add to it by name, and for a
/// service who served it on [rosters] without being one, those [me] may
/// add, offered to who manages it: not to 行政, who add from the whole
/// church's 同工 (2026-12-13). [rosters] are read only for a service.
GroupPeople groupPeople(Member me, List<Member> members, ChurchGroup group, {List<Roster> rosters = const []}) => (
  staff: [...members.where((m) => m.isIn(group))]..sort(_byName),
  addable: [
    for (final m in members)
      if (!m.isIn(group) && me.mayMove(m, group)) m,
  ]..sort(_byName),
  candidates: group is ServiceGroup && me.managesGroup(group)
      ? [
          for (final c in groupCandidates(group, rosters, members))
            if (me.mayMove(c.member, group)) c,
        ]
      : const <Candidate>[],
);

/// Who among [members] leads [group] ([Member.leadsGroup]), by name.
List<Member> groupLeads(ChurchGroup group, List<Member> members) => [
  ...members.where((m) => m.leadsGroup(group)),
]..sort(_byName);

/// Who among [members] is [duty]'s own 負責人 in [serviceType], by name:
/// not the service's.
List<Member> dutyLeads(String serviceType, String duty, List<Member> members) {
  final lead = DutyLead(serviceType, duty);
  return [
    for (final m in members)
      if (m.identities.contains(lead)) m,
  ]..sort(_byName);
}

/// Who is on the list of [duty] in [serviceType] among [members], in its
/// staff [order].
List<Member> dutyPeople(List<Member> members, String serviceType, String duty, StaffOrder order) {
  final byName = {
    for (final m in members)
      if (m.serves(serviceType, duty)) m.name: m,
  };
  return [
    for (final name in order.orderedCandidates(duty, [...byName.keys]..sort(compareNames))) byName[name]!,
  ];
}
