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

  test('a new 事工 gets a color no other has yet, the first free one', () {
    var s = const MinistrySettings();
    expect(s.nextColor(), 0);
    s = s.withMinistries([const Ministry(id: 'a', name: 'A', color: 0), const Ministry(id: 'b', name: 'B', color: 2)]);
    expect(s.nextColor(), 1);
  });

  test('with all six taken the least used comes first', () {
    final s = const MinistrySettings().withMinistries([
      for (var i = 0; i < 7; i++) Ministry(id: 'm$i', name: 'M$i', color: i % 6),
    ]);
    // 0 is used twice, 1..5 once.
    expect(s.nextColor(), 1);
  });

  test("an event shows its 事工's color; the whole church's, a 小組's and a gone 事工's grey", () {
    final s = const MinistrySettings().withMinistries([const Ministry(id: 'a', name: 'A', color: 3)]);
    expect(s.colorOfGroup('ministry:a'), 3);
    expect(s.colorOfGroup(null), isNull);
    expect(s.colorOfGroup('small:a'), isNull);
    expect(s.colorOfGroup('service:a'), isNull);
    expect(s.colorOfGroup('ministry:gone'), isNull);
  });

  test("an event of several groups: the first group's color, and each group's (#87)", () {
    final s = const MinistrySettings().withMinistries([
      const Ministry(id: 'a', name: 'A', color: 3),
      const Ministry(id: 'b', name: 'B', color: 5),
    ]);
    expect(s.colorOfGroups(['ministry:b', 'ministry:a']), 5);
    expect(s.colorOfGroups(['small:x', 'ministry:b']), isNull);
    expect(s.colorOfGroups(const []), isNull);
    expect(s.colorsOfGroups(['ministry:b', 'small:x', 'ministry:a']), [5, null, 3]);
    expect(s.colorsOfGroups(['small:x', 'ministry:gone']), isEmpty, reason: 'all grey: nothing to tell apart');
    expect(s.colorsOfGroups([for (var i = 0; i < 6; i++) 'ministry:a']).length, 4, reason: 'at most four');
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
