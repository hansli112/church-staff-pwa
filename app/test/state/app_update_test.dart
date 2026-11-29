import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:martha/core/app_update_gateway.dart';
import 'package:martha/core/design/components.dart' show openAppSheets;
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/state/plan_draft.dart';
import 'package:martha/state/providers.dart';
import 'package:martha/state/app_update.dart';

import '../support/harness.dart';
import '../support/seed.dart';
import 'calendar_test.dart' show CalendarBackend;
import 'plan_draft_test.dart' show onPiano;

class Updates implements AppUpdateGateway {
  Updates({this.supported = true});
  @override
  String runningVersion = 'running-release';
  @override
  final bool supported;
  Completer<void>? activating;
  int reloads = 0;
  int activations = 0;

  /// The newest version the server has; null when this is it.
  String? latest = 'new-release';
  final checks = <bool>[];
  bool? editing;
  @override
  Future<AppUpdateCheck> check({bool quiet = false}) async {
    checks.add(quiet);
    return AppUpdateCheck(available: latest != null, version: latest ?? runningVersion);
  }

  @override
  Future<void> activate() async {
    activations++;
    await activating?.future;
  }

  @override
  void setEditing(bool editing) => this.editing = editing;
  bool? forced;
  @override
  void reload({bool force = false}) {
    forced = force;
    reloads++;
  }
}

