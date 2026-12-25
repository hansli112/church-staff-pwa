/// Which church the app is in and whether it is open: the one place that
/// decides it. Everything about the current church, read or written, gets
/// it from here.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/backend.dart';
import '../data/echoing_church_data.dart';
import '../domain/models.dart';
import 'app_update.dart' show updateEditLockProvider;
import 'providers.dart';

/// The church the user picked last, remembered on this device.
class SelectedChurch extends Notifier<String?> {
  static const _key = 'selected_church';

  @override
  String? build() {
    // Re-read when the account changes; sign-out clears the key.
    ref.watch(uidProvider);
    return ref.watch(prefsProvider).getString(_key);
  }

  void select(String churchId) {
    state = churchId;
    ref.read(prefsProvider).setString(_key, churchId);
  }

  /// On sign-out: the next account starts from its own first church. The
  /// church on screen stays until the account changes, so nothing loads
  /// another church on the way out.
  Future<void> forget() => ref.read(prefsProvider).remove(_key);
}

final selectedChurchProvider = NotifierProvider<SelectedChurch, String?>(
  SelectedChurch.new,
);

/// The church every screen shows: the one picked last if still a member,
/// otherwise the first open membership (the first of all when none is).
/// Null while loading, while the pick waits on whether a church is open,
/// or with no church.
///
/// The church found that way stays for the account: closed later, it shows
/// its closed page (with 復原), not the next church in its place.
///
/// While the memberships are still coming in, [churchWarmUpProvider]
/// reads the church picked last ahead.
final currentChurchIdProvider = Provider<String?>((ref) {
  final memberships = ref.watch(membershipsProvider).value;
  if (memberships == null || memberships.isEmpty) return null;
  final selected = ref.watch(selectedChurchProvider);
  final found = ref.watch(_foundChurchProvider);
  final uid = ref.watch(uidProvider);
  for (final m in memberships) {
    if (m.churchId == selected) return selected;
  }
  if (found.uid == uid && memberships.any((m) => m.churchId == found.churchId)) return found.churchId;
  final id = _firstOpenChurch(ref, memberships);
  if (id != null) {
    found
      ..uid = uid
      ..churchId = id;
  }
  return id;
});

/// While my memberships are still coming in (from the server, on a phone
/// whose copy of them is gone), the church picked last on this phone, and
/// my member doc in it, are asked for already, so they are on their way
/// with the memberships instead of asked for after them. Only asked for:
/// [currentChurchIdProvider] still picks by the memberships, so a church I
/// have left is refused here and nothing shows it, and another account's
/// pick is gone with sign-out ([SelectedChurch.forget]).
final churchWarmUpProvider = Provider.autoDispose<void>((ref) {
  final uid = ref.watch(uidProvider);
  final id = ref.watch(selectedChurchProvider);
  if (uid == null || id == null) return;
  final church = ref.watch(backendProvider).church(id);
  final reads = [church.church().listen(null, onError: (_) {}), church.member(uid).listen(null, onError: (_) {})];
  ref.onDispose(() {
    for (final read in reads) {
      read.cancel();
    }
  });
});

/// The church [currentChurchIdProvider] found for an account that picked
/// none. Kept here, not picked, so nothing changes another provider while
/// the app builds.
final _foundChurchProvider = Provider<_FoundChurch>((ref) => _FoundChurch());

class _FoundChurch {
  String? uid;
  String? churchId;
}

String? _firstOpenChurch(Ref ref, List<Membership> memberships) {
  final ids = memberships.map((m) => m.churchId).toList()..sort();
  // A church deleted or suspended is passed over: a new sign-in landed on
  // a deleted test church's closed page. Read in order, so only the
  // churches up to an open one are; one that cannot be read is taken.
  for (final id in ids) {
    final open = ref.watch(_churchIsOpenProvider(id));
    if (!open.hasValue && !open.hasError) return null;
    if (open.value != false) return id;
  }
  return ids.first;
}

/// Whether church [churchId] is open, for [currentChurchIdProvider]'s pick.
final _churchIsOpenProvider = StreamProvider.autoDispose.family<bool, String>(
  (ref, churchId) => ref.watch(backendProvider).church(churchId).church().map((c) => c?.isActive ?? false),
);

/// The current church's data. A change made here shows at once
/// ([EchoingChurchData]), and the app does not update over it.
final churchDataProvider = Provider<EchoingChurchData?>((ref) {
  final cid = ref.watch(currentChurchIdProvider);
  if (cid == null) return null;
  final data = EchoingChurchData(
    ref.watch(backendProvider).church(cid),
    beginWrite: ref.watch(updateEditLockProvider).begin,
    me: () => ref.read(uidProvider),
  );
  ref.onDispose(data.close);
  return data;
});

/// Whether a change to the current church, or to my profile, is still on
/// its way.
///
/// One stream provider, not a provider over the church's: that one, first
/// watched while a church is switched, refreshed the app mid-build.
final savingProvider = StreamProvider<bool>((ref) {
  if (ref.watch(profileSavesProvider) > 0) return Stream.value(true);
  return ref.watch(churchDataProvider)?.watchSaving() ?? Stream.value(false);
});

final churchProvider = StreamProvider<Church?>((ref) {
  final data = ref.watch(churchDataProvider);
  if (data == null) return Stream.value(null);
  return data.church();
});

/// The current church's time zone: what today is and every time shown go
/// by it, wherever the phone is.
final churchTimeZoneProvider = Provider<ChurchTimeZone>(
  (ref) => ref.watch(churchProvider.select((c) => c.value?.timeZone ?? ChurchTimeZone.fallback)),
);

/// Whether the current church was deleted by its admin and can still be
/// restored. Turns false when [Church.restoreWindow] runs out.
final churchRestorableProvider = Provider<bool>((ref) {
  final until = ref.watch(churchProvider).value?.restorableUntil;
  if (until == null) return false;
  final now = ref.watch(clockProvider)();
  rebuildAt(ref, until.add(const Duration(milliseconds: 1)), now);
  return !now.isAfter(until);
});

/// Whether the current church is open. Church data is only requested when
/// it is, so a suspended church sends no reads that would be denied.
final churchOpenProvider = Provider<bool>(
  (ref) => ref.watch(churchProvider.select((c) => c.value?.isActive ?? false)),
);

/// Whether the current church is known to be closed. Not the opposite of
/// [churchOpenProvider]: one that has not come in (no connection yet) is
/// neither, though the app shows it as closed ([AppStage.churchClosed]).
final churchKnownClosedProvider = Provider<bool>(
  (ref) => ref.watch(churchProvider.select((c) => c.value?.isActive == false)),
);

/// The current church, for a provider that reads from it: every such
/// provider goes through here, so none reads from a church that is closed
/// (the reads would be denied) and each one starts over when the church
/// changes.
ChurchData openChurch(Ref ref) {
  if (!ref.watch(churchOpenProvider)) throw StateError('Church is not open');
  return ref.watch(churchDataProvider) ?? (throw StateError('No current church'));
}

/// The current church, for an action someone takes on a screen. Screens of
/// a church show only once it is loaded ([AppStage.ready]), or closed for
/// restoring it ([AppStage.churchClosed]).
extension CurrentChurchOfWidget on WidgetRef {
  ChurchData get churchData => read(churchDataProvider) ?? (throw StateError('No current church'));
}

/// [CurrentChurchOfWidget] for state outside a widget.
extension CurrentChurchOfRef on Ref {
  ChurchData get churchData => read(churchDataProvider) ?? (throw StateError('No current church'));
}
