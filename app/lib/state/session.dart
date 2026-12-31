import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/telemetry.dart';
import '../data/backend.dart' show AuthUser;
import '../domain/apple_relay.dart';
import '../domain/limits.dart';
import '../domain/models.dart';
import 'providers.dart';
import 'notifications.dart';
import 'push.dart';
import 'support.dart';
import 'whats_new.dart';

/// Overridden in main() for builds that report to Firebase.
final telemetryProvider = Provider<Telemetry>((ref) => const NoTelemetry());

/// users/{uid} as signing in first makes it: named as the sign-in names
/// [user], else by the email's part before the @.
UserProfile firstProfile(AuthUser user) => UserProfile(
  uid: user.uid,
  name: cutText(
    user.displayName?.trim().isNotEmpty == true
        ? user.displayName!
        : (isAppleRelayEmail(user.email) ? '' : user.email.split('@').first),
    TextLimits.profileName,
  ),
  email: user.email,
);

/// The least time between two tries to register this device for pushes when
/// the app comes back to the front with notifications on.
const pushRetryEvery = Duration(minutes: 5);

/// Counts the times an account or a church was left, so what was kept in
/// memory for one is not found again, even back in it.
final accountEpochProvider = NotifierProvider<AccountEpoch, int>(AccountEpoch.new);

class AccountEpoch extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

/// Side effects of who is signed in and which church is open. Watched once
/// by the app root.
final sessionEffectsProvider = Provider<void>((ref) {
  // users/{uid} the first time someone signs in. Once per account: the user
  // changes again on every reload and token refresh.
  String? ensured;
  ref.listen(authUserProvider, (_, next) {
    final user = next.value;
    if (user == null || user.uid == ensured) return;
    // An email sign-up sets its name a moment after the account exists;
    // wait for it rather than saving the email prefix as the name.
    if (user.usesPassword && (user.displayName?.trim().isEmpty ?? true)) return;
    final uid = user.uid;
    ensured = uid;
    ref.read(backendProvider).profiles.ensure(firstProfile(user))
    // Failed (offline at first sign-in): try again on the next change.
    .catchError((Object _) {
      if (ensured == uid) ensured = null;
    });
  }, fireImmediately: true);

  // A push failure nobody is waiting for: recorded, nothing shown.
  void recordPushError(Object e, StackTrace stack) => ref.read(telemetryProvider).recordError(e, stack);

  ref.listen(uidProvider, (_, uid) {
    ref.read(telemetryProvider).setUser(uid);
    final push = ref.read(pushServiceProvider);
    (uid != null ? push.refresh(uid) : push.signedOut()).catchError(recordPushError);
  }, fireImmediately: true);

  // Known before joining, which decides at once whether to ask for it.
  ref.listen(pushPermissionProvider, (_, _) {});

  // The app icon's number: what is unread in the 通知列表 (#89), here as
  // it changes; pushes bring it while the app is closed.
  ref.listen(unreadTotalProvider, (_, count) {
    if (count != null) ref.read(pushServiceProvider).setBadge(count).ignore();
  }, fireImmediately: true);

  // Back from the phone's settings, maybe with notifications turned on.
  // Also when it was on already: allowed without a token is not fixed by
  // anything else until the next launch. One at a time, and not again within
  // [pushRetryEvery] unless it was off before (back from the settings).
  var refreshing = false;
  DateTime? refreshedAt;
  final lifecycle = AppLifecycleListener(
    onResume: () {
      // A timer stands still while the phone sleeps: another day by now.
      if (ref.read(churchTimeZoneProvider).today(ref.read(clockProvider)()) != ref.read(todayProvider)) {
        ref.invalidate(todayProvider);
      }
      // The same, for what 新功能 waits to list.
      ref.invalidate(listedWhatsNewProvider);
      final uid = ref.read(uidProvider);
      final wasOn = ref.read(pushPermissionProvider).value == PushPermission.granted;
      ref.invalidate(pushPermissionProvider);
      if (uid == null || refreshing) return;
      final now = ref.read(clockProvider)();
      final last = refreshedAt;
      if (wasOn && last != null && now.difference(last) < pushRetryEvery) return;
      refreshing = true;
      refreshedAt = now;
      ref.read(pushServiceProvider).refresh(uid).catchError(recordPushError).whenComplete(() => refreshing = false);
    },
  );
  ref.onDispose(lifecycle.dispose);

  ref.listen(currentChurchIdProvider, (_, cid) => ref.read(telemetryProvider).setChurch(cid), fireImmediately: true);
  // Signed out, or out of a church: what was kept in memory for it goes.
  // Told from here, which is never paused: a provider nothing listens to
  // would miss a change and back.
  void left(String? before) {
    if (before == null) return;
    scheduleMicrotask(() {
      if (ref.mounted) ref.read(accountEpochProvider.notifier).bump();
    });
  }

  ref.listen(uidProvider, (before, _) => left(before));
  ref.listen(currentChurchIdProvider, (before, _) => left(before));
  // My role in it (GA4 `role`): admins and staff use the app differently.
  ref.listen(
    meProvider.select((m) => m.value?.role),
    (_, role) => ref.read(telemetryProvider).setRole(role?.name),
    fireImmediately: true,
  );

  // The home-screen icon, as nextAppIcon has it: a lapsed subscription's
  // goes, and a church's own once I am no longer in it. A moment after the
  // church's page is up, so the system's note on the change comes over the
  // page, not over the splash. Refused, it is tried again next time.
  Timer? soon;
  ref.onDispose(() => soon?.cancel());
  void settleIcon() {
    soon?.cancel();
    soon = Timer(const Duration(milliseconds: 600), () async {
      final stage = ref.read(appStageProvider);
      final church = ref.read(myChurchIconProvider);
      try {
        final change = nextAppIcon(
          current: await ref.read(currentAppIconProvider.future),
          supporter: ref.read(supporterProvider),
          churchKnown: !ref.read(isWebProvider) && stage != AppStage.loading && stage != AppStage.signedOut,
          church: church,
        );
        if (change == null) return;
        await ref.read(currentAppIconProvider.notifier).set(change.to);
      } catch (_) {
        return;
      }
    });
  }

  ref.listen(supporterProvider, (_, _) => settleIcon());
  ref.listen(appStageProvider, (_, _) => settleIcon(), fireImmediately: true);
  ref.listen(myChurchIconProvider, (_, _) => settleIcon());
});

