import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/features/rosters/photo_zoom.dart';

const _viewport = Size(400, 600);

void main() {
  group('zoomTo', () {
    test('the point between the fingers stays between them', () {
      final zoom = zoomTo(2, scene: const Offset(100, 200), under: const Offset(100, 200), viewport: _viewport);
      expect(zoom, (scale: 2.0, offset: const Offset(-100, -200)));
      expect(sceneAt(zoom, const Offset(100, 200)), const Offset(100, 200));
    });

    test('goes with the fingers when they move', () {
      final zoom = zoomTo(2, scene: const Offset(100, 200), under: const Offset(130, 210), viewport: _viewport);
      expect(zoom.offset, const Offset(-70, -190));
    });

    test('no larger than 8, no smaller than whole', () {
      Zoom at(double scale) =>
          zoomTo(scale, scene: const Offset(200, 300), under: const Offset(200, 300), viewport: _viewport);
      expect(at(20), (scale: 8.0, offset: const Offset(-1400, -2100)));
      expect(at(0.2), (scale: 1.0, offset: Offset.zero));
    });

    test('no edge comes inside the screen', () {
      Offset to(Offset under) => zoomTo(2, scene: const Offset(200, 300), under: under, viewport: _viewport).offset;
      expect(to(const Offset(9000, 9000)), Offset.zero);
      expect(to(const Offset(-9000, -9000)), const Offset(-400, -600));
    });
  });
}
