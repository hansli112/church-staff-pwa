part of 'memory_backend.dart';

class MemoryChurchData extends _MemoryChurchBase
    with
        _MemorySmallGroups,
        _MemoryRosters,
        _MemoryUnavailable,
        _MemorySwaps,
        _MemoryServiceSettings,
        _MemoryGroupMembers,
        _MemoryInvites,
        _MemoryChurch,
        _MemoryClaim,
        _MemoryFamily {
  MemoryChurchData(super._b, super.churchId);

  /// Each call as its functions/src file makes it, in the part beside it.
  @override
  Future<R> run<R>(ChurchCall<R> call) async {
    final Future<Object?> answer = switch (call) {
      AnswerJoinRequest(:final uid, :final allow) => answerJoinRequest(uid, allow: allow),
      DeleteSmallGroup(:final id) => deleteSmallGroup(id),
      OrderSmallGroups(:final service, :final ids) => orderSmallGroups(service, ids),
      NotifyPlanned(:final serviceTypes) => notifyPlanned(serviceTypes),
      NotificationsOff(:final serviceTypes, :final ids) => notificationsOff(serviceTypes, ids),
      AskCover(:final roster, :final duty, :final to) => askCover(roster, duty, to: to),
      CoverCandidatesCall(:final roster, :final duty) => coverCandidates(roster, duty),
      SwapCandidates(:final roster, :final duty) => swapCandidates(roster, duty),
      AskSwap(:final roster, :final duty, :final other, :final uid) => askSwap(roster, duty, other, uid),
      AnswerSwap(:final id, :final yes) => answerSwap(id, yes: yes),
      UndoSwap(:final id) => undoSwap(id),
      WithdrawSwap(:final id) => withdrawSwap(id),
      AskUnavailable(:final serviceType, :final from, :final to) => askUnavailable(serviceType, from: from, to: to),
      RemindUnavailable(:final serviceType, :final from, :final to) => remindUnavailable(
        serviceType,
        from: from,
        to: to,
      ),
      SaveUnavailable(:final days, :final uid, :final since) => saveUnavailable(days, uid: uid, since: since),
      SendUnavailable(:final month) => sendUnavailable(month: month),
      SetGroupMember(:final uid, :final group, :final member, :final duties, :final smallGroups) => setGroupMember(
        uid,
        group,
        member: member,
        duties: duties,
        smallGroups: smallGroups,
      ),
      SetServicePastor(:final uid, :final service, :final leads, :final lead) => setServicePastor(
        uid,
        service,
        leads: leads,
        lead: lead,
      ),
      SetMinistryColor(:final id, :final color) => setMinistryColor(id, color),
      AddByName(:final name, :final group) => addByName(name, group),
      SetDuty(:final uid, :final serviceType, :final duty, on: true) => grantDuty(uid, serviceType, duty),
      SetDuty(:final uid, :final serviceType, :final duty, on: false) => revokeDuty(uid, serviceType, duty),
      RenameChurch(:final name) => renameChurch(name),
      SetTimeZone(:final timeZone) => setTimeZone(timeZone),
      DeleteChurch() => deleteChurch(),
      RestoreChurch() => restoreChurch(),
      MergePending(:final pendingId, :final uid) => mergePending(pendingId, uid),
      RenamePending(:final id, :final name) => renamePending(id, name),
      RenameMember(:final uid, :final name) => renameMember(uid, name),
      AskClaim(:final pendingId) => askClaim(pendingId),
      AnswerClaim(:final uid, :final allow) => answerClaim(uid, allow: allow),
      AddFamily(:final id) => addFamily(id),
      AnswerFamily(:final householdId, :final yes) => answerFamily(householdId, yes: yes),
      RemoveFamily(:final id) => removeFamily(id),
      RemoveFromHousehold(:final householdId, :final id) => removeFromHousehold(householdId, id),
    };
    return await answer as R;
  }

  @override
  late final MemoryCalendarData calendar = MemoryCalendarData(this);

  @override
  CalendarWrites get calendarWrites => calendar;

  @override
  late final ChurchLinkData churchLink = _MemoryChurchLink(this);

  @override
  late final WebhookData webhook = _MemoryWebhook(this);

  @override
  late final PhoneCalendarData phoneCalendar = _MemoryPhoneCalendar(this);

  @override
  late final PhotoData photos = _MemoryPhotos(this);

  @override
  late final AttendanceData attendance = _MemoryAttendance(this);

  @override
  late final OfferingData offering = _MemoryOffering(this);

  @override
  late final RosterNoteData rosterNotes = _MemoryRosterNotes(this);

  @override
  late final ShareSnapshotData shareSnapshots = _MemoryShareSnapshots(this);

  @override
  late final ReadOnceData readOnce = _MemoryReadOnce(this);

  // As MemoryChurchData's own, in their parts.

  @override
  UnavailableData get unavailable => this;

  @override
  SwapData get swaps => this;

  @override
  ClaimData get claims => this;

  @override
  FamilyData get family => this;

  @override
  JoiningData get joining => this;

  @override
  JoiningWrites get joiningWrites => this;
}

