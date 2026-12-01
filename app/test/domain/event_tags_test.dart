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

  test('the 每週主題 set: the only one, first, trimmed; the tags stay as they were', () {
    expect(withTheme([communion, theme, baptism], ' 新年感恩：數算主恩 '), const [
      EventTag(name: '新年感恩：數算主恩', color: null),
      communion,
      baptism,
    ]);
    expect(withTheme([communion, baptism], '恩典夠用'), [theme, communion, baptism]);
    expect(
      withTheme([theme, const EventTag(name: '舊的', color: null), communion], '恩典夠用'),
      [theme, communion],
      reason: 'two from an older day become the one',
    );
  });

  test('an empty 每週主題 takes it off; the tags stay', () {
    expect(withTheme([theme, communion], '  '), [communion]);
    expect(withTheme([communion], ''), [communion]);
  });

  test('the words of a day’s 每週主題: empty for none; two in one line', () {
    expect(themeOf([communion, theme]), '恩典夠用');
    expect(themeOf([communion]), '');
    expect(themeOf([theme, const EventTag(name: '舊的', color: null)]), '恩典夠用 · 舊的');
  });
}
