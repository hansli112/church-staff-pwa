import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/state/current_church.dart';

import '../support/harness.dart';
import '../support/seed.dart';

// A toast's 再試一次, 復原 or 通知 belongs to the church and account it was made
// in: in two churches alike, going to the other never sends it there.

const offline = CloudException(CloudErrorCode.unavailable);

/// The same person, services, 同工 and days in 'grace' (open) and 'north'.
MemoryBackend two({Member as = pastor, MemoryBackend? into}) {
  final b = into ?? MemoryBackend(clock: testClock);
  seededChurch(id: 'north', as: as, into: b);
  return seededChurch(as: as, into: b);
}

/// Opens [church], the page as it is (a link to another church does so).
Future<void> to(WidgetTester tester, String church) async {
  ProviderScope.containerOf(
    tester.element(find.byType(Scaffold).first),
    listen: false,
  ).read(selectedChurchProvider.notifier).select(church);
  await settle(tester);
}

Future<void> open(WidgetTester tester, MemoryBackend b) async {
  await pumpApp(tester, b);
  await to(tester, 'grace');
}

Future<void> go(WidgetTester tester, String path) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
  await settle(tester);
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(findShown(text).last);
  await settle(tester);
}

/// The toast's [label] seen, then [leave] done: the toast is gone. Tapped
/// all the same, as a finger already on its way does: nothing said.
Future<void> tapAfter(WidgetTester tester, String label, Future<void> Function() leave) async {
  final action = tester.widget<SnackBarAction>(find.byType(SnackBarAction));
  expect(action.label, label);
  await leave();
  expect(find.byType(SnackBarAction), findsNothing, reason: 'nothing left to tap');
  action.onPressed();
  await settle(tester);
  expect(find.byType(SnackBar), findsNothing, reason: 'nothing done, nothing said');
}

/// Signs in as another admin of both churches, in 'grace' still.
Future<void> asOther(WidgetTester tester, MemoryBackend b) async {
  b.auth.signInAs('editor@example.com', uid: 'editor', name: '林同工');
  await settle(tester);
  await to(tester, 'grace');
}

void otherAdmin(MemoryBackend b) {
  for (final id in ['grace', 'north']) {
    b.members[id]!['editor'] = b.members[id]!['editor']!.withIdentities(const [AdminIdentity()]);
  }
}

String dayId(int day) => Roster.idFor('sunday', Day(2026, 10, day));

/// Picks 李美玉 for 司琴 on October 18, a day nobody has arranged yet.
Future<void> pickOnNewDay(WidgetTester tester) async {
  await go(tester, '/rosters/sunday/2026-10-18');
  await tapText(tester, '司琴');
  await tapText(tester, '李美玉');
}

