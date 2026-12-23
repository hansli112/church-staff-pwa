part of 'memory_backend.dart';

/// [MemoryChurchData] as functions/src/serviceSettings.ts and
/// ministries.ts do it.
mixin _MemoryServiceSettings on _MemoryChurchBase {
  @override
  Future<void> compareAndSetMinistries({required List<Ministry> before, required List<Ministry> after}) async {
    _requireAdmin();
    await _b.write(() {
      final current = _b.ministries[churchId] ?? const MinistrySettings();
      if (!listEquals(current.ministries, before)) {
        if (listEquals(current.ministries, after)) return;
        throw const CloudException(CloudErrorCode.conflict);
      }
      _b.ministries[churchId] = current.withMinistries(after);
    });
  }

  /// As functions/src/ministries.ts setMinistryColor: an admin, or the
  /// 事工's 負責人.
  Future<void> setMinistryColor(String id, int color) async {
    await _b.write(() {
      final me = _b.requireMember(churchId);
      if (color < 0 || color >= Ministry.colorCount) throw const CloudException(CloudErrorCode.unknown);
      if (!me.isAdmin && !me.leadMinistries.contains(id)) {
        throw const CloudException(CloudErrorCode.permissionDenied);
      }
      final current = _b.ministries[churchId] ?? const MinistrySettings();
      if (current.ministries.every((m) => m.id != id)) throw const CloudException(CloudErrorCode.notFound);
      _b.ministries[churchId] = current.withColor(id, color);
    });
  }

  @override
  Future<void> compareAndSetServiceList({required List<Service> before, required List<Service> after}) async {
    _requireAdmin();
    if (after.length > Limits.services) {
      throw const CloudException(CloudErrorCode.permissionDenied);
    }
    await _b.write(() {
      final settings = _b.services[churchId]!;
      if (!listEquals(settings.services, before)) {
        if (listEquals(settings.services, after)) return;
        throw const CloudException(CloudErrorCode.conflict);
      }
      _b.services[churchId] = settings.withServices(after);
    });
  }

  @override
  Future<void> compareAndSetService({
    required Service before,
    required Service after,
    ({String from, String to})? dutyRename,
  }) async {
    await _b.write(() {
      // As functions/src/serviceSettings.ts (testdata/callables.json,
      // editService): what may be saved at all, then who may, then whether
      // it was changed since.
      final me = _b.requireMember(churchId);
      if (before.id != after.id ||
          ![before, after].every(_savableService) ||
          (dutyRename != null && !_renamesDuty(before, after, dutyRename))) {
        throw const CloudException(CloudErrorCode.unknown);
      }
      // Admins anything; its 負責人 and 牧者 its duties (serviceDutyEditing).
      if (!me.editsService(before.id, before.changesTo(after))) {
        throw const CloudException(CloudErrorCode.permissionDenied);
      }
      final settings = _b.services[churchId]!;
      if (settings.byId(before.id) != before) throw const CloudException(CloudErrorCode.conflict);
      if (dutyRename case final rename?) {
        final orders = _b.staffOrders[churchId]!;
        final order = orders[before.id];
        if (order?.rankingsByRole.containsKey(rename.to) ?? false) throw const CloudException(CloudErrorCode.conflict);
        bool affected(List<Zone> zones) =>
            zones.any((zone) => zone.serviceType == before.id && zone.duties.contains(rename.from));
        final changedMembers = _b.members[churchId]!.values.where((member) => affected(member.zones)).length;
        final changedPending = (_b.pendingMembers[churchId]?.values ?? const <PendingMember>[])
            .where((member) => affected(member.zones))
            .length;
        final changedDays = (_b.unavailable[churchId]?.values ?? const <UnavailableDays>[])
            .where((days) => days.withCanRenamed(before.id, rename.from, rename.to) != null)
            .length;
        if (1 +
                changedDays +
                changedMembers +
                changedPending +
                ((order?.rankingsByRole.containsKey(rename.from) ?? false) ? 1 : 0) >
            RosterChange.maxWrites) {
          throw const CloudException(CloudErrorCode.quotaExceeded, reason: CloudReason.tooManyChanges);
        }
        List<Zone> renamed(List<Zone> zones) => [
          for (final zone in zones)
            zone.serviceType == before.id
                ? zone.copyWith(
                    duties: {for (final duty in zone.duties) duty == rename.from ? rename.to : duty}.toList(),
                  )
                : zone,
        ];
        final members = _b.members[churchId]!;
        // The duty's 負責人 keep leading it under its new name.
        final leadOf = DutyLead(before.id, rename.from);
        for (final entry in members.entries.toList()) {
          var m = entry.value;
          if (affected(m.zones)) m = m.copyWith(zones: renamed(m.zones));
          if (m.identities.contains(leadOf)) {
            m = m.withIdentities([
              for (final i in m.identities) i == leadOf ? DutyLead(before.id, rename.to) : i,
            ]);
          }
          members[entry.key] = m;
        }
        final pending = _b.pendingMembers[churchId];
        if (pending != null) {
          for (final entry in pending.entries.toList()) {
            final member = entry.value;
            if (!affected(member.zones)) continue;
            pending[entry.key] = PendingMember(
              id: member.id,
              name: member.name,
              email: member.email,
              role: member.role,
              groups: member.groups,
              zones: renamed(member.zones),
              mutedNotifications: member.mutedNotifications,
            );
          }
        }
        if (order?.rankingsByRole.containsKey(rename.from) ?? false) {
          orders[before.id] = order!.withRolesRenamed({rename.from: rename.to});
        }
        // The days one ticked it as still possible (這天還可以做).
        final theirs = _b.unavailable[churchId] ?? <String, UnavailableDays>{};
        for (final MapEntry(key: uid, value: days) in theirs.entries.toList()) {
          final renamed = days.withCanRenamed(before.id, rename.from, rename.to);
          if (renamed == null) continue;
          final now = _b.clock();
          final was = days.updatedAt;
          theirs[uid] = UnavailableDays(
            renamed.spans,
            was != null && !now.isAfter(was) ? was.add(const Duration(milliseconds: 1)) : now,
          );
        }
      }
      _b.services[churchId] = settings.withServices([
        for (final service in settings.services) service.id == before.id ? after : service,
      ]);
    });
  }
}

/// Whether [service] may be saved as editService takes it (functions/src/
/// serviceSettings.ts service): a name, duties and 特別活動 that are not
/// blank, weekdays from Monday to Sunday in order, and its 聚會時間 and
/// shape ([validServiceTime], [validServiceShape]).
bool _savableService(Service service) =>
    service.name.trim().isNotEmpty &&
    service.duties.every((d) => d.trim().isNotEmpty) &&
    service.events.every((e) => e.name.trim().isNotEmpty) &&
    (service.manyDuties ?? const []).every((d) => d.trim().isNotEmpty) &&
    service.weekdays.every((d) => d >= DateTime.monday && d <= DateTime.sunday) &&
    service.weekdays.indexed.every((e) => e.$1 == 0 || e.$2 > service.weekdays[e.$1 - 1]) &&
    validServiceShape(service) &&
    validServiceTime(service);

/// Whether [after] is [before] with duty [rename.from] named [rename.to] in
/// place, its 多人服事 with it (functions/src/serviceSettings.ts rename).
bool _renamesDuty(Service before, Service after, ({String from, String to}) rename) =>
    rename.from.trim().isNotEmpty &&
    rename.to.trim().isNotEmpty &&
    validDutyRename(before: before.duties, after: after.duties, from: rename.from, to: rename.to) &&
    listEquals(after.manyDuties, before.withDutyRenamed(rename.from, rename.to).manyDuties);
