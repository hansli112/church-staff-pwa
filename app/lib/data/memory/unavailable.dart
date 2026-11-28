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

  @override
  Future<void> saveMine(UnavailableDays days) async {
    await _b.write(() {
      final me = _b.requireMember(churchId);
      if (days.spans.length > Limits.unavailableSpans ||
          days.spans.any((s) => !withinTextLimit(s.note, TextLimits.unavailableNote))) {
        throw const CloudException(CloudErrorCode.unknown);
      }
      (_b.unavailable[churchId] ??= {})[me.uid] = days;
    });
  }

  @override
  Future<void> send() => _b.write(() {
    final me = _b.requireMember(churchId);
    // Through the later of the last month asked and any sent through before,
    // as functions/src/unavailable.ts does.
    final asked = _b.unavailableAsked[churchId]?[me.uid]?.to;
    final before = _b.unavailableSentThrough[churchId]?[me.uid];
    final through = before == null || (asked != null && asked.isAfter(before)) ? asked : before;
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
  /// [to], each asked the months they have not sent, stretched over any
  /// asked before, not sent and not all gone by, as
  /// functions/src/unavailable.ts does. How many.
  Future<int> askUnavailable(String serviceType, {required Day from, required Day to}) async {
    var told = 0;
    await _b.write(() {
      final me = _b.requireMember(churchId);
      final arranges = me.arranges(serviceType);
      if (!_b.services[churchId]!.ids.contains(serviceType) || !arranges.any || to.isBefore(from)) {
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
        var (start, end) = (from, to);
        if (before != null && !filledThrough(through[m.uid], before.to) && !before.to.isBefore(thisMonth)) {
          final earlier = before.from.isBefore(thisMonth) ? thisMonth : before.from;
          if (earlier.isBefore(start)) start = earlier;
          if (before.to.isAfter(end)) end = before.to;
        }
        final sent = through[m.uid];
        if (sent != null && !sent.isBefore(start)) start = Day(sent.year, sent.month + 1, 1);
        theirs[m.uid] = (at: at, from: start, to: end);
      }
      told = waiting.length;
    });
    return told;
  }

  Future<int> remindUnavailable(String serviceType, {required Day from, required Day to}) =>
      askUnavailable(serviceType, from: from, to: to);
}
