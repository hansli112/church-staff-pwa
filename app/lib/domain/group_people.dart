import 'models.dart';
import 'name_order.dart';
import 'staff_order.dart';

// Who is in a group, who leads it, and who may be added to it: what the
// pages of 聚會與事工 list, worked out from the 同工.

/// A group's 同工 by name, and who may be added to it by name.
typedef GroupPeople = ({List<Member> staff, List<Member> addable});

int _byName(Member a, Member b) => compareNames(a.name, b.name);

/// [group]'s 同工 by name, and who [me] may add to it by name.
GroupPeople groupPeople(Member me, List<Member> members, ChurchGroup group) => (
  staff: [...members.where((m) => m.isIn(group))]..sort(_byName),
  addable: [
    for (final m in members)
      if (!m.isIn(group) && me.mayMove(m, group)) m,
  ]..sort(_byName),
);

/// Whether [group]'s page lists [m] as leading it: [Member.leadsGroup], but
/// a service as [shownAsPastor] has it.
bool listedAsLead(Member m, ChurchGroup group) => switch (group) {
  ServiceGroup(:final id) => m.leadTypes.contains(id) || shownAsPastor(m.identities, m.pastorOff, id),
  _ => m.leadsGroup(group),
};

/// Who among [members] [group]'s page lists as leading it ([listedAsLead]),
/// by name.
List<Member> groupLeads(ChurchGroup group, List<Member> members) => [
  ...members.where((m) => listedAsLead(m, group)),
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
