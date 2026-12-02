import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/roster_edit.dart';
import 'package:martha/domain/swap_rule.dart';

void main() {
  const ids = {'志豪': 'u1', '美玉': 'u2', '小明': 'u3'};
  // 志豪 cannot serve the 11th, 美玉 the 4th; 阿德 typed in, no account.
  final rule = SwapRule({
    'u1': const UnavailableDays().add(Day(2026, 10, 11), Day(2026, 10, 11), note: '回高雄'),
    'u2': const UnavailableDays().add(Day(2026, 10, 4), Day(2026, 10, 4)),
  });
  const known = SwapRule({});

  Roster on(int d, List<String> names) => Roster(
    type: 'sunday',
    day: Day(2026, 10, d),
    duties: [
      Duty(role: '招待', people: names, uids: {for (final n in names) n: ?ids[n]}),
    ],
  );
  String said(List<SwapAway> list) => list.map((a) => '${a.name} ${a.day.day} ${a.note}'.trim()).join(' / ');

  group('a trade lands nobody on a day they cannot serve (#169)', () {
    test('one person: whoever goes to a day they cannot serve, either way', () {
      final a = on(4, ['志豪']);
      expect(said(rule.awayOnPerson('招待', SwapSide(a, '志豪'), SwapSide(on(11, ['小明']), '小明'))), '志豪 11 回高雄');
      expect(said(rule.awayOnPerson('招待', SwapSide(a, '志豪'), SwapSide(on(18, ['美玉']), '美玉'))), '美玉 4');
      expect(said(rule.awayOnPerson('招待', SwapSide(a, '志豪'), SwapSide(on(18, ['小明']), '小明'))), '');
      expect(
        said(rule.awayOnPerson('招待', SwapSide(a, '志豪'), SwapSide(on(11, []), null))),
        '志豪 11 回高雄',
        reason: 'moved to a day nobody is on',
      );
    });

    test('a name with no account has no days it cannot serve', () {
      final a = on(4, ['阿德']);
      expect(rule.awayOnPerson('招待', SwapSide(a, '阿德'), SwapSide(on(11, ['小明']), '小明')), isEmpty);
    });

    test('the whole duty: everyone on either side, each to the other day', () {
      expect(said(rule.awayOnDuty('招待', on(4, ['志豪', '小明']), on(11, ['美玉', '阿德']))), '志豪 11 回高雄 / 美玉 4');
      expect(rule.awayOnDuty('招待', on(4, ['小明']), on(18, ['阿德'])), isEmpty);
    });

    test('dragged: a day stays open while anyone there, or nobody, can be traded with', () {
      final from = on(4, ['小明']);
      expect(rule.canPersonSwapTo('招待', from, '小明', on(11, ['美玉'])), isFalse, reason: '美玉 cannot the 4th');
      expect(rule.canPersonSwapTo('招待', from, '小明', on(11, ['美玉', '志豪'])), isTrue, reason: '志豪 can the 4th');
      expect(rule.canPersonSwapTo('招待', on(4, ['志豪']), '志豪', on(11, [])), isFalse);
      expect(known.canPersonSwapTo('招待', from, '小明', on(11, ['美玉'])), isTrue, reason: 'without them known');
    });

    test('dropped: where they land, and who that sends where they cannot go', () {
      final from = on(4, ['志豪']);
      final bad = rule.drop('招待', from, '志豪', on(11, ['小明']), at: '小明');
      expect(bad?.side.person, '小明');
      expect(said(bad!.away), '志豪 11 回高雄');
      expect(rule.drop('招待', from, '志豪', on(18, ['小明']), at: '小明')?.away, isEmpty);
      expect(rule.drop('招待', from, '志豪', on(11, ['小明'])), isNull, reason: 'dropped on nobody in particular');
    });
  });

  group('the write is held to the same rule', () {
    test('a trade of people that sends someone away is refused, with who and where', () {
      final a = on(4, ['志豪']);
      expect(
        () => rule.checkPerson('招待', SwapSide(a, '志豪'), SwapSide(on(11, ['小明']), '小明')),
        throwsA(isA<SwapRefused>().having((e) => said(e.away), 'away', '志豪 11 回高雄')),
      );
      expect(() => rule.checkPerson('招待', SwapSide(a, '志豪'), SwapSide(on(18, ['小明']), '小明')), returnsNormally);
    });

    test('a trade of the whole duty that sends someone away is refused', () {
      expect(
        () => rule.checkDuty('招待', on(4, ['志豪']), on(11, ['小明'])),
        throwsA(isA<SwapRefused>().having((e) => said(e.away), 'away', '志豪 11 回高雄')),
      );
      expect(() => rule.checkDuty('招待', on(4, ['小明']), on(18, ['志豪'])), returnsNormally);
    });

    test('with their days not known, nothing is refused', () {
      known.checkPerson('招待', SwapSide(on(4, ['志豪']), '志豪'), SwapSide(on(11, ['小明']), '小明'));
      known.checkDuty('招待', on(4, ['志豪']), on(11, ['美玉']));
    });
  });
}