/// What every part of [MemoryChurchData] reads: the backend, who is asking,
/// and the checks the rules and functions/src/access.ts make.
abstract class _MemoryChurchBase implements ChurchData {
  _MemoryChurchBase(this._b, this.churchId);

  final MemoryBackend _b;

  @override
  final String churchId;

  String? get _uid => _b.auth.currentUser?.uid;
  Member? get _me => _b.memberOf(churchId, _uid);

  void _requireMember() => _b.requireMember(churchId);

  void _requireAdmin() => _b.requireAdmin(churchId);

  /// The IDs of the services the church has now.
  List<String> get _currentServices => [...?_b.services[churchId]?.services.map((s) => s.id)];

  /// Admins and roster editors: the member list and pending members.
  /// The member list: admins, 行政 and whoever leads something
  /// (firestore.rules readsMembers).
  void _requireRosterEditors() {
    if (!_b.requireMember(churchId).readsMembers(_currentServices)) {
      throw const CloudException(CloudErrorCode.permissionDenied);
    }
  }

  /// A service the church has configured, which the member may edit.
  void _requireRosterEditor(String type) {
    final me = _b.requireMember(churchId);
    if (!me.editsRostersOf(type, _b.services[churchId]!.ids)) {
      throw const CloudException(CloudErrorCode.permissionDenied);
    }
  }

  /// Events' rosters, which are in no service.
  void _requireEventRosterEditor([Iterable<String> groups = const []]) {
    if (!_b.requireMember(churchId).canEditEventRoster(groups)) {
      throw const CloudException(CloudErrorCode.permissionDenied);
    }
  }

  /// Writing [r] over what is saved at its ID, as firestore.rules allow: a
  /// service's day by whoever arranges it, an event's roster by 行政, admins
  /// and its group's 負責人 (the saved group; a new one's as given), and
  /// only as [appMayWriteRoster] lets the app.
  void _requireRosterWrite(Roster r) {
    final saved = _b.rosters[churchId]![r.id];
    if (!appMayWriteRoster(saved, r)) throw const CloudException(CloudErrorCode.permissionDenied);
    // 沒有聚會的原因, as firestore.rules bound it (at most 30 characters).
    if (!withinTextLimit(r.noServiceReason, TextLimits.noServiceReason)) {
      throw const CloudException(CloudErrorCode.permissionDenied);
    }
    if (!r.isEvent) return _requireRosterEditor(r.type);
    _requireEventRosterEditor((saved ?? r).forEvent!.groups);
  }

  @override
  Stream<Church?> church() => _b.watch(() {
    if (_b.memberOf(churchId, _uid) == null) {
      throw const CloudException(CloudErrorCode.permissionDenied);
    }
    return _b.churches[churchId];
  });

  @override
  Stream<Member?> member(String uid) => _b.watch(() => _b.memberOf(churchId, uid));

  @override
  Stream<List<Member>> members() => _b.watch(() {
    _requireRosterEditors();
    return _b.members[churchId]!.values.toList();
  }, equals: _sameList);

  @override
  Stream<ServiceSettings> services() => _b.watch(() {
    _requireMember();
    return _b.services[churchId]!;
  });

  @override
  Stream<MinistrySettings> ministries() => _b.watch(() {
    _requireMember();
    return _b.ministries[churchId] ?? const MinistrySettings();
  });

