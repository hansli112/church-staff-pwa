import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/plan_window.dart';

const sunday = Service(id: 'sunday', name: '主日崇拜', weekdays: [DateTime.sunday], duties: ['司會', '司琴', '招待']);

Roster day(int year, int month, int date, [List<Duty> duties = const []]) =>
    Roster(type: 'sunday', day: Day(year, month, date), duties: duties);

/// 2026/11/30, a Monday: November's last Sunday, the 29th, gone by.
final today = Day(2026, 11, 30);
final nov = Day(2026, 11, 1);

PlanMonthsView viewOf(
  PlanWindow window, {
  List<Roster> saved = const [],
  List<Roster> past = const [],
  Day? readFrom,
  Day? earlier,
  Day? on,
  Arranges arranges = const Arranges.all(),
}) => window.view(
  service: sunday,
  saved: saved,
  past: past,
  readFrom: readFrom ?? nov,
  earlier: earlier,
  today: on ?? today,
  arranges: arranges,
);

/// [PlanWindow.show] with nothing to read, [month] read or not.
Future<bool> showRead(PlanWindow window, Day month, {Day? readFrom}) =>
    window.show(month, readFrom: readFrom ?? nov, readEarlier: (_) async {}, changed: () {});

void main() {
  group('安排服事’s months (#90)', () {
    test('through next December, from the first month read; a month with no day left out', () {
      final view = viewOf(PlanWindow());
      expect(view.months.first, Day(2026, 12, 1), reason: 'November has no Sunday left, none saved');
      expect(view.months.last, Day(2027, 12, 1));
      expect(view.months, hasLength(13));
      expect(view.isTable, isTrue, reason: 'three duties to arrange');
    });

    test('opens at the first month with a day from today on: at the month’s end, the next', () {
      final saved = [day(2026, 11, 29)];
      expect(viewOf(PlanWindow(), saved: saved).month, Day(2026, 12, 1), reason: '11/29 gone by');
      expect(
        viewOf(PlanWindow(), saved: saved, on: Day(2026, 11, 29)).month,
        nov,
        reason: 'a day left today',
      );
      expect(viewOf(PlanWindow(), saved: saved).shown, Day(2026, 12, 1));
    });

    test('a month picked stays, while it has days; else back to the one it opens at', () async {
      final window = PlanWindow();
      expect(await showRead(window, Day(2027, 3, 1)), isTrue);
      expect(viewOf(window).month, Day(2027, 3, 1));
      // Another service, with none that month (nor any): where it opens.
      const none = Service(id: 'none', name: '沒有', weekdays: [], duties: ['司會', '司琴']);
      final other = window.view(
        service: none,
        saved: const [],
        past: const [],
        readFrom: nov,
        earlier: null,
        today: today,
        arranges: const Arranges.all(),
      );
      expect(other.month, isNull);
      expect(other.shown, nov, reason: 'this month, for 分享成圖片');
    });

    test('‹ › pass over months with no day; ‹ from the first goes to the one before with a roster', () {
      final view = viewOf(
        PlanWindow(),
        saved: [day(2026, 11, 1)],
        earlier: Day(2026, 6, 1),
        on: Day(2026, 11, 2),
      );
      expect(view.turn(nov, 1), Day(2026, 12, 1));
      expect(view.turn(Day(2026, 12, 1), -1), nov);
      expect(view.turn(nov, -1), Day(2026, 6, 1), reason: 'not read yet');
      expect(view.turn(Day(2027, 12, 1), 1), isNull, reason: 'nothing after next December');
      expect(view.turn(Day(2026, 12, 1), -1), nov);
      final nothingEarlier = viewOf(PlanWindow(), saved: [day(2026, 11, 1)], on: Day(2026, 11, 2));
      expect(nothingEarlier.turn(nov, -1), isNull, reason: 'nothing earlier');
    });

    test('a month gone by is read first, named while it is; then shown with its own columns', () async {
      final window = PlanWindow();
      final reading = <Day>[];
      Day? goingWhileRead;
      final shown = await window.show(
        Day(2026, 6, 1),
        readFrom: nov,
        readEarlier: (month) async {
          reading.add(month);
          goingWhileRead = window.going;
        },
        changed: () {},
      );
      expect(shown, isTrue);
      expect(reading, [Day(2026, 6, 1)]);
      expect(goingWhileRead, Day(2026, 6, 1));
      expect(window.going, isNull);
      final view = viewOf(
        window,
        past: [
          day(2026, 6, 7, const [Duty(role: '招待'), Duty(role: '舊項目')]),
        ],
        readFrom: Day(2026, 6, 1),
      );
      expect(view.month, Day(2026, 6, 1));
      expect(view.months.take(2), [Day(2026, 6, 1), Day(2026, 12, 1)], reason: 'July to November had none');
      expect(view.dutiesOf(Day(2026, 6, 1)), ['招待', '舊項目'], reason: 'only what it had');
      expect(view.dutiesOf(Day(2026, 12, 1)), ['司會', '司琴', '招待']);
    });

    test('a month read already is shown at once; one not read stays where it was, the months sliding back', () async {
      final window = PlanWindow();
      var read = false;
      expect(
        await window.show(Day(2027, 1, 1), readFrom: nov, readEarlier: (_) async => read = true, changed: () {}),
        isTrue,
      );
      expect(read, isFalse);
      final changes = <Day?>[];
      final shown = await window.show(
        Day(2026, 6, 1),
        readFrom: nov,
        readEarlier: (_) async => throw StateError('offline'),
        changed: () => changes.add(window.going),
      );
      expect(shown, isFalse);
      expect(changes, [Day(2026, 6, 1), null], reason: 'named while read, then not');
      expect(window.resets, 1);
      expect(viewOf(window).month, Day(2027, 1, 1), reason: 'where it was');
    });

    test('和別週交換 reaches from today to two months after the one shown', () async {
      final window = PlanWindow();
      final days = viewOf(window, saved: [day(2026, 11, 29)]).swapDays;
      expect(days.first.day, Day(2026, 12, 6), reason: 'none gone by');
      expect(days.last.day, Day(2027, 2, 28));
      await showRead(window, Day(2027, 3, 1));
      expect(viewOf(window).swapDays.last.day, Day(2027, 5, 30));
      expect(viewOf(window).swapDays.first.day, Day(2026, 12, 6));
    });

    group('one duty to arrange: a list down the months', () {
      PlanMonthsView listOf(PlanWindow window, {Day? earlier}) =>
          viewOf(window, arranges: const Arranges.only({'司琴'}), earlier: earlier);

      test('as many months as fill the screen, three at a time, through next December', () {
        final view = listOf(PlanWindow());
        expect(view.isTable, isFalse);
        expect(view.duties, ['司琴']);
        expect(view.shown, nov, reason: 'this month, for 分享成圖片');
        final short = PlanWindow().list(view, fills: (_) => true);
        expect([for (final m in short) m.month], [Day(2026, 12, 1), Day(2027, 1, 1)], reason: 'Nov to Jan');
        final counted = <int>[];
        final all = PlanWindow().list(
          view,
          fills: (ms) {
            counted.add(ms.length);
            return false;
          },
        );
        expect(counted, [2, 5, 8, 11], reason: 'three more each time');
        expect(all.last.month, Day(2027, 12, 1));
        expect(all, hasLength(13));
      });

      test('near its end three more join on, once till listed again; none past next December', () {
        final window = PlanWindow();
        final view = listOf(window);
        expect(window.list(view, fills: (_) => true), hasLength(2));
        expect(window.join(), isTrue);
        expect(window.join(), isFalse, reason: 'not laid out again yet');
        expect(window.list(view, fills: (_) => true), hasLength(5));
        expect(window.join(), isTrue);
        window.list(view, fills: (_) => false);
        expect(window.join(), isFalse, reason: 'all there');
      });

      test('starts at a month gone by 顯示上個月 went to, not at one ahead a table was at', () async {
        final window = PlanWindow();
        await showRead(window, Day(2027, 3, 1));
        expect(listOf(window).listStart, Day(2026, 12, 1));
        expect(listOf(window, earlier: Day(2026, 6, 1)).listBack, Day(2026, 6, 1));
        await showRead(window, Day(2026, 6, 1), readFrom: Day(2026, 6, 1));
        final back = viewOf(
          window,
          arranges: const Arranges.only({'司琴'}),
          past: [day(2026, 6, 7)],
          readFrom: Day(2026, 6, 1),
        );
        expect(back.listStart, Day(2026, 6, 1));
        expect(back.listBack, isNull, reason: 'nothing earlier');
        expect(window.list(back, fills: (_) => true).first.month, Day(2026, 6, 1));
      });

      test('another service picked: the list starts over, the month picked kept', () async {
        final window = PlanWindow();
        await showRead(window, Day(2027, 3, 1));
        window.list(listOf(window), fills: (_) => false);
        window.switched();
        expect(window.list(listOf(window), fills: (_) => true), hasLength(2));
        expect(viewOf(window).month, Day(2027, 3, 1));
      });
    });
  });
}
