import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/languages.dart';
import 'package:martha/domain/offering.dart';

/// 奉獻統計 (#135): money kept as whole minor units (角分), one currency a church.
void main() {
  group('幣別', () {
    test('選單列九種，日圓、韓元 0 位小數，其餘 2 位', () {
      expect(OfferingCurrency.all.map((c) => c.code), ['TWD', 'CNY', 'USD', 'JPY', 'KRW', 'EUR', 'BRL', 'HKD', 'MYR']);
      expect(OfferingCurrency.all.where((c) => c.decimals == 0).map((c) => c.code), ['JPY', 'KRW']);
      expect(OfferingCurrency.all.where((c) => c.decimals == 2).length, 7);
    });

    test('預設跟教會語言，可以改', () {
      expect(OfferingCurrency.forLanguage(AppLanguage.zhHant).code, 'TWD');
      expect(OfferingCurrency.forLanguage(AppLanguage.zhHans).code, 'CNY');
      expect(OfferingCurrency.forLanguage(AppLanguage.en).code, 'USD');
      expect(OfferingCurrency.forLanguage(AppLanguage.ja).code, 'JPY');
      expect(OfferingCurrency.forLanguage(AppLanguage.ko).code, 'KRW');
      expect(OfferingCurrency.forLanguage(AppLanguage.de).code, 'EUR');
      expect(OfferingCurrency.forLanguage(AppLanguage.es).code, 'EUR');
      expect(OfferingCurrency.forLanguage(AppLanguage.it).code, 'EUR');
      expect(OfferingCurrency.forLanguage(AppLanguage.ptPt).code, 'BRL');
    });

    test('code 找得到，不認得的是 null', () {
      expect(OfferingCurrency.byCode('MYR')?.symbol, 'RM');
      expect(OfferingCurrency.byCode('XXX'), isNull);
    });
  });

  group('金額輸入', () {
    final twd = OfferingCurrency.byCode('TWD')!;
    final jpy = OfferingCurrency.byCode('JPY')!;

    test('兩位小數的幣別存成最小單位', () {
      expect(twd.parse('1,234.50'), 123450);
      expect(twd.parse('1234'), 123400);
      expect(twd.parse('0.5'), 50);
      expect(twd.parse(' 71,800 '), 7180000);
      expect(twd.parse('0'), 0);
    });

    test('日圓、韓元沒有小數', () {
      expect(jpy.parse('1234'), 1234);
      expect(jpy.parse('1,234'), 1234);
      expect(jpy.parse('1234.5'), isNull);
    });

    test('不是金額就是 null：負數、超過位數、空白、文字、超過上限', () {
      expect(twd.parse(''), isNull);
      expect(twd.parse('-5'), isNull);
      expect(twd.parse('1.234'), isNull);
      expect(twd.parse('abc'), isNull);
      expect(twd.parse('1.2.3'), isNull);
      expect(twd.parse('99999999999999'), isNull);
    });
  });

  group('金額顯示', () {
    final twd = OfferingCurrency.byCode('TWD')!;
    final jpy = OfferingCurrency.byCode('JPY')!;

    test('千分位，整數金額不寫 .00', () {
      expect(twd.format(7180000), '71,800');
      expect(twd.format(123450), '1,234.50');
      expect(twd.format(5), '0.05');
      expect(twd.format(0), '0');
      expect(jpy.format(1234567), '1,234,567');
    });

    test('帶符號', () {
      expect(twd.format(7180000, symbol: true), 'NT\$71,800');
      expect(OfferingCurrency.byCode('MYR')!.format(123450, symbol: true), 'RM1,234.50');
    });
  });

  group('一次奉獻', () {
    test('合計是各類型的和，沒收奉獻是 0', () {
      expect(const OfferingDay(amounts: {'tithe': 100, 'thanks': 250}).total, 350);
      expect(const OfferingDay.none().total, 0);
      expect(const OfferingDay.none().none, isTrue);
    });

    test('金額和確認的人要合規則：沒有負數、類型在清單裡、確認的人不超過字數', () {
      final types = {'tithe', 'thanks'};
      expect(validOfferingDay(const OfferingDay(amounts: {'tithe': 100}), types), isTrue);
      expect(validOfferingDay(const OfferingDay(amounts: {'tithe': -1}), types), isFalse);
      expect(validOfferingDay(const OfferingDay(amounts: {'other': 1}), types), isFalse);
      expect(validOfferingDay(const OfferingDay(amounts: {}), types), isFalse, reason: '什麼都沒填不是一次奉獻');
      expect(validOfferingDay(OfferingDay(amounts: {'tithe': 1}, confirmedBy: '王' * 41), types), isFalse);
      expect(validOfferingDay(const OfferingDay.none(), types), isTrue);
    });
  });

  group('誰看得到金額的設定', () {
    test('預設沒有財務、行政不看', () {
      const access = OfferingAccess();
      expect(access.finance, isEmpty);
      expect(access.officeSees, isFalse);
    });
  });
}
