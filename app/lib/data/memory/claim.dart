part of 'memory_backend.dart';

/// [MemoryChurchData] as functions/src/claim.ts and claimAsks.ts do it:
/// claiming and mergePending decide every row of testdata/callables.json
/// as the functions do.
mixin _MemoryClaim on _MemoryChurchBase implements ClaimData {
  Future<void> renamePending(String id, String name) async {
    await _b.renameHeld?.future;
    // As functions/src/claim.ts renamePending. The name is looked at before who may.
    final named = _text(name, TextLimits.profileName);
    final me = _b.functionAccess(churchId, allowed: (me) => me.inGroup(Group.rosterEditors))!;
    final pending = _b.pendingMembers[churchId] ?? {};
    final p = pending[id];
    if (p == null) throw const CloudException(CloudErrorCode.notFound);
    if (!me.isAdmin && p.role == Role.admin) throw const CloudException(CloudErrorCode.permissionDenied);
    final key = nameKey(named);
    if ([
      ..._b.members[churchId]!.values.map((m) => m.name),
      for (final o in pending.values)
        if (o.id != id) o.name,
    ].any((n) => nameKey(n) == key)) {
      throw const CloudException(CloudErrorCode.duplicateName);
    }
    _renameOnRosters(id, p.name, named);
    pending[id] = PendingMember(
      id: p.id,
      name: named,
      email: p.email,
      role: p.role,
      groups: p.groups,
      zones: p.zones,
      smallGroups: p.smallGroups,
      ministryStaff: p.ministryStaff,
      mutedNotifications: p.mutedNotifications,
      identities: p.identities,
    );
    _b.notify();
  }

  Future<void> renameMember(String uid, String name) async {
    await _b.renameHeld?.future;
    // As functions/src/renames.ts renameMember. The name is looked at before who may.
    final named = _text(name, TextLimits.profileName);
    final me = _b.functionAccess(churchId, allowed: (me) => me.inGroup(Group.rosterEditors))!;
    final members = _b.members[churchId]!;
    final m = members[uid];
    if (m == null) throw const CloudException(CloudErrorCode.notFound);
    if (!me.isAdmin && m.isAdmin) throw const CloudException(CloudErrorCode.permissionDenied);
    final key = nameKey(named);
    if ([
      for (final o in members.values)
        if (o.uid != uid) o.name,
      ...(_b.pendingMembers[churchId] ?? {}).values.map((p) => p.name),
    ].any((n) => nameKey(n) == key)) {
      throw const CloudException(CloudErrorCode.duplicateName);
    }
    _renameOnRosters(uid, m.name, named);
    members[uid] = m.copyWith(name: named);
    _b.notify();
  }

  /// [id], once [old], is [named] now on the rosters and staff orders, and
  /// in their families.
  void _renameOnRosters(String id, String old, String named) {
    _renameInFamilies(_b, churchId, id, named);
    final staffOrders = _b.staffOrders[churchId] ?? {};
    for (final e in [...staffOrders.entries]) {
      staffOrders[e.key] = StaffOrder({
        for (final r in e.value.rankingsByRole.entries) r.key: [for (final n in r.value) n == old ? named : n],
      });
    }
    final rosters = _b.rosters[churchId]!;
    for (final key in [...rosters.keys]) {
      final value = rosters[key]!;
      if (!value.duties.any((d) => d.uids.containsValue(id))) continue;
      rosters[key] = value.copyWith(duties: [for (final d in value.duties) d.renamed(id, named)]);
    }
  }

  @override
  Stream<List<ClaimAsk>> asks() => _b.watch(() {
    _requireAdmin();
    return (_b.claimAsks[churchId] ?? const <String, ClaimAsk>{}).values.toList();
  }, equals: _sameList);

  @override
  Stream<ClaimAsk?> askOf(String uid) => _b.watch(() {
    // As firestore.rules: their own, or an admin.
    final me = _b.requireMember(churchId);
    if (me.uid != uid && !me.isAdmin) throw const CloudException(CloudErrorCode.permissionDenied);
    return _b.claimAsks[churchId]?[uid];
  });

  @override
  Future<List<ClaimCandidate>> candidates() async {
    // As functions/src/claimAsks.ts claimCandidates.
    _b.functionAccess(churchId, allowed: (_) => true);
    final groups = {for (final g in _b.smallGroups[churchId]?.values ?? const <SmallGroupDetails>[]) g.id: g.name};
    return [
      for (final p in (_b.pendingMembers[churchId] ?? const <String, PendingMember>{}).values)
        if (p.name.trim().isNotEmpty)
          ClaimCandidate(
            pendingId: p.id,
            name: p.name.trim(),
            smallGroups: {
              for (final id in p.smallGroups)
                if (groups[id] case final name? when name.isNotEmpty) name,
              for (final z in p.zones) ...z.smallGroups,
            }.toList(),
            serves: _servesOfPending(_b, churchId, p),
          ),
    ];
  }

  Future<void> askClaim(String? pendingId) async {
    // As functions/src/claimAsks.ts askClaim (the admins' push aside).
    final me = _b.functionAccess(churchId, allowed: (_) => true)!;
    final asks = _b.claimAsks[churchId] ??= {};
    if (pendingId == null) {
      asks.remove(me.uid);
    } else {
      final p = _b.pendingMembers[churchId]?[pendingId];
      if (p == null) throw const CloudException(CloudErrorCode.notFound);
      asks[me.uid] = ClaimAsk(uid: me.uid, name: me.name, pendingId: pendingId, pendingName: p.name);
    }
    _b.notify();
  }

  Future<void> answerClaim(String uid, {required bool allow}) async {
    _functionAdmin();
    final ask = _b.claimAsks[churchId]?[uid];
    if (ask == null) throw const CloudException(CloudErrorCode.notFound);
    if (allow) await mergePending(ask.pendingId, uid);
    _b.claimAsks[churchId]?.remove(uid);
    _b.notify();
  }

  Future<void> mergePending(String pendingId, String uid) async {
    _functionAdmin();
    await _b.mergeHeld?.future;
    final p = _b.pendingMembers[churchId]?[pendingId];
    final m = _b.memberOf(churchId, uid);
    if (p == null || m == null) throw const CloudException(CloudErrorCode.notFound);
    _b.members[churchId]![uid] = _merged(_b, churchId, m, p, carry: true);
    _settlePending(_b, churchId, pendingId, uid);
    _b.notify();
  }
}
