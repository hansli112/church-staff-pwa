part of 'models.dart';

/// What a member may do, from their 身分 and groups: the app's copy of
/// functions/src/powers.ts and firestore.rules, checked against both by
/// testdata/church_rules.json.
extension MemberPowers on Member {
  /// In [group]: admins hold every one, 行政 both (as the rules read them).
  bool inGroup(Group group) => isAdmin || groups.contains(group);

  /// A 牧者: in the pastors group.
  bool get isPastor => groups.contains(Group.pastors);

  /// Whether this member is a 牧者 of service [id]: every one, those made
  /// later too, but those taken off them ([Member.pastorOff]; none off an
  /// admin).
  bool pastorOf(String id) => isPastor && (isAdmin || !pastorOff.contains(id));

  /// A 牧者 nothing was taken off.
  bool get pastorOfEveryService => isPastor && (isAdmin || pastorOff.isEmpty);

  /// Whether this member leads service [id], as its 負責人 or 牧者.
  bool leadsService(String id) => pastorOf(id) || leadTypes.contains(id);

  /// Whether this member leads any service ([leadsService]), a 牧者 one of
  /// [current], those the church has now.
  bool leadsAnyService(Iterable<String> current) =>
      leadTypes.isNotEmpty || pastorOfEveryService || current.any(pastorOf);

  /// Whether this member leads anything, so picks people and adds 同工.
  bool leads(Iterable<String> current) =>
      leadsAnyService(current) || leadMinistries.isNotEmpty || leadSmallGroups.isNotEmpty || leadDuties.isNotEmpty;

  /// The service a 小組 is in, led by them; [id] '' for one in none, which
  /// only a 牧者 nothing was taken off leads (firestore.rules managesIn).
  bool _leadsServiceOf(String id) => id.isEmpty ? pastorOfEveryService : leadsService(id);

  /// Whether the 服事表 tab shows this member every service, not only
  /// their 牧區: admins, 行政 and a 牧者 nothing was taken off.
  bool get seesAllServices => inGroup(Group.rosterEditors) || pastorOfEveryService;

  /// Whether this member may edit all of a [serviceType] roster: admins,
  /// 行政 and its 負責人 or 牧者 (testdata/church_rules.json,
  /// rosterEditing).
  bool canEditRosters(String serviceType) => inGroup(Group.rosterEditors) || leadsService(serviceType);

  /// [canEditRosters], of a service among [serviceIds], those the church
  /// has had (settings/services `ids`: one taken off the list keeps its
  /// rosters editable): the backend and the rules refuse any other.
  bool editsRostersOf(String serviceType, Iterable<String> serviceIds) =>
      serviceIds.contains(serviceType) && canEditRosters(serviceType);

  /// Whether this member may edit all of an event's roster: admins and 行政.
  bool get canEditEventRosters => inGroup(Group.rosterEditors);

  /// Whether this member arranges any roster, and so sees who cannot serve
  /// when (不能服事的日子, #91; firestore.rules arrangesRosters): admins,
  /// 行政, and the 負責人 of a service (and its 牧者), a 事工 (its events')
  /// or a duty.
  bool arrangesRosters(Iterable<String> current) =>
      inGroup(Group.rosterEditors) || leadsAnyService(current) || leadMinistries.isNotEmpty || leadDuties.isNotEmpty;

  /// Whether this member keeps someone else's 不能服事的日子 (#91;
  /// testdata/church_rules.json unavailableWriting): admins and 行政
  /// anyone's; whoever else [arrangesRosters] only those without an
  /// account ([pending]), who have nobody to keep theirs. Everyone keeps
  /// their own.
  bool writesUnavailableFor({required bool pending, required Iterable<String> current}) =>
      inGroup(Group.rosterEditors) ||
      (pending && (leadsAnyService(current) || leadMinistries.isNotEmpty || leadDuties.isNotEmpty));

  /// The duties this member arranges on a day of [serviceType] (null: an
  /// event's, none) without editing all of it, as their 負責人; through
  /// the backend (editLedDuties).
  Set<String> ledDuties(String? serviceType) => {
    if (serviceType != null)
      for (final i in identities)
        if (i case DutyLead(:final service, :final duty) when service == serviceType) duty,
  };

  /// Whether this member leads [group]: a service as its 負責人 or 牧者, a
  /// 事工, or a 小組 as its 小組長.
  bool leadsGroup(ChurchGroup group) => switch (group) {
    ServiceGroup(:final id) => leadsService(id),
    MinistryGroup(:final id) => leadMinistries.contains(id),
    SmallGroup(:final id) => leadSmallGroups.contains(id),
    GatheringGroup() => false,
  };

