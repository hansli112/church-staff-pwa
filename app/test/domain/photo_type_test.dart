import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/photo_type.dart';

void main() {
  test('an image is what its first bytes say it is', () {
    List<int> b(String s) => s.codeUnits;
    expect(photoMimeType([0xFF, 0xD8, 0xFF, 0xE0, 0]), 'image/jpeg');
    expect(photoMimeType([0x89, ...b('PNG'), 13, 10, 26, 10, 0]), 'image/png');
    expect(photoMimeType(b('RIFF\u0000\u0000\u0000\u0000WEBPVP8 ')), 'image/webp');
    expect(photoMimeType(b('\u0000\u0000\u0000\u0018ftypheic')), 'image/heic');
  });

  test('anything the backend does not read is no image', () {
    expect(photoMimeType(const []), isNull);
    expect(photoMimeType('GIF89a'.codeUnits), isNull);
    expect(photoMimeType('%PDF-1.7'.codeUnits), isNull);
    expect(photoMimeType('RIFF\u0000\u0000\u0000\u0000WAVE'.codeUnits), isNull);
    expect(photoMimeType('\u0000\u0000\u0000\u0018ftypqt  '.codeUnits), isNull);
    expect(photoMimeType([0xFF, 0xD8]), isNull);
  });
}