  /// The group [key] names, a 小組 with its service, for who may see it.
  ChurchGroup? _group(String key) => switch (ChurchGroup.parse(key)) {
    SmallGroup(:final id) => _b.smallGroups[churchId]?[id]?.group ?? SmallGroup(id),
    final g => g,
  };

  void _requireAttendanceWriter(String key) {
    final group = _group(key);
    if (group == null || !_b.requireMember(churchId).writesAttendance(group)) {
      throw const CloudException(CloudErrorCode.permissionDenied);
    }
  }

  /// As [_requireAttendanceWriter], or one the group asked to (fillers), or,
  /// a service's [day], one on a duty it names that day (fillerDuties):
  /// AttendanceFillers.fillsOn; without a [day], every day's only.
  void _requireAttendanceFiller(String key, [Day? day]) {
    final group = _group(key);
    final record = _b.attendance[churchId]?[key];
    final me = _b.requireMember(churchId);
    if (group == null) throw const CloudException(CloudErrorCode.permissionDenied);
    final fillers = AttendanceFillers(
      group,
      fillers: record?.fillers ?? const [],
      fillerDuties: record?.fillerDuties ?? const [],
      duties: day == null || group is! ServiceGroup
          ? null
          : {day: _b.rosters[churchId]?[Roster.idFor(group.id, day)]?.duties ?? const <Duty>[]},
    );
    if (!(day == null ? fillers.fillsEveryDay(me) : fillers.fillsOn(me, day))) {
      throw const CloudException(CloudErrorCode.permissionDenied);
    }
  }

  /// Who sees everyone's 不能服事的日子 (firestore.rules arrangesRosters).
  void _requireArrangesRosters() {
    if (!_b.requireMember(churchId).arrangesRosters(_currentServices)) {
      throw const CloudException(CloudErrorCode.permissionDenied);
    }
  }

  // What the Cloud Functions do for the church: refused as
  // functions/src/access.ts refuses ([MemoryBackend.functionAccess]).

  Member _functionAdmin({bool allowClosed = false}) =>
      _b.functionAccess(churchId, allowed: (me) => me.isAdmin, allowClosed: allowClosed)!;

  /// As calendarWrite: an event of groups [before] (null: none yet) becoming
  /// [after] (null: deleted), judged by the event as the calendar has it
  /// (Member.mayWriteEvent).
  void _requireEventWrite(List<String>? Function() before, List<String>? after) {
    _b.functionAccess(
      churchId,
      // Admins and 行政 write any event: whose it was is looked up for
      // others, and anyone who leads nothing is refused before that.
      allowed: (me) =>
          me.inGroup(Group.calendarEditors) || (me.makesEvents(_currentServices) && me.mayWriteEvent(before(), after)),
    );
    if (after != null && eventGroupsOf(after) == null) {
      throw const CloudException(CloudErrorCode.unknown);
    }
  }

  /// As Google: one of its own events (CalendarEvent.googleOnly) is
  /// neither changed nor deleted here.
  void _requireChangeable(String? id) {
    if ((_b.calendarEvents[churchId] ?? const <CalendarEvent>[]).any((e) => e.id == id && e.googleOnly)) {
      throw const CloudException(CloudErrorCode.unknown, reason: CloudReason.googleOnly);
    }
  }

  /// Undoing a delete takes the cancelled roster of [restoreRosterOf]
  /// along: for a 負責人, only one of an event they could have deleted.
  void _requireRestore(String? restoreRosterOf) {
    if (restoreRosterOf == null) return;
    final from = _b.rosters[churchId]![Roster.idForEvent(restoreRosterOf)];
    if (from != null) _requireEventWrite(() => from.forEvent!.groups, null);
  }

  /// Event [id]'s groups as the calendar has them now, none the church's.
  List<String>? _groupsNow(String? id) {
    if (id == null) return null;
    for (final e in _b.calendarEvents[churchId] ?? const <CalendarEvent>[]) {
      if (e.id == id) return e.groups;
    }
    throw const CloudException(CloudErrorCode.notFound);
  }

  /// As the backend's photo calls (access.ts `arranges`): someone who
  /// arranges any of a service the church has.
  void _rosterEditorOf(String serviceType) => _b.functionAccess(
    churchId,
    allowed: (me) => _b.services[churchId]!.ids.contains(serviceType) && me.arranges(serviceType).any,
  );
}
