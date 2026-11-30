part of 'memory_backend.dart';

/// [MemoryChurchData]'s 不能服事的日子 (#91): kept as firestore.rules let
/// them be, and asked for as functions/src/unavailable.ts does.
mixin _MemoryUnavailable on _MemoryChurchBase implements UnavailableData {
  @override
  Stream<UnavailableDays> of(String uid) => _b
      .watch(() {
        if (uid != _uid) _requireArrangesRosters();
        _requireMember();
        return _b.unavailable[churchId]?[uid] ?? const UnavailableDays();
      })
      .asyncMap((days) async {
        await _b.unavailableEchoHeld?.future;
        return days;
      });

  @override
  Stream<Map<String, UnavailableDays>> everyones() => _b.watch(() {
    _requireArrangesRosters();
    return {...?_b.unavailable[churchId]};
  }, equals: mapEquals);

  /// As functions/src/unavailable.ts keeps them.
  Future<void> saveUnavailable(UnavailableDays days) async {
    await _b.write(() {
      final me = _b.requireMember(churchId);
      if (days.spans.length > Limits.unavailableSpans ||
          days.spans.any((s) => s.to.isBefore(s.from) || !withinTextLimit(s.note, TextLimits.unavailableNote))) {
        throw const CloudException(CloudErrorCode.unknown);
      }
      // As keptSpans: each note trimmed, in order of their first day.
      (_b.unavailable[churchId] ??= {})[me.uid] = UnavailableDays(
        [
          for (final s in days.spans) UnavailableSpan(s.from, s.to, note: s.note.trim()),
        ]..sort((a, b) => a.from.compareTo(b.from)),
      );
    });
  }

  Future<void> sendUnavailable() => _b.write(() {
    final me = _b.requireMember(churchId);
    final through = sentThroughOnSend(
      _b.unavailableAsked[churchId]?[me.uid]?.to,
      _b.unavailableSentThrough[churchId]?[me.uid],
    );
    if (through != null) (_b.unavailableSentThrough[churchId] ??= {})[me.uid] = through;
  });

  @override
  Stream<UnavailableAsked?> askedOfMe() => _b.watch(() {
    final me = _b.requireMember(churchId);
    final asked = _b.unavailableAsked[churchId]?[me.uid];
    if (asked == null) return null;
    return UnavailableAsked(
      at: asked.at,
      from: asked.from,
      to: asked.to,
      sentThrough: _b.unavailableSentThrough[churchId]?[me.uid],
    );
  });

  @override
  Stream<Map<String, Day>> sentThrough() => _b.watch(() {
    _requireArrangesRosters();
    return {...?_b.unavailableSentThrough[churchId]};
  }, equals: mapEquals);

  /// 通知同工填 (#91), and 再通知: to those of [askedToFill] not sent through
  /// [to], each asked their [askedMonths], as functions/src/unavailable.ts
  /// does. How many.
  Future<int> askUnavailable(String serviceType, {required Day from, required Day to}) async {
    var told = 0;
    await _b.write(() {
      final me = _b.requireMember(churchId);
      // As askWrites: the months first, then who may.
      if (to.isBefore(from)) throw const CloudException(CloudErrorCode.unknown);
      // A roster editor of a service the church has, or a duty's 負責人
      // there (churchAccess `arranges`).
      final arranges = me.arranges(serviceType);
      if (!(_b.services[churchId]!.ids.contains(serviceType) && me.canEditRosters(serviceType)) &&
          me.ledDuties(serviceType).isEmpty) {
        throw const CloudException(CloudErrorCode.permissionDenied);
      }
      final through = _b.unavailableSentThrough[churchId] ?? const <String, Day>{};
      final waiting = [
        for (final m in askedToFill(_b.members[churchId]!.values, serviceType, arranges, me.uid))
          if (!filledThrough(through[m.uid], to)) m,
      ];
      final at = _b.clock();
      final thisMonth = _b.churches[churchId]!.timeZone.today(at).firstOfMonth;
      final theirs = _b.unavailableAsked[churchId] ??= {};
      for (final m in waiting) {
        final before = theirs[m.uid];
        final months = askedMonths(
          (from: from, to: to),
          before: before == null ? null : (from: before.from, to: before.to),
          sentThrough: through[m.uid],
          thisMonth: thisMonth,
        );
        theirs[m.uid] = (at: at, from: months.from, to: months.to);
      }
      told = waiting.length;
    });
    return told;
  }

  Future<int> remindUnavailable(String serviceType, {required Day from, required Day to}) =>
      askUnavailable(serviceType, from: from, to: to);
}
