import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/limits.dart';
import 'package:martha/state/shared_import.dart';

import '../support/harness.dart';
import '../support/seed.dart';
import '../support/shared_images.dart';

const _channel = MethodChannel('martha/shared_images');

/// The phone's side of the channel, answering `waiting` with [answer].
void phone(Object? Function(MethodCall call) answer) {
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_channel, (call) async => answer(call));
  addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('from the phone', () {
    test('the images put there, when, and how many were left out', () async {
      phone(
        (_) => {
          'at': 1000,
          'extra': 2,
          'unreadable': 1,
          'images': [jpegBytes, pngBytes],
        },
      );
      final batch = (await const PhoneSharedImages().waiting())!;
      expect(batch.id, 1000);
      expect(batch.at, DateTime.fromMillisecondsSinceEpoch(1000));
      expect([for (final i in batch.images) i.mimeType], ['image/jpeg', 'image/png']);
      expect(batch.extra, 2);
      expect(batch.unreadable, 1);
    });

    test('a store version without it: nothing waits, and clearing is no error', () async {
      expect(await const PhoneSharedImages().waiting(), isNull);
      await const PhoneSharedImages().clear();
    });

    test('the phone failing to read them: nothing waits', () async {
      phone((_) => throw PlatformException(code: 'io'));
      expect(await const PhoneSharedImages().waiting(), isNull);
      await const PhoneSharedImages().clear();
    });

    test('a file that is no image the backend reads, or over its size, is left out and counted', () async {
      phone(
        (_) => {
          'at': 1000,
          'images': [
            Uint8List.fromList('GIF89a-and-some-more'.codeUnits),
            jpegBytes,
            Uint8List(Limits.photoBytes + 1)..setAll(0, jpegBytes),
          ],
        },
      );
      final batch = (await const PhoneSharedImages().waiting())!;
      expect(batch.images, hasLength(1));
      expect(batch.unreadable, 2);
    });

    test('never more than three', () async {
      phone(
        (_) => {
          'at': 1000,
          'images': [jpegBytes, jpegBytes, jpegBytes, jpegBytes],
        },
      );
      final batch = (await const PhoneSharedImages().waiting())!;
      expect(batch.images, hasLength(3));
      expect(batch.extra, 1);
    });

    test('a file: its name, and its size and content read from where the phone keeps it', () async {
      final folder = Directory.systemTemp.createTempSync();
      addTearDown(() => folder.deleteSync(recursive: true));
      final kept = File('${folder.path}/file.xlsx')..writeAsBytesSync([1, 2, 3, 4]);
      phone(
        (_) => {
          'at': 1000,
          'extra': 2,
          'images': <Uint8List>[],
          'file': {'path': kept.path, 'name': '主日 服事表.xlsx'},
        },
      );
      final batch = (await const PhoneSharedImages().waiting())!;
      expect(batch.images, isEmpty);
      expect(batch.extra, 2);
      expect(batch.file!.name, '主日 服事表.xlsx');
      expect(await batch.file!.length(), 4);
      expect(await batch.file!.read(), [1, 2, 3, 4]);
    });

    test('a file that is not one a roster is read from is deleted', () async {
      final calls = <String>[];
      phone((call) {
        calls.add(call.method);
        return call.method == 'clear'
            ? null
            : {
                'at': 1000,
                'file': {'path': '/nowhere/file', 'name': '流程.pptx'},
              };
      });
      expect(await const PhoneSharedImages().waiting(), isNull);
      expect(calls, ['waiting', 'clear']);
    });

    test('clearing names the images it means, so newer ones stay', () async {
      final calls = <Object?>[];
      phone((call) {
        calls.add((call.method, call.arguments));
        return null;
      });
      await const PhoneSharedImages().clear(1000);
      await const PhoneSharedImages().clear();
      expect(calls, [('clear', 1000), ('clear', null)]);
    });
  });

  group('waiting to be imported', () {
    Future<(ProviderContainer, FakeSharedImages)> opened(
      MemoryBackend b, {
      SharedBatch? batch,
      Map<String, Object> savedPrefs = const {},
    }) async {
      final phone = FakeSharedImages(batch);
      final c = ProviderContainer(
        overrides: [
          ...await testOverrides(b, savedPrefs: savedPrefs),
          sharedImagesProvider.overrideWithValue(phone),
        ],
      );
      addTearDown(c.dispose);
      c.listen(sharedImportProvider, (_, _) {});
      await pumpEventQueue();
      return (c, phone);
    }

    test('images put there before the app opened are found', () async {
      final (c, _) = await opened(seededChurch(as: editor), batch: sharedBatch());
      expect(c.read(sharedImportProvider)?.images, hasLength(1));
    });

    test('and those put there while it was in the background, on coming back', () async {
      final (c, phone) = await opened(seededChurch(as: editor));
      expect(c.read(sharedImportProvider), isNull);
      phone.batch = sharedBatch(count: 2);
      final binding = TestWidgetsFlutterBinding.instance;
      for (final s in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        binding.handleAppLifecycleStateChanged(s);
      }
      await pumpEventQueue();
      expect(c.read(sharedImportProvider)?.images, hasLength(2));
    });

    test('images put there over 30 minutes ago do not come up, and are deleted', () async {
      final (c, phone) = await opened(
        seededChurch(as: editor),
        batch: sharedBatch(at: testNow.subtract(const Duration(minutes: 31))),
      );
      expect(c.read(sharedImportProvider), isNull);
      expect(phone.batch, isNull);
      final (c2, _) = await opened(
        seededChurch(as: editor),
        batch: sharedBatch(at: testNow.subtract(const Duration(minutes: 29))),
      );
      expect(c2.read(sharedImportProvider), isNotNull);
    });

    test('waiting on the sign-in page past the 30 minutes, they are dropped on coming back', () async {
      var now = testNow;
      final (c, phone) = await opened(MemoryBackend(clock: () => now), batch: sharedBatch());
      expect(c.read(sharedImportProvider), isNotNull);
      now = now.add(const Duration(hours: 2));
      await c.read(sharedImportProvider.notifier).check();
      expect(c.read(sharedImportProvider), isNull);
      expect(phone.batch, isNull);
    });

    test('on its page they are not dropped for taking long', () async {
      var now = testNow;
      final (c, _) = await opened(
        seededChurch(as: editor, clock: () => now),
        batch: sharedBatch(),
      );
      final shared = c.read(sharedImportProvider.notifier)..opened();
      now = now.add(const Duration(hours: 2));
      await shared.check();
      expect(c.read(sharedImportProvider), isNotNull);
    });

    test('signing out deletes them', () async {
      final b = seededChurch(as: editor);
      final (c, phone) = await opened(b, batch: sharedBatch());
      await b.auth.signOut();
      await pumpEventQueue();
      expect(c.read(sharedImportProvider), isNull);
      expect(phone.batch, isNull);
    });

    test('signing in keeps those shared before it', () async {
      final b = MemoryBackend(clock: testClock);
      final (c, _) = await opened(b, batch: sharedBatch());
      b.auth.signInAs('editor@example.com', uid: 'editor', name: '林同工');
      await pumpEventQueue();
      expect(c.read(sharedImportProvider), isNotNull);
    });

    test('another account than the one last on this phone never sees them', () async {
      await opened(seededChurch(as: editor));
      final (c, phone) = await opened(seededChurch(), batch: sharedBatch(), savedPrefs: await phonePrefs());
      expect(c.read(sharedImportProvider), isNull);
      expect(phone.batch, isNull);
    });

    test('newer images take their place, but not under an import begun', () async {
      final (c, phone) = await opened(seededChurch(as: editor), batch: sharedBatch());
      final shared = c.read(sharedImportProvider.notifier)..opened();
      final newer = testNow.add(const Duration(seconds: 5));
      phone.batch = sharedBatch(at: newer, count: 2);
      await shared.check();
      expect(c.read(sharedImportProvider)?.images, hasLength(2));

      shared.held = true;
      phone.batch = sharedBatch(at: newer.add(const Duration(seconds: 5)), count: 3);
      await shared.check();
      expect(c.read(sharedImportProvider)?.images, hasLength(2));
      await shared.leave();
      expect(c.read(sharedImportProvider)?.images, hasLength(3), reason: 'come up once it is done');
    });

    test('leaving deletes them', () async {
      final (c, phone) = await opened(seededChurch(as: editor), batch: sharedBatch());
      await (c.read(sharedImportProvider.notifier)..opened()).leave();
      expect(c.read(sharedImportProvider), isNull);
      expect(phone.batch, isNull);
    });
  });
}
