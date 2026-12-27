import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/design/components.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/features/rosters/people_picker.dart';
import 'package:martha/features/rosters/rosters_screen.dart' show selectedServiceProvider;
import 'package:martha/domain/models.dart';
import 'package:martha/state/app_update.dart';
import 'package:martha/state/providers.dart';
import 'package:martha/state/session.dart';

import '../state/app_update_test.dart' show Updates;
import '../support/harness.dart';
import '../support/seed.dart';
import '../support/telemetry.dart';

Future<void> go(WidgetTester tester, String location) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
  await settle(tester);
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(findShown(text).last);
  await settle(tester);
}

/// The preview's button once nothing waits: 「匯入 2 天」.
final Finder importDays = find.textContaining(RegExp(r'^匯入 \d+ 天$'));

Future<void> tapImport(WidgetTester tester) async {
  await tester.tap(importDays);
  await settle(tester);
}

/// Opens the line of [day], 「10月18日 週日」, to its duties.
Future<void> openDay(WidgetTester tester, String day) async {
  await tester.ensureVisible(find.text(day).last);
  await tester.tap(find.text(day).last);
  await settle(tester);
}

/// 貼上 JSON sits under the prompt help in 進階, below a phone-sized screen.
/// The field under 進階, opened already: brought into view.
Future<void> openPasteJson(WidgetTester tester) async {
  await tester.ensureVisible(find.byType(TextField).last);
  await tester.pump();
}

/// Pastes [rows] under 進階 and opens their preview.
Future<void> previewPasted(WidgetTester tester, List<Object> rows) async {
  await go(tester, '/rosters/import/sunday');
  await tapText(tester, '進階');
  await openPasteJson(tester);
  await tester.enterText(find.byType(TextField), jsonEncode(rows));
  await tester.scrollUntilVisible(find.text('預覽'), 200, scrollable: find.byType(Scrollable).first);
  await tapText(tester, '預覽');
}

/// The system's back, as a swipe or the back button does it.
Finder inPicker(String text) => find.descendant(of: find.byType(PeoplePicker), matching: find.text(text));

Future<void> back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await settle(tester);
}

/// The editor's church, the editor having agreed that photo recognition
/// sends to Gemini.
MemoryBackend agreedChurch() {
  final b = seededChurch(as: editor);
  b.users[editor.uid] = b.users[editor.uid]!.copyWith(photoAiConsent: true);
  return b;
}

class PhotoPickerFake extends ImagePickerPlatform {
  PhotoPickerFake({this.pending, this.error, this.bytes});
  final Uint8List? bytes;
  final Future<List<XFile>>? pending;

  /// What picking fails with, if it does.
  final Object? error;

  @override
  Future<List<XFile>> getMultiImageWithOptions({
    MultiImagePickerOptions options = const MultiImagePickerOptions(),
  }) =>
      (error == null ? null : Future<List<XFile>>.error(error!)) ??
      pending ??
      Future.value([
        XFile.fromData(bytes ?? Uint8List.fromList([1, 2, 3]), mimeType: 'image/jpeg', name: 'roster.jpg'),
      ]);
}

