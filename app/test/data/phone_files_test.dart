import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/phone_files.dart';

/// The copy file_picker makes of a file chosen: `tmp/<folder>/<name>` on
/// iPhone, `cache/file_picker/<folder>/<name>` on Android, where Dart's
/// temporary folder is `code_cache`, beside `cache`.
void main() {
  late Directory app;

  setUp(() {
    app = Directory.systemTemp.createTempSync('app');
    addTearDown(() => app.deleteSync(recursive: true));
  });

  File file(String path) => File('${app.path}/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync('roster');

  Future<void> iPhone(String path) => deletePickedCopy(path, os: 'ios', temp: Directory('${app.path}/tmp'));
  Future<void> android(String path) =>
      deletePickedCopy(path, os: 'android', temp: Directory('${app.path}/code_cache')..createSync());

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
    await deletePickedCopy(copy.path, os: 'ios', temp: Directory('${app.path}/var'));
    expect(copy.existsSync(), isFalse);
  });

  test('gone already, or on a computer, where the picker gives the file itself: nothing', () async {
    await iPhone('${app.path}/tmp/UUID/gone.pdf');
    await android('${app.path}/cache/file_picker/1/gone.pdf');
    final own = file('tmp/服事表.pdf');
    await deletePickedCopy(own.path, os: 'macos', temp: Directory('${app.path}/tmp'));
    expect(own.existsSync(), isTrue);
  });
}
