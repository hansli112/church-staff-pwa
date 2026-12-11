import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/design/tokens.dart';
import 'package:martha/domain/identities.dart';

void main() {
  test('the colors a 事工 can take are the six of the palette', () {
    expect(Ministry.colorCount, EventColors.count);
  });

  test('a 事工 shows its own color; one without falls back to a stable one from its ID order', () {
    final s = const MinistrySettings().withMinistries([
      const Ministry(id: 'a', name: '敬拜團', color: 4),
      const Ministry(id: 'b', name: '多媒體'),
      const Ministry(id: 'c', name: '關懷'),
    ]);
    expect(s.colorOf('a'), 4);
    expect(s.colorOf('b'), 1);
    expect(s.colorOf('c'), 2);
    expect(s.colorOf('gone'), isNull);
  });

  test('picking a color changes only that 事工', () {
    final s = const MinistrySettings().withMinistries([
      const Ministry(id: 'a', name: 'A', color: 0),
      const Ministry(id: 'b', name: 'B', color: 1),
    ]);
    final next = s.withColor('b', 5);
    expect(next.colorOf('a'), 0);
    expect(next.colorOf('b'), 5);
    expect(next.ids, s.ids);
  });
}
