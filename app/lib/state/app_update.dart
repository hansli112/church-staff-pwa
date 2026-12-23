import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_update_gateway.dart';
import '../core/design/components.dart' show openAppSheets;
import 'plan_draft.dart';
import 'providers.dart';

enum UpdateRejection { editing, scopeChanged, noUpdate }

class UpdateRejected implements Exception {
  const UpdateRejected(this.reason);
  final UpdateRejection reason;
}

enum AppUpdatePhase { idle, checking, current, ready, applying, failed }

class AppUpdateState {
  const AppUpdateState({
    required this.runningVersion,
    required this.supported,
    this.phase = AppUpdatePhase.idle,
    this.availableVersion,
    this.promptedVersion,
    this.error,
  });
  final String runningVersion;
  final bool supported;
  final AppUpdatePhase phase;
  final String? availableVersion;

  /// The new version already offered (the toast, or 關於 after a check),
  /// which is not offered again.
  final String? promptedVersion;
  final Object? error;
  bool get busy => phase == AppUpdatePhase.checking || phase == AppUpdatePhase.applying;
}

final appUpdateGatewayProvider = Provider<AppUpdateGateway>((ref) => createAppUpdateGateway());

/// When the web app checks for a new version on its own: each time the tab
/// comes back in front (its page turns visible: [AppLifecycleListener.onShow])
/// and every hour it stays open. None on phones, which the stores update.
final updateCheckTriggersProvider = Provider<Stream<void>>((ref) {
  if (!kIsWeb) return const Stream.empty();
  final triggers = StreamController<void>.broadcast();
  final shown = AppLifecycleListener(onShow: () => triggers.add(null));
  final hourly = Timer.periodic(const Duration(hours: 1), (_) => triggers.add(null));
  ref.onDispose(() {
    shown.dispose();
    hourly.cancel();
    triggers.close();
  });
  return triggers.stream;
});
final appUpdateProvider = NotifierProvider<AppUpdateController, AppUpdateState>(AppUpdateController.new);
typedef _UpdateIdentity = ({String? uid, String? cid, String? memberUid, bool active});

class AppUpdateController extends Notifier<AppUpdateState> {
  _UpdateIdentity? _checkedIdentity;
  @override
  AppUpdateState build() {
    final gateway = ref.watch(appUpdateGatewayProvider);
    if (gateway.supported) {
      final checks = ref.watch(updateCheckTriggersProvider).listen((_) => checkQuietly());
      ref.onDispose(checks.cancel);
    }
    return AppUpdateState(runningVersion: gateway.runningVersion, supported: gateway.supported);
  }

  _UpdateIdentity _identity() => (
    uid: ref.read(uidProvider),
    cid: ref.read(churchDataProvider)?.churchId,
    memberUid: ref.read(meProvider).value?.uid,
    active: ref.read(churchOpenProvider),
  );
  void _set(AppUpdatePhase phase, {String? availableVersion, String? promptedVersion, Object? error}) =>
      state = AppUpdateState(
        runningVersion: state.runningVersion,
        supported: state.supported,
        phase: phase,
        availableVersion: availableVersion ?? state.availableVersion,
        promptedVersion: promptedVersion ?? state.promptedVersion,
        error: error,
      );
  bool get _locked =>
      ref.read(updateEditLockProvider).locked ||
      ref.read(backendProvider).connectivity.pendingWrites > 0 ||
      _unsaved(ref.read(planDraftProvider), openAppSheets.value);

  /// Any page will do, and the app reopens at the same address; only
  /// editing or saving holds the update back. martha_app.js and the
  /// worker's APPLY allow the same (any path of this site).
  void _safe() {
    if (_locked) throw const UpdateRejected(UpdateRejection.editing);
    if (_identity() != _checkedIdentity) throw const UpdateRejected(UpdateRejection.scopeChanged);
  }

  Future<void> check() async {
    if (state.busy) return;
    final identity = _identity();
    _set(AppUpdatePhase.checking);
    try {
      final result = await ref.read(appUpdateGatewayProvider).check();
      if (!ref.mounted || identity != _identity()) throw const UpdateRejected(UpdateRejection.scopeChanged);
      _checkedIdentity = identity;
      state = AppUpdateState(
        runningVersion: state.runningVersion,
        supported: state.supported,
        phase: result.available ? AppUpdatePhase.ready : AppUpdatePhase.current,
        availableVersion: result.available ? result.version : null,
        // 關於 shows what was found: no toast for it as well.
        promptedVersion: result.available ? result.version : state.promptedVersion,
      );
    } catch (error) {
      if (ref.mounted) _set(AppUpdatePhase.failed, error: error);
      rethrow;
    }
  }

  /// A check the app makes on its own ([updateCheckTriggersProvider]): it
  /// only downloads and verifies a new version, which [updatePromptProvider]
  /// then offers. Failing says nothing; the next one tries again.
  Future<void> checkQuietly() async {
    if (!state.supported || state.busy) return;
    final identity = _identity();
    try {
      final result = await ref.read(appUpdateGatewayProvider).check(quiet: true);
      if (!ref.mounted || state.busy || !result.available || identity != _identity()) return;
      _checkedIdentity = identity;
      // The same as found before: what 關於 says about it stays.
      if (result.version == state.availableVersion) return;
      state = AppUpdateState(
        runningVersion: state.runningVersion,
        supported: state.supported,
        phase: AppUpdatePhase.ready,
        availableVersion: result.version,
        promptedVersion: state.promptedVersion,
      );
    } catch (_) {
      /* Offline, or the worker is not ready: the next check tries again. */
    }
  }

  /// [version] was offered (the toast showed): it is not offered again.
  void prompted(String version) {
    if (state.promptedVersion != version) _set(state.phase, promptedVersion: version, error: state.error);
  }

