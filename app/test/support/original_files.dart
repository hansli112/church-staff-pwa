import 'dart:typed_data';

import 'package:martha/state/original_file.dart';

/// The phone's own viewer, or [app] that can open the file; none when not.
class FakeOriginalFiles implements OriginalFiles {
  FakeOriginalFiles({this.app = true});

  final bool app;

  /// The names opened.
  final opened = <String>[];

  /// The file left on the phone.
  Uint8List? kept;

  @override
  Future<bool> available() async => true;

  @override
  Future<bool> open(String name, Uint8List bytes, {required String title}) async {
    kept = bytes;
    opened.add(name);
    return app;
  }

  @override
  Future<void> clear() async => kept = null;
}
