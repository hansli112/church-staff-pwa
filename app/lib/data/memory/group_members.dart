part of 'memory_backend.dart';

/// [MemoryChurchData] as functions/src/groupMembers.ts and
/// pendingMembers.ts do it: setGroupMember, setDuty and addByName decide
/// every row of testdata/callables.json as the functions do.
mixin _MemoryGroupMembers on _MemoryChurchBase {
  @override
  Stream<List<PendingMember>> pendingMembers() => _b.watch(() {
    _requireRosterEditors();
    // As functions/src/family.ts onHouseholdWritten keeps it.
    final households = (_b.households[churchId] ?? const {}).values;
    return [
      for (final p in (_b.pendingMembers[churchId] ?? const {}).values)
        p.copyWith(
          heardBy: {
            for (final h in households)
              if (h.noAccount.contains(p.id))
                for (final u in h.people)
                  if (!h.noAccount.contains(u)) u,
          },
        ),
    ];
  }, equals: _sameList);

  @override
  Future<void> setPendingIdentities(
    String id,
    List<Identity> identities, {
    List<String>? pastorOff,
  }) async {
    _requireAdmin();
    final pending = _b.pendingMembers[churchId];
    final p = pending?[id];
    if (p == null) throw const CloudException(CloudErrorCode.notFound);
    pending![id] = p.copyWith(identities: identities, pastorOff: pastorOff);
    _b.notify();
  }

  /// As functions/src/servicePastors.ts setServicePastor: by an admin, of a
  /// 牧者; nobody is told, nor any notification turned off.
  Future<bool> setServicePastor(String uid, String service, {required bool leads, bool lead = false}) async {
    _functionAdmin();
    var wasLead = false;
    await _b.write(() {
      final ids = _b.services[churchId]?.ids ?? const <String>[];
      final member = _b.members[churchId]?[uid];
      final pending = _b.pendingMembers[churchId]?[uid];
      if (member == null && pending == null) throw const CloudException(CloudErrorCode.notFound);
      if (!ids.contains(service)) throw const CloudException(CloudErrorCode.unknown);
      final identities = member?.identities ?? pending!.identities;
      if (!identities.any((i) => i is PastorIdentity)) throw const CloudException(CloudErrorCode.conflict);
      wasLead = member?.leadTypes.contains(service) == true && identities.contains(ServiceLead(service));
      if (member != null) {
        _b.members[churchId]![uid] = member.asServicePastor(service, leads: leads, lead: lead, ids: ids);
      } else {
        // Someone with no account is 負責人 of nothing.
        _b.pendingMembers[churchId]![uid] = pending!.copyWith(
          identities: identities,
          pastorOff: [...pending.pastorOff.where((s) => s != service), if (!leads) service],
        );
      }
    });
    return wasLead;
  }

  @override
  Future<void> deletePendingMember(String id) async {
    _requireAdmin();
    await _b.write(() {
      _b.pendingMembers[churchId]?.remove(id);
      _b.pendingRosterIds[churchId]?.remove(id);
      _b.claimAsks[churchId]?.removeWhere((_, a) => a.pendingId == id);
      _leaveFamilies(_b, churchId, id);
      // As onPendingMemberDeleted (dropUnavailable, repointFillers).
      _b.unavailable[churchId]?.remove(id);
      _repointFillers(_b, churchId, id, null);
    });
  }

  @override
  Future<void> compareAndSetMember({required Member before, required Member after}) async {
    if (before.uid != after.uid) throw ArgumentError('member uid cannot change');
    _requireAdmin();
    if (after.uid == _uid && !after.isAdmin) {
      throw const CloudException(CloudErrorCode.permissionDenied);
    }
    _checkName(after.name);
    await _b.write(() {
      final members = _b.members[churchId]!;
      final current = members[after.uid];
      if (current == null) throw const CloudException(CloudErrorCode.notFound);
      if (!current.sameAdminFields(before)) {
        if (current.sameAdminFields(after)) return;
        throw const CloudException(CloudErrorCode.conflict);
      }
      // As memberToJson writes it.
      members[after.uid] = current.copyWith(
        name: after.name,
        role: after.role,
        groups: after.groups,
        zones: after.zones,
        identities: after.identities,
        pastorOff: after.pastorOff,
        smallGroups: after.smallGroups,
        ministryStaff: after.ministryStaff,
        // As functions/src/triggers.ts onPastorMade: every service's
        // 服事表異動 off for one just made a whole church's 牧者.
        mutedNotifications: after.pastorOnly && !current.pastorOnly
            ? {...current.mutedNotifications, NotificationKind.rosterOversight}
            : null,
      );
    });
  }

  Future<void> setGroupMember(
    String uid,
    ChurchGroup group, {
    required bool member,
    List<String> duties = const [],
    List<String> smallGroups = const [],
  }) async {
    await _b.write(() {
      // As functions/src/groupMembers.ts: the group as it is now, then who
      // may move whom.
      final me = _b.requireMember(churchId);
      final members = _b.members[churchId]!;
      final service = switch (group) {
        ServiceGroup(:final id) => _b.services[churchId]!.byId(id),
        MinistryGroup() || SmallGroup() || GatheringGroup() => null,
      };
      final ministry = switch (group) {
        MinistryGroup(:final id) => _b.ministries[churchId]?.byId(id),
        _ => null,
      };
      final small = switch (group) {
        SmallGroup(:final id) => _b.smallGroups[churchId]?[id],
        _ => null,
      };
      final known = switch (group) {
        ServiceGroup() => service != null,
        MinistryGroup() => ministry != null,
        // A 其他聚會 has no 同工 of its own.
        GatheringGroup() => throw const CloudException(CloudErrorCode.unknown),
        SmallGroup() => small != null,
      };
      if (!known) throw const CloudException(CloudErrorCode.permissionDenied);
      final pending = _b.pendingMembers[churchId]?[uid];
      final them = members[uid] ?? (pending == null ? null : _pendingAsTarget(pending));
      if (them == null) throw const CloudException(CloudErrorCode.notFound);
      if (!me.mayMove(them, small?.group ?? group)) {
        throw const CloudException(CloudErrorCode.permissionDenied);
      }
      if (duties.any((d) => !(service?.duties.contains(d) ?? true))) throw const CloudException(CloudErrorCode.unknown);
      final next = them.inGroupAs(
        group,
        member: member,
        duties: duties.toSet().toList(),
        smallGroups: smallGroups.toSet().toList(),
      );
      if (pending == null) {
        members[uid] = next;
        return;
      }
      // One without an account may be in a 小組 by the name their move kept.
      _b.pendingMembers[churchId]![uid] = pending.copyWith(
        smallGroups: next.smallGroups,
        ministryStaff: next.ministryStaff,
        zones: [
          for (final z in next.zones)
            if (small != null && !member && z.serviceType == small.service)
              z.copyWith(
                smallGroups: [
                  for (final g in z.smallGroups)
                    if (g.trim() != small.name.trim()) g,
                ],
              )
            else
              z,
        ],
      );
    });
  }

  /// Pending member [p] as setGroupMember and setDuty read them: their own
  /// 小組 by ID, those their move named left in their zones.
  static Member _pendingAsTarget(PendingMember p) => Member(
    uid: p.id,
    name: p.name,
    role: p.role,
    groups: p.groups,
    zones: p.zones,
    smallGroups: p.smallGroups,
    ministryStaff: p.ministryStaff,
  );

  Future<String> addByName(String name, ChurchGroup group) async {
    var id = '';
    await _b.write(() {
      // As functions/src/groupMembers.ts addByName.
      final me = _b.requireMember(churchId);
      final named = _text(name, TextLimits.profileName);
      final known = switch (group) {
        ServiceGroup(:final id) => _b.services[churchId]!.byId(id) != null,
        MinistryGroup(:final id) => _b.ministries[churchId]?.byId(id) != null,
        SmallGroup(:final id) => _b.smallGroups[churchId]?[id] != null,
        GatheringGroup() => throw const CloudException(CloudErrorCode.unknown),
      };
      // A 小組 as its service's lead sees it: [mayMove] reads its service.
      final of = switch (group) {
        SmallGroup(:final id) => _b.smallGroups[churchId]?[id]?.group ?? group,
        _ => group,
      };
      if (!known || !me.addsStaffTo(of)) throw const CloudException(CloudErrorCode.permissionDenied);
      final key = nameKey(named);
      final pending = _b.pendingMembers[churchId] ??= {};
      if ([
        ..._b.members[churchId]!.values.map((m) => m.name),
        ...pending.values.map((p) => p.name),
      ].any((n) => nameKey(n) == key)) {
        throw const CloudException(CloudErrorCode.duplicateName);
      }
      id = 'named-${pending.length + 1}-${_b.clock().microsecondsSinceEpoch}';
      pending[id] = PendingMember(
        id: id,
        name: named,
        zones: [if (group is ServiceGroup) Zone(serviceType: group.id)],
        smallGroups: {if (group is SmallGroup) group.id},
        ministryStaff: {if (group is MinistryGroup) group.id},
      );
    });
    return id;
  }

  Future<void> grantDuty(String uid, String serviceType, String duty) =>
      _setDuty(uid, serviceType, duty, (m) => m.withDuty(serviceType, duty), granting: true);

  Future<void> revokeDuty(String uid, String serviceType, String duty) =>
      _setDuty(uid, serviceType, duty, (m) => m.withoutDuty(serviceType, duty), granting: false);

  /// As functions/src/groupMembers.ts setDuty: [change] applied to member
  /// [uid] as they are when written, by whoever edits [duty]'s list.
  Future<void> _setDuty(
    String uid,
    String serviceType,
    String duty,
    Member Function(Member) change, {
    required bool granting,
  }) async {
    await _b.write(() {
      final me = _b.requireMember(churchId);
      final service = _b.services[churchId]!.byId(serviceType);
      if (service == null || !me.editsDutyList(serviceType, duty)) {
        throw const CloudException(CloudErrorCode.permissionDenied);
      }
      final pending = _b.pendingMembers[churchId]?[uid];
      final now = _b.members[churchId]![uid] ?? (pending == null ? null : _pendingAsTarget(pending));
      if (now == null) throw const CloudException(CloudErrorCode.notFound);
      if (granting && !service.duties.contains(duty)) throw const CloudException(CloudErrorCode.unknown);
      if (pending == null) {
        _b.members[churchId]![uid] = change(now);
      } else {
        _b.pendingMembers[churchId]![uid] = pending.copyWith(zones: change(now).zones);
      }
    });
  }

  @override
  Future<void> removeMember(String uid) async {
    final target = _b.memberOf(churchId, uid);
    // Leaving needs no open church: a member of a suspended one may go.
    final allowed = uid == _uid
        ? target != null && !target.isAdmin
        : _b.isActiveMember(churchId, _uid) && (_me?.isAdmin ?? false);
    if (!allowed) throw const CloudException(CloudErrorCode.permissionDenied);
    await _b.write(() {
      _b.members[churchId]!.remove(uid);
      // As onMemberDeleted: the church's notifications go with them, their
      // 不能服事的日子, and their place in a family.
      _b.notifications[uid]?.removeWhere((n) => n.churchId == churchId);
      _b.unavailable[churchId]?.remove(uid);
      _b.unavailableAsked[churchId]?.remove(uid);
      _b.unavailableSent[churchId]?.remove(uid);
      _leaveFamilies(_b, churchId, uid);
      _b._releaseCalendar(churchId, uid);
    });
  }
}
