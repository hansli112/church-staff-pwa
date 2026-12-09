import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/backend.dart';
import '../domain/models.dart';
import '../domain/staff_order.dart';
import '../domain/stand_in.dart';
import '../domain/swap.dart';
import 'providers.dart';
import 'session.dart';

/// The key of my [duty] on [roster] in [swapActionsProvider]'s state.
String swapAskKey(Roster roster, String duty) => '${roster.id}/$duty';

/// 找人代／交換 of my own duties, and answering what I am asked (#92):
/// what the backend is asked, in what order, and what is logged. Its state
/// is my duties with an ask or a 收回 on its way, as [swapAskKey]s: one
/// tap asks once, from the day's 你的服事 or the roster's menu alike; while
/// one is on its way, another for the same duty is not sent and comes back
/// null (or false). Failures are thrown. What a screen shows, the sheets
/// to pick from and the toasts, stay with the screen.
final swapActionsProvider = NotifierProvider<SwapActions, Set<String>>(SwapActions.new);

class SwapActions extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  /// Runs [call] for [key] unless one already is: null then.
  Future<T?> _once<T>(String key, Future<T> Function() call) async {
    if (state.contains(key)) return null;
    state = {...state, key};
    try {
      return await call();
    } finally {
      if (ref.mounted) state = {...state}..remove(key);
    }
  }

  void _log(String name, String kind, [Map<String, Object> more = const {}]) =>
      ref.read(telemetryProvider).logEvent(name, {'kind': kind, ...more});

  /// 請人代 for my [duty] on [roster]: asks those free on its list. How many
  /// were asked; 0, nobody could be, so the leads and those serving that
  /// day were told instead.
  Future<int?> askCover(Roster roster, String duty) => _once(swapAskKey(roster, duty), () async {
    final asked = await ref.churchData.askCover(roster, duty);
    _log('swap_ask', 'cover');
    return asked;
  });

  /// Whom 找一位同工代 may ask for my [duty] on [roster]: those [askCover]
  /// would ask (only the backend knows them: the list and who is away), in
  /// the order 選人 lists them ([StandIns.suggest]), then the others off
  /// the list by name. The duty's 同工排序 is read once unless already on
  /// hand; without it, by name.
  Future<CoverCandidates?> coverPicks(Roster roster, String duty) => _once(swapAskKey(roster, duty), () async {
    final found = await ref.churchData.coverCandidates(roster, duty);
    final order =
        ref.read(staffOrderProvider(roster.type)).value ??
        await ref.churchData.staffOrder(roster.type).first.catchError((_) => StaffOrder());
    final standIns = StandIns(roster: roster, duty: duty, order: order);
    return (people: standIns.suggest(found.people), others: standIns.listOrder(found.others, (p) => p.name));
  });

  /// 找一位同工代: asks [picked] alone. Whether it was sent.
  Future<bool> askOne(Roster roster, String duty, CoverCandidate picked) async =>
      await _once(swapAskKey(roster, duty), () async {
        await ref.churchData.askCover(roster, duty, to: picked.uid);
        _log('swap_ask', 'one');
        return true;
      }) ??
      false;

  /// Whom 和別週交換 may ask for my [duty] on [roster]: those on it on the
  /// service's later days (only the backend knows who of them, or I, is
  /// away: [swapPartners]).
  Future<List<SwapCandidate>?> swapPicks(Roster roster, String duty) =>
      _once(swapAskKey(roster, duty), () => ref.churchData.swapCandidates(roster, duty));

  /// 和別週交換: asks [picked] to trade their day for mine. Whether it was
  /// sent.
  Future<bool> askSwap(Roster roster, String duty, SwapCandidate picked) async =>
      await _once(swapAskKey(roster, duty), () async {
        await ref.churchData.askSwap(roster, duty, Roster(type: roster.type, day: picked.day), picked.uid);
        _log('swap_ask', 'swap');
        return true;
      }) ??
      false;

  /// 收回 my open request [r]. Whether it was sent.
  Future<bool> withdraw(SwapRequest r) async =>
      await _once('${r.rosterId}/${r.duty}', () async {
        await ref.churchData.withdrawSwap(r.id);
        return true;
      }) ??
      false;

  /// 我來／接受 ([yes]) or 不方便 for [r], asked of me. Taken, what gives it
  /// back (復原); null for 不方便.
  Future<Future<void> Function()?> answer(SwapRequest r, {required bool yes}) async {
    final data = ref.churchData;
    await data.answerSwap(r.id, yes: yes);
    _log('swap_answer', r.kind.name, {'result': yes ? 'yes' : 'no'});
    return yes ? () => data.undoSwap(r.id) : null;
  }
}

/// My requests still open on the roster [rosterId], by duty.
final myOpenAsksProvider = Provider.autoDispose.family<Map<String, SwapRequest>, String>(
  (ref, rosterId) => {
    for (final r in ref.watch(myOpenSwapRequestsProvider).value ?? const <SwapRequest>[])
      if (r.rosterId == rosterId) r.duty: r,
  },
);

/// What others ask of me that still waits on me: not over, and not one I
/// said 不方便 to.
final asksWaitingOnMeProvider = Provider.autoDispose<List<SwapRequest>>((ref) {
  final me = ref.watch(uidProvider);
  final today = ref.watch(todayProvider);
  return [
    for (final r in ref.watch(swapRequestsToMeProvider).value ?? const <SwapRequest>[])
      if (me != null && !r.passed.contains(me) && !r.day.isBefore(today)) r,
  ];
});
