import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/models.dart';

void main() {
  const communion = EventTag(name: '聖餐', color: 0);
  const baptism = EventTag(name: '浸禮', color: 4);
  const theme = EventTag(name: '恩典夠用', color: null);

  test('a day’s 特別活動: its 每週主題 first, the rest in their saved order', () {
    expect(themesFirst([communion, theme, baptism]), [theme, communion, baptism]);
    expect(themesFirst([baptism, communion]), [baptism, communion]);
  });

  test('the theme is the one with no colour; the rest are the tags', () {
    expect([communion, theme, baptism].theme, '恩典夠用');
    expect([communion, baptism].theme, isNull);
    expect([communion, theme, baptism].tags, [communion, baptism]);
  });
}
