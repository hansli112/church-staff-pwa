import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/orientation.dart';

void main() {
  test('a phone keeps to portrait, held either way', () {
    expect(locksPortrait(const Size(402, 874)), isTrue); // iPhone 16 Pro
    expect(locksPortrait(const Size(874, 402)), isTrue);
    expect(locksPortrait(const Size(440, 956)), isTrue); // iPhone 16 Pro Max
    expect(locksPortrait(const Size(344, 882)), isTrue); // a folded Fold
  });

  test('a tablet turns freely', () {
    expect(locksPortrait(const Size(744, 1133)), isFalse); // iPad mini
    expect(locksPortrait(const Size(1366, 1024)), isFalse); // iPad Pro 12.9 on its side
    expect(locksPortrait(const Size(800, 1280)), isFalse); // an Android tablet
    expect(locksPortrait(const Size(673, 841)), isFalse); // an unfolded Fold
  });

  test('a screen not measured yet is left alone', () {
    expect(locksPortrait(Size.zero), isFalse);
  });
}
