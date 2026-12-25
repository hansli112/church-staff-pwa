import 'dart:typed_data';

/// The files a roster can be read from (匯入服事表), by their extension.
/// The sizes are functions/src/photo.ts's, checked before anything is sent.
/// Not in [Limits]: its numbers must match functions/src/limits.ts one for one.
enum RosterFileKind {
  pdf('application/pdf'),
  docx('application/vnd.openxmlformats-officedocument.wordprocessingml.document'),
  doc('application/msword'),
  xlsx('application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'),
  xls('application/vnd.ms-excel');

  const RosterFileKind(this.mimeType);

  final String mimeType;

  /// Word or Excel.
  bool get isOffice => this != pdf;

  /// The most such a file can be, in bytes (PDF 20 MB, Office 10 MB).
  int get maxBytes => (isOffice ? 10 : 20) * 1024 * 1024;

  /// The kind [name]'s extension says; null: not one that can be read.
  static RosterFileKind? of(String name) {
    final dot = name.lastIndexOf('.');
    if (dot < 0) return null;
    final extension = name.substring(dot + 1).toLowerCase();
    return values.where((k) => k.name == extension).firstOrNull;
  }

  static RosterFileKind? ofMimeType(String mimeType) => values.where((k) => k.mimeType == mimeType).firstOrNull;
}

/// A file to read a roster from, not read yet: picked with 選檔案, or shared
/// from another app. [discard] deletes the copy made for the app to read it
/// from; null: there is none, or it is deleted elsewhere.
typedef RosterFile = ({
  String name,
  Future<int?> Function() length,
  Future<Uint8List> Function() read,
  Future<void> Function()? discard,
});

/// What was in a file read, and its name, to look at again (原檔).
typedef OriginalFile = ({String name, Uint8List bytes});

/// A file over its [RosterFileKind.maxBytes], found on the phone: nothing was
/// read or sent.
class RosterFileTooBig implements Exception {
  const RosterFileTooBig();
}
