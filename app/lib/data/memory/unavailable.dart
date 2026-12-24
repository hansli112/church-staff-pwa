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
  Stream<Map<String, UnavailableDays>> everyones() async* {
    await _b.unavailableReadHeld?.future;
    yield* _b.watch(() {
      _requireArrangesRosters();
      return {...?_b.unavailable[churchId]};
    }, equals: mapEquals);
  }

  /// As functions/src/unavailable.ts keeps them (unavailableSave): the
  /// caller's own, or [uid]'s for one who may; over what was kept at
  /// [since] only; a stretch as it was stays whoever wrote it, any other is
  /// the caller's.
  Future<DateTime> saveUnavailable(UnavailableDays days, {String? uid, required DateTime? since}) async {
    late DateTime at;
    await _b.write(() {
      final me = _b.requireMember(churchId);
      if (days.spans.length > Limits.unavailableSpans ||
          days.spans.any(
            (s) =>
                s.to.isBefore(s.from) ||
                !withinTextLimit(s.note, TextLimits.unavailableNote) ||
                s.can.length > Limits.unavailableCan ||
                !s.can.every((k) => k.length <= Limits.unavailableCanKey && _canKey.hasMatch(k)),
          )) {
        throw const CloudException(CloudErrorCode.unknown);
      }
      final owner = uid ?? me.uid;
      final self = owner == me.uid;
      final pending = !self && _b.members[churchId]?[owner] == null;
      if (pending && _b.pendingMembers[churchId]?[owner] == null) throw const CloudException(CloudErrorCode.notFound);
      if (!self && !me.writesUnavailableFor(pending: pending, current: _currentServices)) {
        throw const CloudException(CloudErrorCode.permissionDenied);
      }
      final theirs = _b.unavailable[churchId] ??= {};
      final before = theirs[owner];
      if (since?.millisecondsSinceEpoch != before?.updatedAt?.millisecondsSinceEpoch) {
        throw const CloudException(CloudErrorCode.conflict);
      }
      final now = _b.clock();
      final was = before?.updatedAt;
      at = was != null && !now.isAfter(was) ? was.add(const Duration(milliseconds: 1)) : now;
      // The stretch kept before that [s] is, as it was.
      UnavailableSpan? same(UnavailableSpan s) => before?.spans
          .where(
            (w) => w.from == s.from && w.to == s.to && w.note == s.note.trim() && listEquals(w.can, _ticks(s)),
          )
          .firstOrNull;
      // As keptSpans: each note trimmed, in order of their first day.
      theirs[owner] = UnavailableDays(
        [
          for (final s in days.spans)
            UnavailableSpan(
              s.from,
              s.to,
              note: s.note.trim(),
              can: _ticks(s),
              by: same(s) == null ? (self ? null : me.uid) : same(s)!.by,
              byName: same(s) == null ? (self ? '' : me.name) : same(s)!.byName,
            ),
        ]..sort((a, b) => a.from.compareTo(b.from)),
        at,
      );
    });
    return at;
  }

  /// 送出 or 都可以服事: every month asked, or only [month] (#128h), which
  /// must be one of them, as functions/src/unavailable.ts does.
  Future<void> sendUnavailable({Day? month}) => _b.write(() {
    final me = _b.requireMember(churchId);
    final asked = _b.unavailableAsked[churchId]?[me.uid];
    final before = _b.unavailableSent[churchId]?[me.uid] ?? const SentMonths();
    if (month != null && (asked == null || month.isBefore(asked.from) || month.isAfter(asked.to))) {
      throw const CloudException(CloudErrorCode.unknown);
    }
    final sent = month == null
        ? sentOnSend(
            asked == null ? null : (from: asked.from, to: asked.to),
            before,
          )
        : before.add(month, month);
    if (!sent.isEmpty) (_b.unavailableSent[churchId] ??= {})[me.uid] = sent;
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
      sentMonths: _b.unavailableSent[churchId]?[me.uid] ?? const SentMonths(),
    );
  });

  @override
  Stream<Map<String, SentMonths>> sentMonths() => _b.watch(() {
    _requireArrangesRosters();
    return {...?_b.unavailableSent[churchId]};
  }, equals: mapEquals);

  /// 通知同工填 (#91), and 再通知: to those of [askedToFill] who have not sent
  /// every month, each asked their [askedMonths], as functions/src/unavailable.ts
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
      final sent = _b.unavailableSent[churchId] ?? const <String, SentMonths>{};
      final waiting = [
        for (final m in askedToFill(_b.members[churchId]!.values, serviceType, arranges, me.uid))
          if (!(sent[m.uid]?.covers(from, to) ?? false)) m,
      ];
      final at = _b.clock();
      final thisMonth = _b.churches[churchId]!.timeZone.today(at).firstOfMonth;
      final theirs = _b.unavailableAsked[churchId] ??= {};
      for (final m in waiting) {
        final before = theirs[m.uid];
        final months = askedMonths(
          (from: from, to: to),
          before: before == null ? null : (from: before.from, to: before.to),
          sent: sent[m.uid] ?? const SentMonths(),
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

/// A service's ID and a duty's name, as keptSpans takes them.
final _canKey = RegExp(r'^[A-Za-z0-9_-]{1,64}/.+$', dotAll: true);

/// What [s] ticks, each once, sorted.
List<String> _ticks(UnavailableSpan s) => s.can.toSet().toList()..sort();
