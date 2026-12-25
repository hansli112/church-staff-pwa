import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/deep_link.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/roster_file.dart';
import 'package:martha/state/original_file.dart';
import 'package:martha/state/providers.dart';
import 'package:martha/state/shared_import.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../support/harness.dart';
import '../support/original_files.dart';
import '../support/seed.dart';
import '../support/shared_images.dart';
import 'import_test.dart' show back, tapImport, tapText;

const _rows = [
  {
    'date': '2026-10-18',
    'duties': [
      {
        'role': '司會',
        'people': ['林同工'],
      },
    ],
  },
];

/// The church, whoever is signed in having agreed to the photo AI.
MemoryBackend agreed(Member as, {DateTime Function() clock = testClock}) {
  final b = seededChurch(as: as, clock: clock)..recognized = _rows;
  b.users[as.uid] = b.users[as.uid]!.copyWith(photoAiConsent: true);
  return b;
}

/// The app opened with [batch] shared to it.
Future<FakeSharedImages> open(WidgetTester tester, MemoryBackend b, [SharedBatch? batch]) async {
  final phone = FakeSharedImages(batch);
  await pumpApp(tester, b, overrides: [sharedImagesProvider.overrideWithValue(phone)]);
  return phone;
}

/// [batch] shared from another app while this one was in the background.
Future<void> shareTo(WidgetTester tester, FakeSharedImages phone, SharedBatch batch) async {
  phone.batch = batch;
  for (final s in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
    tester.binding.handleAppLifecycleStateChanged(s);
  }
  await settle(tester);
}

String at(WidgetTester tester) => GoRouter.of(tester.element(find.byType(Scaffold).first)).state.uri.path;

bool enabled(WidgetTester tester, String label) =>
    tester.widget<PrimaryButton>(find.widgetWithText(PrimaryButton, label)).onPressed != null;

/// [url] opened on the phone, as iOS hands it to Flutter.
Future<void> openUrl(WidgetTester tester, String url, {bool settled = true}) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.navigation.name,
    SystemChannels.navigation.codec.encodeMethodCall(MethodCall('pushRouteInformation', {'location': url})),
    (_) {},
  );
  if (settled) await settle(tester);
}

/// What the iPhone's share extension opens the app with.
const jump = 'app.marthasit.share://import';

Finder get pictures => find.byType(Image);

/// The preview's title; a button on the page before it says the same.
Finder get preview => find.descendant(of: find.byType(AppBar), matching: find.text('預覽'));