void main() {
  group('runWithUndo', () {
    testWidgets('再試一次 in another church saves the day in neither', (tester) async {
      final b = two();
      await open(tester, b);
      b.failNextWrite = offline;
      await pickOnNewDay(tester);
      await tapAfter(tester, '再試一次', () => to(tester, 'north'));
      expect(b.rosters['north'], isNot(contains(dayId(18))));
      expect(b.rosters['grace'], isNot(contains(dayId(18))));
    });

    testWidgets('one that fails once I am in another church is said, not offered again', (tester) async {
      final b = two();
      await open(tester, b);
      final held = b.writeHeld = Completer<void>();
      await pickOnNewDay(tester);
      await to(tester, 'north');
      b.failNextWrite = offline;
      held.complete();
      await settle(tester);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('再試一次'), findsNothing);
      expect(b.rosters['north'], isNot(contains(dayId(18))));
    });

    testWidgets('one saved once I am in another church offers no 復原', (tester) async {
      final b = two();
      await open(tester, b);
      final held = b.writeHeld = Completer<void>();
      await pickOnNewDay(tester);
      await to(tester, 'north');
      held.complete();
      await settle(tester);
      expect(find.text('復原'), findsNothing);
      expect(b.rosters['grace'], contains(dayId(18)));
      expect(b.rosters['north'], isNot(contains(dayId(18))));
    });

    testWidgets('there and back again: 再試一次 is gone', (tester) async {
      final b = two();
      await open(tester, b);
      b.failNextWrite = offline;
      await pickOnNewDay(tester);
      expect(find.text('再試一次'), findsOneWidget);
      await to(tester, 'north');
      await to(tester, 'grace');
      expect(find.text('再試一次'), findsNothing);
      expect(b.rosters['north'], isNot(contains(dayId(18))));
    });

    testWidgets('a toast still waiting its turn is not shown in another church', (tester) async {
      final b = two();
      await open(tester, b);
      b.failNextWrite = offline;
      await pickOnNewDay(tester);
      b.failNextWrite = offline;
      // The one before is still on its way out as the church changes.
      final retry = tester.widget<SnackBarAction>(find.byType(SnackBarAction));
      retry.onPressed();
      await tester.pump(const Duration(milliseconds: 20));
      expect(b.failNextWrite, isNull, reason: 'failed again');
      ProviderScope.containerOf(
        tester.element(find.byType(Scaffold).first),
        listen: false,
      ).read(selectedChurchProvider.notifier).select('north');
      await settle(tester);
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);
      expect(find.text('再試一次'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('再試一次 once another account is signed in, in the same church, saves nothing', (tester) async {
      final b = two();
      await open(tester, b);
      b.failNextWrite = offline;
      await pickOnNewDay(tester);
      await tapAfter(tester, '再試一次', () async {
        b.auth.signInAs('editor@example.com', uid: 'editor', name: '林同工');
        await settle(tester);
        await to(tester, 'grace');
      });
      expect(b.rosters['grace'], isNot(contains(dayId(18))));
    });

    testWidgets('復原 of a deleted 其他聚會 makes it in no other church', (tester) async {
      final b = two();
      for (final id in ['grace', 'north']) {
        b.churches[id] = b.churches[id]!.copyWith(attendanceSince: () => Day(2026, 9, 1));
      }
      b.gatherings['grace'] = {'a': const Gathering(id: 'a', name: '長者共餐')};
      await open(tester, b);
      await go(tester, '/me/attendance/gathering/a');
      await tester.scrollUntilVisible(find.text('刪除這個聚會'), 200, scrollable: find.byType(Scrollable).last);
      await tapText(tester, '刪除這個聚會');
      expect(b.gatherings['grace'], isEmpty);
      await tapAfter(tester, '復原', () => to(tester, 'north'));
      expect(b.gatherings['north'] ?? const {}, isEmpty);
      expect(b.gatherings['grace'], isEmpty);
    });
  });

  testWidgets("復原 of someone taken off a duty's list puts them on no other church's", (tester) async {
    final b = two();
    b.members['north']!['hao'] = staffHao.copyWith(zones: const [Zone(serviceType: 'sunday')]);
    await open(tester, b);
    await go(tester, '/rosters/plan/sunday');
    final name = find.descendant(
      of: find.byWidgetPredicate((w) => w is Semantics && w.properties.label == '招待, 10月4日 週日'),
      matching: find.text('陳志豪'),
    );
    final gesture = await tester.startGesture(tester.getCenter(name));
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.up();
    await settle(tester);
    await tapText(tester, '從招待名單移除');
    expect(b.members['grace']!['hao']!.serves('sunday', '招待'), isFalse);
    await tapAfter(tester, '復原', () => to(tester, 'north'));
    expect(b.members['north']!['hao']!.serves('sunday', '招待'), isFalse);
    expect(b.members['grace']!['hao']!.serves('sunday', '招待'), isFalse);
  });

  group('同工 added to a 小組', () {
    Future<MemoryBackend> added(WidgetTester tester, {bool fails = false}) async {
      final b = two();
      for (final id in ['grace', 'north']) {
        b.smallGroups[id] = {'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday')};
      }
      await open(tester, b);
      await go(tester, '/me/groups/small/joy');
      await tester.scrollUntilVisible(find.text('0 人'), 200, scrollable: find.byType(Scrollable).last);
      await tapText(tester, '0 人');
      await tapText(tester, '李美玉');
      if (fails) b.failNextWrite = offline;
      await tapText(tester, '完成');
      return b;
    }

    testWidgets('再試一次 adds them in no other church', (tester) async {
      final b = await added(tester, fails: true);
      await tapAfter(tester, '再試一次', () => to(tester, 'north'));
      expect(b.members['north']!['mei']!.smallGroups, isEmpty);
      expect(b.members['grace']!['mei']!.smallGroups, isEmpty);
    });

    testWidgets('復原 is gone with the church', (tester) async {
      final b = await added(tester);
      await tapAfter(tester, '復原', () => to(tester, 'north'));
      expect(b.members['grace']!['mei']!.smallGroups, {'joy'});
    });
  });

  group('安排服事', () {
    Future<_Notifying> arranged(WidgetTester tester) async {
      final b = _Notifying();
      two(into: b);
      await open(tester, b);
      await go(tester, '/rosters/plan/sunday');
      await tester.tap(find.byWidgetPredicate((w) => w is Semantics && w.properties.label == '司琴, 10月11日 週日'));
      await settle(tester);
      await tapText(tester, '李美玉');
      return b;
    }

    testWidgets('通知 N 位同工 tells nobody in another church', (tester) async {
      final b = await arranged(tester);
      await tapText(tester, '完成');
      await tapAfter(tester, '通知 1 位同工', () => to(tester, 'north'));
      expect(b.told, isEmpty);
    });

    testWidgets('再試一次 of 通知 tells nobody in another church', (tester) async {
      final b = await arranged(tester);
      await tapText(tester, '完成');
      b.error = offline;
      await tapText(tester, '通知 1 位同工');
      expect(b.told, ['grace']);
      b.error = null;
      await tapAfter(tester, '再試一次', () => to(tester, 'north'));
      expect(b.told, ['grace']);
    });

    testWidgets('⋯ 通知, saved once I am in another church, tells those of the one arranged', (tester) async {
      final b = await arranged(tester);
      await tester.tap(find.byWidgetPredicate((w) => w is PopupMenuButton).last);
      await settle(tester);
      await tester.tap(find.textContaining('通知 1 位同工').last);
      await settle(tester);
      final held = b.writeHeld = Completer<void>();
      await tester.tap(find.text('通知').last);
      await tester.pump(const Duration(milliseconds: 400));
      await to(tester, 'north');
      held.complete();
      await settle(tester);
      expect(b.told, ['grace']);
    });
  });

  testWidgets('安排服事 ⋯ 通知, saved as another account signs in, is not told in their name', (tester) async {
    final b = _Notifying();
    two(into: b);
    otherAdmin(b);
    await open(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await tester.tap(find.byWidgetPredicate((w) => w is Semantics && w.properties.label == '司琴, 10月11日 週日'));
    await settle(tester);
    await tapText(tester, '李美玉');
    await tester.tap(find.byWidgetPredicate((w) => w is PopupMenuButton).last);
    await settle(tester);
    await tester.tap(find.textContaining('通知 1 位同工').last);
    await settle(tester);
    b.onSaved = () => b.auth.signInAs('editor@example.com', uid: 'editor', name: '林同工');
    await tapText(tester, '通知');
    expect(b.rosters['grace']![dayId(11)]!.duties.firstWhere((d) => d.role == '司琴').people, ['李美玉']);
    expect(b.told, isEmpty);
  });

  group('移除同工, sent once 復原 is over', () {
    Future<MemoryBackend> removing(WidgetTester tester) async {
      final b = two();
      otherAdmin(b);
      await open(tester, b);
      await go(tester, '/me/members');
      await tapText(tester, '陳志豪');
      await tester.scrollUntilVisible(find.text('移除同工'), 300);
      await tapText(tester, '移除同工');
      expect(find.text('已移除「陳志豪」'), findsOneWidget);
      return b;
    }

    testWidgets('in another church by then, it is the one they were in', (tester) async {
      final b = await removing(tester);
      await to(tester, 'north');
      await tester.pump(const Duration(seconds: 6));
      await settle(tester);
      expect(b.members['grace'], isNot(contains('hao')));
      expect(b.members['north'], contains('hao'));
    });

    testWidgets('another account signed in by then, nobody is removed in their name', (tester) async {
      final b = await removing(tester);
      await asOther(tester, b);
      await tester.pump(const Duration(seconds: 6));
      await settle(tester);
      expect(b.members['grace'], contains('hao'));
      await go(tester, '/me/members');
      expect(find.text('陳志豪'), findsOneWidget, reason: 'back on the list');
    });
  });

  testWidgets('a logo still being read as the church changes is the logo of the one it was picked in', (tester) async {
    final b = two();
    await open(tester, b);
    final photo = _SlowPhoto();
    ImagePickerPlatform.instance = _OnePhoto(photo);
    await go(tester, '/me/church');
    final row = find.ancestor(of: find.text('上傳 logo'), matching: find.byType(ListRow));
    tester.widget<ListRow>(row).onTap!();
    await settle(tester);
    await to(tester, 'north');
    photo.read.complete(Uint8List.fromList(img.encodePng(img.Image(width: 4, height: 4))));
    await settle(tester);
    expect(b.churches['grace']!.logoUrl, isNotNull);
    expect(b.churches['north']!.logoUrl, isNull);
  });

  testWidgets("再試一次 of an event's 備註 keeps its roster in no other church", (tester) async {
    final b = two();
    final xmas = CalendarEvent(
      id: 'xmas',
      title: '聖誕晚會',
      start: DateTime(2026, 10, 9, 19),
      end: DateTime(2026, 10, 9, 21),
    );
    for (final id in ['grace', 'north']) {
      b.connectCalendar(id, calendarName: '教會行事曆');
      b.calendarEvents[id] = [xmas];
    }
    await open(tester, b);
    unawaited(GoRouter.of(tester.element(find.byType(Scaffold).first)).push('/rosters/event/xmas', extra: xmas));
    await settle(tester);
    b.failNextWrite = offline;
    await tapText(tester, '新增備註');
    await tester.enterText(find.byType(TextField).last, '6:00 彩排');
    await tapText(tester, '完成');
    await tapAfter(tester, '再試一次', () => to(tester, 'north'));
    expect(b.rosters['north'], isNot(contains('ev_xmas')));
    expect(b.rosterNotes['north'] ?? const {}, isEmpty);
    expect(b.rosters['grace'], isNot(contains('ev_xmas')));
  });

  testWidgets('復原 of days I cannot serve marks them in no other church', (tester) async {
    final b = two(as: staffMei);
    b.unavailable['grace'] = {'mei': const UnavailableDays().add(Day(2026, 10, 20), Day(2026, 10, 23))};
    await open(tester, b);
    await go(tester, '/me/unavailable');
    await tester.scrollUntilVisible(find.text('刪除'), 200, scrollable: find.byType(Scrollable).last);
    await tapText(tester, '刪除');
    expect(b.unavailable['grace']!['mei']!.isEmpty, isTrue);
    await tapAfter(tester, '復原', () => to(tester, 'north'));
    expect(b.unavailable['north']?['mei']?.spans ?? const [], isEmpty);
    expect(b.unavailable['grace']!['mei']!.isEmpty, isTrue);
  });
}

/// Which churches 通知 was asked for in, in order; it fails with [error].
class _Notifying extends MemoryBackend {
  _Notifying() : super(clock: testClock);

  final told = <String>[];
  Object? error;

  /// Called as rosters are saved, before the app hears so.
  VoidCallback? onSaved;

  @override
  ChurchData church(String churchId) => _NotifyingData(this, churchId);
}

class _NotifyingData extends MemoryChurchData {
  _NotifyingData(this.backend, String churchId) : super(backend, churchId);

  final _Notifying backend;

  @override
  Future<PlannedNotice> notifyPlanned(List<String> serviceTypes) async {
    backend.told.add(churchId);
    if (backend.error case final e?) throw e;
    return (people: 1, later: false);
  }

  @override
  Future<void> saveRosters(RosterChange change, {required Member? by}) async {
    await super.saveRosters(change, by: by);
    if (backend.onSaved case final saved?) {
      saved();
      await pumpEventQueue();
    }
  }
}

/// A photo picked at once, its bytes there once [read] is completed.
class _SlowPhoto extends XFile {
  _SlowPhoto() : super('logo.png');

  final read = Completer<Uint8List>();

  @override
  Future<Uint8List> readAsBytes() => read.future;
}

class _OnePhoto extends ImagePickerPlatform {
  _OnePhoto(this.photo);

  final XFile photo;

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async => photo;
}
