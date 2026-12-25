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
