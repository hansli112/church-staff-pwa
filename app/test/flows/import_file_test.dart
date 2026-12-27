import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:martha/core/design/balanced_text.dart';

import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/roster_file.dart';
import 'package:martha/features/rosters/import_screen.dart';
import 'package:martha/state/original_file.dart';

import '../support/harness.dart';
import '../support/original_files.dart';
import 'import_test.dart' show agreedChurch, back, go, tapImport, tapText;

const _rows = [
  {
    'date': '2026-10-18',
    'duties': [
      {'role': '司琴', 'people': <String>[]},
    ],
  },
];

/// A sentence on the page, however its lines break.
Finder _said(String text) => find.byWidgetPredicate((w) => w is BalancedText && w.text == text);

/// A picked file, [size] bytes by its own account, counting reads.
class _Picked {
  _Picked(this.name, {this.size = 9, this.gone = false});

  final String name;
  final int size;
  final bool gone;
  int reads = 0;

  /// Whether the picker's copy of it is still on the phone.
  bool copied = true;

  RosterFile get file => (
    name: name,
    length: () async => size,
    read: () async {
      reads++;
      if (gone) throw StateError('gone');
      return Uint8List.fromList('%PDF-1.7\n'.codeUnits);
    },
    discard: () async => copied = false,
  );
}

/// The church's import page, the picker giving [picked] (null: cancelled).
Future<MemoryBackend> _page(
  WidgetTester tester,
  _Picked? picked, {
  void Function(MemoryBackend)? set,
  OriginalFiles? originals,
  Future<void>? choosing,
}) async {
  final b = agreedChurch()..recognized = _rows;
  set?.call(b);
  await pumpApp(
    tester,
    b,
    overrides: [
      rosterFilePickerProvider.overrideWithValue(() async {
        await choosing;
        return picked?.file;
      }),
      if (originals != null) originalFilesProvider.overrideWithValue(originals),
    ],
  );
  await go(tester, '/rosters/import/sunday');
  return b;
}