  /// Whether this member manages [group]'s 同工: as an admin, its 負責人,
  /// or, for a 小組, its service's.
  bool managesGroup(ChurchGroup group) =>
      isAdmin ||
      leadsGroup(group) ||
      switch (group) {
        SmallGroup(:final service?) => _leadsServiceOf(service),
        _ => false,
      };

  /// Whether this member may open, change or close a 小組 of service
  /// [before] (null: none yet) as one of [after] (null: closed)
  /// (testdata/church_rules.json, smallGroupEditing): admins any; a
  /// service's 負責人 and 牧者 those in it.
  bool mayEditSmallGroup(String? before, String? after) =>
      isAdmin || ((before != null || after != null) && [before, after].every((s) => s == null || _leadsServiceOf(s)));

  /// Whether this member may set when 小組 [group] meets, and nothing else
  /// of it (testdata/church_rules.json, smallGroupScheduling): who may
  /// change it, and its 小組長.
  bool schedulesSmallGroup(SmallGroup group) =>
      leadsGroup(group) || (group.service != null && mayEditSmallGroup(group.service, group.service));

  /// Whether this member sets when [group] meets (聚會時間): a 小組's as
  /// [schedulesSmallGroup], not 行政; any other's who sets its 人數
  /// ([writesAttendance]).
  bool schedules(ChurchGroup group) => switch (group) {
    SmallGroup() => schedulesSmallGroup(group),
    _ => writesAttendance(group),
  };

  /// Whether this member sees every group's 人數 and puts them together
  /// (人數總覽, #93): admins and 行政.
  bool get overseesAttendance => inGroup(Group.rosterEditors);

  /// Whether this member sees the 人數 of [group] in 人數總覽: who puts them
  /// together, every group's; a 牧者, those of the services they lead and
  /// the 小組 in them, and every 事工's, 其他聚會's and 小組's in no service,
  /// whatever was taken off them (2026-12-22); a closed 小組's (service
  /// null) only when nothing was.
  bool seesAttendance(ChurchGroup group) =>
      overseesAttendance ||
      (isPastor &&
          (pastorOfEveryService ||
              switch (group) {
                ServiceGroup(:final id) => pastorOf(id),
                SmallGroup(:final service) => service != null && (service.isEmpty || pastorOf(service)),
                MinistryGroup() || GatheringGroup() => true,
              }));

  /// Whether this member fills in the 人數 of [group], and sets when it
  /// meets and who else fills them in (testdata/church_rules.json,
  /// attendanceAccess, `manages`): admins and 行政 any, a 其他聚會's too; a
  /// service's 負責人 and 牧者 its own and its 小組'; a 小組長 their 小組's;
  /// a 事工's 負責人 theirs (#74).
  bool writesAttendance(ChurchGroup group) => overseesAttendance || managesGroup(group);

  /// Whether this member fills in the 人數 of [group], whose [fillers]
  /// (負責回報) they may be one of, and sees them.
  bool fillsAttendance(ChurchGroup group, List<String> fillers) => writesAttendance(group) || fillers.contains(uid);

  /// Whether this member sees the amounts of service [service]'s 奉獻
  /// (testdata/church_rules.json, offeringAccess, #135): admins, its 牧者,
  /// whoever the church named 財務, and 行政 once the church turned that on.
  bool seesOffering(OfferingAccess config, String service) => pastorOf(service) || _seesEveryOffering(config);

  /// Whether this member turns service [service]'s 奉獻統計 off and on: one
  /// who sets up its 人數 ([writesAttendance]) and sees its amounts, so
  /// neither 財務 alone nor its 聚會負責人 (firestore.rules says the same).
  bool switchesOffering(OfferingAccess config, String service) =>
      writesAttendance(ServiceGroup(service)) && seesOffering(config, service);

  /// Whether this member sees the amounts of any of [current], the
  /// services the church has now.
  bool seesAnyOffering(OfferingAccess config, Iterable<String> current) =>
      pastorOfEveryService || current.any(pastorOf) || _seesEveryOffering(config);

  bool _seesEveryOffering(OfferingAccess config) =>
      isAdmin || config.finance.contains(uid) || (config.officeSees && inGroup(Group.rosterEditors));

  /// Whether this member enters a service's 奉獻: who see them, 行政 (seeing
  /// them or not), and those asked to ([fillers]), who see none, only which
  /// weeks are filled in.
  bool writesOffering(OfferingAccess config, String service, List<String> fillers) =>
      seesOffering(config, service) || inGroup(Group.rosterEditors) || fillers.contains(uid);

