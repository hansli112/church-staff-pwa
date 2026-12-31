import 'package:martha/core/languages.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/models.dart';

import 'world.dart';

class MemoryWorld implements ContractWorld {
  @override
  final MemoryBackend backend = MemoryBackend();

  @override
  Future<String> signUp(String email, {String name = '', bool verified = true}) async {
    await backend.auth.registerWithEmail(name, email, contractPassword, AppLanguage.zhHant);
    if (verified) {
      backend.auth.verify(email);
      await backend.auth.reload();
    }
    return backend.auth.currentUser!.uid;
  }

  @override
  Future<void> signIn(String email) => backend.auth.signInWithEmail(email, contractPassword);

  @override
  Future<void> signOut() => backend.auth.signOut();

  @override
  Future<void> verify(String email) async => backend.auth.verify(email);

  @override
  Future<void> makeOperator(String email) async {
    await signIn(email);
    backend.auth.operators.add(backend.auth.currentUser!.uid);
  }

  @override
  Future<void> addPending(String churchId, PendingMember pending, {List<String> rosterIds = const []}) async {
    backend.addPending(churchId, pending, rosterIds: rosterIds);
  }

  @override
  Future<void> addSmallGroup(String churchId, SmallGroupDetails group) async {
    backend.smallGroups.putIfAbsent(churchId, () => {})[group.id] = group;
    backend.notify();
  }

  @override
  ChurchData anotherDevice(String churchId) => backend.church(churchId);

  @override
  Future<void> connectCalendar(String churchId) async => backend.connectCalendar(
    churchId,
    calendarName: '教會行事曆',
    calendarId: 'cal-1',
    by: backend.auth.currentUser!.uid,
  );

  @override
  Future<void> takeOverCalendar(String churchId) async {
    await backend.church(churchId).calendar.authUrl(takeOver: true);
    backend.takeOverCalendar(churchId, backend.auth.currentUser!.uid);
  }

  @override
  Future<void> stopPhotoReading() async => backend.recognizeFailure = const CloudException(CloudErrorCode.unavailable);

  @override
  Future<void> addNotification(String uid, NotificationItem n) async => backend.addNotification(uid, n);

  // MemoryBackend works the rows out as they are read.
  @override
  Future<void> openCoversGone(String churchId) async {}

  // MemoryBackend takes these away with the change itself.
  @override
  Future<void> notificationsGone(String uid, String churchId) async {}

  @override
  Future<void> plannedGone(String churchId) async {}

  // A memory profile is always whole, so there is nothing to leave out.
  @override
  Future<void> leaveOnlyPushStatus(String uid) async {}

  @override
  Future<void> showNotificationsOff() async {
    backend.minimumBuilds = const MinimumBuilds(showNotificationsOff: true);
    backend.notify();
  }

  @override
  Future<void> setDevice(String uid, {required bool on}) async {
    on ? backend.noDevice.remove(uid) : backend.noDevice.add(uid);
  }

  @override
  Future<void> turnOffInSystem(String uid, {bool another = false}) => setDevice(uid, on: another);

  @override
  Future<void> backdateDeletion(String churchId, Duration ago) async {
    final c = backend.churches[churchId]!;
    backend.churches[churchId] = Church(
      id: c.id,
      name: c.name,
      status: c.status,
      logoUrl: c.logoUrl,
      homeName: c.homeName,
      deletedAt: backend.clock().subtract(ago),
    );
    backend.notify();
  }
}
