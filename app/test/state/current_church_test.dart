import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:martha/data/backend.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/state/providers.dart';

import '../support/harness.dart';
import '../support/seed.dart';

void main() {
  Future<ProviderContainer> open(MemoryBackend backend) async {
    final container = ProviderContainer(overrides: await testOverrides(backend));
    addTearDown(container.dispose);
    container.listen(churchProvider, (_, _) {});
    await pumpEventQueue();
    return container;
  }

  test('reads from the church wait until it is open', () async {
    final backend = seededChurch();
    backend.churches['grace'] = backend.churches['grace']!.copyWith(status: ChurchStatus.suspended);
    final container = await open(backend);
    expect(container.read(churchOpenProvider), isFalse);
    expect(() => container.read(servicesProvider.future), throwsA(isA<StateError>()));
  });

  test('sign-out forgets the picked church but keeps it on screen until the account changes', () async {
    final backend = seededChurch();
    final container = await open(backend);
    container.read(selectedChurchProvider.notifier).select('grace');
    await container.read(selectedChurchProvider.notifier).forget();
    expect(container.read(prefsProvider).getString('selected_church'), isNull);
    expect(container.read(currentChurchIdProvider), 'grace');
  });

  test('in two churches with none picked, the church on screen deleted shows its closed page', () async {
    final backend = MemoryBackend(clock: testClock);
    backend.addChurch('恩典堂', id: 'agrace');
    backend.addChurch('希望堂', id: 'hope');
    const me = Member(uid: 'u1', name: '王牧師', role: Role.admin);
    backend.addMember('agrace', me);
    backend.addMember('hope', me);
    backend.auth.signInAs('a@example.com', uid: 'u1');
    final container = await open(backend);
    final ids = <String?>[];
    container.listen(currentChurchIdProvider, (_, s) => ids.add(s), fireImmediately: true);
    container.listen(appStageProvider, (_, _) {});
    await pumpEventQueue();
    expect(container.read(currentChurchIdProvider), 'agrace');
    expect(container.read(appStageProvider), AppStage.ready);
    ids.clear();

    backend.churches['agrace'] = backend.churches['agrace']!.copyWith(status: ChurchStatus.deleted);
    backend.notify();
    await pumpEventQueue();

    expect(container.read(currentChurchIdProvider), 'agrace');
    expect(container.read(appStageProvider), AppStage.churchClosed);
    expect(ids, everyElement('agrace'));
  });

  test('in two churches with none picked, one closed at sign-in and opened again does not take over', () async {
    final backend = MemoryBackend(clock: testClock);
    backend.addChurch('恩典堂', id: 'agrace');
    backend.addChurch('希望堂', id: 'hope');
    const me = Member(uid: 'u1', name: '王牧師', role: Role.admin);
    backend.addMember('agrace', me);
    backend.addMember('hope', me);
    backend.churches['agrace'] = backend.churches['agrace']!.copyWith(status: ChurchStatus.deleted);
    backend.auth.signInAs('a@example.com', uid: 'u1');
    final container = await open(backend);
    final ids = <String?>[];
    container.listen(currentChurchIdProvider, (_, s) => ids.add(s), fireImmediately: true);
    await pumpEventQueue();
    expect(container.read(currentChurchIdProvider), 'hope');
    ids.clear();

    backend.churches['agrace'] = backend.churches['agrace']!.copyWith(status: ChurchStatus.active);
    backend.notify();
    await pumpEventQueue();

    expect(container.read(currentChurchIdProvider), 'hope');
    expect(ids, everyElement('hope'));
  });

  group('while my memberships are still coming in', () {
    Future<(ProviderContainer, StreamController<List<Membership>>)> opening(_Asked backend, String? picked) async {
      final memberships = StreamController<List<Membership>>();
      addTearDown(memberships.close);
      final container = ProviderContainer(
        overrides: [
          ...await testOverrides(backend, savedPrefs: {'selected_church': ?picked}),
          membershipsProvider.overrideWith((ref) => memberships.stream),
        ],
      );
      addTearDown(container.dispose);
      container.listen(appStageProvider, (_, _) {});
      await pumpEventQueue();
      return (container, memberships);
    }

    test('the church picked last on this phone is asked for already, then opens', () async {
      final backend = _Asked();
      seededChurch(into: backend);
      final (container, memberships) = await opening(backend, 'grace');
      expect(container.read(appStageProvider), AppStage.loading);
      expect(backend.asked, contains('grace'));

      memberships.add(await backend.memberships.watchMine(container.read(uidProvider)!).first);
      await pumpEventQueue();
      expect(container.read(currentChurchIdProvider), 'grace');
      expect(container.read(appStageProvider), AppStage.ready);
    });

    test('one I have left is only asked for: the memberships pick the church', () async {
      final backend = _Asked();
      seededChurch(into: backend);
      final (container, memberships) = await opening(backend, 'gone');
      expect(backend.asked, contains('gone'));
      expect(container.read(appStageProvider), AppStage.loading);

      memberships.add(await backend.memberships.watchMine(container.read(uidProvider)!).first);
      await pumpEventQueue();
      expect(container.read(currentChurchIdProvider), 'grace');
      expect(container.read(appStageProvider), AppStage.ready);
    });

    test('with none picked on this phone, nothing is asked for before them', () async {
      final backend = _Asked();
      seededChurch(into: backend);
      final (container, _) = await opening(backend, null);
      expect(container.read(appStageProvider), AppStage.loading);
      expect(backend.asked, isEmpty);
    });
  });
}

/// Records which churches' data is asked for.
class _Asked extends MemoryBackend {
  _Asked() : super(clock: testClock);

  final asked = <String>[];

  @override
  ChurchData church(String churchId) {
    asked.add(churchId);
    return super.church(churchId);
  }
}
