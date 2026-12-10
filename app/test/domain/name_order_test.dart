import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/name_order.dart';

List<String> sorted(List<String> names) => [...names]..sort(compareNames);

void main() {
  group('names in 注音 order', () {
    test('林 ㄌ, 張 ㄓ, 陳 ㄔ, 王 ㄨ: by the first symbol, not by code point', () {
      expect(sorted(['王大明', '陳大明', '張大明', '林大明']), ['林大明', '張大明', '陳大明', '王大明']);
    });

    test('one surname stays together, then by the next character', () {
      // 美 ㄇㄟˇ, 大 ㄉㄚˋ, 志 ㄓˋ
      expect(sorted(['陳志豪', '林小美', '陳大明', '陳美玉']), ['林小美', '陳美玉', '陳大明', '陳志豪']);
    });

    test('homophone surnames do not interleave: 江 and 姜 are both ㄐㄧㄤ', () {
      expect(sorted(['江美玉', '姜大明', '江大同']), ['姜大明', '江美玉', '江大同']);
    });

    test('same syllable: by tone, 一聲 ㄚ ˊ ˇ ˋ', () {
      // 媽 ㄇㄚ, 麻 ㄇㄚˊ, 馬 ㄇㄚˇ, 罵 ㄇㄚˋ
      expect(sorted(['罵', '馬', '麻', '媽']), ['媽', '麻', '馬', '罵']);
    });

    test('a 多音字 surname is read as the surname: 曾 ㄗㄥ, 單 ㄕㄢˋ', () {
      // 曾 as ㄘㄥˊ would come after 蔡 ㄘㄞˋ; as ㄗㄥ it comes before 蔡, after 陳 ㄔ.
      expect(sorted(['孫小明', '蔡小明', '曾小明', '陳小明']), ['陳小明', '曾小明', '蔡小明', '孫小明']);
      // 單 as ㄉㄢ would come before 林 ㄌ; as ㄕㄢˋ it comes after 張 ㄓ.
      expect(sorted(['張小明', '單小明', '林小明']), ['林小明', '張小明', '單小明']);
    });

    test('English names come after every Chinese name, in order, ignoring case', () {
      expect(sorted(['john', 'Amy', '王小明', 'Bob', '安安']), ['安安', '王小明', 'Amy', 'Bob', 'john']);
      expect(compareNames('amy', 'AMY') == 0, isFalse, reason: 'still a total order');
      expect(compareNames('amy', 'Bob'), lessThan(0));
      expect(compareNames('Bob', 'amy'), greaterThan(0));
    });

    test('a character not in the table goes after the known ones, by code unit', () {
      expect(sorted(['\u{20000}', '王', '\u{3400}']).first, '王');
    });

    test('equal names compare equal', () {
      expect(compareNames('王小明', '王小明'), 0);
    });

    test('a name that is the start of another comes first', () {
      expect(sorted(['王小明', '王', '王小']), ['王', '王小', '王小明']);
      expect(sorted(['Amy Lin', 'Amy']), ['Amy', 'Amy Lin']);
    });

    test('Chinese and English mixed in one name: the Chinese character before the letter', () {
      expect(sorted(['王Amy', '王小明', 'Amy王', 'Amy小']), ['王小明', '王Amy', 'Amy小', 'Amy王']);
    });

    test('a space or a digit inside a name comes after a character in that place', () {
      expect(sorted(['王 小明', '王小明', '第1小組', '第一小組']), ['第一小組', '第1小組', '王小明', '王 小明']);
    });

    test('spaces around a name do not move it', () {
      expect(sorted([' 王小明 ', '陳大明', '林小美 ']), ['林小美 ', '陳大明', ' 王小明 ']);
    });
  });
}
