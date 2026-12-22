import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/state/providers.dart';
import 'package:martha/state/shared_import.dart';

import '../support/harness.dart';
import '../support/seed.dart';
import '../support/shared_images.dart';
import 'import_test.dart' show back, tapText;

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
MemoryBackend agreed(Member as) {
  final b = seededChurch(as: as)..recognized = _rows;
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

Finder get pictures => find.byType(Image);

/// The preview's title; a button on the page before it says the same.
Finder get preview => find.descendant(of: find.byType(AppBar), matching: find.text('預覽'));

void main() {
  testWidgets('one service I arrange: picked already, and nothing is read until 辨識', (tester) async {
    final b = agreed(editor);
    final phone = await open(tester, b, sharedBatch(count: 2));
    expect(findShown('照片匯入'), findsOneWidget);
    expect(find.text('2 張圖片'), findsOneWidget);
    expect(pictures, findsNWidgets(2));
    expect(find.text('主日崇拜'), findsOneWidget);
    expect(find.text('拍照'), findsNothing);
    expect(b.photosUsed['grace'] ?? 0, 0);

    await tapText(tester, '辨識');
    expect(b.photosUsed['grace'], 1);
    expect(preview, findsOneWidget);
    expect(phone.batch, isNull, reason: 'read, the phone keeps no copy');

    await tester.scrollUntilVisible(find.text('套用到服事表'), 300);
    await tapText(tester, '套用到服事表');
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
    expect(find.text('用 AI 辨識照片'), findsOneWidget);
    await tapText(tester, '取消');
    expect(b.photosUsed['grace'] ?? 0, 0);
    expect(find.text('1 張圖片'), findsOneWidget);
    await tapText(tester, '辨識');
    await tapText(tester, '同意並繼續');
    expect(b.photosUsed['grace'], 1);
  });

  testWidgets('what was left out is said', (tester) async {
    await open(tester, agreed(editor), sharedBatch(count: 3, extra: 4, unreadable: 1));
    expect(findShown('一次最多 3 張，多的沒有放進來'), findsOneWidget);
    expect(findShown('有 1 張圖片打不開，沒有放進來'), findsOneWidget);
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

  testWidgets('left while they are read: read on, and the result waits under 照片匯入 as ever', (tester) async {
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
}
