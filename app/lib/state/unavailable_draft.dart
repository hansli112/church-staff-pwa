import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/backend.dart';
import '../domain/models.dart';
import 'providers.dart';
import 'session.dart';

/// 不能服事的日子 being changed from a page: [owner]'s, or mine (null), as
/// they show there. A change shows at once and is kept in turn, made over
/// what the backend had when it was made; refused because someone kept
/// them meanwhile, what is kept now shows instead.
class UnavailableDraft extends Notifier<UnavailableDays> {
  UnavailableDraft(this.owner);

  /// Whose: null, mine.
  final String? owner;

  /// What was last changed here, shown until the backend's days are the
  /// same: they come back after the save, sometimes well after.
  UnavailableDays? _shown;

  /// The save on its way, if any, and whether it was kept. The next waits
  /// for it, so they land in order, and one overtaken while waiting is left
  /// to the next.
  Future<bool>? _writing;

  /// When what is shown was changed over was kept (null: nothing yet): the
  /// next save is made over it.
  DateTime? _base;

  @override
  UnavailableDays build() {
    if (owner == null) {
      ref.listen(myUnavailableDaysProvider, (_, _) => _changed());
    } else {
      ref.listen(unavailableDaysProvider, (_, _) => _changed());
    }
    return _days;
  }

  /// As the backend has them, once known.
  UnavailableDays? get _saved {
    if (owner == null) return ref.read(myUnavailableDaysProvider).value;
    final everyone = ref.read(unavailableDaysProvider);
    // Nobody's kept yet, once everyone's are known.
    return everyone.value?[owner] ?? (everyone.hasValue ? const UnavailableDays() : null);
  }

  UnavailableDays get _days => _shown ?? _saved ?? const UnavailableDays();

  void _show(UnavailableDays? shown) {
    _shown = shown;
    if (ref.mounted) state = _days;
  }

  void _changed() {
    state = _days;
    _settle();
  }

  /// Once the save on its way, if any, is done: whether it was kept.
  Future<bool> get written => _writing ?? Future.value(true);

  /// Takes [span] off, as [save] does; what comes back puts it on again,
  /// refused once they were kept anew. The page may be gone by then, and
  /// this with it: it then only writes.
  Future<Future<void> Function()> remove(UnavailableSpan span) async {
    final data = ref.churchData;
    final today = ref.read(todayProvider);
    final before = _days;
    await save(before.remove(span));
    final removed = _base;
    return () async {
      if (ref.mounted) return save(before);
      await data.saveUnavailable(before.since(today), uid: owner, since: removed);
    };
  }

  /// Keeps [next] (what is past dropped), showing it at once. Throws when
  /// it is refused. What the backend has then shows again:
  /// - when someone kept them meanwhile ([CloudErrorCode.conflict]);
  /// - otherwise, only when nothing was changed here after [next].
  Future<void> save(UnavailableDays next) async {
    final data = ref.churchData;
    final telemetry = ref.read(telemetryProvider);
    if (_shown == null) _base = _saved?.updatedAt;
    final kept = next.since(ref.read(todayProvider));
    _show(kept);
    final before = _writing;
    final done = Completer<bool>();
    _writing = done.future;
    var ok = false;
    try {
      await before;
      if (identical(_shown, kept)) {
        _base = await data.saveUnavailable(kept, uid: owner, since: _base);
        telemetry.logEvent(owner == null ? 'unavailable_set' : 'unavailable_set_for');
      }
      ok = true;
    } catch (e) {
      final changed = e is CloudException && e.code == CloudErrorCode.conflict;
      if (changed || identical(_shown, kept)) _show(null);
      rethrow;
    } finally {
      done.complete(ok);
      if (identical(_writing, done.future)) _writing = null;
      _settle();
    }
  }

  /// Back to the backend's days once nothing is on its way and they are
  /// what was last shown.
  void _settle() {
    final shown = _shown;
    if (!ref.mounted || shown == null || _writing != null) return;
    if (_saved?.since(ref.read(todayProvider)) == shown) _show(null);
  }
}

/// [UnavailableDraft] of a page open on someone's (null: mine).
final unavailableDraftProvider = NotifierProvider.autoDispose.family<UnavailableDraft, UnavailableDays, String?>(
  UnavailableDraft.new,
);