void main() {
  testWidgets('a file chosen is recognized at once, sent as what its extension says', (tester) async {
    final b = await _page(tester, _Picked('主日服事表.xlsx'));
    expect(find.text('匯入服事表'), findsOneWidget);
    expect(_said('AI 自動辨識照片、PDF、Word、Excel'), findsOneWidget);

    await tapText(tester, '選擇檔案');

    final sent = b.photosSent.single.single;
    expect(sent.mimeType, 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
    expect(find.text('預覽'), findsOneWidget);
    expect(find.text('照片'), findsNothing, reason: 'there is no photo to look at');
    expect(b.photosUsed['grace'], 1);
  });

  group('原檔', () {
    testWidgets('on the preview, opens the file read; imported, it is deleted', (tester) async {
      final originals = FakeOriginalFiles();
      await _page(tester, _Picked('服事表.pdf'), originals: originals);
      expect(find.text('原檔'), findsNothing);
      await tapText(tester, '選擇檔案');
      expect(originals.kept, isNull, reason: 'only once it is looked at');
      await tapText(tester, '原檔');
      expect(originals.opened, ['服事表.pdf']);
      expect(originals.kept, '%PDF-1.7\n'.codeUnits);
      await tapImport(tester);
      expect(originals.kept, isNull);
    });

    testWidgets('left: deleted; gone on with, it opens again', (tester) async {
      final originals = FakeOriginalFiles();
      await _page(tester, _Picked('服事表.pdf'), originals: originals);
      await tapText(tester, '選擇檔案');
      await tapText(tester, '原檔');
      await back(tester);
      expect(originals.kept, isNull);
      await tapText(tester, '繼續');
      await tapText(tester, '原檔');
      expect(originals.opened, hasLength(2));
    });

    testWidgets('signed out: deleted', (tester) async {
      final originals = FakeOriginalFiles();
      final b = await _page(tester, _Picked('服事表.pdf'), originals: originals);
      await tapText(tester, '選擇檔案');
      await tapText(tester, '原檔');
      await b.auth.signOut();
      await settle(tester);
      expect(originals.kept, isNull);
    });

    testWidgets('no app opens such a file: said', (tester) async {
      await _page(tester, _Picked('服事表.xls'), originals: FakeOriginalFiles(app: false));
      await tapText(tester, '選擇檔案');
      await tapText(tester, '原檔');
      expect(findShown('找不到可以開這個檔案的 App'), findsOneWidget);
    });

    testWidgets('not on the web, nor in a store version from before it', (tester) async {
      await _page(tester, _Picked('服事表.pdf'), originals: const NoOriginalFiles());
      await tapText(tester, '選擇檔案');
      expect(find.text('預覽'), findsOneWidget);
      expect(find.text('原檔'), findsNothing);
    });

    testWidgets('one left on the phone by the app being killed is deleted as it starts', (tester) async {
      final originals = FakeOriginalFiles()..kept = Uint8List(1);
      await _page(tester, null, originals: originals);
      expect(originals.kept, isNull);
    });
  });

  testWidgets('the copy the picker made is deleted once read, before the answer is in', (tester) async {
    final gate = Completer<void>();
    final picked = _Picked('服事表.pdf');
    await _page(tester, picked, set: (b) => b.recognizing = gate.future);
    await tapText(tester, '選擇檔案');
    expect(find.textContaining('辨識中'), findsOneWidget);
    expect(picked.copied, isFalse);
    gate.complete();
    await settle(tester);
    expect(find.text('預覽'), findsOneWidget);
  });

  testWidgets('one that cannot be read: said, and the copy is deleted', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    final picked = _Picked('服事表.pdf', gone: true);
    await _page(tester, picked);
    await tapText(tester, '選擇檔案');
    expect(_said('檔案打不開，請換一個或改用截圖'), findsOneWidget);
    expect(picked.copied, isFalse);
  });

  testWidgets('the page left while choosing: the copy is deleted, nothing read', (tester) async {
    final picked = _Picked('服事表.pdf');
    final chosen = Completer<void>();
    final b = await _page(tester, picked, choosing: chosen.future);
    await tapText(tester, '選擇檔案');
    await go(tester, '/rosters');
    chosen.complete();
    await settle(tester);
    expect(picked.copied, isFalse);
    expect(picked.reads, 0);
    expect(b.photosSent, isEmpty);
  });

  testWidgets('the picker cancelled changes nothing', (tester) async {
    final b = await _page(tester, null);
    await tapText(tester, '選擇檔案');
    expect(find.text('匯入服事表'), findsOneWidget);
    expect(b.photosSent, isEmpty);
    expect(b.photosUsed['grace'] ?? 0, 0);
  });

  testWidgets('while it is read: the file\'s icon and name, and left and come back it is still read', (tester) async {
    const name = '竹圍靈糧福音中心主日崇拜服事表二〇二六年十二月到二〇二七年一月.xlsx';
    final gate = Completer<void>();
    final b = await _page(tester, _Picked(name), set: (b) => b.recognizing = gate.future);
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);

    await tapText(tester, '選擇檔案');
    expect(find.text(name), findsOneWidget);
    expect(find.byIcon(Symbols.description_rounded), findsOneWidget);
    expect(find.textContaining('辨識中'), findsOneWidget);

    await go(tester, '/rosters');
    await go(tester, '/rosters/import/sunday');
    expect(find.text(name), findsOneWidget);

    gate.complete();
    await settle(tester);
    expect(find.text('預覽'), findsOneWidget);
    expect(b.photosUsed['grace'], 1);
  });

  testWidgets('a PDF being read shows the PDF icon', (tester) async {
    final gate = Completer<void>();
    await _page(tester, _Picked('服事表.pdf'), set: (b) => b.recognizing = gate.future);
    await tapText(tester, '選擇檔案');
    expect(find.byIcon(Symbols.picture_as_pdf_rounded), findsOneWidget);
    gate.complete();
    await settle(tester);
  });

  for (final (name, size, message) in [
    ('服事表.pdf', 20 * 1024 * 1024 + 1, 'PDF 超過 20 MB，請改用截圖'),
    ('服事表.docx', 10 * 1024 * 1024 + 1, 'Word、Excel 超過 10 MB，請另存成 PDF'),
    ('服事表.xls', 10 * 1024 * 1024 + 1, 'Word、Excel 超過 10 MB，請另存成 PDF'),
    ('服事表.pages', 9, '檔案打不開，請換一個或改用截圖'),
  ]) {
    testWidgets('$name of $size bytes is refused on the phone: $message', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      final picked = _Picked(name, size: size);
      final b = await _page(tester, picked);
      await tapText(tester, '選擇檔案');
      expect(_said(message), findsOneWidget);
      expect(picked.reads, 0, reason: 'refused before it is read');
      expect(picked.copied, isFalse);
      expect(b.photosSent, isEmpty);
    });
  }

  const unknown = CloudErrorCode.unknown;
  const down = CloudException(CloudErrorCode.unavailable);
  // A 429 with no reason: the platform is busy, not the month used up.
  const busy = CloudException(CloudErrorCode.quotaExceeded);
  for (final (name, failure, message) in [
    ('a.pdf', const CloudException(unknown, reason: CloudReason.tooLarge), 'PDF 超過 20 MB，請改用截圖'),
    // Under the size the phone allows: too much inside it.
    ('a.docx', const CloudException(unknown, reason: CloudReason.tooLarge), '檔案內容太多，請只留服事表再試'),
    ('a.pdf', const CloudException(unknown, reason: CloudReason.tooManyPages), '檔案超過 10 頁，請只留服事表那幾頁'),
    ('a.pdf', const CloudException(unknown, reason: CloudReason.passwordProtected), '檔案有密碼，請移除密碼或改用截圖'),
    ('a.doc', const CloudException(unknown, reason: CloudReason.unopenable), '檔案打不開，請換一個或改用截圖'),
    ('a.xlsx', down, '現在讀不了 Word、Excel，請另存成 PDF 再試'),
    ('a.xlsx', busy, '現在讀不了 Word、Excel，請另存成 PDF 再試'),
    ('a.pdf', down, 'AI 辨識暫時不能用，請稍後再試'),
    ('a.pdf', busy, 'AI 辨識暫時不能用，請稍後再試'),
    ('a.pdf', const CloudException(unknown), '辨識失敗，請改用清楚的截圖再試'),
    (
      'a.xlsx',
      const CloudException(CloudErrorCode.quotaExceeded, reason: CloudReason.church),
      '這個月的 30 次用完了，下個月 1 日恢復',
    ),
  ]) {
    testWidgets('$name refused with $failure says: $message', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      await _page(tester, _Picked(name), set: (b) => b.recognizeFailure = failure);
      await tapText(tester, '選擇檔案');
      expect(_said(message), findsOneWidget);
    });
  }
}