void main() {
  test('update activation cannot reload if a draft starts while waiting for the worker', () async {
    final backend = CalendarBackend();
    final updates = Updates();
    final container = ProviderContainer(
      overrides: [
        ...await testOverrides(backend),
        appUpdateGatewayProvider.overrideWithValue(updates),
      ],
    );
    addTearDown(container.dispose);
    container.listen(appStageProvider, (_, _) {});
    container.listen(meProvider, (_, _) {});
    await pumpEventQueue();
    final action = container.read(appUpdateProvider.notifier);
    await action.check();
    expect(container.read(appUpdateProvider).runningVersion, 'running-release');
    updates.activating = Completer<void>();
    final applying = action.apply();
    await pumpEventQueue();
    final release = container.read(updateEditLockProvider).begin();
    updates.activating!.complete();
    await expectLater(applying, throwsA(isA<UpdateRejected>()));
    expect(updates.reloads, 0);
    release();
  });

  Future<(ProviderContainer, StreamController<void>)> web(Updates updates, {MemoryBackend? backend}) async {
    final triggers = StreamController<void>.broadcast();
    addTearDown(triggers.close);
    final container = ProviderContainer(
      overrides: [
        ...await testOverrides(backend ?? CalendarBackend()),
        appUpdateGatewayProvider.overrideWithValue(updates),
        updateCheckTriggersProvider.overrideWithValue(triggers.stream),
      ],
    );
    addTearDown(container.dispose);
    container.listen(appStageProvider, (_, _) {});
    container.listen(meProvider, (_, _) {});
    container.listen(updatePromptProvider, (_, _) {});
    await pumpEventQueue();
    return (container, triggers);
  }

  test('updating reloads from any page; only editing holds it back', () async {
    final updates = Updates();
    final (container, _) = await web(updates);
    final action = container.read(appUpdateProvider.notifier);
    await action.check();
    final release = container.read(updateEditLockProvider).begin();
    await expectLater(action.apply(), throwsA(isA<UpdateRejected>()));
    expect(updates.reloads, 0);
    release();
    await action.apply();
    expect(updates.reloads, 1);
  });

  test(
    'back in front (or each hour), the web app checks quietly, and offers what it found without applying it',
    () async {
      final updates = Updates();
      final (container, triggers) = await web(updates);
      expect(updates.checks, isEmpty, reason: 'nothing checks until the tab comes back');
      expect(container.read(updatePromptProvider), isNull);
      triggers.add(null);
      await pumpEventQueue();
      expect(updates.checks, [true]);
      expect(container.read(updatePromptProvider), 'new-release');
      expect(container.read(appUpdateProvider).phase, AppUpdatePhase.ready);
      expect(updates.activations, 0);
      expect(updates.reloads, 0);
    },
  );

  test('nothing new: nothing offered', () async {
    final updates = Updates()..latest = null;
    final (container, triggers) = await web(updates);
    triggers.add(null);
    await pumpEventQueue();
    expect(updates.checks, [true]);
    expect(container.read(updatePromptProvider), isNull);
  });

  test('while editing it is not offered; once saved it is, and it never reloads on its own', () async {
    final updates = Updates();
    final (container, triggers) = await web(updates);
    final release = container.read(updateEditLockProvider).begin();
    await pumpEventQueue();
    triggers.add(null);
    await pumpEventQueue();
    expect(container.read(appUpdateProvider).availableVersion, 'new-release');
    expect(container.read(updatePromptProvider), isNull);
    release();
    await pumpEventQueue();
    expect(container.read(updatePromptProvider), 'new-release');
    expect(updates.reloads, 0);
  });

  test('安排服事 picks before 完成 count as editing: not offered, not applied', () async {
    final b = seededChurch();
    final updates = Updates();
    final (container, triggers) = await web(updates, backend: b);
    final plan = container.read(planDraftProvider.notifier)..hold();
    plan.add(onPiano(b, 11, staffMei.name, staffMei.uid));
    triggers.add(null);
    await pumpEventQueue();
    expect(container.read(updatePromptProvider), isNull);
    await expectLater(container.read(appUpdateProvider.notifier).refresh(), throwsA(isA<UpdateRejected>()));
    expect(updates.reloads, 0);
    plan.discard();
    await pumpEventQueue();
    expect(container.read(updatePromptProvider), 'new-release');
  });

  test('with a sheet open (what is in it may not be saved): not offered until it closes', () async {
    final updates = Updates();
    final (container, triggers) = await web(updates);
    openAppSheets.value++;
    addTearDown(() => openAppSheets.value = 0);
    triggers.add(null);
    await pumpEventQueue();
    expect(container.read(updatePromptProvider), isNull);
    openAppSheets.value--;
    await pumpEventQueue();
    expect(container.read(updatePromptProvider), 'new-release');
  });

  test('each version is offered once; a newer one is offered again', () async {
    final updates = Updates();
    final (container, triggers) = await web(updates);
    triggers.add(null);
    await pumpEventQueue();
    container.read(appUpdateProvider.notifier).prompted('new-release');
    expect(container.read(updatePromptProvider), isNull);
    triggers.add(null);
    await pumpEventQueue();
    expect(container.read(updatePromptProvider), isNull, reason: 'dismissed: not again for the same version');
    updates.latest = 'newer-release';
    triggers.add(null);
    await pumpEventQueue();
    expect(container.read(updatePromptProvider), 'newer-release');
  });

  test('found by 檢查更新 in 關於, which shows it: no toast as well', () async {
    final updates = Updates();
    final (container, _) = await web(updates);
    await container.read(appUpdateProvider.notifier).check();
    expect(container.read(updatePromptProvider), isNull);
  });

  test('「重新整理」 on the toast applies what was found and reloads', () async {
    final updates = Updates();
    final (container, triggers) = await web(updates);
    triggers.add(null);
    await pumpEventQueue();
    await container.read(appUpdateProvider.notifier).refresh();
    expect(updates.checks, [true], reason: 'what the quiet check found is applied');
    expect(updates.activations, 1);
    expect(updates.reloads, 1);
  });

  test('too old to run: 「重新整理」 switches to the newest and reloads, even with something open to edit', () async {
    final updates = Updates();
    final (container, _) = await web(updates);
    container.read(updateEditLockProvider).begin();
    await container.read(appUpdateProvider.notifier).reloadRequired();
    expect(updates.editing, isFalse);
    expect(updates.forced, isTrue, reason: 'a field left focused under the hidden app does not stop it');
    expect(updates.activations, 1);
    expect(updates.reloads, 1);
  });

  test('phones never check on their own', () async {
    final updates = Updates(supported: false);
    final (container, triggers) = await web(updates);
    triggers.add(null);
    await pumpEventQueue();
    expect(updates.checks, isEmpty);
    expect(container.read(updatePromptProvider), isNull);
  });

  test('edit leases remain locked through pending work and release exactly once', () async {
    final locks = UpdateEditLock();
    final release = locks.begin();
    expect(locks.locked, isTrue);
    final pending = Completer<void>();
    final write = locks.during(() => pending.future);
    release();
    release();
    expect(locks.locked, isTrue);
    pending.complete();
    await write;
    expect(locks.locked, isFalse);
  });
}
