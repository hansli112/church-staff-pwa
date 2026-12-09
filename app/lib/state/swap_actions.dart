import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/backend.dart';
import '../domain/models.dart';
import '../domain/staff_order.dart';
import '../domain/stand_in.dart';
import '../domain/swap.dart';
import 'providers.dart';
import 'session.dart';

/// The key of my [duty] on [roster] in [swapActionsProvider]'s state.
String swapAskKey(Roster roster, String duty) => _key(roster.id, duty);

/// The key of a request asked of me in [swapActionsProvider]'s state while
/// my answer is on its way.
String swapAnswerKey(SwapRequest r) => 'answer/${r.id}';

/// What answering a request gave: [undo] is set when I took it.
typedef SwapAnswered = ({Future<void> Function()? undo});

String _key(String rosterId, String duty) => '$rosterId/$duty';

typedef _Log = void Function(String name, String kind, [Map<String, Object> more]);

/// 找人代／交換 of my own duties, and answering what I am asked (#92):
/// what the backend is asked, in what order, and what is logged. Its state
/// is my duties with an ask or a 收回 on its way, as [swapAskKey]s, and the
/// requests I am answering ([swapAnswerKey]): one tap asks once, from the
/// day's 你的服事 or the roster's menu alike; while one is on its way, another for the same duty is not sent and comes back
/// null (or false). Failures are thrown. What a screen shows, the sheets
/// to pick from and the toasts, stay with the screen.
final swapActionsProvider = NotifierProvider<SwapActions, Set<String>>(SwapActions.new);

class SwapActions extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  /// Runs [call] for [key] unless one already is: null then.
  Future<T?> _once<T>(String key, Future<T> Function(_Log log) call) async {
    if (state.contains(key)) return null;
    state = {...state, key};
    try {
      return await call(_log());
    } finally {
      if (ref.mounted) state = {...state}..remove(key);
    }
  }

  /// Logs to the telemetry of now, so a write that outlives this is still logged.
  _Log _log() {
    final telemetry = ref.read(telemetryProvider);
    return (name, kind, [more = const {}]) => telemetry.logEvent(name, {'kind': kind, ...more});
  }

  /// 請人代 for my [duty] on [roster]: asks those free on its list. How many
  /// were asked; 0, nobody could be, so the leads and those serving that
  /// day were told instead.
  Future<int?> askCover(Roster roster, String duty) => _once(swapAskKey(roster, duty), (log) async {
    final asked = await ref.churchData.askCover(roster, duty);
    log('swap_ask', 'cover');
    return asked;
  });

  /// Whom 找一位同工代 may ask for my [duty] on [roster]: those [askCover]
  /// would ask (only the backend knows them: the list and who is away), in
  /// the order 選人 lists them ([StandIns.suggest]), then the others off
  /// the list by name. The duty's 同工排序 is read once unless already on
  /// hand; without it, by name.
  Future<CoverCandidates?> coverPicks(Roster roster, String duty) => _once(swapAskKey(roster, duty), (_) async {
    final found = await ref.churchData.coverCandidates(roster, duty);
    final order =
        ref.read(staffOrderProvider(roster.type)).value ??
        await ref.churchData.staffOrder(roster.type).first.catchError((_) => StaffOrder());
    final standIns = StandIns(roster: roster, duty: duty, order: order);
    return (people: standIns.suggest(found.people), others: standIns.listOrder(found.others, (p) => p.name));
  });

  /// 找一位同工代: asks [picked] alone. Whether it was sent.
  Future<bool> askOne(Roster roster, String duty, CoverCandidate picked) async =>
      await _once(swapAskKey(roster, duty), (log) async {
        await ref.churchData.askCover(roster, duty, to: picked.uid);
        log('swap_ask', 'one');
        return true;
      }) ??
      false;

  /// Whom 和別週交換 may ask for my [duty] on [roster]: those on it on the
  /// service's later days (only the backend knows who of them, or I, is
  /// away: [swapPartners]).
  Future<List<SwapCandidate>?> swapPicks(Roster roster, String duty) =>
      _once(swapAskKey(roster, duty), (_) => ref.churchData.swapCandidates(roster, duty));

  /// 和別週交換: asks [picked] to trade their day for mine. Whether it was
  /// sent.
  Future<bool> askSwap(Roster roster, String duty, SwapCandidate picked) async =>
      await _once(swapAskKey(roster, duty), (log) async {
        await ref.churchData.askSwap(roster, duty, Roster(type: roster.type, day: picked.day), picked.uid);
        log('swap_ask', 'swap');
        return true;
      }) ??
      false;

  /// 收回 my open request [r]. Whether it was sent.
  Future<bool> withdraw(SwapRequest r) async =>
      await _once(_key(r.rosterId, r.duty), (_) async {
        await ref.churchData.withdrawSwap(r.id);
        return true;
      }) ??
      false;

  /// 我來／接受 ([yes]) or 不方便 for [r], asked of me. Null while an answer
  /// to [r] is on its way: one tap answers once. Else [SwapAnswered.undo]
  /// is, for taken, what gives it back (復原), null for 不方便.
  Future<SwapAnswered?> answer(SwapRequest r, {required bool yes}) => _once(swapAnswerKey(r), (log) async {
    final data = ref.churchData;
    await data.answerSwap(r.id, yes: yes);
    log('swap_answer', r.kind.name, {'result': yes ? 'yes' : 'no'});
    return (undo: yes ? () => data.undoSwap(r.id) : null);
  });
}