void main() {
  testWidgets('a pending photo picker blocks update reload even after leaving import', (tester) async {
    final selection = Completer<List<XFile>>();
    final oldPicker = ImagePickerPlatform.instance;
    ImagePickerPlatform.instance = PhotoPickerFake(pending: selection.future);
    addTearDown(() {
      ImagePickerPlatform.instance = oldPicker;
      if (!selection.isCompleted) selection.complete([]);
    });
    final updates = Updates();
    await pumpApp(tester, agreedChurch(), overrides: [appUpdateGatewayProvider.overrideWithValue(updates)]);
    await go(tester, '/rosters/import/sunday');
    final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
    await tapText(tester, '選擇照片');
    await go(tester, '/rosters');
    await go(tester, '/me');
    final action = container.read(appUpdateProvider.notifier);
    await action.check();
    await expectLater(
      action.apply(),
      throwsA(isA<UpdateRejected>().having((e) => e.reason, 'reason', UpdateRejection.editing)),
    );
    expect(updates.reloads, 0);
    selection.complete([]);
    await settle(tester);
    await action.apply();
    expect(updates.reloads, 1);
  });

  testWidgets('a photo picker result from a previous church cannot be recognized in the new church', (tester) async {
    final selection = Completer<List<XFile>>();
    final oldPicker = ImagePickerPlatform.instance;
    ImagePickerPlatform.instance = PhotoPickerFake(pending: selection.future);
    addTearDown(() => ImagePickerPlatform.instance = oldPicker);
    final b = agreedChurch();
    b.addChurch('另一間教會', id: 'other');
    b.setServices('other', const [sundayService]);
    b.addMember('other', editor);
    await pumpApp(tester, b);
    await go(tester, '/rosters/import/sunday');
    await tapText(tester, '選擇照片');
    final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
    container.read(selectedChurchProvider.notifier).select('other');
    await settle(tester);
    selection.complete([
      XFile.fromData(Uint8List.fromList([1, 2, 3]), mimeType: 'image/jpeg'),
    ]);
    await settle(tester);
    expect(find.text('預覽'), findsNothing);
    expect(b.photosUsed['grace'] ?? 0, 0);
    expect(b.photosUsed['other'] ?? 0, 0);
  });

  testWidgets('while the picker is open, 拍照 and 選擇照片 wait for it', (tester) async {
    final selection = Completer<List<XFile>>();
    final oldPicker = ImagePickerPlatform.instance;
    ImagePickerPlatform.instance = PhotoPickerFake(pending: selection.future);
    addTearDown(() {
      ImagePickerPlatform.instance = oldPicker;
      if (!selection.isCompleted) selection.complete([]);
    });
    await pumpApp(tester, agreedChurch());
    await go(tester, '/rosters/import/sunday');
    await tapText(tester, '選擇照片');
    expect(tester.widget<SecondaryButton>(find.widgetWithText(SecondaryButton, '選擇照片')).onPressed, isNull);
    expect(tester.widget<PrimaryButton>(find.widgetWithText(PrimaryButton, '拍照')).onPressed, isNull);
    selection.complete([]);
    await settle(tester);
    expect(tester.widget<SecondaryButton>(find.widgetWithText(SecondaryButton, '選擇照片')).onPressed, isNotNull);
  });

  testWidgets('left while photos are read, the rows are there on coming back', (tester) async {
    final oldPicker = ImagePickerPlatform.instance;
    ImagePickerPlatform.instance = PhotoPickerFake();
    addTearDown(() => ImagePickerPlatform.instance = oldPicker);
    final b = agreedChurch();
    final reading = Completer<void>();
    b.recognizing = reading.future;
    b.recognized = [
      {
        'date': '2026-10-18',
        'duties': [
          {
            'role': '司琴',
            'people': ['李美玉'],
          },
        ],
      },
    ];
    await pumpApp(tester, b);
    await go(tester, '/rosters');
    await tester.pumpAndSettle();
    unawaited(GoRouter.of(tester.element(find.byType(Scaffold).first)).push('/rosters/import/sunday'));
    await settle(tester);
    await tapText(tester, '選擇照片');
    GoRouter.of(tester.element(find.byType(Scaffold).last)).pop();
    await settle(tester);
    reading.complete();
    await settle(tester);
    unawaited(GoRouter.of(tester.element(find.byType(Scaffold).first)).push('/rosters/import/sunday'));
    await settle(tester);
    await tapText(tester, '繼續上次的匯入');
    expect(find.text('預覽'), findsOneWidget);
    expect(b.photosUsed['grace'], 1);
  });

  Future<Completer<void>> readingPhoto(WidgetTester tester) async {
    final oldPicker = ImagePickerPlatform.instance;
    ImagePickerPlatform.instance = PhotoPickerFake();
    addTearDown(() => ImagePickerPlatform.instance = oldPicker);
    final b = agreedChurch();
    final reading = Completer<void>();
    b.recognizing = reading.future;
    b.recognized = const [];
    await pumpApp(tester, b);
    await go(tester, '/rosters/import/sunday');
    await tapText(tester, '選擇照片');
    return reading;
  }

  testWidgets('a photo being read shows itself, the time gone, and how long it usually takes', (tester) async {
    final reading = await readingPhoto(tester);
    expect(find.byType(Image), findsOneWidget, reason: 'the photo that was picked');
    expect(findShown('辨識中・已過 0:00'), findsOneWidget);
    expect(findShown('通常要 1 分鐘左右'), findsOneWidget);
    await tester.pump(const Duration(seconds: 25));
    expect(findShown('辨識中・已過 0:25'), findsOneWidget);
    reading.complete();
    await settle(tester);
  });

  testWidgets('a photo read for over a minute says it is still being read', (tester) async {
    final reading = await readingPhoto(tester);
    await tester.pump(const Duration(seconds: 59));
    expect(findShown('還在辨識・已過 0:59'), findsNothing);
    await tester.pump(const Duration(seconds: 21));
    expect(findShown('還在辨識・已過 1:20'), findsOneWidget);
    expect(findShown('比平常久一點，再等一下'), findsOneWidget);
    expect(find.textContaining('辨識中・'), findsNothing);
    expect(find.text('通常要 1 分鐘左右'), findsNothing);
    reading.complete();
    await settle(tester);
  });

  testWidgets('a scan line sweeps the photo while it is read', (tester) async {
    final reading = await readingPhoto(tester);
    expect(find.byKey(const ValueKey('scan-line')), findsOneWidget);
    reading.complete();
    await settle(tester);
  });

  testWidgets('with motion turned off the scan line is not there', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final reading = await readingPhoto(tester);
    expect(find.byType(Image), findsOneWidget);
    expect(find.byKey(const ValueKey('scan-line')), findsNothing);
    reading.complete();
    await settle(tester);
  });

  testWidgets("進階 copies the photo prompt, the church's own, for an AI of the editor's choosing", (tester) async {
    final out = captureOutbox(tester);
    final b = agreedChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/import/sunday');
    await tapText(tester, '進階');
    await tapText(tester, '複製 AI 指令');
    expect(out.copied.single, contains('主日崇拜'));
    expect(out.copied.single, contains('司琴'));
    expect(findShown('已複製，連同服事表傳給 AI，再把它回的 JSON 貼上來'), findsOneWidget);
    expect(b.photosUsed['grace'] ?? 0, 0, reason: 'only recognizing here counts a photo');
  });

  testWidgets('the first photo asks once whether it may go to Gemini; no is nothing sent', (tester) async {
    final oldPicker = ImagePickerPlatform.instance;
    ImagePickerPlatform.instance = PhotoPickerFake();
    addTearDown(() => ImagePickerPlatform.instance = oldPicker);
    final b = seededChurch(as: editor);
    await pumpApp(tester, b);
    await go(tester, '/rosters/import/sunday');

    await tapText(tester, '選擇照片');
    expect(findShown('服事表和同工名單會送到 Google 的 Gemini，辨識成服事表。Google 不會拿這些內容訓練 AI。'), findsOneWidget);
    await tapText(tester, '取消');
    expect(b.photosUsed['grace'] ?? 0, 0);
    expect(b.users[editor.uid]!.photoAiConsent, isFalse);

    await tapText(tester, '選擇照片');
    await tapText(tester, '同意並繼續');
    expect(b.users[editor.uid]!.photoAiConsent, isTrue);
    expect(b.photosUsed['grace'], 1);
  });

  testWidgets('agreeing on a slow connection goes on to the photo, not waiting for it to be kept', (tester) async {
    final oldPicker = ImagePickerPlatform.instance;
    ImagePickerPlatform.instance = PhotoPickerFake();
    addTearDown(() => ImagePickerPlatform.instance = oldPicker);
    final b = seededChurch(as: editor);
    await pumpApp(tester, b);
    await go(tester, '/rosters/import/sunday');
    b.writeHeld = Completer();

    await tapText(tester, '選擇照片');
    await tapText(tester, '同意並繼續');
    expect(b.photosUsed['grace'], 1);
    expect(b.users[editor.uid]!.photoAiConsent, isTrue);
    b.writeHeld!.complete();
  });

  testWidgets('photos that cannot be read say so', (tester) async {
    final oldPicker = ImagePickerPlatform.instance;
    ImagePickerPlatform.instance = PhotoPickerFake(error: Exception('camera roll unavailable'));
    addTearDown(() => ImagePickerPlatform.instance = oldPicker);
    final b = agreedChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/import/sunday');
    await tapText(tester, '選擇照片');
    expect(find.text('辨識失敗，請換一張清楚一點的照片再試'), findsOneWidget);
    expect(b.photosUsed['grace'] ?? 0, 0);
  });

  testWidgets('the preview stays, its controls off, while the editor cannot edit for a moment', (tester) async {
    final b = agreedChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/import/sunday');
    await tapText(tester, '進階');
    await openPasteJson(tester);
    await tester.enterText(
      find.byType(TextField),
      jsonEncode([
        {
          'date': '2026-10-18',
          'duties': [
            {
              'role': '司琴',
              'people': ['李美玉'],
            },
          ],
        },
      ]),
    );
    await tester.scrollUntilVisible(find.text('預覽'), 200, scrollable: find.byType(Scrollable).first);
    await tapText(tester, '預覽');
    final saved = Map.of(b.rosters['grace']!);
    b.members['grace']!['editor'] = b.members['grace']!['editor']!.copyWith(identities: const []);
    b.notify();
    await settle(tester);
    expect(find.text('預覽'), findsOneWidget, reason: 'the preview, not the start page');
    await tapImport(tester);
    expect(b.rosters['grace'], saved);
  });

  testWidgets('offline, recognizing a photo says the app is read-only', (tester) async {
    final oldPicker = ImagePickerPlatform.instance;
    ImagePickerPlatform.instance = PhotoPickerFake();
    addTearDown(() => ImagePickerPlatform.instance = oldPicker);
    final b = agreedChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/import/sunday');
    b.setOnline(false);
    await tapText(tester, '選擇照片');
    expect(find.text('離線中，連線後才能儲存'), findsOneWidget);
    expect(b.photosUsed['grace'] ?? 0, 0);
  });

  testWidgets('photo recognition opens the same editable canonical preview as pasted JSON', (tester) async {
    final oldPicker = ImagePickerPlatform.instance;
    ImagePickerPlatform.instance = PhotoPickerFake();
    addTearDown(() => ImagePickerPlatform.instance = oldPicker);
    final b = agreedChurch();
    b.recognized = [
      {
        'date': '2026-10-18',
        'duties': [
          {
            'role': '司琴',
            'people': ['李美玉'],
          },
        ],
        'events': [
          {'name': '聖餐', 'color': 5},
        ],
      },
    ];
    await pumpApp(tester, b);
    await go(tester, '/rosters/import/sunday');
    await tapText(tester, '選擇照片');
    expect(find.text('預覽'), findsOneWidget);
    await openDay(tester, '10月18日 週日');
    await tester.ensureVisible(find.text('聖餐').first);
    await tester.tap(find.text('聖餐').first);
    await settle(tester);
    await tester.enterText(find.byType(TextField), '浸禮');
    await tapText(tester, '完成');
    await tapImport(tester);
    expect(savedDay(b, 18).events, [const EventTag(name: '浸禮', color: 5)]);
    expect(b.photosUsed['grace'], 1);
  });

  testWidgets("a photo's repeats are merged, not refused: a day twice, a duty twice, a name twice", (tester) async {
    final oldPicker = ImagePickerPlatform.instance;
    ImagePickerPlatform.instance = PhotoPickerFake();
    addTearDown(() => ImagePickerPlatform.instance = oldPicker);
    final b = agreedChurch();
    b.recognized = [
      {
        'date': '2026-10-18',
        'duties': [
          {
            'role': '司琴',
            'people': ['李美玉', '李美玉'],
          },
          {
            'role': '招待',
            'people': ['陳志豪'],
          },
          {
            'role': '招待',
            'people': ['林同工'],
          },
        ],
      },
      // The same week on a second photo.
      {
        'date': '2026-10-18',
        'duties': [
          {
            'role': '招待',
            'people': ['陳志豪', '王牧師'],
          },
        ],
        'events': [
          {'name': '聖餐', 'color': 5},
        ],
      },
    ];
    await pumpApp(tester, b);
    await go(tester, '/rosters/import/sunday');
    await tapText(tester, '選擇照片');
    expect(findShownContaining('處要修'), findsNothing);
    await tapImport(tester);
    expect(peopleOn(b, 18, '司琴'), ['李美玉']);
    expect(peopleOn(b, 18, '招待'), ['陳志豪', '林同工', '王牧師']);
    expect(savedDay(b, 18).events, [const EventTag(name: '聖餐', color: 5)]);
  });

  testWidgets('pasted JSON needs candidate confirmation or explicit guest before applying', (tester) async {
    final b = agreedChurch();
    final telemetry = RecordingTelemetry();
    await pumpApp(tester, b, overrides: [telemetryProvider.overrideWithValue(telemetry)]);
    await previewPasted(tester, [
      {
        'date': '2026-10-18',
        'duties': [
          {
            'role': '司琴',
            'people': ['美玉'],
          },
          {
            'role': '招待',
            'people': ['吳小芬'],
          },
        ],
      },
    ]);
    expect(find.text('匯入方式'), findsNothing, reason: 'always merged into the day');
    // The button says what it waits for: only the name nobody is close to.
    final waiting = find.widgetWithText(FilledButton, '還有 1 項要確認');
    expect(tester.widget<FilledButton>(waiting).onPressed, isNotNull, reason: 'the way to it');
    // 美玉 is 李美玉 until said otherwise: no question mark, the photo's name under it.
    expect(find.widgetWithText(ListRow, '找不到'), findsOneWidget);
    await tapText(tester, '已對到');
    expect(find.widgetWithText(ListRow, '李美玉'), findsOneWidget);
    await tester.tap(find.widgetWithText(ListRow, '服事表上寫「美玉」'));
    await settle(tester);
    // Its name heads the sheet: a heading, not a choice.
    expect(findShown('「美玉」是誰'), findsOneWidget);
    await tapText(tester, '李美玉');
    expect(find.widgetWithText(FilledButton, '還有 1 項要確認'), findsOneWidget, reason: 'nothing more to confirm');
    await tester.tap(find.widgetWithText(ListRow, '找不到'));
    await settle(tester);
    await tapText(tester, '臨時排「吳小芬」');
    await tapImport(tester);
    expect(peopleOn(b, 18, '司琴'), ['李美玉']);
    expect(peopleOn(b, 18, '招待'), ['吳小芬']);
    expect(savedDay(b, 18).duties.firstWhere((d) => d.role == '司琴').uids, {'李美玉': 'mei'});
    expect(savedDay(b, 18).duties.firstWhere((d) => d.role == '招待').uids, isEmpty);
    expect(b.pendingMembers['grace'] ?? const {}, isEmpty, reason: '臨時排 adds nobody');
    expect(telemetry.named('roster_import'), [
      {'method': 'text'},
    ]);
    expect(telemetry.named('roster_edit'), isEmpty, reason: 'counted as an import, not an edit');
  });

  testWidgets('a name two members are close to asks which, and the pick is listed as matched', (tester) async {
    final b = agreedChurch();
    b.addMember('grace', const Member(uid: 'yu2', name: '吳美玉'));
    await pumpApp(tester, b);
    await previewPasted(tester, [
      {
        'date': '2026-10-18',
        'duties': [
          {
            'role': '司琴',
            'people': ['美玉'],
          },
        ],
      },
    ]);
    expect(findShownContaining('建議：'), findsOneWidget);
    expect(find.text('已對到'), findsNothing);
    expect(find.widgetWithText(FilledButton, '還有 1 項要確認'), findsOneWidget);
    await tapText(tester, '美玉');
    await tester.tap(findShown('吳美玉'));
    await settle(tester);
    expect(find.text('還沒對到的名字'), findsNothing);
    await tapText(tester, '已對到');
    expect(find.text('服事表上寫「美玉」'), findsOneWidget);
    await tapImport(tester);
    expect(peopleOn(b, 18, '司琴'), ['吳美玉']);
  });

  testWidgets('a name one character off the only member is asked, not matched by itself', (tester) async {
    final b = agreedChurch();
    await pumpApp(tester, b);
    await previewPasted(tester, [
      {
        'date': '2026-10-18',
        'duties': [
          {
            'role': '司琴',
            'people': ['陳志鈞'],
          },
          {
            'role': '招待',
            'people': ['吳小芬'],
          },
        ],
      },
    ]);
    final unmatched = find.widgetWithText(ListSection, '還沒對到的名字');
    expect(find.descendant(of: unmatched, matching: find.text('吳小芬')), findsOneWidget);
    expect(find.descendant(of: unmatched, matching: find.text('陳志鈞')), findsOneWidget);
    expect(find.descendant(of: unmatched, matching: find.text('選陳志豪')), findsOneWidget);
    expect(find.text('已對到'), findsNothing);
    expect(find.widgetWithText(FilledButton, '還有 2 項要確認'), findsOneWidget);
    await tapText(tester, '陳志鈞');
    await tester.tap(findShown('陳志豪'));
    await settle(tester);
    await tapText(tester, '已對到');
    expect(find.text('服事表上寫「陳志鈞」'), findsOneWidget);
    await tapText(tester, '吳小芬');
    await tapText(tester, '臨時排「吳小芬」');
    await tapImport(tester);
    expect(peopleOn(b, 18, '司琴'), ['陳志豪']);
  });

  testWidgets('a close name can be arranged once instead, or added as a 同工', (tester) async {
    final b = agreedChurch();
    await pumpApp(tester, b);
    await previewPasted(tester, [
      {
        'date': '2026-10-18',
        'duties': [
          {
            'role': '司琴',
            'people': ['陳志鈞'],
          },
          {
            'role': '招待',
            'people': ['李美王'],
          },
        ],
      },
    ]);
    await tapText(tester, '陳志鈞');
    await tapText(tester, '臨時排「陳志鈞」');
    await tapText(tester, '李美王');
    await tapText(tester, '新增同工「李美王」');
    await tapImport(tester);
    expect(peopleOn(b, 18, '司琴'), ['陳志鈞']);
    expect(peopleOn(b, 18, '招待'), ['李美王']);
    expect(savedDay(b, 18).duties.firstWhere((d) => d.role == '司琴').uids, isEmpty);
    expect(b.pendingMembers['grace']!.values.single.name, '李美王');
  });

  testWidgets('a title after a name is left out, and two of that name are chosen as for any name', (tester) async {
    final b = agreedChurch();
    b.addMember('grace', const Member(uid: 'hao2', name: '陳志豪'));
    await pumpApp(tester, b);
    await previewPasted(tester, [
      {
        'date': '2026-10-18',
        'duties': [
          {
            'role': '司琴',
            'people': ['李美玉姊妹'],
          },
          {
            'role': '招待',
            'people': ['陳志豪弟兄', '吳小芬', '張大衛'],
          },
        ],
      },
    ]);
    await tester.tap(find.widgetWithText(ListRow, '找不到的都新增成同工'));
    await settle(tester);
    expect(findShown('新增 2 位同工'), findsOneWidget);
    await tapText(tester, '新增');
    await settle(tester);
    await tester.tap(find.widgetWithText(ListRow, '陳志豪弟兄'));
    await settle(tester);
    // Both of the name are offered first.
    expect(findShown('陳志豪'), findsNWidgets(2));
    await tester.tap(findShown('陳志豪').first);
    await settle(tester);
    await tapImport(tester);
    expect(peopleOn(b, 18, '司琴'), ['李美玉']);
    expect(peopleOn(b, 18, '招待'), ['陳志豪', '吳小芬', '張大衛']);
  });

  testWidgets('a name arranged this once, or added as a 同工, stays under matched and can be changed', (tester) async {
    final b = agreedChurch();
    await pumpApp(tester, b);
    await previewPasted(tester, [
      {
        'date': '2026-10-18',
        'duties': [
          {
            'role': '司琴',
            'people': ['吳小芬'],
          },
          {
            'role': '招待',
            'people': ['張大衛'],
          },
        ],
      },
    ]);
    expect(find.text('已對到'), findsNothing);
    await tester.tap(find.widgetWithText(ListRow, '吳小芬').first);
    await settle(tester);
    await tapText(tester, '臨時排「吳小芬」');
    // Not a 同工: a block of their own, the name with nothing beside it.
    expect(find.text('已對到'), findsNothing);
    expect(find.text('不是同工，只寫名字'), findsOneWidget);
    expect(find.text('只排這次'), findsNothing);
    // Tapping it opens the picker again: now a member.
    await tester.tap(find.widgetWithText(ListRow, '吳小芬').first);
    await settle(tester);
    expect(findShown('「吳小芬」是誰'), findsOneWidget);
    await tapText(tester, '李美玉');
    expect(find.text('不是同工，只寫名字'), findsNothing);
    await tapText(tester, '已對到');
    expect(find.text('服事表上寫「吳小芬」'), findsOneWidget);
    // Added as a 同工: listed too.
    await tester.tap(find.widgetWithText(ListRow, '張大衛').first);
    await settle(tester);
    await tapText(tester, '新增同工「張大衛」');
    expect(find.textContaining('個人名要確認'), findsNothing);
    expect(find.text('服事表上寫「張大衛」'), findsNothing, reason: 'same name: no line under it');
    await tester.tap(find.widgetWithText(ListRow, '張大衛').first);
    await settle(tester);
    expect(findShown('「張大衛」是誰'), findsOneWidget, reason: 'listed as matched, open to change');
    await tapText(tester, '張大衛');
    await tapImport(tester);
    expect(peopleOn(b, 18, '司琴'), ['李美玉']);
    expect(peopleOn(b, 18, '招待'), ['張大衛']);
  });

  testWidgets('a name nobody has becomes one of the service\'s 同工 without an account, as in the picker', (
    tester,
  ) async {
    final b = agreedChurch();
    await pumpApp(tester, b);
    await previewPasted(tester, [
      {
        'date': '2026-10-18',
        'duties': [
          {
            'role': '招待',
            'people': ['吳小芬'],
          },
        ],
      },
    ]);
    await tester.tap(find.widgetWithText(ListRow, '找不到'));
    await settle(tester);
    expect(findShown('所有同工'), findsOneWidget, reason: 'nobody to suggest: everyone, to pick from');
    await tapText(tester, '新增同工「吳小芬」');
    final added = b.pendingMembers['grace']!.values.single;
    expect(added.name, '吳小芬');
    expect(added.zones.map((z) => z.serviceType), ['sunday']);
    await tapImport(tester);
    expect(peopleOn(b, 18, '招待'), ['吳小芬']);
    expect(savedDay(b, 18).duties.firstWhere((d) => d.role == '招待').uids, {'吳小芬': added.id});
  });

  testWidgets('a name typed in place of the sheet\'s is arranged this once, or added as a 同工', (tester) async {
    final b = agreedChurch();
    await pumpApp(tester, b);
    await previewPasted(tester, [
      {
        'date': '2026-10-18',
        'duties': [
          {
            'role': '司琴',
            'people': ['美玉'],
          },
          {
            'role': '招待',
            'people': ['小芬'],
          },
        ],
      },
    ]);
    await tapText(tester, '已對到');
    await tester.tap(find.widgetWithText(ListRow, '服事表上寫「美玉」'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, '陳志豪');
    await settle(tester);
    expect(findShown('新增同工「陳志豪」'), findsNothing, reason: 'someone has the name: them, listed');
    expect(findShown('臨時排「陳志豪」'), findsNothing);
    await tester.enterText(find.byType(TextField).last, '李美鈺');
    await settle(tester);
    expect(findShown('新增同工「李美鈺」'), findsOneWidget);
    await tapText(tester, '臨時排「李美鈺」');
    await tester.tap(find.widgetWithText(ListRow, '找不到'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, '王小芬');
    await settle(tester);
    await tapText(tester, '新增同工「王小芬」');
    await tapImport(tester);
    expect(peopleOn(b, 18, '司琴'), ['李美鈺']);
    expect(savedDay(b, 18).duties.firstWhere((d) => d.role == '司琴').uids, isEmpty);
    final added = b.pendingMembers['grace']!.values.single;
    expect(added.name, '王小芬');
    expect(peopleOn(b, 18, '招待'), ['王小芬']);
    expect(savedDay(b, 18).duties.firstWhere((d) => d.role == '招待').uids, {'王小芬': added.id});
  });

  testWidgets('first time, everyone the sheet names that nobody has is added as 同工 at once', (tester) async {
    final b = agreedChurch();
    await pumpApp(tester, b);
    await previewPasted(tester, [
      {
        'date': '2026-10-18',
        'duties': [
          {
            'role': '司琴',
            'people': ['美玉'],
          },
          {
            'role': '招待',
            'people': ['吳小芬', '張大衛'],
          },
        ],
      },
    ]);
    // Not 美玉, who is 李美玉: the names are listed first.
    await tester.tap(find.widgetWithText(ListRow, '找不到的都新增成同工'));
    await settle(tester);
    expect(findShown('新增 2 位同工'), findsOneWidget);
    expect(findShown('吳小芬'), findsWidgets);
    expect(findShown('張大衛'), findsWidgets);
    await tapText(tester, '新增');
    await settle(tester);
    expect({for (final p in b.pendingMembers['grace']!.values) p.name}, {'吳小芬', '張大衛'});
    expect(find.textContaining('項要確認'), findsNothing);
    expect(find.text('找不到的都新增成同工'), findsNothing);
  });

  testWidgets('large text import preview keeps dates readable without horizontal overflow', (tester) async {
    await pumpApp(tester, agreedChurch(), textScale: 3);
    await go(tester, '/rosters/import/sunday');
    await tester.ensureVisible(find.text('進階').last);
    // Clear of the tab bar, which the page runs under.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -200));
    await settle(tester);
    await tapText(tester, '進階');
    await openPasteJson(tester);
    await tester.scrollUntilVisible(find.byType(TextField), 300, scrollable: find.byType(Scrollable).first);
    await tester.enterText(
      find.byType(TextField),
      jsonEncode([
        {'date': '2026-10-18', 'duties': []},
      ]),
    );
    await tester.scrollUntilVisible(find.text('預覽'), 200, scrollable: find.byType(Scrollable).first);
    // Clear of the tab bar, which the page runs under.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -200));
    await settle(tester);
    await tapText(tester, '預覽');
    await tester.scrollUntilVisible(find.text('10月18日 週日'), 200);
    await openDay(tester, '10月18日 週日');
    await tester.scrollUntilVisible(find.text('日期'), 200);
    await settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the shared preview edits date, duty, people and event color before applying', (tester) async {
    final b = agreedChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/import/sunday');
    await tapText(tester, '進階');
    await openPasteJson(tester);
    await tester.enterText(
      find.byType(TextField),
      jsonEncode([
        {
          'date': '2026-10-18',
          'duties': [
            {
              'role': '司琴',
              'people': ['李美玉'],
            },
          ],
          'events': [
            {'name': '聖餐', 'color': 0},
          ],
        },
      ]),
    );
    await tester.scrollUntilVisible(find.text('預覽'), 200, scrollable: find.byType(Scrollable).first);
    await tapText(tester, '預覽');
    await openDay(tester, '10月18日 週日');
    await tapText(tester, '日期');
    // A day from a month: typed, 10/18/2026 reads the other way in some places.
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.descendant(of: find.byType(CalendarDatePicker), matching: find.text('25')));
    await settle(tester);
    await tapText(tester, '司琴');
    await tester.enterText(find.byType(TextField).at(0), '招待');
    // The names are picked from the church, as a duty is: 李美玉 off, a
    // visitor typed and arranged this once.
    await tapText(tester, '名字');
    await tester.tap(inPicker('李美玉'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, '周大衛');
    await settle(tester);
    await tapText(tester, '臨時排「周大衛」');
    await tapText(tester, '完成');
    await tapText(tester, '完成');
    await tester.ensureVisible(find.text('聖餐').first);
    await tester.tap(find.text('聖餐').first);
    await settle(tester);
    await tester.enterText(find.byType(TextField), '浸禮');
    await tester.tap(find.byType(DropdownButtonFormField<int?>));
    await settle(tester);
    await tapText(tester, '紫');
    expect(tester.testTextInput.isVisible, isFalse, reason: 'the keyboard went for the colours, and stays away');
    await tapText(tester, '完成');
    await tapImport(tester);
    expect(peopleOn(b, 25, '招待'), ['周大衛']);
    expect(savedDay(b, 25).events, [const EventTag(name: '浸禮', color: 5)]);
    expect(b.rosters['grace']!.keys.any((id) => id.startsWith('2026-10-18_')), isFalse);
  });

  testWidgets('a duty row opens its names as one grey row, picked from the church as a duty is', (tester) async {
    await pumpApp(tester, agreedChurch());
    await previewPasted(tester, [
      {
        'date': '2026-10-25',
        'duties': [
          {
            'role': '招待',
            'people': ['李美玉', '陳志豪'],
          },
        ],
      },
    ]);
    await openDay(tester, '10月25日 週日');
    await tapText(tester, '招待');
    expect(find.byType(TextField), findsOneWidget, reason: 'the duty name only: names are not typed in a box');
    expect(find.text('名字'), findsOneWidget);
    expect(find.text('李美玉、陳志豪'), findsNWidgets(2), reason: 'on the day, and in the editor');
    await tester.tap(find.text('李美玉、陳志豪').last);
    await settle(tester);
    // The picker of a duty: the people there, ticked.
    expect(find.text('招待'), findsWidgets);
    expect(find.text('先空著'), findsNothing, reason: 'nothing here to leave empty or take off the day');
    expect(find.text('這一天沒有這項服事'), findsNothing);
    expect(
      find.descendant(of: find.byType(PeoplePicker), matching: find.byIcon(Symbols.more_horiz_rounded)),
      findsNothing,
      reason: 'no ⋯ either',
    );
    await tester.tap(inPicker('陳志豪'));
    await settle(tester);
    await tapText(tester, '完成');
    expect(find.text('李美玉'), findsWidgets);
    expect(find.text('李美玉、陳志豪'), findsOneWidget, reason: 'only on the day: the editor has one name');
  });

  testWidgets('leaving the duty editor after changing its names asks whether to discard them', (tester) async {
    await pumpApp(tester, agreedChurch());
    await previewPasted(tester, [
      {
        'date': '2026-10-25',
        'duties': [
          {
            'role': '招待',
            'people': ['李美玉'],
          },
        ],
      },
    ]);
    await openDay(tester, '10月25日 週日');
    await tapText(tester, '招待');
    await tapText(tester, '名字');
    await tester.tap(inPicker('陳志豪'));
    await settle(tester);
    await tapText(tester, '完成');
    await back(tester);
    expect(find.text('放棄變更？'), findsOneWidget);
    await tapText(tester, '放棄變更');
    expect(find.text('李美玉'), findsOneWidget, reason: 'the day still has its names');
  });

  testWidgets('a picker left with changes asks to discard, and discarding leaves the names and the people alone', (
    tester,
  ) async {
    await pumpApp(tester, agreedChurch());
    await previewPasted(tester, [
      {
        'date': '2026-10-25',
        'duties': [
          {
            'role': '招待',
            'people': ['周大衛'],
          },
        ],
      },
    ]);
    await openDay(tester, '10月25日 週日');
    await tapText(tester, '招待');
    await tester.tap(find.text('周大衛').last);
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, '吳新');
    await settle(tester);
    await tapText(tester, '臨時排「吳新」');
    await back(tester);
    expect(find.text('放棄變更？'), findsOneWidget);
    await tapText(tester, '放棄變更');
    await back(tester);
    expect(find.text('吳新'), findsNothing);
    expect(find.text('周大衛'), findsWidgets);
  });

  testWidgets('three-character names fit a 390-wide screen in the summary and the duty row', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await pumpApp(tester, agreedChurch());
    await previewPasted(tester, [
      {
        'date': '2026-10-25',
        'duties': [
          {
            'role': '招待',
            'people': ['李美玉', '陳志豪'],
          },
        ],
      },
    ]);
    await openDay(tester, '10月25日 週日');
    expect(find.text('李美玉、陳志豪'), findsWidgets);
    expect(tester.takeException(), isNull);
    await tapText(tester, '招待');
    final names = find.text('李美玉、陳志豪');
    expect(names, findsNWidgets(2));
    final box = tester.getRect(names.last);
    expect(box.right, lessThanOrEqualTo(390 - 16));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a row dated before today, which would be skipped, is moved to a day from today on', (tester) async {
    final b = agreedChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/import/sunday');
    await tapText(tester, '進階');
    await openPasteJson(tester);
    await tester.enterText(
      find.byType(TextField),
      jsonEncode([
        {
          'date': '2023-03-05',
          'duties': [
            {
              'role': '司琴',
              'people': ['李美玉'],
            },
          ],
        },
      ]),
    );
    await tester.scrollUntilVisible(find.text('預覽'), 200, scrollable: find.byType(Scrollable).first);
    await tapText(tester, '預覽');
    await openDay(tester, '2023年3月5日 週日');
    await tapText(tester, '日期');
    expect(find.text('2026年10月'), findsOneWidget, reason: "today's month, not March 2023's");
    await tester.tap(find.descendant(of: find.byType(CalendarDatePicker), matching: find.text('18')));
    await settle(tester);
    await tapImport(tester);
    expect(peopleOn(b, 18, '司琴'), ['李美玉']);
  });

  testWidgets('applying, an admin remembers who was scheduled for each duty, without asking', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/import/sunday');
    await tapText(tester, '進階');
    await openPasteJson(tester);
    await tester.enterText(
      find.byType(TextField),
      jsonEncode([
        {
          'date': '2026-10-18',
          'duties': [
            {
              'role': '司琴',
              'people': ['陳志豪'],
            },
          ],
        },
      ]),
    );
    await tester.scrollUntilVisible(find.text('預覽'), 200, scrollable: find.byType(Scrollable).first);
    await tapText(tester, '預覽');
    expect(find.textContaining('陳志豪負責'), findsNothing, reason: 'nothing to tap for it');
    await tapImport(tester);
    expect(peopleOn(b, 18, '司琴'), ['陳志豪']);
    expect(b.members['grace']!['hao']!.serves('sunday', '司琴'), isTrue);

    await tapText(tester, '復原');
    expect(b.members['grace']!['hao']!.serves('sunday', '司琴'), isFalse, reason: 'undone with the import');
  });

  testWidgets('a duty not in the settings puts nobody on a list', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/import/sunday');
    await tapText(tester, '進階');
    await openPasteJson(tester);
    await tester.enterText(
      find.byType(TextField),
      jsonEncode([
        {
          'date': '2026-10-18',
          'duties': [
            {
              'role': '鼓',
              'people': ['陳志豪'],
            },
          ],
        },
      ]),
    );
    await tester.scrollUntilVisible(find.text('預覽'), 200, scrollable: find.byType(Scrollable).first);
    await tapText(tester, '預覽');
    await tapText(tester, '鼓');
    await tapText(tester, '只在這幾天加「鼓」');
    await tapImport(tester);
    expect(peopleOn(b, 18, '鼓'), ['陳志豪']);
    expect(b.members['grace']!['hao']!.serves('sunday', '鼓'), isFalse);
  });

  testWidgets('an admin can repair a missing duty and common event in preview', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/import/sunday');
    await tapText(tester, '進階');
    await openPasteJson(tester);
    await tester.enterText(
      find.byType(TextField),
      jsonEncode([
        {
          'date': '2026-10-18',
          'duties': [
            {
              'role': '鼓',
              'people': ['陳志豪'],
            },
          ],
          'events': [
            {'name': '浸禮', 'color': 2},
          ],
        },
      ]),
    );
    await tester.scrollUntilVisible(find.text('預覽'), 200, scrollable: find.byType(Scrollable).first);
    await tapText(tester, '預覽');
    // The duty is asked at the top, the event under itself on its day.
    await tapText(tester, '鼓');
    await tapText(tester, '新增「鼓」到主日崇拜的服事項目');
    expect(find.text('還沒對到的服事項目'), findsNothing, reason: 'set, so nothing left to ask');
    await tester.scrollUntilVisible(find.text('10月18日 週日'), 200);
    await openDay(tester, '10月18日 週日');
    await tester.scrollUntilVisible(find.text('新增「浸禮」到主日崇拜的常用特別活動'), 200);
    expect(
      tester.getTopLeft(find.text('新增「浸禮」到主日崇拜的常用特別活動')).dy,
      greaterThan(tester.getBottomLeft(find.text('浸禮')).dy),
    );
    await tapText(tester, '新增「浸禮」到主日崇拜的常用特別活動');
    expect(b.services['grace']!.byId('sunday')!.duties, contains('鼓'));
    expect(b.members['grace']!['hao']!.serves('sunday', '鼓'), isFalse, reason: 'not until applied');
    expect(b.services['grace']!.byId('sunday')!.events, contains(const EventTag(name: '浸禮', color: 2)));
    expect(
      b.rosters['grace']!.keys.any((id) => id.startsWith('2026-10-18_')),
      isFalse,
      reason: 'repair does not apply the import',
    );
  });

  testWidgets('the long repair line wraps whole on a 390-wide screen, three-character names', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await pumpApp(tester, seededChurch());
    await previewPasted(tester, [
      {
        'date': '2026-10-18',
        'duties': [
          {
            'role': '招待組',
            'people': ['陳志豪'],
          },
        ],
        'events': [
          {'name': '聖誕晚會', 'color': 2},
        ],
      },
    ]);
    void whole(String line) {
      final box = tester.getRect(findShown(line).last);
      expect(box.left, greaterThanOrEqualTo(0));
      expect(box.right, lessThanOrEqualTo(390));
    }

    await tapText(tester, '招待組');
    whole('新增「招待組」到主日崇拜的服事項目');
    await tapText(tester, '只在這幾天加「招待組」');
    await openDay(tester, '10月18日 週日');
    await tester.scrollUntilVisible(find.text('新增「聖誕晚會」到主日崇拜的常用特別活動'), 200);
    whole('新增「聖誕晚會」到主日崇拜的常用特別活動');
    expect(tester.takeException(), isNull);
  });

  testWidgets('invalid rows block the entire import with an actionable error and editable JSON', (tester) async {
    final b = agreedChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/import/sunday');
    await tapText(tester, '進階');
    await openPasteJson(tester);
    await tester.enterText(
      find.byType(TextField),
      jsonEncode([
        {
          'date': '2026-10-18',
          'duties': [
            {
              'role': '司琴',
              'people': ['李美玉'],
            },
          ],
        },
        {
          'date': '2026-10-25',
          'duties': [],
          'events': ['聖餐'],
        },
      ]),
    );
    await tester.scrollUntilVisible(find.text('預覽'), 200, scrollable: find.byType(Scrollable).first);
    await tapText(tester, '預覽');
    // Said on the day itself, not in a list to tap into.
    expect(findShownContaining('活動要有名稱和顏色'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, '還有 1 處要修')).onPressed, isNotNull);
    await tester.tap(find.byTooltip('編輯 JSON'));
    await settle(tester);
    await tester.enterText(
      find.byType(TextField),
      jsonEncode([
        {
          'date': '2026-10-18',
          'duties': [
            {
              'role': '司琴',
              'people': ['李美玉'],
            },
          ],
        },
        {
          'date': '2026-10-25',
          'duties': [],
          'events': [
            {'name': '聖餐', 'color': 0},
          ],
        },
      ]),
    );
    await tapText(tester, '完成');
    await tapImport(tester);
    expect(peopleOn(b, 18, '司琴'), ['李美玉']);
    expect(savedDay(b, 25).events, [const EventTag(name: '聖餐', color: 0)]);
  });

  testWidgets('a day the sheet does not say is picked on the day itself', (tester) async {
    final b = agreedChurch();
    await pumpApp(tester, b);
    await previewPasted(tester, [
      {
        'date': '10/18',
        'duties': [
          {
            'role': '司琴',
            'people': ['李美玉'],
          },
        ],
      },
    ]);
    expect(findShown('看不出是哪一天'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, '還有 1 處要修')).onPressed, isNotNull);
    await tapText(tester, '點這裡選');
    await tester.tap(find.descendant(of: find.byType(CalendarDatePicker), matching: find.text('18')));
    await settle(tester);
    await tapImport(tester);
    expect(peopleOn(b, 18, '司琴'), ['李美玉']);
  });

  testWidgets('ordinary editors can import one-day gaps without acquiring settings repair actions', (tester) async {
    final b = agreedChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/import/sunday');
    await tapText(tester, '進階');
    await openPasteJson(tester);
    await tester.enterText(
      find.byType(TextField),
      jsonEncode([
        {
          'date': '2026-10-18',
          'duties': [
            {
              'role': '鼓',
              'people': ['陳志豪'],
            },
          ],
          'events': [
            {'name': '浸禮', 'color': 2},
          ],
        },
      ]),
    );
    await tester.scrollUntilVisible(find.text('預覽'), 200, scrollable: find.byType(Scrollable).first);
    await tapText(tester, '預覽');
    await tapText(tester, '鼓');
    expect(findShown('新增「鼓」到主日崇拜的服事項目'), findsNothing);
    await tapText(tester, '只在這幾天加「鼓」');
    await openDay(tester, '10月18日 週日');
    expect(find.text('未設為常用特別活動：浸禮'), findsOneWidget);
    expect(find.text('新增「浸禮」到主日崇拜的常用特別活動'), findsNothing);
    await tapImport(tester);
    expect(peopleOn(b, 18, '鼓'), ['陳志豪']);
    expect(b.services['grace']!.byId('sunday')!.duties, isNot(contains('鼓')));
    expect(b.members['grace']!['hao']!.serves('sunday', '鼓'), isFalse);
    expect(b.services['grace']!.byId('sunday')!.events, isNot(contains(const EventTag(name: '浸禮', color: 2))));
  });

  testWidgets('switching churches clears the old import preview instead of applying it to a new church', (
    tester,
  ) async {
    final b = agreedChurch();
    b.addChurch('另一間教會', id: 'other');
    b.setServices('other', const [sundayService]);
    b.addMember('other', editor);
    b.addMember('other', staffMei);
    await pumpApp(tester, b);
    await go(tester, '/rosters/import/sunday');
    await tapText(tester, '進階');
    await openPasteJson(tester);
    await tester.enterText(
      find.byType(TextField),
      jsonEncode([
        {
          'date': '2026-10-18',
          'duties': [
            {
              'role': '司琴',
              'people': ['李美玉'],
            },
          ],
        },
      ]),
    );
    await tester.scrollUntilVisible(find.text('預覽'), 200, scrollable: find.byType(Scrollable).first);
    await tapText(tester, '預覽');
    final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
    container.read(selectedChurchProvider.notifier).select('other');
    await settle(tester);
    expect(find.text('預覽'), findsNothing);
    expect(importDays, findsNothing);
    expect(b.rosters['other'], isEmpty);
  });

  testWidgets('apply refuses a changed roster until its new difference has been shown', (tester) async {
    final b = agreedChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/import/sunday');
    await tapText(tester, '進階');
    await openPasteJson(tester);
    await tester.enterText(
      find.byType(TextField),
      jsonEncode([
        {
          'date': '2026-10-11',
          'duties': [
            {
              'role': '司琴',
              'people': ['李美玉'],
            },
          ],
        },
      ]),
    );
    await tester.scrollUntilVisible(find.text('預覽'), 200, scrollable: find.byType(Scrollable).first);
    await tapText(tester, '預覽');
    final day = savedDay(b, 11);
    b.rosters['grace']![day.id] = day.copyWith(
      duties: [
        for (final duty in day.duties)
          duty.role == '司琴' ? const Duty(role: '司琴', people: ['陳志豪'], uids: {'陳志豪': 'hao'}) : duty,
      ],
    );
    b.notify();
    // Deliver the backend stream, without drawing a newer preview frame.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tapImport(tester);
    expect(peopleOn(b, 11, '司琴'), ['陳志豪']);
    expect(find.text('服事表已變更，請重新檢查差異後再套用'), findsOneWidget);
    expect(find.text('預覽'), findsOneWidget);
  });

  testWidgets('an edit made while reviewing the preview survives the import', (tester) async {
    final b = agreedChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/import/sunday');
    await tapText(tester, '進階');
    await openPasteJson(tester);
    await tester.enterText(
      find.byType(TextField),
      jsonEncode([
        {
          'date': '2026-10-11',
          'duties': [
            {
              'role': '司琴',
              'people': ['李美玉'],
            },
          ],
        },
      ]),
    );
    await tester.scrollUntilVisible(find.text('預覽'), 200, scrollable: find.byType(Scrollable).first);
    await tapText(tester, '預覽');
    // Meanwhile someone else sets 招待 on that day.
    final day = savedDay(b, 11);
    b.rosters['grace']![day.id] = day.copyWith(
      duties: [
        for (final d in day.duties) d.role == '招待' ? const Duty(role: '招待', people: ['陳志豪']) : d,
      ],
    );
    b.notify();
    await settle(tester);
    await tapImport(tester);
    expect(peopleOn(b, 11, '司琴'), ['李美玉']);
    expect(peopleOn(b, 11, '招待'), ['陳志豪']);
  });

  testWidgets('a day is one line; opened, a change left clear keeps what is saved, and the day circle does them all', (
    tester,
  ) async {
    final b = agreedChurch();
    await pumpApp(tester, b);
    await previewPasted(tester, [
      {
        'date': '2026-10-11',
        'duties': [
          {
            'role': '司琴',
            'people': ['李美玉'],
          },
          {
            'role': '招待',
            'people': ['陳志豪'],
          },
        ],
      },
    ]);
    Finder dayCircle() => find.byWidgetPredicate(
      (w) => w is Semantics && w.properties.checked != null && w.properties.label == '10月11日 週日',
    );
    // 招待 already has somebody: said on the day's one line, closed.
    await tester.scrollUntilVisible(find.text('新增 1 項 · 取代招待'), 300);
    expect(find.text('司琴'), findsNothing);
    await openDay(tester, '10月11日 週日');
    expect(find.bySemanticsLabel('套用司琴的變更'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('套用司琴的變更'));
    await settle(tester);
    expect(findShown('待定 · 保留原本的'), findsOneWidget);
    await tester.ensureVisible(dayCircle());
    await tester.tap(dayCircle());
    await settle(tester);
    expect(
      findShownContaining('保留原本的'),
      findsNWidgets(3),
      reason: 'the day circle clears what is left ticked: both rows, and the day line',
    );
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, '匯入 0 天')).onPressed, isNull);
    await tester.tap(dayCircle());
    await settle(tester);
    expect(findShownContaining('保留原本的'), findsNothing);
    await tester.tap(find.bySemanticsLabel('套用招待的變更').last);
    await settle(tester);
    await openDay(tester, '10月11日 週日');
    expect(find.text('司琴'), findsNothing, reason: 'a tap on the line closes the day');
    await openDay(tester, '10月11日 週日');
    await tapImport(tester);
    expect(peopleOn(b, 11, '司琴'), ['李美玉']);
    expect(peopleOn(b, 11, '招待'), ['李美玉']);
  });

  testWidgets('a day with no meeting, or moved, is left alone until the person says so', (tester) async {
    final b = agreedChurch();
    b.rosters['grace']!['2026-10-18_sunday'] = Roster(type: 'sunday', day: Day(2026, 10, 18), noService: true);
    b.rosters['grace']!['2026-10-25_sunday'] = Roster(
      type: 'sunday',
      day: Day(2026, 10, 25),
      movedTo: Day(2026, 10, 24),
    );
    await pumpApp(tester, b);
    final read = [
      for (final d in ['2026-10-11', '2026-10-18', '2026-10-25'])
        {
          'date': d,
          'duties': [
            {
              'role': '司琴',
              'people': ['李美玉'],
            },
            {
              'role': '招待',
              'people': ['陳志豪'],
            },
          ],
        },
    ];
    await previewPasted(tester, read);
    await tester.scrollUntilVisible(find.text('這天沒有聚會'), 300);
    expect(find.text('沒有聚會'), findsOneWidget, reason: 'the grey tag');
    expect(
      find.byWidgetPredicate((w) => w is Tag && w.label.startsWith('改到 ')),
      findsOneWidget,
      reason: 'the grey tag',
    );
    expect(find.text('聚會改到 10月24日'), findsOneWidget);
    expect(find.text('讀到 2 個名字'), findsNWidgets(2));
    await tapImport(tester);
    expect(peopleOn(b, 11, '司琴'), ['李美玉']);
    expect(b.rosters['grace']!['2026-10-18_sunday']!.duties, isEmpty);
    expect(b.rosters['grace']!['2026-10-25_sunday']!.duties, isEmpty);
  });

  testWidgets('a day with no meeting opens to what was read, and its circle writes it', (tester) async {
    final b = agreedChurch();
    b.rosters['grace']!['2026-10-18_sunday'] = Roster(type: 'sunday', day: Day(2026, 10, 18), noService: true);
    await pumpApp(tester, b);
    await previewPasted(tester, [
      {
        'date': '2026-10-18',
        'duties': [
          {
            'role': '司琴',
            'people': ['李美玉'],
          },
        ],
      },
    ]);
    await tester.scrollUntilVisible(find.text('這天沒有聚會'), 300);
    await tapText(tester, '這天沒有聚會');
    expect(find.text('李美玉'), findsWidgets);
    expect(find.text('改成要套用'), findsNothing);
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.checked == false && (w.properties.label ?? '').startsWith('10月18日'),
      ),
    );
    await settle(tester);
    await tapImport(tester);
    expect(peopleOn(b, 18, '司琴'), ['李美玉']);
  });

  testWidgets('applying leaves the preview faded until it is done, then 服事表 shows the service at 已匯入', (
    tester,
  ) async {
    final b = agreedChurch();
    await pumpApp(tester, b);
    await previewPasted(tester, [
      {
        'date': '2026-10-11',
        'duties': [
          {
            'role': '司琴',
            'people': ['李美玉'],
          },
        ],
      },
    ]);
    await tapImport(tester);
    expect(find.text('預覽'), findsNothing, reason: 'the preview is closed');
    expect(findShownContaining('已匯入 1 天'), findsOneWidget);
    expect(find.text('復原'), findsOneWidget);
  });

  testWidgets('還有 N 處要修 goes to the first place to fix, then the next, and round again', (tester) async {
    final b = agreedChurch();
    await pumpApp(tester, b);
    Map<String, Object> day(int d, {bool bad = false}) => {
      'date': '2026-11-${d.toString().padLeft(2, '0')}',
      'duties': [
        {
          'role': '司琴',
          'people': ['李美玉'],
        },
      ],
      if (bad) 'events': ['聖餐'],
    };
    await previewPasted(tester, [
      for (var d = 1; d <= 12; d++) day(d, bad: d == 1 || d == 12),
    ]);
    final button = find.widgetWithText(FilledButton, '還有 2 處要修');
    expect(button, findsOneWidget);
    final fix = findShownContaining('活動要有名稱和顏色');
    final height = tester.getSize(find.byType(Scaffold).first).height;
    bool onScreen() => [
      for (var i = 0; i < fix.evaluate().length; i++) tester.getTopLeft(fix.at(i)).dy,
    ].any((top) => top > 0 && top < height);

    await tester.tap(button);
    await settle(tester);
    expect(onScreen(), isTrue);
    final first = tester.getTopLeft(fix.first).dy;
    await tester.tap(button);
    await settle(tester);
    expect(onScreen(), isTrue);
    expect(find.text('11月12日 週四'), findsWidgets, reason: 'the second one is the last day');
    await tester.tap(button);
    await settle(tester);
    expect(find.text('11月1日 週日'), findsWidgets, reason: 'round to the first again');
    expect(tester.getTopLeft(fix.first).dy, first);
  });

  testWidgets('還有 N 處要修 still goes round when the list is already scrolled to the bottom', (tester) async {
    final b = agreedChurch();
    await pumpApp(tester, b);
    Map<String, Object> day(int d, {bool bad = false}) => {
      'date': '2026-11-${d.toString().padLeft(2, '0')}',
      'duties': [
        {
          'role': '司琴',
          'people': ['李美玉'],
        },
      ],
      if (bad) 'events': ['聖餐'],
    };
    await previewPasted(tester, [
      for (var d = 1; d <= 12; d++) day(d, bad: d == 1),
    ]);
    final button = find.widgetWithText(FilledButton, '還有 1 處要修');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -20000));
    await settle(tester);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -20000));
    await settle(tester);
    await tester.tap(button);
    await settle(tester);
    expect(find.text('11月1日 週日'), findsWidgets);
    expect(findShownContaining('活動要有名稱和顏色'), findsWidgets);
  });

  testWidgets('after applying, 服事表 is on the imported service, at the first day imported', (tester) async {
    final b = agreedChurch();
    for (var d = 0; d < 14; d++) {
      final day = Day(2026, 11, 1).addDays(7 * d);
      b.rosters['grace']!['${day.key}_sunday'] = Roster(type: 'sunday', day: day);
    }
    await pumpApp(tester, b);
    await previewPasted(tester, [
      {
        'date': '2027-03-07',
        'duties': [
          {
            'role': '司琴',
            'people': ['李美玉'],
          },
        ],
      },
    ]);
    await tapImport(tester);
    final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
    expect(container.read(selectedServiceProvider), 'sunday');
    expect(find.text('3月'), findsOneWidget, reason: 'scrolled to the first day imported');
  });

  testWidgets('used-up photos say when they come back', (tester) async {
    final b = seededChurch();
    b.photosUsed['grace'] = 30;
    await pumpApp(tester, b);
    await go(tester, '/rosters/import/sunday');
    expect(findShownContaining('這個月的 30 次用完了'), findsOneWidget);
    final take = tester.widget<FilledButton>(find.byType(FilledButton).first);
    expect(take.onPressed, isNull);
  });

  testWidgets('an authorized roster editor can paste JSON under advanced controls; the format is in the AI prompt', (
    tester,
  ) async {
    await pumpApp(tester, agreedChurch());
    await go(tester, '/rosters/import/sunday');
    await tapText(tester, '進階');
    expect(find.textContaining('"duties"'), findsNothing, reason: 'no example to read or type');
    await openPasteJson(tester);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets("an AI's whole reply pastes: the ```json fence and its words around the array are left out", (
    tester,
  ) async {
    await pumpApp(tester, agreedChurch());
    await go(tester, '/rosters/import/sunday');
    await tapText(tester, '進階');
    await openPasteJson(tester);
    final rows = jsonEncode([
      {
        'date': '2026-10-18',
        'duties': [
          {
            'role': '司琴',
            'people': ['李美玉'],
          },
        ],
      },
    ]);
    await tester.enterText(find.byType(TextField), '這是轉好的 JSON：\n```json\n$rows\n```');
    await tester.scrollUntilVisible(find.text('預覽'), 200, scrollable: find.byType(Scrollable).first);
    await tapText(tester, '預覽');
    expect(find.text('JSON 格式不對，請用下方範例的陣列格式'), findsNothing);
    expect(importDays, findsOneWidget);
  });

  testWidgets('staff do not see 安排服事 or photo import', (tester) async {
    await pumpApp(tester, seededChurch(as: staffMei));
    await go(tester, '/rosters');
    expect(find.text('安排服事'), findsNothing);
    expect(find.text('匯入服事表'), findsNothing);
  });

  testWidgets('安排服事 says itself in words on 服事表; photo import is a tap into its menu', (tester) async {
    await pumpApp(tester, seededChurch());
    await go(tester, '/rosters');
    final inBar = find.descendant(of: find.byType(AppBar), matching: find.text('安排服事'));
    expect(inBar, findsOneWidget, reason: 'what an arranger opens every month, not an icon');
    expect(find.text('匯入服事表'), findsNothing, reason: 'once, when starting out');
    await tester.tap(inBar);
    await settle(tester);
    await tester.tap(find.byIcon(Symbols.more_horiz_rounded));
    await settle(tester);
    await tester.tap(find.text('匯入服事表'));
    await settle(tester);
    expect(
      GoRouter.of(tester.element(find.byType(Scaffold).last)).state.matchedLocation,
      startsWith('/rosters/import/sunday'),
    );
  });
}
