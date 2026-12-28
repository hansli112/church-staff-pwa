/// 新功能 (#317) on this device: what has been seen, and what gets a dot.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/models.dart';
import '../domain/offering.dart';
import '../domain/whats_new.dart';
import '../domain/whats_new_list.dart';
import 'offering.dart';
import 'providers.dart';

final whatsNewItemsProvider = Provider<List<WhatsNew>>((ref) => whatsNewItems);

/// The IDs of the items mine to use here; null until that is known, so that
/// nothing is passed over for a doc not read yet. Listened to by the app
/// itself (app.dart), so it is never paused on a tab out of sight.
final whatsNewUsableProvider = Provider.autoDispose<Set<String>?>((ref) {
  // As every church read (openChurch): none before the church is known open.
  if (!ref.watch(churchOpenProvider)) return null;
  final meState = ref.watch(meProvider);
  final servicesState = ref.watch(servicesProvider);
  final me = meState.isLoading ? null : meState.value;
  final services = servicesState.isLoading ? null : servicesState.value;
  if (me == null || services == null) return null;
  final ids = [for (final s in services.services) s.id];
  var offering = const OfferingAccess();
  // Who may switch a service's 奉獻統計 sets up its 人數: nobody else's answer
  // turns on the church's settings, so theirs are not read for it.
  if (!me.isAdmin && ids.any((s) => me.writesAttendance(ServiceGroup(s)))) {
    final settings = ref.watch(offeringSettingsProvider);
    if (settings.isLoading || settings.hasError) return null;
    offering = settings.value?.access ?? offering;
  }
  return {
    for (final i in ref.watch(whatsNewItemsProvider))
      if (mayUse(me, i.who, services: ids, offering: offering)) i.id,
  };
});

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
  for (final i in ref.read(whatsNewItemsProvider))
    if (!usable.contains(i.id)) i.id,
]);

/// The IDs with a dot ([unseenWhatsNew]). Worked out by the widget, not in a
/// provider of its own, which would be paused with the tab it is on.
Set<String> watchUnseenWhatsNew(WidgetRef ref) {
  final usable = ref.watch(whatsNewUsableProvider);
  final viewed = ref.watch(whatsNewViewedProvider);
  final passedOver = ref.watch(whatsNewPassedOverProvider);
  final joinedAt = ref.watch(meProvider.select((m) => m.value?.joinedAt));
  final timeZone = ref.watch(churchTimeZoneProvider);
  if (usable == null) return const {};
  return unseenWhatsNew(
    ref.watch(whatsNewItemsProvider),
    usable: (i) => usable.contains(i.id),
    viewed: viewed,
    passedOver: passedOver,
    joined: joinedAt == null ? null : timeZone.today(joinedAt),
  );
}
