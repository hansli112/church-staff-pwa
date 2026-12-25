import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/roster_file.dart';

void main() {
  test('the extension says what a file is sent as and how big it may be', () {
    const mb = 1024 * 1024;
    final expected = {
      '服事表.pdf': ('application/pdf', 20 * mb, false),
      '服事表.DOCX': ('application/vnd.openxmlformats-officedocument.wordprocessingml.document', 10 * mb, true),
      'a.b.doc': ('application/msword', 10 * mb, true),
      'roster.Xlsx': ('application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', 10 * mb, true),
      'roster.xls': ('application/vnd.ms-excel', 10 * mb, true),
    };
    for (final MapEntry(key: name, value: (mime, limit, office)) in expected.entries) {
      final kind = RosterFileKind.of(name)!;
      expect((kind.mimeType, kind.maxBytes, kind.isOffice), (mime, limit, office), reason: name);
    }
  });

  test('anything else is not a roster file', () {
    for (final name in ['服事表.pptx', 'roster', 'roster.jpg', 'pdf']) {
      expect(RosterFileKind.of(name), isNull, reason: name);
    }
  });
}