  /// Whether 人數總覽 lists anything for them (#95): every group for
  /// admins and 行政; a service's and its 小組' for its 負責人 and 牧者; every
  /// 事工's and 其他聚會's too for a 牧者.
  bool get seesAttendanceOverview => overseesAttendance || isPastor || leadTypes.isNotEmpty;

  /// Whether this member sees the 人數 of [group]: who fills them in, and
  /// who sees it all the same ([seesAttendance]).
  bool readsAttendance(ChurchGroup group, [List<String> fillers = const []]) =>
      fillsAttendance(group, fillers) || seesAttendance(group);

  /// The group keys whose 人數 this member is reminded of, at 21:00 and on
  /// 首頁 (testdata/church_rules.json, attendanceReminded): a service's as
  /// its 負責人, not its 牧者, who only sees them; a 小組's as its 小組長; a
  /// 事工's as its 負責人 (#74).
  /// Those of the groups that asked them to fill theirs in (fillers) too:
  /// [AttendanceData.mine].
  List<String> get remindedAttendance => [
    ...{
      for (final i in identities)
        ...switch (i) {
          ServiceLead(:final service) => [ServiceGroup(service).key],
          SmallGroupLead(:final smallGroup) => [SmallGroup(smallGroup).key],
          _ => const <String>[],
        },
      for (final id in leadMinistries) MinistryGroup(id).key,
    },
  ];

  /// Whether this member is reminded of group [key]'s 人數, whose
  /// [fillers] (負責回報) they may be one of; a 負責人 taken off it
  /// ([leadsOff], 2026-12-13) is only when asked by name.
  bool remindedOf(String key, List<String> fillers, [List<String> leadsOff = const []]) =>
      (remindedAttendance.contains(key) && !leadsOff.contains(uid)) || fillers.contains(uid);

  /// [leadsGroup] by an event's group key; the church's ('') nobody leads.
  bool _leadsKey(String key) => switch (ChurchGroup.parse(key)) {
    final g? => leadsGroup(g),
    null => false,
  };

  /// Whether this member may add [target] to [group] or take them out
  /// (testdata/church_rules.json, groupMembership): an admin anyone; 行政
  /// anyone but an admin; the group's 負責人 (a 小組's service's too) only a
  /// plain 同工, since 身分 are the admin's to give.
  bool mayMove(Member target, ChurchGroup group) =>
      editsMember(target.role) || (managesGroup(group) && target.identities.isEmpty);

  /// Whether this member opens the page in 同工 of someone whose 身分 is
  /// [role], with an account or without one, and renames them
  /// (functions/src/renames.ts renameWrite): admins anyone; 行政 anyone
  /// but an admin. Moving them in and out of groups is [mayMove]'s.
  bool editsMember(Role role) => isAdmin || (inGroup(Group.rosterEditors) && role != Role.admin);

  /// Whether this member may add a plain 同工 to [group], someone new by
  /// name too (addByName): [mayMove] for one holding no 身分.
  bool addsStaffTo(ChurchGroup group) => inGroup(Group.rosterEditors) || managesGroup(group);

  /// Whether this member may put anyone on the list of [duty] in
  /// [serviceType], or take them off it (testdata/church_rules.json,
  /// dutyListEditing, #94): admins and 行政 any; a service's 負責人 and
  /// 牧者 its duties; a duty's 負責人 that duty. Being on a list gives
  /// nothing, so anyone may be put on it.
  bool editsDutyList(String serviceType, String duty) =>
      canEditRosters(serviceType) || ledDuties(serviceType).contains(duty);

  /// What this member arranges on a day of [serviceType]: all of it, or
  /// only the duties they are the 負責人 of.
  Arranges arranges(String serviceType) =>
      canEditRosters(serviceType) ? const Arranges.all() : Arranges.only(ledDuties(serviceType));

  /// As [arranges], on the roster of an event of [groups] (none: the
  /// church's): all of it for admins, 行政 and the 負責人 of any of the
  /// groups; nothing for anyone else.
  Arranges arrangesEvent(Iterable<String> groups) => canEditEventRoster(groups) ? const Arranges.all() : Arranges.none;

  /// Whether this member arranges all of an event's roster of [groups]
  /// (none: the church's; testdata/church_rules.json, rosterEditing, #87):
  /// admins, 行政 and the 負責人 of any one of the groups.
  bool canEditEventRoster(Iterable<String> groups) => canEditEventRosters || groups.any(_leadsKey);

