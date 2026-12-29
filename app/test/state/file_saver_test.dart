import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/state/export.dart';
import 'package:share_plus/share_plus.dart';

// Where a file goes: the system share sheet, or a download.

void main() {
  late List<ShareParams> shared;
  late List<String> downloaded;

  setUp(() {
    shared = [];
    downloaded = [];
  });

  PlatformFileSaver saver({
    required bool web,
    required TargetPlatform platform,
    ShareResultStatus status = ShareResultStatus.unavailable,
    Object? refuses,
  }) => PlatformFileSaver(
    web: web,
    platform: platform,
    share: (params) async {
      shared.add(params);
      if (refuses != null) throw refuses;
      return ShareResult('', status);
    },
    download: (file, name) async => downloaded.add(name),
  );

  Future<bool> image(PlatformFileSaver s) => s.save('十月.png', Uint8List.fromList([1]), 'image/png');

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    group('a ${platform.name} browser', () {
      test('shares a picture with the share sheet; the web cannot say it was used, so it was', () async {
        expect(await image(saver(web: true, platform: platform)), isTrue);
        expect(shared.single.fileNameOverrides, ['十月.png']);
        expect(shared.single.downloadFallbackEnabled, isFalse);
        // iOS may hand a title on beside the file, as a text file of its own.
        expect(shared.single.title, isNull);
        expect(downloaded, isEmpty);
      });

      test('the share sheet closed unused: not shared, nothing downloaded', () async {
        expect(await image(saver(web: true, platform: platform, status: ShareResultStatus.dismissed)), isFalse);
        expect(downloaded, isEmpty);
      });

      test('refused (no file sharing, or too long after the tap): downloaded instead', () async {
        final s = saver(web: true, platform: platform, refuses: Exception('NotAllowedError'));
        expect(await image(s), isTrue);
        expect(downloaded, ['十月.png']);
      });

      test('a CSV is downloaded', () async {
        expect(await saver(web: true, platform: platform).save('a.csv', Uint8List(1), 'text/csv'), isTrue);
        expect(downloaded, ['a.csv']);
        expect(shared, isEmpty);
      });
    });
  }

  test('a computer’s browser downloads a picture', () async {
    for (final platform in [TargetPlatform.macOS, TargetPlatform.windows, TargetPlatform.linux]) {
      expect(await image(saver(web: true, platform: platform)), isTrue);
    }
    expect(downloaded, hasLength(3));
    expect(shared, isEmpty);
  });

  test('the app shares every file, and says when the sheet was closed unused', () async {
    final s = saver(web: false, platform: TargetPlatform.iOS, status: ShareResultStatus.dismissed);
    expect(await s.save('a.csv', Uint8List(1), 'text/csv'), isFalse);
    expect(shared.single.title, 'a.csv');
    expect(downloaded, isEmpty);
  });

  // 分享服事表 by six months: two pictures at once (#320).
  group('several files', () {
    final two = [
      ('一.png', Uint8List.fromList([1])),
      ('二.png', Uint8List.fromList([2])),
    ];
    Future<bool> all(PlatformFileSaver s) => s.saveAll(two, 'image/png', title: '主日崇拜');

    test('the app hands them to one share sheet, in order', () async {
      for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
        shared.clear();
        expect(await all(saver(web: false, platform: platform)), isTrue);
        expect(shared.single.fileNameOverrides, ['一.png', '二.png']);
        expect([for (final f in shared.single.files!) (await f.readAsBytes()).single], [1, 2]);
        expect(shared.single.title, '主日崇拜');
      }
      expect(downloaded, isEmpty);
    });

    test('closed unused: not shared', () async {
      for (final web in [true, false]) {
        final s = saver(web: web, platform: TargetPlatform.iOS, status: ShareResultStatus.dismissed);
        expect(await all(s), isFalse);
      }
      expect(downloaded, isEmpty);
    });

    test('a phone’s browser shares them together, no title beside them', () async {
      expect(await all(saver(web: true, platform: TargetPlatform.iOS)), isTrue);
      expect(shared.single.files, hasLength(2));
      expect(shared.single.title, isNull);
      expect(downloaded, isEmpty);
    });

    test('refused there: each downloaded, in order', () async {
      expect(await all(saver(web: true, platform: TargetPlatform.android, refuses: Exception('NotAllowed'))), isTrue);
      expect(downloaded, ['一.png', '二.png']);
    });

    test('refused in the app: said, not lost', () async {
      final s = saver(web: false, platform: TargetPlatform.android, refuses: Exception('no'));
      await expectLater(all(s), throwsException);
    });

    test('a computer’s browser downloads each, in order', () async {
      expect(await all(saver(web: true, platform: TargetPlatform.macOS)), isTrue);
      expect(downloaded, ['一.png', '二.png']);
      expect(shared, isEmpty);
    });
  });

  test('how a file leaves: the share sheet, or a browser’s download', () {
    expect(sentBy('image/png', web: false, platform: TargetPlatform.iOS), 'share');
    expect(sentBy('text/csv', web: false, platform: TargetPlatform.android), 'share');
    expect(sentBy('image/png', web: true, platform: TargetPlatform.android), 'share');
    expect(sentBy('text/csv', web: true, platform: TargetPlatform.android), 'download');
    expect(sentBy('image/png', web: true, platform: TargetPlatform.macOS), 'download');
  });
}