void main() {
  testWidgets('one service I arrange: picked already, and nothing is read until 辨識', (tester) async {
    final b = agreed(editor);
    final phone = await open(tester, b, sharedBatch(count: 2));
    expect(findShown('匯入服事表'), findsOneWidget);
    expect(find.text('2 張圖片'), findsOneWidget);
    expect(pictures, findsNWidgets(2));
    expect(find.text('主日崇拜'), findsOneWidget);
    expect(find.text('拍照'), findsNothing);
    expect(b.photosUsed['grace'] ?? 0, 0);

    await tapText(tester, '辨識');
    expect(b.photosUsed['grace'], 1);
    expect(preview, findsOneWidget);
    expect(phone.batch, isNull, reason: 'read, the phone keeps no copy');

    await tapImport(tester);
    expect(at(tester), '/rosters');
    expect(peopleOn(b, 18, '司會'), ['林同工']);
  });

  testWidgets('two services: neither picked, and 辨識 waits for one', (tester) async {
    final b = agreed(pastor);
    await open(tester, b, sharedBatch());
    expect(findShown('哪個聚會的服事表'), findsOneWidget);
    expect(enabled(tester, '辨識'), isFalse);
    expect(tester.widgetList<ListRow>(find.byType(ListRow)).where((r) => r.selected == true), isEmpty);
    await tapText(tester, '青年崇拜');
    expect(enabled(tester, '辨識'), isTrue);
    await tapText(tester, '主日崇拜');
    await tapText(tester, '辨識');
    expect(preview, findsOneWidget);
  });

  testWidgets('shared while the app was in the background: over the page open, and back to it', (tester) async {
    final phone = await open(tester, agreed(editor));
    await tapText(tester, '行事曆');
    expect(at(tester), '/calendar');
    await shareTo(tester, phone, sharedBatch());
    expect(find.text('1 張圖片'), findsOneWidget);
    await back(tester);
    expect(at(tester), '/calendar');
    expect(find.text('1 張圖片'), findsNothing);
    expect(phone.batch, isNull, reason: 'given up: deleted');
    // Back in front with nothing shared: nothing comes up.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(at(tester), '/calendar');
  });

  testWidgets('opened on it from the start: back goes home, not out of the app', (tester) async {
    final phone = await open(tester, agreed(editor), sharedBatch());
    await back(tester);
    expect(at(tester), '/home');
    expect(phone.batch, isNull);
  });

  testWidgets('the first time, what is sent where is asked before anything is read', (tester) async {
    final b = seededChurch(as: editor)..recognized = _rows;
    await open(tester, b, sharedBatch());
    await tapText(tester, '辨識');
    expect(find.text('用 AI 辨識服事表'), findsOneWidget);
    await tapText(tester, '取消');
    expect(b.photosUsed['grace'] ?? 0, 0);
    expect(find.text('1 張圖片'), findsOneWidget);
    await tapText(tester, '辨識');
    await tapText(tester, '同意並繼續');
    expect(b.photosUsed['grace'], 1);
  });

  // The page has no shell around it, whose Scaffold shows the toasts of the
  // others.
  for (final over in [false, true]) {
    testWidgets('its toasts show, ${over ? 'over a page open' : 'the only page there is'}', (tester) async {
      captureOutbox(tester);
      final phone = await open(tester, agreed(editor), over ? null : sharedBatch());
      if (over) await shareTo(tester, phone, sharedBatch());
      await tester.scrollUntilVisible(find.text('進階'), 200, scrollable: find.byType(Scrollable).first);
      await tapText(tester, '進階');
      await tester.ensureVisible(find.text('複製 AI 指令'));
      await tapText(tester, '複製 AI 指令');
      expect(findShown('已複製，連同服事表傳給 AI，再把它回的 JSON 貼上來').hitTestable(), findsOneWidget);
    });
  }

  testWidgets('what was left out is said', (tester) async {
    await open(tester, agreed(editor), sharedBatch(count: 3, extra: 4, unreadable: 1));
    expect(findShown('一次最多 3 張，多的沒有傳過來'), findsOneWidget);
    expect(findShown('有 1 張圖片打不開，沒有傳過來'), findsOneWidget);
  });

  group('a file', () {
    const name = '主日崇拜服事表 2026年12月–2027年1月（第三版，含音控投影）.xlsx';

    testWidgets('its icon and name, which service, and nothing is read until 辨識', (tester) async {
      final b = agreed(pastor);
      final phone = await open(tester, b, sharedFile(name));
      expect(findShown('匯入服事表'), findsOneWidget);
      expect(find.text(name), findsOneWidget);
      expect(find.byIcon(Symbols.description_rounded), findsOneWidget);
      expect(find.textContaining('張圖片'), findsNothing);
      expect(find.textContaining('一次只能'), findsNothing);
      expect(enabled(tester, '辨識'), isFalse);
      expect(b.photosSent, isEmpty);

      await tapText(tester, '主日崇拜');
      await tapText(tester, '辨識');
      final sent = b.photosSent.single.single;
      expect(sent.mimeType, 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
      expect(sent.bytes, pdfBytes);
      expect(preview, findsOneWidget);
      expect(phone.batch, isNull, reason: 'read, the phone keeps no copy');

      await tapImport(tester);
      expect(at(tester), '/rosters');
      expect(peopleOn(b, 18, '司會'), ['林同工']);
    });

    testWidgets('its preview opens the file too', (tester) async {
      final originals = FakeOriginalFiles();
      final phone = FakeSharedImages(sharedFile(name));
      await pumpApp(
        tester,
        agreed(editor),
        overrides: [
          sharedImagesProvider.overrideWithValue(phone),
          originalFilesProvider.overrideWithValue(originals),
        ],
      );
      await tapText(tester, '辨識');
      await tapText(tester, '原檔');
      expect(originals.opened, [name]);
      await back(tester);
      expect(originals.kept, isNull);
    });

    testWidgets('more shared with it: only the first came, and it says so', (tester) async {
      await open(tester, agreed(editor), sharedFile(name, extra: 2));
      expect(findShown('一次只能匯入一個檔案，其他的沒有傳過來'), findsOneWidget);
    });

    testWidgets('refused by the backend: why, and the file stays to try again', (tester) async {
      final b = agreed(editor)
        ..recognizeFailure = const CloudException(CloudErrorCode.unknown, reason: CloudReason.passwordProtected);
      final phone = await open(tester, b, sharedFile('服事表.pdf'));
      await tapText(tester, '辨識');
      expect(findShown('檔案有密碼，請移除密碼或改用截圖'), findsOneWidget);
      expect(find.text('服事表.pdf'), findsOneWidget);
      expect(phone.batch, isNotNull);
      b.recognizeFailure = null;
      await tapText(tester, '辨識');
      expect(preview, findsOneWidget);
    });

    testWidgets('another shared while it is read, and it fails: tried again, then the other comes up', (tester) async {
      final gate = Completer<void>();
      final b = agreed(editor)
        ..recognizing = gate.future
        ..recognizeFailure = const CloudException(CloudErrorCode.unavailable);
      final phone = await open(tester, b);
      await shareTo(tester, phone, sharedFile('十二月.pdf', on: phone));
      await tapText(tester, '辨識');
      // The phone keeps one share: the first file is gone from it.
      await shareTo(tester, phone, sharedFile('一月.pdf', at: testNow.add(const Duration(seconds: 9)), on: phone));
      gate.complete();
      await settle(tester);
      expect(findShown('AI 辨識暫時不能用，請稍後再試'), findsOneWidget);
      expect(find.text('十二月.pdf'), findsOneWidget);

      b.recognizeFailure = null;
      await tapText(tester, '辨識');
      expect(preview, findsOneWidget);
      expect(b.photosSent.last.single.bytes, pdfBytes);
      await tapImport(tester);
      expect(find.text('一月.pdf'), findsOneWidget);
      await tapText(tester, '辨識');
      expect(preview, findsOneWidget);
    });

    testWidgets('gone from the phone by then: said, nothing sent', (tester) async {
      final b = agreed(editor);
      await open(tester, b, sharedFile('服事表.pdf', gone: true));
      await tapText(tester, '辨識');
      expect(findShown('檔案打不開，請換一個或改用截圖'), findsOneWidget);
      expect(b.photosSent, isEmpty);
    });

    testWidgets('not signed in: a file is what is waiting', (tester) async {
      final b = agreed(editor);
      await b.auth.signOut();
      await open(tester, b, sharedFile(name));
      expect(findShown('登入後就能匯入剛才的檔案'), findsOneWidget);
    });

    testWidgets('in no church yet: to join one, then share the file again', (tester) async {
      final b = MemoryBackend(clock: testClock)..auth.signInAs('new@example.com', uid: 'new', name: '新人');
      await open(tester, b, sharedFile(name));
      expect(findShown('要先加入教會，才能匯入服事表。加入後再把檔案分享過來就好。'), findsOneWidget);
    });
  });

  testWidgets('the month used up: 辨識 is off, 進階 still works', (tester) async {
    final b = agreed(editor)..photosUsed['grace'] = 30;
    await open(tester, b, sharedBatch());
    expect(enabled(tester, '辨識'), isFalse);
    await tester.scrollUntilVisible(find.text('進階'), 200, scrollable: find.byType(Scrollable).first);
    await tapText(tester, '進階');
    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(find.byType(TextField), '[{"date":"2026-10-18","duties":[]}]');
    await tester.pump();
    await tester.ensureVisible(find.text('預覽'));
    await tester.pump();
    await tapText(tester, '預覽');
    expect(preview, findsOneWidget);
  });

  testWidgets('reading fails: the images stay, to try again', (tester) async {
    final b = agreed(editor)..recognizeFailure = Exception('unclear');
    final phone = await open(tester, b, sharedBatch());
    await tapText(tester, '辨識');
    expect(pictures, findsOneWidget);
    expect(phone.batch, isNotNull);
    b.recognizeFailure = null;
    await tapText(tester, '辨識');
    expect(preview, findsOneWidget);
  });

  testWidgets('more shared while a preview is up wait until it is left', (tester) async {
    final phone = await open(tester, agreed(editor), sharedBatch());
    await tapText(tester, '辨識');
    await shareTo(tester, phone, sharedBatch(at: testNow.add(const Duration(seconds: 9)), count: 2));
    expect(preview, findsOneWidget);
    await back(tester);
    expect(find.text('2 張圖片'), findsOneWidget);
  });

  testWidgets('someone who arranges nothing is told who can', (tester) async {
    final phone = await open(tester, agreed(staffMei), sharedBatch());
    expect(findShown('能安排服事的人才能匯入服事表，請找教會的管理員'), findsOneWidget);
    expect(find.text('辨識'), findsNothing);
    await back(tester);
    expect(phone.batch, isNull);
  });

  testWidgets('not signed in: said on the sign-in page, and gone on with after it', (tester) async {
    final b = agreed(editor);
    await b.auth.signOut();
    await open(tester, b, sharedBatch());
    expect(findShown('登入後就能匯入剛才的圖片'), findsOneWidget);
    b.auth.signInAs('editor@example.com', uid: editor.uid, name: editor.name);
    await settle(tester);
    expect(find.text('1 張圖片'), findsOneWidget);
  });

  testWidgets('in no church yet: to join one first', (tester) async {
    final b = MemoryBackend(clock: testClock)..auth.signInAs('new@example.com', uid: 'new', name: '新朋友');
    final phone = await open(tester, b, sharedBatch());
    expect(findShown('要先加入教會，才能匯入服事表。加入後再把圖片分享過來就好。'), findsOneWidget);
    await tapText(tester, '加入教會');
    expect(at(tester), '/welcome');
    expect(phone.batch, isNull);
  });

  testWidgets('signing out with the images up: the next person sees none', (tester) async {
    final b = agreed(editor);
    final phone = await open(tester, b, sharedBatch());
    await b.auth.signOut();
    await settle(tester);
    expect(at(tester), '/login');
    expect(phone.batch, isNull);
    b.auth.signInAs('mei@example.com', uid: staffMei.uid, name: staffMei.name);
    await settle(tester);
    expect(pictures, findsNothing);
    expect(at(tester), '/home');
  });

  testWidgets('left while they are read: read on, and the result waits under 匯入服事表 as ever', (tester) async {
    final reading = Completer<void>();
    final b = agreed(editor)..recognizing = reading.future;
    final phone = await open(tester, b, sharedBatch());
    await tapText(tester, '辨識');
    expect(findShownContaining('辨識中'), findsOneWidget);
    await back(tester);
    expect(phone.batch, isNull);
    reading.complete();
    await settle(tester);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/rosters/import/sunday');
    await settle(tester);
    await tapText(tester, '繼續上次的匯入');
    expect(preview, findsOneWidget);
    // Other images shared now start clean, not on that preview.
    final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
    expect(container.read(sharedImportProvider), isNull);
    await shareTo(tester, phone, sharedBatch(at: testNow.add(const Duration(minutes: 1))));
    expect(find.text('1 張圖片'), findsOneWidget);
    expect(preview, findsNothing);
  });

  testWidgets('others shared while the AI question is up: neither is read until 辨識 is pressed on them', (tester) async {
    final b = seededChurch(as: editor)..recognized = _rows;
    final phone = await open(tester, b, sharedBatch());
    await tapText(tester, '辨識');
    await shareTo(tester, phone, sharedBatch(at: testNow.add(const Duration(seconds: 9)), count: 2));
    await tapText(tester, '同意並繼續');
    expect(b.photosUsed['grace'] ?? 0, 0);
    expect(find.text('2 張圖片'), findsOneWidget);
    expect(phone.batch, isNotNull, reason: 'not read yet');
    await tapText(tester, '辨識');
    expect(b.photosUsed['grace'], 1);
    expect(preview, findsOneWidget);
    expect(phone.batch, isNull);
  });

  testWidgets('picking a service leaves the pictures as they are, not read again', (tester) async {
    await open(tester, agreed(pastor), sharedBatch());
    Object shown() => (tester.widget<Image>(pictures).image as ResizeImage).imageProvider;
    final before = shown();
    await tapText(tester, '青年崇拜');
    expect(shown(), before);
  });

  testWidgets('services slow to come: blank for a second, then the spinner', (tester) async {
    final phone = FakeSharedImages(sharedBatch());
    final services = StreamController<ServiceSettings>();
    addTearDown(services.close);
    await pumpApp(
      tester,
      agreed(editor),
      settled: false,
      overrides: [
        sharedImagesProvider.overrideWithValue(phone),
        servicesProvider.overrideWith((ref) => services.stream),
      ],
    );
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(at(tester), '/import');
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('not signed in, the images deleted for waiting too long: the sign-in page promises none', (tester) async {
    var now = testNow;
    final b = seededChurch(as: editor, clock: () => now);
    await b.auth.signOut();
    final phone = await open(tester, b, sharedBatch());
    expect(findShown('登入後就能匯入剛才的圖片'), findsOneWidget);
    now = now.add(const Duration(minutes: 31));
    await shareTo(tester, phone, phone.batch!);
    expect(phone.batch, isNull);
    expect(findShown('登入後就能匯入剛才的圖片'), findsNothing);
  });

  group('signing in with email, my church slow to come', () {
    /// Images shared while signed out, then signed in after a wrong
    /// password, my churches coming as the test sends them.
    Future<(FakeSharedImages, StreamController<List<Membership>>)> signedIn(
      WidgetTester tester,
      MemoryBackend b, {
      Stream<Church?> Function()? church,
      bool shared = true,
    }) async {
      final mine = StreamController<List<Membership>>.broadcast();
      addTearDown(mine.close);
      await b.auth.signOut();
      final phone = FakeSharedImages(shared ? sharedBatch() : null);
      await pumpApp(
        tester,
        b,
        overrides: [
          sharedImagesProvider.overrideWithValue(phone),
          membershipsProvider.overrideWith(
            (ref) => ref.watch(uidProvider) == null ? Stream.value(const <Membership>[]) : mine.stream,
          ),
          if (church != null)
            churchProvider.overrideWith(
              (ref) => ref.watch(currentChurchIdProvider) == null ? Stream.value(null) : church(),
            ),
        ],
      );
      await tapText(tester, '用 email 登入');
      await tester.enterText(find.byType(TextField).first, 'editor@example.com');
      await tester.enterText(find.byType(TextField).last, 'wrong');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect(at(tester), '/login');
      b.auth.signInAs('editor@example.com', uid: editor.uid, name: editor.name);
      await settle(tester);
      expect(at(tester), '/loading');
      return (phone, mine);
    }

    final membership = [const Membership(churchId: 'grace', member: editor)];

    /// My church's doc, [wait] after it is asked for.
    Stream<Church?> after(MemoryBackend b, int wait) =>
        Stream.fromFuture(Future.delayed(Duration(milliseconds: wait), () => b.churches['grace']));

    // Firestore, its server out of reach, answers an empty list from a new
    // phone's cache: in no church, until the server is there. Then the
    // church itself is read, the loading page up meanwhile: shorter than
    // the import page takes to go, or longer.
    for (final wait in [0, 50, 200, 2000]) {
      testWidgets('in no church at first, then mine, read in ${wait}ms: the images are still there', (tester) async {
        final b = agreed(editor);
        final (phone, mine) = await signedIn(tester, b, church: () => after(b, wait));
        mine.add(const []);
        await settle(tester);
        expect(at(tester), '/import');
        mine.add(membership);
        await tester.pump(const Duration(milliseconds: 10));
        for (var i = 0; i < 3; i++) {
          await settle(tester);
        }
        expect(at(tester), '/import');
        expect(find.text('1 張圖片'), findsOneWidget);
        expect(phone.batch, isNotNull);

        await back(tester);
        expect(at(tester), '/home');
        expect(phone.batch, isNull, reason: 'left by the person: deleted');
      });
    }

    testWidgets('my churches refused at first: the images are still there', (tester) async {
      final (phone, mine) = await signedIn(tester, agreed(editor));
      mine.addError(Exception('refused'));
      await settle(tester);
      expect(findShown('要先加入教會，才能匯入服事表。加入後再把圖片分享過來就好。'), findsOneWidget);
      mine.add(membership);
      await settle(tester);
      expect(find.text('1 張圖片'), findsOneWidget);
      expect(phone.batch, isNotNull);
    });

    testWidgets('shared again on the sign-in page: the newer ones come up', (tester) async {
      final b = agreed(editor);
      final (phone, mine) = await signedIn(tester, b, church: () => after(b, 50));
      await shareTo(tester, phone, sharedBatch(at: testNow.add(const Duration(seconds: 9)), count: 2));
      mine.add(const []);
      await settle(tester);
      mine.add(membership);
      await settle(tester);
      expect(find.text('2 張圖片'), findsOneWidget);
      expect(phone.batch, isNotNull);
    });

    testWidgets('shared while in no church yet, over the welcome page: there once my church is', (tester) async {
      final b = agreed(editor);
      final (phone, mine) = await signedIn(tester, b, church: () => after(b, 50), shared: false);
      mine.add(const []);
      await settle(tester);
      expect(at(tester), '/welcome');
      await shareTo(tester, phone, sharedBatch());
      mine.add(membership);
      await settle(tester);
      expect(at(tester), '/import');
      expect(find.text('1 張圖片'), findsOneWidget);
      expect(phone.batch, isNotNull);
    });

    // No answer yet is not closed: its doc is not on this phone, and the
    // server is out of reach.
    for (final (what, answer) in [
      ('not found', (StreamController<Church?> c) => c.add(null)),
      ('refused', (StreamController<Church?> c) => c.addError(Exception('refused'))),
    ]) {
      testWidgets('my church $what at first: the images come up once it is there', (tester) async {
        final b = agreed(editor);
        final church = StreamController<Church?>.broadcast();
        addTearDown(church.close);
        final (phone, mine) = await signedIn(tester, b, church: () => church.stream);
        mine.add(membership);
        await settle(tester);
        answer(church);
        await settle(tester);
        expect(at(tester), '/closed');
        expect(phone.batch, isNotNull);
        church.add(b.churches['grace']);
        await settle(tester);
        expect(at(tester), '/import');
        expect(find.text('1 張圖片'), findsOneWidget);
        await back(tester);
        expect(at(tester), '/home');
        expect(phone.batch, isNull);
      });
    }

    /// On the closed page, my church not found yet, the images set aside.
    Future<(FakeSharedImages, StreamController<List<Membership>>, StreamController<Church?>)> setAside(
      WidgetTester tester,
      MemoryBackend b,
    ) async {
      final church = StreamController<Church?>.broadcast();
      addTearDown(church.close);
      final (phone, mine) = await signedIn(tester, b, church: () => church.stream);
      mine.add(membership);
      await settle(tester);
      church.add(null);
      await settle(tester);
      expect(at(tester), '/closed');
      expect(phone.batch, isNotNull);
      return (phone, mine, church);
    }

    testWidgets('set aside, then in no church after all: their page says to join one', (tester) async {
      final (phone, mine, _) = await setAside(tester, agreed(editor));
      mine.add(const []);
      await settle(tester);
      expect(at(tester), '/import');
      expect(findShown('要先加入教會，才能匯入服事表。加入後再把圖片分享過來就好。'), findsOneWidget);
      await tapText(tester, '加入教會');
      expect(at(tester), '/welcome');
      expect(phone.batch, isNull);
    });

    for (final (where, church) in [('in no church', false), ('my church there', true)]) {
      testWidgets('set aside for over 30 minutes, then $where: deleted, not brought up', (tester) async {
        var now = testNow;
        final b = agreed(editor, clock: () => now);
        final (phone, mine, doc) = await setAside(tester, b);
        now = now.add(const Duration(minutes: 31));
        church ? doc.add(b.churches['grace']) : mine.add(const []);
        await settle(tester);
        expect(at(tester), church ? '/home' : '/welcome');
        expect(phone.batch, isNull);
      });
    }

    testWidgets('set aside, then back in the app over 30 minutes later: deleted', (tester) async {
      var now = testNow;
      final b = agreed(editor, clock: () => now);
      final (phone, _, doc) = await setAside(tester, b);
      now = now.add(const Duration(minutes: 31));
      await shareTo(tester, phone, phone.batch!);
      expect(phone.batch, isNull);
      doc.add(b.churches['grace']);
      await settle(tester);
      expect(at(tester), '/home');
    });

    testWidgets('set aside, then signed out: deleted', (tester) async {
      final b = agreed(editor);
      final (phone, _, _) = await setAside(tester, b);
      await b.auth.signOut();
      await settle(tester);
      expect(at(tester), '/login');
      expect(phone.batch, isNull);
      expect(findShown('登入後就能匯入剛才的圖片'), findsNothing);
    });

    testWidgets('my church closed: the images are deleted, also when not found at first', (tester) async {
      final b = agreed(editor);
      final church = StreamController<Church?>.broadcast();
      addTearDown(church.close);
      final (phone, mine) = await signedIn(tester, b, church: () => church.stream);
      mine.add(membership);
      await settle(tester);
      church.add(null);
      await settle(tester);
      church.add(b.churches['grace']!.copyWith(status: ChurchStatus.suspended));
      await settle(tester);
      expect(at(tester), '/closed');
      expect(phone.batch, isNull);
      church.add(b.churches['grace']);
      await settle(tester);
      expect(at(tester), '/home');
    });
  });

  for (final over in [false, true]) {
    testWidgets('the images gone with their page up${over ? ' over another' : ''}: back, not a blank page', (
      tester,
    ) async {
      final b = agreed(editor);
      final phone = await open(tester, b, over ? null : sharedBatch());
      if (over) {
        await tapText(tester, '行事曆');
        await shareTo(tester, phone, sharedBatch());
      }
      expect(at(tester), '/import');
      // Straight into another account: what was shared is not theirs.
      b.auth.signInAs('mei@example.com', uid: staffMei.uid, name: staffMei.name);
      await settle(tester);
      expect(phone.batch, isNull);
      expect(at(tester), over ? '/calendar' : '/home');
    });
  }

  testWidgets('the church closed: images shared are deleted, on their page or not', (tester) async {
    final b = agreed(editor);
    final asOpen = b.churches['grace']!;
    final phone = await open(tester, b, sharedBatch());
    expect(at(tester), '/import');
    b.churches['grace'] = asOpen.copyWith(status: ChurchStatus.suspended);
    b.notify();
    await settle(tester);
    expect(at(tester), '/closed');
    expect(phone.batch, isNull);
    await shareTo(tester, phone, sharedBatch(at: testNow.add(const Duration(seconds: 9))));
    expect(at(tester), '/closed');
    expect(phone.batch, isNull);
  });

  group('the app opened by the iPhone\'s share extension', () {
    testWidgets('closed until then: their page, and back goes home', (tester) async {
      final phone = await open(tester, agreed(editor), sharedBatch());
      await openUrl(tester, jump);
      expect(at(tester), '/import');
      expect(find.text('1 張圖片'), findsOneWidget);
      expect(phone.batch, isNotNull);
      await back(tester);
      expect(at(tester), '/home');
      expect(phone.batch, isNull);
    });

    testWidgets('its URL there while the app still loads: their page', (tester) async {
      final phone = FakeSharedImages(sharedBatch());
      await pumpApp(tester, agreed(editor), settled: false, overrides: [sharedImagesProvider.overrideWithValue(phone)]);
      await openUrl(tester, jump, settled: false);
      await settle(tester);
      expect(at(tester), '/import');
      expect(find.text('1 張圖片'), findsOneWidget);
      expect(phone.batch, isNotNull);
    });

    for (final urlFirst in [false, true]) {
      testWidgets('in the background, its URL ${urlFirst ? 'before' : 'after'} coming to the front: '
          'one page, over the one open', (tester) async {
        final phone = await open(tester, agreed(editor));
        await tapText(tester, '行事曆');
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        phone.batch = sharedBatch();
        if (urlFirst) await openUrl(tester, jump, settled: false);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        if (!urlFirst) await openUrl(tester, jump, settled: false);
        await settle(tester);
        expect(at(tester), '/import');
        expect(find.text('1 張圖片'), findsOneWidget);
        await back(tester);
        expect(at(tester), '/calendar');
        expect(phone.batch, isNull);
      });
    }

    testWidgets('in front all along (side by side on an iPad): their page comes up', (tester) async {
      final phone = await open(tester, agreed(editor));
      await tapText(tester, '行事曆');
      phone.batch = sharedBatch();
      await openUrl(tester, jump);
      expect(at(tester), '/import');
      await back(tester);
      expect(at(tester), '/calendar');
    });

    testWidgets('with their preview up: it stays, and nothing more comes up', (tester) async {
      await open(tester, agreed(editor), sharedBatch());
      await tapText(tester, '辨識');
      await openUrl(tester, jump);
      expect(preview, findsOneWidget);
      await back(tester);
      expect(at(tester), '/home');
    });

    testWidgets('not signed in: stays on signing in, then their page', (tester) async {
      final b = agreed(editor);
      await b.auth.signOut();
      final phone = await open(tester, b, sharedBatch());
      await openUrl(tester, jump);
      expect(at(tester), '/login');
      expect(findShown('登入後就能匯入剛才的圖片'), findsOneWidget);
      b.auth.signInAs('editor@example.com', uid: editor.uid, name: editor.name);
      await settle(tester);
      expect(at(tester), '/import');
      expect(find.text('1 張圖片'), findsOneWidget);
      expect(phone.batch, isNotNull);
    });

    // Anyone can open the scheme: with no images, that only opens the app.
    for (final url in [jump, 'app.marthasit.share://c/hope/join/HOPE2026', 'app.marthasit.share:/me']) {
      testWidgets('$url with nothing shared: the page open stays', (tester) async {
        await open(tester, agreed(editor));
        await tapText(tester, '行事曆');
        await openUrl(tester, url);
        expect(at(tester), '/calendar');
      });
    }

    // Only its own scheme is kept from the router.
    testWidgets('other URLs opened while the app is up still go to their page', (tester) async {
      final b = agreed(editor);
      b.addChurch('希望堂', id: 'hope');
      b.invites['HOPE2026'] = Invite(
        code: 'HOPE2026',
        churchId: 'hope',
        churchName: '希望堂',
        expiresAt: testNow.add(const Duration(days: 7)),
      );
      await open(tester, b);
      await openUrl(tester, 'https://marthasit.com/calendar');
      expect(at(tester), '/calendar');
      await openUrl(tester, 'https://marthasit.com/c/hope/join/HOPE2026');
      expect(at(tester), '/c/hope/join/HOPE2026');
      expect(find.textContaining('希望堂'), findsWidgets);
    });

    testWidgets('nothing shared, signing in for an invite link: the link is kept', (tester) async {
      final b = agreed(editor);
      await b.auth.signOut();
      await open(tester, b);
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/c/hope/join/HOPE2026');
      await settle(tester);
      Uri uri() => GoRouter.of(tester.element(find.byType(Scaffold).first)).state.uri;
      final before = uri();
      expect(before.queryParameters['from'], '/c/hope/join/HOPE2026');
      await openUrl(tester, jump);
      expect(uri(), before);
    });
  });

  test('the share extension opens a URL the app registers and knows', () {
    final scheme = Uri.parse(jump).scheme;
    expect(File('ios/Runner/Info.plist').readAsStringSync(), contains('<string>$scheme</string>'));
    expect(File('ios/ShareExtension/ShareViewController.swift').readAsStringSync(), contains('"$jump"'));
    expect(scheme, shareExtensionScheme);
  });

  group('the share sheet offers the app for images and roster files, and nothing else:', () {
    test('iPhone', () {
      final rule = File('ios/ShareExtension/Info.plist').readAsStringSync();
      final types = [for (final m in RegExp('UTI-CONFORMS-TO "([^"]+)"').allMatches(rule)) m[1]];
      expect(types, [
        'public.image',
        'com.adobe.pdf',
        'org.openxmlformats.wordprocessingml.document',
        'com.microsoft.word.doc',
        'org.openxmlformats.spreadsheetml.sheet',
        'com.microsoft.excel.xls',
      ]);
      expect(rule, isNot(contains('TRUEPREDICATE')));
    });

    test('Android', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      final activity = manifest.substring(manifest.indexOf('android:name=".ShareActivity"'));
      final types = [
        for (final m in RegExp(
          'android:mimeType="([^"]+)"',
        ).allMatches(activity.substring(0, activity.indexOf('</activity>'))))
          m[1],
      ];
      expect(types, ['image/*', for (final kind in RosterFileKind.values) kind.mimeType, 'application/octet-stream']);
    });
  });
}
