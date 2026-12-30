part of 'memory_backend.dart';

/// [MemoryChurchData] as functions/src/rosterChange.ts and ledDuties.ts
/// do it, with firestore.rules for a day written directly.
mixin _MemoryRosters on _MemoryChurchBase {
  @override
  Stream<List<Roster>> rosters({required Day from}) => _b.watch(() {
    _requireMember();
    return (_b.rosters[churchId]!.values.where((r) => !r.lastDay.isBefore(from)).toList()
      ..sort((a, b) => a.day.compareTo(b.day)));
  }, equals: _sameList);

  @override
  Stream<StaffOrder> staffOrder(String serviceType) => _b.watch(() {
    _requireMember();
    return _b.staffOrders[churchId]![serviceType] ?? StaffOrder();
  });

  @override
  Future<List<Roster>> pastRosters({required Day from, required Day before}) async {
    _requireMember();
    return [
      for (final r in _b.rosters[churchId]!.values)
        if (!r.day.isBefore(from) && r.day.isBefore(before)) r,
    ];
  }

  @override
  Future<Roster?> rosterBefore({required String serviceType, required Day before}) async {
    _requireMember();
    Roster? latest;
    for (final r in _b.rosters[churchId]!.values) {
      if (r.forEvent != null || r.type != serviceType || !r.day.isBefore(before)) continue;
      if (latest == null || r.day.isAfter(latest.day)) latest = r;
    }
    return latest;
  }

  @override
  Future<List<Roster>> eventRosters() async {
    _requireMember();
    return [
      for (final r in _b.rosters[churchId]!.values)
        if (r.forEvent case final e? when !e.cancelled) r,
    ]..sort((a, b) => b.day.compareTo(a.day));
  }

  /// The way the app sends it: [by]'s of only some duties of its days
  /// as ledDuties.ts, the rest as whole days.
  @override
  Future<void> saveRosters(RosterChange change, {required Member? by}) =>
      change.onlyLedDutiesBy(by) ? _saveLedDuties(change) : _saveRosters(change);

  /// [change] as whole days, as firestore.rules lets them be written.
  Future<void> _saveRosters(RosterChange change) async {
    final RosterChange(:staffOrder) = change;
    final uid = _uid;
    await _b.write(() {
      if (_uid != uid) throw const CloudException(CloudErrorCode.permissionDenied);
      _requireMember();
      final saved = _b.rosters[churchId]!;
      final savedOrder = switch (staffOrder) {
        final o? => _b.staffOrders[churchId]![o.serviceType] ?? StaffOrder(),
        null => null,
      };
      if (!change.before.keys.every((id) => change.expects(id, saved[id])) || savedOrder != staffOrder?.before) {
        // Saved already: this change sent before, its answer lost.
        if (change.before.keys.every((id) => change.landed(id, saved[id])) && savedOrder == staffOrder?.after) return;
        throw const CloudException(CloudErrorCode.conflict);
      }
      if (staffOrder case final order?) _requireRosterEditor(order.serviceType);
      // Check every permission before changing anything (including deletes).
      for (final entry in change.after.entries) {
        final roster = entry.value ?? saved[entry.key];
        if (roster == null) continue;
        if (entry.value == null) {
          roster.isEvent ? _requireEventRosterEditor(roster.forEvent!.groups) : _requireRosterEditor(roster.type);
        } else {
          _requireRosterWrite(roster);
        }
      }
      for (final entry in change.after.entries) {
        if (entry.value == null) {
          saved.remove(entry.key);
        } else {
          saved[entry.key] = entry.value!.copyWith(saved: true);
        }
      }
      _plan(change);
      if (staffOrder case final order?) _b.staffOrders[churchId]![order.serviceType] = order.after;
    });
  }

  /// [change] by a 負責人 of only some duties of its days.
  Future<void> _saveLedDuties(RosterChange change) async {
    final uid = _uid;
    await _b.write(() {
      // As functions/src/ledDuties.ts: compared first, then only the duties
      // the caller's 事工 lead.
      if (_uid != uid) throw const CloudException(CloudErrorCode.permissionDenied);
      final me = _b.requireMember(churchId);
      final saved = _b.rosters[churchId]!;
      final grants = <DutyLead>[];
      for (final id in change.before.keys) {
        if (!change.expects(id, saved[id])) throw const CloudException(CloudErrorCode.conflict);
      }
      for (final entry in change.after.entries) {
        final next = entry.value;
        final was = change.before[entry.key];
        final day = next ?? was;
        if (day == null || (saved[entry.key]?.forEvent?.cancelled ?? false)) {
          throw const CloudException(CloudErrorCode.permissionDenied);
        }
        final roles = me.ledDuties(day.isEvent ? null : day.type);
        final template = day.isEvent ? const <String>[] : _b.services[churchId]!.byId(day.type)?.duties ?? const [];
        final ministryLead = !day.isEvent && me.leadMinistries.isNotEmpty;
        final added = addedLedDuty(ministryLead: ministryLead, template: template, before: was, after: next);
        if (!mayAddLedDuty(
          ministryLead: ministryLead,
          roles: roles,
          template: template,
          before: was,
          after: next,
        )) {
          throw const CloudException(CloudErrorCode.permissionDenied);
        }
        if (added != null && !roles.contains(added)) grants.add(DutyLead(day.type, added));
        if (was == null && !day.isEvent && !_b.services[churchId]!.ids.contains(day.type)) {
          throw const CloudException(CloudErrorCode.unknown);
        }
      }
      if (grants.isNotEmpty) {
        // Only a name nobody else leads in that service, and what the
        // rules let a member document hold.
        final others = _b.members[churchId]!.values.where((m) => m.uid != me.uid);
        for (final g in grants) {
          if (others.any((m) => m.ledDuties(g.service).contains(g.duty))) {
            throw const CloudException(CloudErrorCode.permissionDenied, reason: CloudReason.dutyHasLead);
          }
        }
        final led = [
          ...me.identities,
          for (final g in grants)
            if (!me.identities.contains(g)) g,
        ];
        final leading = {for (final d in led.whereType<DutyLead>()) '${d.service}/${d.duty}'};
        if (led.length > 20 || leading.length > 100) {
          throw const CloudException(CloudErrorCode.quotaExceeded, reason: CloudReason.tooManyLedDuties);
        }
        _b.members[churchId]![me.uid] = me.withIdentities(led);
      }
      _plan(change);
      for (final entry in change.after.entries) {
        // The day's order stays as it was: only the duties are written.
        saved[entry.key] = entry.value!.copyWith(saved: true, dutyOrder: saved[entry.key]?.dutyOrder ?? const []);
      }
    });
  }

  /// Keeps whom a change made in 安排服事 puts on or takes off, but the
  /// editor, for 通知同工. A change told at once, their own, or on and off
  /// again leaves nothing waiting once they have what they had before.
  void _plan(RosterChange change) {
    final waiting = _b.planned[churchId] ??= {};
    for (final MapEntry(key: id, value: now) in change.after.entries) {
      final was = change.before[id];
      final day = now ?? was;
      if (day == null || day.isEvent) continue;
      final uids = {
        for (final r in [?was, ?now])
          for (final d in r.duties) ...d.uids.values,
      };
      for (final uid in uids) {
        // As functions/src/rosterNewsPeople.ts planned: one of the 同工
        // without an account yet has no member to tell, but maybe a family.
        if (!_b.members[churchId]!.containsKey(uid) &&
            !(_b.households[churchId]?.values.any((h) => h.noAccount.contains(uid)) ?? false)) {
          continue;
        }
        final before = was?.dutiesOf(uid: uid) ?? const <String>[];
        final after = now?.dutiesOf(uid: uid) ?? const <String>[];
        if (setEquals(before.toSet(), after.toSet())) continue;
        final key = '$id/$uid';
        final entry = waiting[key];
        final roles = plannedAfter(
          entry?.roles,
          before: before,
          after: after,
          told: !change.via.waitsForNotice || uid == _uid,
        );
        if (roles == null) {
          waiting.remove(key);
        } else {
          waiting[key] = (service: entry?.service ?? day.type, roles: roles);
        }
      }
    }
  }

  @override
  Stream<List<PlannedWait>> plannedWaiting(String serviceType) => _b.watch(() {
    _requireRosterEditors();
    return [
      for (final MapEntry(:key, :value) in (_b.planned[churchId] ?? const {}).entries)
        if (value.service == serviceType)
          (rosterId: key.split('/').first, uid: key.split('/').last, roles: value.roles),
    ];
  }, equals: _sameList);

  /// Me, who may press 通知同工 for [serviceTypes]: who arranges every one.
  Member _requireArranges(List<String> serviceTypes) {
    final me = _b.requireMember(churchId);
    for (final serviceType in serviceTypes) {
      if (!_b.services[churchId]!.ids.contains(serviceType) || !me.arranges(serviceType).any) {
        throw const CloudException(CloudErrorCode.permissionDenied);
      }
    }
    return me;
  }

  /// As functions/src/notificationsOff.ts.
  Future<Set<String>> notificationsOff(List<String> serviceTypes, List<String> ids) async {
    _b.requireNetwork();
    final me = _requireArranges(serviceTypes);
    if (!_b.minimumBuilds.showNotificationsOff) return const {};
    final members = _b.members[churchId]!;
    bool on(String uid) =>
        !_b.noDevice.contains(uid) &&
        !(members[uid]?.mutedNotifications.contains(NotificationKind.rosterChange) ?? true);
    final off = <String>{};
    for (final id in ids) {
      if (id == me.uid || !_tellable(me, serviceTypes, id)) continue;
      final hear = members.containsKey(id)
          ? [id]
          : [
              for (final h in _b.households[churchId]?.values ?? const <Household>[])
                if (h.noAccount.contains(id)) ...h.people.where((u) => u != me.uid && members.containsKey(u)),
            ];
      if (hear.isNotEmpty && !hear.any(on)) off.add(id);
    }
    return off;
  }

  /// Whether [me] could tell [id] with 通知同工 for [serviceTypes]: of the
  /// services and duties they arrange, on a list, on a day ahead, or with
  /// news waiting. Admins and 行政, who arrange every service, anyone.
  bool _tellable(Member me, List<String> serviceTypes, String id) {
    final who = _b.members[churchId]![id] ?? _b.pendingMembers[churchId]?[id]?.asMember(const []);
    if (who == null) return false;
    if (me.inGroup(Group.rosterEditors)) return true;
    final today = _b.churches[churchId]!.timeZone.today(_b.clock());
    return serviceTypes.any((type) {
      final arranges = me.arranges(type);
      final groups = _b.smallGroups[churchId] ?? const <String, SmallGroupDetails>{};
      return who.zones.any((z) => z.serviceType == type && (arranges.all || z.duties.any(arranges.has))) ||
          arranges.all && who.smallGroups.any((g) => groups[g]?.service == type) ||
          _b.rosters[churchId]!.values.any(
            (r) =>
                r.type == type &&
                !r.day.isBefore(today) &&
                r.dutiesOf(uid: id, smallGroups: who.smallGroups).any(arranges.has),
          ) ||
          (_b.planned[churchId] ?? const {}).entries.any((e) {
            final [rosterId, uid] = e.key.split('/');
            if (uid != id || e.value.service != type) return false;
            final day = _b.rosters[churchId]![rosterId];
            // Of a day gone by nobody is told.
            if (day != null && day.lastDay.isBefore(today)) return false;
            final holds = day?.dutiesOf(uid: id) ?? const <String>[];
            final news = plannedTold(e.value.roles, holds, arranges);
            return news.added.isNotEmpty || news.removed.isNotEmpty;
          });
    });
  }

  Future<PlannedNotice> notifyPlanned(List<String> serviceTypes) async {
    var people = 0;
    await _b.write(() {
      final me = _requireArranges(serviceTypes);
      final saved = _b.rosters[churchId] ?? const <String, Roster>{};
      final today = _b.churches[churchId]!.timeZone.today(_b.clock());
      final waiting = _b.planned[churchId] ??= {};
      // Each person once, whatever number of the services they are on.
      final told = <String>{};
      for (final MapEntry(:key, :value) in waiting.entries.toList()) {
        if (!serviceTypes.contains(value.service)) continue;
        // As functions/src/rosterNewsQueue.ts notifyPlanned: of the duties I
        // arrange, everyone but me; the rest still waits.
        final arranges = me.arranges(value.service);
        final [rosterId, uid] = key.split('/');
        final day = saved[rosterId];
        if (day != null && day.lastDay.isBefore(today)) {
          waiting.remove(key);
          continue;
        }
        final news = plannedTold(value.roles, day?.dutiesOf(uid: uid) ?? const [], arranges);
        // One without an account is heard of by their family, but me.
        final heard =
            _b.members[churchId]!.containsKey(uid) ||
            (_b.households[churchId]?.values.any(
                  (h) => h.noAccount.contains(uid) && h.people.any((u) => u != me.uid && !h.noAccount.contains(u)),
                ) ??
                false);
        if (uid != me.uid && heard && (news.added.isNotEmpty || news.removed.isNotEmpty)) told.add(uid);
        if (news.next == null) {
          waiting.remove(key);
        } else {
          waiting[key] = (service: value.service, roles: news.next!);
        }
      }
      people = told.length;
    });
    return (people: people, later: false);
  }
}
