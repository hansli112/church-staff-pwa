import 'dart:typed_data';

Future<int?> phoneFileLength(String path) => throw UnsupportedError('no files');

Future<Uint8List> readPhoneFile(String path) => throw UnsupportedError('no files');

Future<String> writeAlone(String folder, String name, Uint8List bytes) => throw UnsupportedError('no files');

Future<void> deleteFolder(String folder) => throw UnsupportedError('no files');

/// The web's picker makes no copy.
class PickedCopies {
  const PickedCopies._();

  static Future<PickedCopies> before({String? os, Object? temp}) async => const PickedCopies._();

  Future<void> delete(String path) async {}
}
