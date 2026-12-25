import 'dart:io';
import 'dart:typed_data';

Future<int?> phoneFileLength(String path) => File(path).length();

Future<Uint8List> readPhoneFile(String path) => File(path).readAsBytes();

/// [bytes] as the only file in [folder], called [name]; its path.
Future<String> writeAlone(String folder, String name, Uint8List bytes) async {
  await deleteFolder(folder);
  await Directory(folder).create(recursive: true);
  final file = File('$folder/$name');
  await file.writeAsBytes(bytes);
  return file.path;
}

Future<void> deleteFolder(String folder) async {
  final directory = Directory(folder);
  if (directory.existsSync()) await directory.delete(recursive: true);
}

/// The copies made of a file chosen: file_picker's, whose path it gives,
/// and before it, on iPhone, one of the system's in `tmp/<bundle>-Inbox/`.
/// Never a file of the person's; one that cannot be deleted is left to the
/// system.
class PickedCopies {
  const PickedCopies._(this._folder, this._inbox);

  /// Before choosing: what is there by then is not of the file chosen. [os]
  /// and [temp] are the phone's, but in tests.
  static Future<PickedCopies> before({String? os, Directory? temp}) async {
    final tmp = temp ?? Directory.systemTemp;
    return switch (os ?? Platform.operatingSystem) {
      'ios' => PickedCopies._(tmp, await _inboxes(tmp)),
      // Dart's is `code_cache` there, beside `cache`.
      'android' => PickedCopies._(Directory('${tmp.parent.path}/cache/file_picker'), null),
      // The picker gives the file itself.
      _ => const PickedCopies._(null, null),
    };
  }

  /// The app's own, that file_picker copies into.
  final Directory? _folder;

  /// What was in the system's own, and since when; null: it makes none.
  final Map<String, DateTime>? _inbox;

  /// Deletes those of the file chosen, copied to [path].
  Future<void> delete(String path) async {
    final folder = _folder;
    if (folder == null) return;
    try {
      // Where both really are, whatever links or `..` are on the way.
      final own = await folder.resolveSymbolicLinks();
      final copy = File(await File(path).resolveSymbolicLinks());
      if (!copy.path.startsWith('$own/')) return;
      if (_inbox case final before?) {
        final name = _nameOf(copy), size = await copy.length();
        for (final MapEntry(key: path, value: since) in (await _inboxes(folder)).entries) {
          final file = File(path);
          try {
            // The system puts one in place of another of its name.
            if (before[path] == since || _nameOf(file) != name || await file.length() != size) continue;
            await file.delete();
          } on FileSystemException {
            // file_picker's goes all the same.
          }
        }
      }
      await copy.delete();
      // Not recursive: only if nothing else is in it.
      if (copy.parent.path != own) await copy.parent.delete();
    } on FileSystemException {
      // Gone already, or something else is beside it.
    }
  }

  /// The files right in the `*-Inbox` folders of [tmp], by where they really
  /// are, and when each was put there. Links are not followed.
  static Future<Map<String, DateTime>> _inboxes(Directory tmp) async {
    try {
      final own = Directory(await tmp.resolveSymbolicLinks());
      return {
        await for (final folder in own.list(followLinks: false))
          if (folder is Directory && folder.path.endsWith('-Inbox'))
            await for (final file in folder.list(followLinks: false))
              if (file is File) file.path: (await file.stat()).changed,
      };
    } on FileSystemException {
      return const {};
    }
  }

  static String _nameOf(File file) => file.uri.pathSegments.last;
}
