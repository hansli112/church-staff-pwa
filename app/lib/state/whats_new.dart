/// 新功能 (#317) on this device: what has been seen, and what gets a dot.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/church_time.dart';
import '../domain/offering.dart';
import '../domain/whats_new.dart';
import '../domain/whats_new_list.dart';
import 'connectivity.dart';
import 'providers.dart';

final whatsNewItemsProvider = Provider<List<WhatsNew>>((ref) => whatsNewItems);

/// [whatsNewItemsProvider]'s that are listed by now ([listedWhatsNew]): all
/// that is shown, dotted or recorded comes from these.
final listedWhatsNewProvider = Provider<List<WhatsNew>>((ref) {
  final items = ref.watch(whatsNewItemsProvider);
  final now = ref.watch(clockProvider)();
  final listed = listedWhatsNew(items, ChurchTimeZone.taipei.today(now));
  // Again as the next of the rest comes due.
  final due = [
    for (final i in items)
      if (!listed.contains(i)) i.date,
  ]..sort();
  if (due.isNotEmpty) rebuildAt(ref, ChurchTimeZone.taipei.instantOf(due.first.midnight), now);
  return listed;
});

/// The IDs of the items mine to use here, by what the server says now; null
/// while it cannot be asked. A phone's copy of my 身分 may be old, and what
/// is recorded from it (seen, passed over) is for good. Listened to by the
/// app itself (app.dart), so it is never paused on a tab out of sight.
final whatsNewUsableProvider = FutureProvider.autoDispose<Set<String>?>((ref) async {
  // As every church read (openChurch): none before the church is known open.
  if (!ref.watch(churchOpenProvider)) return null;
  final data = ref.watch(churchDataProvider);
  final uid = ref.watch(uidProvider);
  final items = ref.watch(listedWhatsNewProvider);
  // Asked again as what it turns on changes, and as the network comes back.
  ref.watch(onlineProvider);
  ref.watch(churchProvider.select((c) => (c.value?.attendanceSince, c.value?.offeringSince)));
  final known = ref.watch(meProvider.select((m) => m.value));
  final serviceIds = ref.watch(
    servicesProvider.select((s) => s.value == null ? null : [for (final x in s.value!.services) x.id].join('\u0000')),
  );
  if (data == null || uid == null || known == null || serviceIds == null) return null;
  // All recorded already: no dot whatever the answer, so nothing is asked.
  final kept = {...ref.read(whatsNewViewedProvider), ...ref.read(whatsNewPassedOverProvider)};
  if (items.every((i) => kept.contains(i.id))) return {for (final i in items) i.id};
  final ids = serviceIds.isEmpty ? const <String>[] : serviceIds.split('\u0000');
  try {
    final server = data.readOnce;
    final me = await server.member(uid);
    final church = await server.church();
    if (me == null || church == null) return null;
    final offeringOn = church.offeringSince != null;
    var offering = const OfferingAccess();
    // The church's settings name its 財務, who may be anyone; an admin's
    // answer is the same whatever they say.
    if (offeringOn && !me.isAdmin) {
      offering = (await server.offeringSettings())?.access ?? offering;
    }
    return {
      for (final i in items)
        if (mayUse(
          me,
          i.who,
          services: ids,
          offering: offering,
          offeringOn: offeringOn,
          attendanceOn: church.attendanceSince != null,
        ))
          i.id,
    };
  } catch (_) {
    // No answer: no dot and nothing recorded, until asked again.
    return null;
  }
});

/// [whatsNewUsableProvider]'s answer, unless it is being asked anew.
Set<String>? settledUsable(AsyncValue<Set<String>?> usable) => usable.isLoading ? null : usable.value;

/// Item IDs kept on this device under [_key].
abstract class _KeptIds extends Notifier<Set<String>> {
  String _key = '';

  String keyFor(String uid, String churchId);

  @override
  Set<String> build() {
    _key = keyFor(ref.watch(uidProvider) ?? '', ref.watch(currentChurchIdProvider) ?? '');
    return {...?ref.watch(prefsProvider).getStringList(_key)};
  }

  void add(Iterable<String> ids) {
    if (state.containsAll(ids)) return;
    state = {...state, ...ids};
    ref.read(prefsProvider).setStringList(_key, state.toList());
  }
}

/// Seen in the list: whatever church it was opened in.
class _Viewed extends _KeptIds {
  @override
  String keyFor(String uid, String churchId) => 'whatsNewSeen.$uid';
}

/// There while not mine to use in this church, so never a dot here.
class _PassedOver extends _KeptIds {
  @override
  String keyFor(String uid, String churchId) => 'whatsNewPassedOver.$uid.$churchId';
}

final whatsNewViewedProvider = NotifierProvider<_Viewed, Set<String>>(_Viewed.new);
final whatsNewPassedOverProvider = NotifierProvider<_PassedOver, Set<String>>(_PassedOver.new);

/// The items not [usable] by me are passed over for good.
void passOverWhatsNew(WidgetRef ref, Set<String> usable) => ref.read(whatsNewPassedOverProvider.notifier).add([
  for (final i in ref.read(listedWhatsNewProvider))
    if (!usable.contains(i.id)) i.id,
]);

/// The IDs with a dot ([unseenWhatsNew]). Worked out by the widget, not in a
/// provider of its own, which would be paused with the tab it is on.
Set<String> watchUnseenWhatsNew(WidgetRef ref) {
  final usable = settledUsable(ref.watch(whatsNewUsableProvider));
  final viewed = ref.watch(whatsNewViewedProvider);
  final passedOver = ref.watch(whatsNewPassedOverProvider);
  final joinedAt = ref.watch(meProvider.select((m) => m.value?.joinedAt));
  final timeZone = ref.watch(churchTimeZoneProvider);
  if (usable == null) return const {};
  return unseenWhatsNew(
    ref.watch(listedWhatsNewProvider),
    usable: (i) => usable.contains(i.id),
    viewed: viewed,
    passedOver: passedOver,
    joined: joinedAt == null ? null : timeZone.today(joinedAt),
  );
}
