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

/// Deletes the copy file_picker made of a file chosen, at [path], and the
/// folder made for it. Only in the app's own folder for them, so never a
/// file of the person's; one that cannot be deleted is left to the system.
/// [os] and [temp] are the phone's, but in tests.
Future<void> deletePickedCopy(String path, {String? os, Directory? temp}) async {
  final tmp = temp ?? Directory.systemTemp;
  final copies = switch (os ?? Platform.operatingSystem) {
    'ios' => tmp,
    // Dart's is `code_cache` there, beside `cache`.
    'android' => Directory('${tmp.parent.path}/cache/file_picker'),
    // The picker gives the file itself.
    _ => null,
  };
  if (copies == null) return;
  try {
    // Where both really are, whatever links or `..` are on the way.
    final own = await copies.resolveSymbolicLinks();
    final copy = File(await File(path).resolveSymbolicLinks());
    if (!copy.path.startsWith('$own/')) return;
    await copy.delete();
    // Not recursive: only if nothing else is in it.
    if (copy.parent.path != own) await copy.parent.delete();
  } on FileSystemException {
    // Gone already, or something else is beside it.
  }
}
