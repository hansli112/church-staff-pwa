import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/call_wait.dart';

void main() {
  const base = Duration(seconds: 190);

  /// The length of [bytes] as base64, as it is sent.
  int encoded(int bytes) => (bytes + 2) ~/ 3 * 4;

  test('a small photo waits about as long as the function may run', () {
    final wait = waitWithUpload(base, encoded(300 * 1024));
    expect(wait, greaterThan(base));
    expect(wait, lessThan(base + const Duration(seconds: 5)));
  });

  test('a 20 MB file also waits for its upload at 1 Mbps', () {
    final wait = waitWithUpload(base, encoded(20 * 1024 * 1024));
    // 27,962,028 bytes at 125,000 a second is 223.7 s, on top of the 190.
    expect(wait.inSeconds, 413);
  });

  test('nothing sent, nothing added', () {
    expect(waitWithUpload(base, 0), base);
  });
}