/// How long signing out waits for this device's token to come off the
/// account.
const signOutPushWait = Duration(seconds: 3);

/// Signs out: this device stops getting pushes, and the picked church is
/// forgotten. With no connection, taking this device's token off the
/// account waits for one, so signing out goes on after [signOutPushWait];
/// the token is then deleted at the next sign-in or launch
/// (FirebasePushService). 登出 tapped again meanwhile waits on the same one.
///
/// The token comes off the account before signing out, not after: the
/// account's own rules are what let it be taken off.
Future<void> signOut(WidgetRef ref) {
  final pending = ref.read(_signingOutProvider);
  return pending.current ??= _signOut(ref).whenComplete(() => pending.current = null);
}

/// The sign-out under way, if any.
final _signingOutProvider = Provider<_SigningOut>((ref) => _SigningOut());

class _SigningOut {
  Future<void>? current;
}

Future<void> _signOut(WidgetRef ref) async {
  // Read before waiting: the page that asked can be gone by then, and its
  // ref with it.
  final uid = ref.read(uidProvider);
  final push = ref.read(pushServiceProvider);
  final church = ref.read(selectedChurchProvider.notifier);
  final auth = ref.read(backendProvider).auth;
  if (uid != null) await push.unregister(uid).timeout(signOutPushWait, onTimeout: () {});
  await church.forget();
  await auth.signOut();
}
