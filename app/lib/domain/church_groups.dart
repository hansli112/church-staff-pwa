import 'models.dart';

/// A group of the church with its name.
typedef NamedGroup = ({ChurchGroup group, String name});

/// The church's groups (#82–#85), each with its name: its services, 事工
/// (with its service's when two share one, MinistrySettings.nameOf) and
/// 小組, a 小組 resolved with the service it is in. What lists, names
/// or looks up a group asks this, so a 小組 never reaches a rule without
/// its service.
class ChurchGroups {
  ChurchGroups({
    required ServiceSettings services,
    required MinistrySettings ministries,
    required List<SmallGroupDetails> smallGroups,
    List<Gathering> gatherings = const [],
  }) : _services = services,
       _ministries = ministries,
       _smallGroups = smallGroups,
       _gatherings = gatherings;

  final ServiceSettings _services;
  final MinistrySettings _ministries;
  final List<SmallGroupDetails> _smallGroups;
  final List<Gathering> _gatherings;

  /// Every group to pick from, in order: the services in use, the 事工,
  /// the 小組; not a 其他聚會, which is only for its 人數.
  List<NamedGroup> get all => [
    for (final s in _services.services) (group: ServiceGroup(s.id), name: s.name),
    for (final m in _ministries.ministries) (group: MinistryGroup(m.id), name: _ministries.nameOf(m.id)),
    for (final g in _smallGroups) (group: g.group, name: g.name),
  ];

  /// The group [key] ([ChurchGroup.key]) names, with its name, a service
  /// no longer in use too; null for the church's ('') or one gone.
  NamedGroup? byKey(String key) => switch (ChurchGroup.parse(key)) {
    ServiceGroup(:final id) => switch (_services.byId(id)) {
      final s? => (group: ServiceGroup(id), name: s.name),
      null => null,
    },
    MinistryGroup(:final id) => switch (_ministries.byId(id)) {
      final m? => (group: MinistryGroup(id), name: _ministries.nameOf(m.id)),
      null => null,
    },
    SmallGroup(:final id) => switch (_smallGroups.byId(id)) {
      final g? => (group: g.group, name: g.name),
      null => null,
    },
    GatheringGroup(:final id) => switch (_gatherings.where((g) => g.id == id).firstOrNull) {
      final g? => (group: GatheringGroup(id), name: g.name),
      null => null,
    },
    null => null,
  };

  /// The groups [me] leads, as 負責人, 牧者 or 小組長: services, then 事工,
  /// then 小組. A whole church's 牧者, every service, in the church's order.
  List<NamedGroup> ledBy(Member me) => [
    if (me.groups.contains(Group.pastors))
      for (final s in _services.services) (group: ServiceGroup(s.id), name: s.name)
    else
      for (final id in me.leadTypes)
        if (_services.byId(id) case final s?) (group: ServiceGroup(id), name: s.name),
    for (final id in me.leadMinistries)
      if (_ministries.byId(id) != null) (group: MinistryGroup(id), name: _ministries.nameOf(id)),
    for (final g in _smallGroups)
      if (me.leadSmallGroups.contains(g.id)) (group: g.group, name: g.name),
  ];

  /// Whose [me] may make an event (#84), in order: the church's (null)
  /// first for admins and 行政, then each of [all] whose events they write.
  List<NamedGroup?> eventGroupsOf(Member me) => [
    if (me.mayWriteEvent(null, const [''])) null,
    for (final g in all)
      if (me.mayWriteEvent(null, [g.group.key])) g,
  ];
}

/// Whose a new event is without asking (#84), of [keys] (whose it may be,
/// [ChurchGroup.key], null the church's): [from]'s when it is one of them,
/// made from that group's page; the church's for admins and 行政 (it among
/// [keys]), changed in 屬於 if need be, since only they change the church's
/// events; or the only one; or, a 負責人 with several, the [last] one they
/// gave an event to when it is still theirs to give it to (2026-12-06,
/// changed in 屬於 like any other app's default). Null when 新增活動 asks
/// first: several to pick from and none chosen before, or none at all
/// (nothing to make).
({String? key})? newEventGroup(List<String?> keys, {String? from, String? last}) => switch (keys) {
  _ when from != null && keys.contains(from) => (key: from),
  _ when keys.contains(null) => (key: null),
  [final only] => (key: only),
  _ when last != null && keys.contains(last) => (key: last),
  _ => null,
};
