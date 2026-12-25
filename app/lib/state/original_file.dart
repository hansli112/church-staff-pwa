import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/phone_files.dart';
import '../domain/roster_file.dart';
import 'providers.dart';

/// Looking at the file a roster was read from (原檔): on an iPhone in the
/// app, on Android in an app that opens such files. The draft holds what is
/// in the file; the phone has a copy only from its being opened until the
/// import is done with or left.
abstract interface class OriginalFiles {
  /// Whether this app can open files at all.
  Future<bool> available();

  /// Opens [bytes] as a file called [name], shown under [title] where the app
  /// itself shows it. False: no app on the phone opens such a file.
  Future<bool> open(String name, Uint8List bytes, {required String title});

  /// Deletes the copy opened, if there is one.
  Future<void> clear();
}

/// The web build does not open them.
class NoOriginalFiles implements OriginalFiles {
  const NoOriginalFiles();

  @override
  Future<bool> available() async => false;

  @override
  Future<bool> open(String name, Uint8List bytes, {required String title}) async => false;

  @override
  Future<void> clear() async {}
}

/// Through the native side. A Shorebird patch also reaches store versions
/// from before it had one: there, none can be opened.
class PhoneOriginalFiles implements OriginalFiles {
  static const _channel = MethodChannel('martha/original_file');

  /// One after the other: a copy is not deleted while the next is written.
  Future<void> _last = Future.value();

  Future<T> _next<T>(Future<T> Function() work) {
    final done = _last.then((_) => work());
    _last = done.then((_) {}, onError: (_) {});
    return done;
  }

  /// Where the copy goes, a folder for it alone; null: this store version
  /// opens none.
  Future<String?> _folder() async {
    try {
      return await _channel.invokeMethod<String>('folder');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<bool> available() async => await _folder() != null;

  @override
  Future<bool> open(String name, Uint8List bytes, {required String title}) => _next(() async {
    final folder = await _folder();
    if (folder == null) return false;
    final path = await writeAlone(folder, _fileName(name), bytes);
    return await _channel.invokeMethod<bool>('open', {
          'path': path,
          'type': RosterFileKind.of(name)?.mimeType,
          'title': title,
        }) ??
        false;
  });

  @override
  Future<void> clear() => _next(() async {
    final folder = await _folder();
    if (folder == null) return;
    try {
      await deleteFolder(folder);
    } catch (_) {
      // Deleted when the app next starts.
    }
  });

  /// [name] as one file's own: no folder in it, and no longer than the 255
  /// bytes a name may take. Its extension stays.
  static String _fileName(String name) {
    final flat = name.replaceAll(RegExp(r'[/\\\x00-\x1F]'), '_');
    final dot = flat.lastIndexOf('.');
    final extension = dot < 0 ? '' : flat.substring(dot);
    final stem = StringBuffer();
    var left = 200 - extension.length;
    for (final rune in flat.substring(0, dot < 0 ? null : dot).runes) {
      final letter = String.fromCharCode(rune);
      left -= utf8.encode(letter).length;
      if (left < 0) break;
      stem.write(letter);
    }
    return '$stem$extension';
  }
}

final originalFilesProvider = Provider<OriginalFiles>(
  (ref) => ref.watch(isWebProvider) ? const NoOriginalFiles() : PhoneOriginalFiles(),
);

/// Whether the preview offers 原檔.
final originalFilesAvailableProvider = FutureProvider<bool>((ref) => ref.watch(originalFilesProvider).available());