  /// Whether this member may change an event of [before] groups (null: none
  /// yet) to [after] (null: deleted), none being the church's
  /// (testdata/church_rules.json, eventWriting, #87): admins and 行政 any;
  /// a 負責人 an event whose groups they all lead, as they were and as they
  /// would be, never the church's: so not one with a group they do not lead,
  /// nor taking such a group off it.
  bool mayWriteEvent(Iterable<String>? before, Iterable<String>? after) {
    if (inGroup(Group.calendarEditors)) return true;
    bool own(Iterable<String>? groups) => groups == null || (groups.isNotEmpty && groups.every(_leadsKey));
    return (before != null || after != null) && own(before) && own(after);
  }

  /// Whether this member may change or delete [event] as it is, keeping
  /// its groups: whether tapping it opens it to edit.
  bool editsEvent(CalendarEvent event) => mayWriteEvent(event.groups, event.groups);

  /// Whether this member changes the services' settings (settings/services):
  /// their duties, 常用特別活動 and when they meet. Admins only.
  bool get editsServiceSettings => isAdmin;

  /// Whether this member may save a change to service [serviceId] that
  /// changes [changes], its keys in settings/services that differ
  /// (testdata/church_rules.json, serviceDutyEditing): admins anything;
  /// its 負責人 and 牧者 only its duties, which take several people
  /// (2026-12-02) and its color (2026-12-11).
  bool editsService(String serviceId, Set<String> changes) =>
      isAdmin || (leadsService(serviceId) && changes.every(_serviceDutyKeys.contains));

  /// Whether this member changes the color of [group] (顏色, in settings and
  /// on the calendar's 顯示與篩選): a service's as [editsService] says, a
  /// 事工's by an admin or its 負責人; a 小組 and a 其他聚會 have none.
  bool editsGroupColor(ChurchGroup group) => switch (group) {
    ServiceGroup(:final id) => editsService(id, const {'color'}),
    MinistryGroup(:final id) => isAdmin || leadMinistries.contains(id),
    SmallGroup() || GatheringGroup() => false,
  };

  /// Whether this member adds, renames, reorders and deletes the duties of
  /// service [serviceId], and sets 多人服事 ([editsService]).
  bool editsServiceDuties(String serviceId) => editsService(serviceId, _serviceDutyKeys);

  /// Whether this member may make events: admins, 行政 and a group's
  /// 負責人, its own; not a duty's 負責人, whose duty is no group's
  /// (functions/src/powers.ts, makesEvents).
  bool makesEvents(Iterable<String> current) =>
      inGroup(Group.calendarEditors) ||
      leadsAnyService(current) ||
      leadMinistries.isNotEmpty ||
      leadSmallGroups.isNotEmpty;

  /// Whether this member sees the church's member list: admins, 行政 and
  /// whoever leads something.
  bool readsMembers(Iterable<String> current) => inGroup(Group.rosterEditors) || leads(current);

  /// What picking people for [duty] on [roster] may change besides who is
  /// on it that day, the church's [services] as they are.
  DutyRights rightsOnDuty(Roster roster, String duty, {ServiceSettings? services}) {
    if (roster.isEvent) return const DutyRights();
    final type = roster.type;
    final arrangesAll = arranges(type).all;
    // A duty only this day has: no list.
    final editsList = (services?.byId(type)?.duties.contains(duty) ?? false) && editsDutyList(type, duty);
    return DutyRights(
      // Putting someone on the list moves the staff order too: only whoever
      // arranges all of the day. A 事工's 負責人 only takes off, and puts
      // on from the duty's page (#94).
      putsOnList: arrangesAll && editsList,
      takesOffList: editsList,
      // The staff order is the whole service's: not a duty's 負責人's.
      reorders: arrangesAll,
      addsStaff: addsStaffTo(ServiceGroup(type)),
      dropsFutureGuests: true,
    );
  }
}

/// What picking people for a duty on a day may change besides who is on
/// it: [MemberPowers.rightsOnDuty]. An event's roster is in no service:
/// no list, no staff order of its own, no one to add to it.
@immutable
class DutyRights {
  const DutyRights({
    this.putsOnList = false,
    this.takesOffList = false,
    this.reorders = false,
    this.addsStaff = false,
    this.dropsFutureGuests = false,
  });

  /// Puts anyone on the duty's list, picking them.
  final bool putsOnList;

  /// Takes someone off the duty's list.
  final bool takesOffList;

  /// Drags the duty's staff order.
  final bool reorders;

  /// Adds a 同工 by a name typed (新增同工).
  final bool addsStaff;

  /// Takes a name arranged this once off the days ahead too (之後都不排).
  final bool dropsFutureGuests;
}

/// What of a service its 負責人 and 牧者 change (serviceDutyEditing).
const _serviceDutyKeys = {'duties', 'manyDuties', 'color'};
