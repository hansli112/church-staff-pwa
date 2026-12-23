import 'dart:convert';
import 'dart:typed_data';

import 'package:martha/data/backend.dart';
import 'package:martha/state/shared_import.dart';

import 'harness.dart';

/// The first bytes of a JPEG.
final jpegBytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0, 16, 0x4A, 0x46, 0x49, 0x46, 0, 1]);

/// A whole PNG, one pixel.
final pngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

SharedBatch sharedBatch({DateTime? at, int count = 1, int extra = 0, int unreadable = 0}) {
  final when = at ?? testNow;
  return SharedBatch(
    id: when.millisecondsSinceEpoch,
    at: when,
    images: [for (var i = 0; i < count; i++) PhotoInput(mimeType: 'image/png', bytes: pngBytes)],
    extra: extra,
    unreadable: unreadable,
  );
}

/// The phone, with [batch] shared to the app from another.
class FakeSharedImages implements SharedImages {
  FakeSharedImages([this.batch]);

  SharedBatch? batch;

  @override
  Future<SharedBatch?> waiting() async => batch;

  @override
  Future<void> clear([int? id]) async {
    if (id == null || batch?.id == id) batch = null;
  }
}
