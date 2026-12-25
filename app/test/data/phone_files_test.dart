import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/phone_files.dart';

/// The copy file_picker makes of a file chosen: `tmp/<folder>/<name>` on
/// iPhone, `cache/file_picker/<folder>/<name>` on Android, where Dart's
/// temporary folder is `code_cache`, beside `cache`. Before it, iOS puts one
/// of its own in `tmp/<bundle>-Inbox/`.
void main() {
  late Directory app;

  setUp(() {
    app = Directory.systemTemp.createTempSync('app');
    addTearDown(() => app.deleteSync(recursive: true));
  });

  File file(String path) => File('${app.path}/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync('roster');

  Future<PickedCopies> iPhonePicking() => PickedCopies.before(os: 'ios', temp: Directory('${app.path}/tmp'));
  Future<void> iPhone(String path) async => (await iPhonePicking()).delete(path);
  Future<void> android(String path) async => (await PickedCopies.before(
    os: 'android',
    temp: Directory('${app.path}/code_cache')..createSync(),
  )).delete(path);

  test('iPhone: the copy goes, with its folder, and nothing else in tmp', () async {
    final copy = file('tmp/UUID/服事表.pdf');
    final other = file('tmp/other/服事表.pdf');
    await iPhone(copy.path);
    expect(copy.parent.existsSync(), isFalse);
    expect(other.existsSync(), isTrue);
  });

  test('iPhone: a copy right in tmp leaves tmp', () async {
    final copy = file('tmp/服事表.pdf');
    await iPhone(copy.path);
    expect(copy.existsSync(), isFalse);
    expect(Directory('${app.path}/tmp').existsSync(), isTrue);
  });

  test('Android: the copy goes, with its folder, and nothing else in the cache', () async {
    final copy = file('cache/file_picker/1766600000000/服事表.pdf');
    final other = file('cache/file_picker/1766600000001/服事表.pdf');
    final shared = file('cache/shared_images/1-0-0/file');
    await android(copy.path);
    expect(copy.parent.existsSync(), isFalse);
    expect(other.existsSync(), isTrue);
    await android(shared.path);
    expect(shared.existsSync(), isTrue);
  });

  test('a folder with something else in it stays', () async {
    final copy = file('tmp/UUID/服事表.pdf');
    final other = file('tmp/UUID/other.pdf');
    await iPhone(copy.path);
    expect(copy.existsSync(), isFalse);
    expect(other.existsSync(), isTrue);
  });

  test('never a file outside, however its path is written', () async {
    final own = file('Documents/服事表.pdf');
    file('tmp/UUID/a.pdf');
    file('cache/file_picker/1/a.pdf');
    final link = Link('${app.path}/tmp/UUID/link.pdf')..createSync(own.path);
    // Begins as the folder's name does.
    final beside = file('tmp2/服事表.pdf');
    for (final path in [own.path, '${app.path}/tmp/UUID/../../Documents/服事表.pdf', link.path, beside.path]) {
      await iPhone(path);
    }
    await android(own.path);
    await android('${app.path}/cache/file_picker/1/../../../Documents/服事表.pdf');
    expect(own.existsSync(), isTrue);
    expect(beside.existsSync(), isTrue);
  });

  test('the folder reached through a link, as /var is on iPhone', () async {
    final copy = file('tmp/UUID/服事表.pdf');
    Link('${app.path}/var').createSync('${app.path}/tmp');
    await (await PickedCopies.before(os: 'ios', temp: Directory('${app.path}/var'))).delete(copy.path);
    expect(copy.existsSync(), isFalse);
  });

  test('gone already, or on a computer, where the picker gives the file itself: nothing', () async {
    await iPhone('${app.path}/tmp/UUID/gone.pdf');
    await android('${app.path}/cache/file_picker/1/gone.pdf');
    final own = file('tmp/服事表.pdf');
    await (await PickedCopies.before(os: 'macos', temp: Directory('${app.path}/tmp'))).delete(own.path);
    expect(own.existsSync(), isTrue);
  });

  group("iPhone's own copy", () {
    const inbox = 'tmp/app.marthasit-Inbox';

    test('goes with the other, and only it', () async {
      final left = file('$inbox/一月.pdf');
      final picking = await iPhonePicking();
      final own = file('Documents/服事表.pdf');
      final first = file('$inbox/服事表.pdf');
      // Come meanwhile, but not what was chosen.
      final other = file('$inbox/other.pdf');
      final elsewhere = file('tmp/elsewhere/服事表.pdf');
      final copy = file('tmp/UUID/服事表.pdf');
      await picking.delete(copy.path);
      expect(first.existsSync(), isFalse);
      expect(copy.existsSync(), isFalse);
      for (final f in [left, own, other, elsewhere]) {
        expect(f.existsSync(), isTrue, reason: f.path);
      }
    });

    test('there before choosing, or of another size: stays', () async {
      final before = file('$inbox/服事表.pdf');
      final picking = await iPhonePicking();
      await picking.delete(file('tmp/UUID/服事表.pdf').path);
      expect(before.existsSync(), isTrue);

      final again = await iPhonePicking();
      final larger = file('$inbox/一月.pdf')..writeAsStringSync('another roster');
      await again.delete(file('tmp/UUID/一月.pdf').path);
      expect(larger.existsSync(), isTrue);
    });

    test('one there before, that iPhone put this one in place of: goes', () async {
      final left = file('$inbox/服事表.pdf');
      final picking = await iPhonePicking();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      left.deleteSync();
      final first = file('$inbox/服事表.pdf');
      await picking.delete(file('tmp/UUID/服事表.pdf').path);
      expect(first.existsSync(), isFalse);
    });

    test('the same file chosen twice: gone both times', () async {
      for (final folder in ['UUID1', 'UUID2']) {
        final picking = await iPhonePicking();
        final first = file('$inbox/服事表.pdf');
        await picking.delete(file('tmp/$folder/服事表.pdf').path);
        expect(first.existsSync(), isFalse);
      }
    });

    test('cannot be deleted: the other goes all the same', () async {
      final picking = await iPhonePicking();
      final first = file('$inbox/服事表.pdf');
      final copy = file('tmp/UUID/服事表.pdf');
      Process.runSync('chmod', ['555', first.parent.path]);
      addTearDown(() => Process.runSync('chmod', ['755', first.parent.path]));
      await picking.delete(copy.path);
      expect(first.existsSync(), isTrue);
      expect(copy.parent.existsSync(), isFalse);
    });

    test('never through a link out of tmp', () async {
      final own = file('Documents/服事表.pdf');
      final picking = await iPhonePicking();
      final copy = file('tmp/UUID/服事表.pdf');
      Link('${app.path}/tmp/other-Inbox').createSync('${app.path}/Documents');
      Link('${app.path}/$inbox/服事表.pdf').createSync(own.path, recursive: true);
      await picking.delete(copy.path);
      expect(own.existsSync(), isTrue);
      expect(copy.existsSync(), isFalse);
    });

    test('a file chosen from outside tmp leaves it', () async {
      final picking = await iPhonePicking();
      final own = file('Documents/服事表.pdf');
      final first = file('$inbox/服事表.pdf');
      await picking.delete(own.path);
      expect(own.existsSync(), isTrue);
      expect(first.existsSync(), isTrue);
    });
  });
}