  /// 「重新整理」 on the toast: the version found, or checked again if the
  /// account or church changed since, then the update as from 關於.
  Future<void> refresh() async {
    if (state.availableVersion == null || _identity() != _checkedIdentity) await check();
    await apply();
  }

  /// 「重新整理」 when this web version is too old to run
  /// ([updateRequiredProvider]): the app underneath is hidden, nothing on it
  /// can be finished, so editing does not hold this back. The newest
  /// version is staged and switched to if it can be; the reload opens it
  /// either way (the worker opens a staged version on any load).
  Future<void> reloadRequired() async {
    final gateway = ref.read(appUpdateGatewayProvider);
    gateway.setEditing(false);
    if (state.supported) {
      try {
        // Straight to the page, not [check]: that returns at once while
        // 關於's check or an apply is still going.
        if ((await gateway.check()).available) await gateway.activate();
      } catch (_) {
        /* Reload anyway: what is staged opens, else this version asks again. */
      }
    }
    gateway.reload(force: true);
  }

  Future<void> apply() async {
    final gateway = ref.read(appUpdateGatewayProvider);
    try {
      if (state.availableVersion == null || state.busy) throw const UpdateRejected(UpdateRejection.noUpdate);
      _safe();
      _set(AppUpdatePhase.applying);
      gateway.setEditing(_locked);
      await gateway.activate();
      if (!ref.mounted) throw const UpdateRejected(UpdateRejection.scopeChanged);
      _safe();
      gateway.setEditing(_locked);
      gateway.reload(); // no await between the last safety check and refresh
    } catch (error) {
      if (ref.mounted) _set(AppUpdatePhase.failed, error: error);
      rethrow;
    }
  }
}

/// Synchronous safety count; notifications are asynchronous so acquiring a
/// route/widget lease during initState never modifies providers during build.
class UpdateEditLock {
  int _count = 0;
  final _changes = StreamController<int>.broadcast();
  bool get locked => _count > 0;
  Stream<int> watch() async* {
    yield _count;
    yield* _changes.stream;
  }

  void Function() begin() {
    _changes.add(++_count);
    var released = false;
    return () {
      if (!released) {
        released = true;
        _changes.add(--_count);
      }
    };
  }

  Future<T> during<T>(Future<T> Function() work) async {
    final release = begin();
    try {
      return await work();
    } finally {
      release();
    }
  }
}

final updateEditLockProvider = Provider<UpdateEditLock>((ref) => UpdateEditLock());

/// The new version to offer now (the toast 「有新版本 · 重新整理」), once
/// each: found by a quiet check, not offered yet, and nothing being edited
/// or saved; once that is done, it is offered then. Never on phones.
final updatePromptProvider = Provider<String?>((ref) {
  final update = ref.watch(appUpdateProvider);
  if (!update.supported) return null;
  final version = update.availableVersion;
  if (version == null || version == update.promptedVersion || update.busy) return null;
  return ref.watch(updateBlockedProvider) ? null : version;
});
final _editCountProvider = StreamProvider<int>((ref) => ref.watch(updateEditLockProvider).watch());
final _writeCountProvider = StreamProvider<int>((ref) => ref.watch(backendProvider).connectivity.watchPendingWrites());
final _sheetsOpenProvider = Provider<int>((ref) {
  void changed() => ref.invalidateSelf();
  openAppSheets.addListener(changed);
  ref.onDispose(() => openAppSheets.removeListener(changed));
  return openAppSheets.value;
});

/// Also unsaved, though no edit lease says so: 安排服事's picks before 完成,
/// and whatever is in an open sheet. Reads `days`, not `shown`: a draft
/// parked after a refused save (#189b) still blocks an update, as it is
/// still unsaved work.
bool _unsaved(PlanDraftState plan, int sheets) => plan.days.isNotEmpty || sheets > 0;

final updateBlockedProvider = Provider<bool>((ref) {
  ref.watch(_editCountProvider);
  ref.watch(_writeCountProvider);
  return ref.watch(updateEditLockProvider).locked ||
      ref.watch(backendProvider).connectivity.pendingWrites > 0 ||
      _unsaved(ref.watch(planDraftProvider), ref.watch(_sheetsOpenProvider));
});

void Function() beginEdit(Ref ref) => ref.read(updateEditLockProvider).begin();
Future<T> withEditLock<T>(Ref ref, Future<T> Function() work) => ref.read(updateEditLockProvider).during(work);

/// A retained editor route stays protected even when another indexed-stack
/// tab is showing. Pending mutations take independent leases through finally.
class UpdateEditGuard extends ConsumerStatefulWidget {
  const UpdateEditGuard({required this.child, super.key});
  final Widget child;
  @override
  ConsumerState<UpdateEditGuard> createState() => _UpdateEditGuardState();
}

class _UpdateEditGuardState extends ConsumerState<UpdateEditGuard> {
  late final void Function() _release;
  @override
  void initState() {
    super.initState();
    _release = ref.read(updateEditLockProvider).begin();
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

bool isUpdateEditorRoute(String path) =>
    path == '/account' ||
    path == '/account/sign-in' ||
    path.startsWith('/welcome/create') ||
    path.startsWith('/welcome/move') ||
    path.startsWith('/admin') && path != '/admin/stats' ||
    path.startsWith('/rosters/import/') ||
    path == '/import' ||
    const {
      '/me/profile/name',
      '/me/language',
      '/me/link',
      '/me/webhook',
      '/me/webhook/weekly',
      '/me/calendar',
      '/me/calendar/connect',
      '/me/calendar/take-over',
      '/me/profile/calendar',
      '/me/notifications',
      '/me/invites',
    }.contains(path) ||
    RegExp(r'^/me/(?:members|services)/[^/]+$').hasMatch(path);
