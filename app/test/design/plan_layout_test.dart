import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/design/tokens.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/shown_roster.dart';
import 'package:martha/features/rosters/plan_layout.dart';

// In the test font every character is a square as wide as the font is
// tall: a name of 15 points is 15 wide a character. A line is as tall as
// the ruler measures one.

const _theme = EventTag(name: '主題', color: null);
EventTag tag(String name) => EventTag(name: name, color: 1);

Roster sunday({
  int date = 11,
  List<Duty> duties = const [],
  List<EventTag> events = const [],
  bool noService = false,
}) => Roster(
  type: 'sunday',
  day: Day(2026, 10, date),
  duties: duties,
  events: events,
  noService: noService,
);

ShownRoster arranging(Roster day) => shownRoster(day, on: RosterSurface.arranging);

/// Someone with an account on [role].
Duty duty(String role, List<String> names) =>
    Duty(role: role, people: names, uids: {for (final n in names) n: 'uid-$n'});

ShownName name(String name, {int? atOnce, bool mine = false}) => ShownName(name, atOnce: atOnce, mine: mine);

void main() {
  late TextRuler ruler;
  setUp(() => ruler = TextRuler());
  tearDown(() => ruler.dispose());

  /// One line of [style]'s text.
  double line(TextStyle style) => ruler.size('A', style).height;

  group('under a date', () {
    List<DateLine> under({String? theme, List<String> tags = const []}) => DateLine.under(
      arranging(
        sunday(
          events: [
            if (theme != null) EventTag(name: theme, color: _theme.color),
            for (final t in tags) tag(t),
          ],
        ),
      ),
    );

    String describe(DateLine l) => switch (l) {
      ThemeLine() => 'theme ${l.text} ×${l.maxLines}',
      TagLine(:final more) => 'tag ${l.text} ×${l.maxLines}${more > 0 ? ' +$more' : ''}',
      MoreLine() => l.text,
      WeekdayLine() => 'weekday',
      EmptyLine() => 'empty ${l.text} ×${l.maxLines}',
    };

    test('空格 under a date: last, after its 每週主題 and 特別活動; none, nothing', () {
      final day = shownRoster(
        Roster(
          type: 'sunday',
          day: Day(2026, 10, 4),
          events: [
            EventTag(name: '感恩', color: _theme.color),
            tag('聖餐'),
          ],
        ),
        on: RosterSurface.arranging,
      );
      expect(DayHeadLayout.lines(day, empty: '空 2 格').map(describe), ['theme 感恩 ×1', 'tag 聖餐 ×1', 'empty 空 2 格 ×2']);
      expect(DayHeadLayout.lines(day).map(describe), ['theme 感恩 ×1', 'tag 聖餐 ×1']);
    });

    test('a 每週主題 alone takes up to two lines', () {
      expect(under(theme: '感恩').map(describe), ['theme 感恩 ×2']);
    });

    test('a 每週主題 with 特別活動: a line each, the first tag and how many more', () {
      expect(under(theme: '感恩', tags: ['聖餐']).map(describe), ['theme 感恩 ×1', 'tag 聖餐 ×1']);
      expect(under(theme: '感恩', tags: ['聖餐', '浸禮', '奉獻']).map(describe), ['theme 感恩 ×1', 'tag 聖餐 ×1 +2']);
    });

    test('特別活動 alone: one on two lines, two a line each, past two the first and how many more', () {
      expect(under(tags: ['聖餐']).map(describe), ['tag 聖餐 ×2']);
      expect(under(tags: ['聖餐', '浸禮']).map(describe), ['tag 聖餐 ×1', 'tag 浸禮 ×1']);
      expect(under(tags: ['聖餐', '浸禮', '奉獻']).map(describe), ['tag 聖餐 ×1', '+2']);
    });

    test('nothing: the weekday down the one duty’s list, nothing on a month’s head', () {
      final day = arranging(sunday());
      expect(DayListLayout.lines(day).map(describe), ['weekday']);
      expect(DayHeadLayout.lines(day), isEmpty);
    });

    test('never more than two lines, so the one duty’s rows, all as tall, hold them', () {
      for (final theme in [null, '感恩']) {
        for (var n = 0; n <= 4; n++) {
          final day = arranging(
            sunday(
              events: [
                if (theme != null) EventTag(name: theme, color: null),
                for (var i = 0; i < n; i++) tag('活動$i'),
              ],
            ),
          );
          for (final lines in [DayListLayout.lines(day), DayHeadLayout.lines(day)]) {
            expect(lines.fold(0, (sum, l) => sum + l.maxLines), lessThanOrEqualTo(2), reason: '$theme, $n tags');
          }
        }
      }
      expect(
        DayListLayout.rowHeight(TextScaler.noScaling, TargetPlatform.iOS),
        greaterThanOrEqualTo(AppText.title3.fontSize! * DayListLayout.dayHeight + line(DateLine.eventStyle) * 2),
      );
    });
  });

  group('a month’s head', () {
    // Wide enough for a line of four of 12 points, past the head's padding.
    final width = 48 + DayHeadLayout.padding.horizontal;
    double height(List<EventTag> events) => DayHeadLayout.heightFor(ruler, [arranging(sunday(events: events))], width);
    double expected(int lines) =>
        (DayHeadLayout.padding.vertical + line(DayHeadLayout.dayStyle) + line(DateLine.plainStyle) * lines + 1)
            .ceilToDouble();

    test('a 每週主題 alone: as many lines as it takes, two at most', () {
      expect(height([const EventTag(name: '感恩', color: null)]), expected(1));
      expect(height([const EventTag(name: '感恩節感恩節', color: null)]), expected(2));
      expect(height([const EventTag(name: '感恩節感恩節感恩節感恩節', color: null)]), expected(2));
    });

    test('a 每週主題 with 特別活動: one line each, however long', () {
      expect(height([const EventTag(name: '感恩節感恩節感恩節', color: null), tag('聖餐聖餐聖餐聖餐')]), expected(2));
      expect(height([const EventTag(name: '感恩', color: null), tag('聖餐'), tag('浸禮'), tag('奉獻')]), expected(2));
    });

    test('the heads are all as tall as the tallest', () {
      final days = [
        arranging(sunday()),
        arranging(sunday(date: 18, events: [tag('聖餐聖餐聖餐聖餐聖餐')])),
      ];
      expect(DayHeadLayout.heightFor(ruler, days, width), expected(2));
      expect(DayHeadLayout.heightFor(ruler, [days.first], width), expected(0));
    });
  });

  group('who is in a month’s cell', () {
    // 60 for the names past the cell's padding; 49 beside a count (19 wide
    // with its gap), the end padding's 8 in.
    const width = 76.0;
    double nameLine() => line(PeopleLayout.nameStyle);
    PeopleLayout measure(List<ShownName> people) => PeopleLayout.measured(people, ruler: ruler, width: width);

    test('a name a line, or two broken at its space; the space between them and the padding in the height', () {
      final layout = measure([name('Abcd'), name('Ab Cdef')]);
      expect(layout.names.map((n) => n.text), ['Abcd', 'Ab\nCdef']);
      expect(layout.names.map((n) => n.cut), [false, false]);
      expect(layout.height, Space.s * 2 + nameLine() + 6 + nameLine() * 2);
    });

    test('past two, the first two and how many more under them', () {
      final layout = measure([name('A'), name('B'), name('C'), name('D')]);
      expect(layout.names.map((n) => n.text), ['A', 'B']);
      expect((layout.more, layout.moreInLine), (2, false));
      expect(layout.height, Space.s * 2 + nameLine() * 2 + 6 + nameLine());
    });

    test('a count takes the end padding first: a name that fits with it stays whole', () {
      // 45 wide: with the number, 57; within the 60 of the names, the
      // number in the end padding.
      final layout = measure([name('Abc', atOnce: 2), name('Defg')]);
      expect(layout.spare, AtOnceCount.spare);
      expect(layout.padding.resolve(TextDirection.ltr), const EdgeInsets.fromLTRB(Space.s, Space.s, 0, Space.s));
      expect(layout.names.first.text, 'Abc');
      expect(
        ruler.size('Abc', PeopleLayout.nameStyle).width,
        lessThanOrEqualTo(width - Space.s * 2 + AtOnceCount.spare - AtOnceCount.widthOf(ruler, 2)),
      );
      // The others keep off the padding it takes, and are not cut short.
      expect(layout.names.last.cut, isFalse);
    });

    test('the number takes the end padding: a name is cut short only by what it needs past it', () {
      // The number is 12 wide here (a digit of the test's font is as wide
      // as it is tall), 4 past the end padding; a phone's digit fits it.
      final past = AtOnceCount.widthOf(ruler, 2) - AtOnceCount.spare;
      expect(past, 4);
      // 60 wide in a room of 64: whole, the number after it.
      final whole = PeopleLayout.measured([name('Abcd', atOnce: 2)], ruler: ruler, width: 80);
      expect((whole.names.single.text, whole.names.single.maxLines), ('Abcd', 1));
      expect(
        ruler.size('Abcd', PeopleLayout.nameStyle).width,
        lessThanOrEqualTo(80 - Space.s * 2 + AtOnceCount.spare - AtOnceCount.widthOf(ruler, 2)),
      );
      // In a room of 60, 4 short: cut on its line, not wrapped onto more.
      final layout = measure([name('Abcd', atOnce: 2)]);
      expect((layout.names.single.text, layout.names.single.maxLines, layout.names.single.cut), ('Abcd', 1, true));
      expect(layout.height, Space.s * 2 + nameLine());
      // Alone it would fit whole.
      expect(measure([name('Abcd')]).names.single.cut, isFalse);

      final two = measure([name('Ab Cdefg', atOnce: 3)]).names.single;
      expect((two.text, two.maxLines, two.cut), ('Ab\nCdefg', 2, true));
    });

    test('mine in bold: measured as it is drawn', () {
      expect(measure([name('Ab', mine: true)]).names.single.style.fontWeight, FontWeight.w700);
    });

    test('on the one duty’s list: a line a name, the count of more after the second', () {
      final layout = PeopleLayout.inLine([name('Christopher Lee'), name('B'), name('C')]);
      expect(layout.names.map((n) => (n.text, n.maxLines, n.softWrap, n.cut)), [
        ('Christopher Lee', 1, false, true),
        ('B', 1, false, true),
      ]);
      expect((layout.more, layout.moreInLine), (1, true));
    });
  });

  group('how wide a column is', () {
    double wanted(List<Roster> days, {List<String> heads = const [], int lines = 2}) =>
        ColumnWidths().wanted(ruler, heads: heads, duties: {'司會', '司琴'}, days: days, lines: lines);
    // As wide as [chars] names of 15 points, the padding and a pixel more.
    double wide(int chars) => chars * 15.0 + Space.s * 2 + 1;

    test('as wide as the names, each on its lines broken at a space', () {
      expect(
        wanted([
          sunday(
            duties: [
              duty('司會', ['Abcdef']),
            ],
          ),
        ]),
        wide(6),
      );
      expect(
        wanted([
          sunday(
            duties: [
              duty('司會', ['Abc Defgh']),
            ],
          ),
        ]),
        wide(5),
      );
      expect(
        wanted([
          sunday(
            duties: [
              duty('司會', ['Abc Defgh']),
            ],
          ),
        ], lines: 1),
        ColumnWidths.widest,
      );
    });

    test('from the names alone: one on two duties that day, its count beside it, widens nothing', () {
      final once = wanted([
        sunday(
          duties: [
            duty('司會', ['Abcdef']),
          ],
        ),
      ]);
      final twice = wanted([
        sunday(
          duties: [
            duty('司會', ['Abcdef']),
            duty('司琴', ['Abcdef']),
          ],
        ),
      ]);
      expect(
        arranging(
          sunday(
            duties: [
              duty('司會', ['Abcdef']),
              duty('司琴', ['Abcdef']),
            ],
          ),
        ).duty('司會')!.people.single.atOnce,
        2,
      );
      expect(twice, once);
    });

    test('names behind a count of more, and duties not shown, widen nothing', () {
      expect(
        wanted([
          sunday(
            duties: [
              duty('司會', ['Ab', 'Cd', 'Efghijk']),
              duty('領詩', ['Lmnopqr']),
            ],
          ),
        ]),
        ColumnWidths.narrowest,
      );
    });

    test('the longest tenth are cut short rather than every column widened', () {
      final days = [
        for (var i = 0; i < 9; i++)
          sunday(
            date: i + 1,
            duties: [
              duty('司會', ['Abc']),
            ],
          ),
        sunday(
          date: 20,
          duties: [
            duty('司會', ['Abcdefg']),
          ],
        ),
      ];
      expect(wanted(days), ColumnWidths.narrowest);
      expect(
        wanted(
          days.take(9).followedBy([
            sunday(
              date: 20,
              duties: [
                duty('司會', ['Abcde']),
              ],
            ),
            sunday(
              date: 21,
              duties: [
                duty('司會', ['Abcde']),
              ],
            ),
          ]).toList(),
        ),
        wide(5),
      );
    });

    test('the duties’ names over the columns, on two lines', () {
      expect(wanted(const [], heads: ['Worship Leader']), 'Worship'.length * 13.0 + Space.s * 2 + 1);
    });
  });

  group('a month’s rows', () {
    const least = 52.0;
    MonthLayout lay(List<Roster> days, {required bool byDuty}) => MonthLayout(
      ruler: ruler,
      days: [for (final d in days) arranging(d)],
      duties: const ['司會', '司琴'],
      byDuty: byDuty,
      startWidth: 80,
      dateWidth: 70,
      cellWidth: 76,
      least: least,
    );
    // Two names, the second on two lines: taller than a row's least.
    final full = sunday(
      duties: [
        duty('司會', ['Abc', 'Ab Cdef']),
        duty('司琴', ['Xyz']),
      ],
    );
    double tall() => Space.s * 2 + line(PeopleLayout.nameStyle) * 3 + 6;

    test('each as tall as its tallest cell', () {
      expect(lay([full], byDuty: true).rowHeights, [tall().ceilToDouble(), least]);
      expect(lay([full], byDuty: false).rowHeights, [tall().ceilToDouble()]);
    });

    test('沒有聚會 makes no row taller: a block down its column, or a line along its row', () {
      final off = sunday(
        date: 18,
        duties: [
          duty('司會', ['A', 'B', 'C', 'D']),
        ],
        noService: true,
      );
      expect(lay([full, off], byDuty: true).rowHeights, lay([full], byDuty: true).rowHeights);
      expect(lay([full, off], byDuty: false).rowHeights.last, least);
    });

    test('a duty’s name broken at its spaces to fit where it is drawn', () {
      expect(lay([full], byDuty: false).dutyName('司會'), '司會');
      final named = MonthLayout(
        ruler: ruler,
        days: [arranging(full)],
        duties: const ['Ab Cdef'],
        byDuty: false,
        startWidth: 80,
        dateWidth: 70,
        cellWidth: 76,
        least: least,
      );
      expect(named.dutyName('Ab Cdef'), 'Ab\nCdef');
      expect(named.headHeight, (line(MonthLayout.headStyle) * 2 + Space.s * 2 + 1).ceilToDouble());
    });
  });
}
