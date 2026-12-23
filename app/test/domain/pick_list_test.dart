import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/pick_list.dart';
import 'package:martha/domain/serving_around.dart';
import 'package:martha/domain/staff.dart';
import 'package:martha/domain/staff_order.dart';

// 選人清單: who the picker lists for a duty on a day, where and in which
// order, with what is said under each name.

Member member(
  String uid,
  String name, {
  List<String> duties = const [],
  String service = 'sunday',
  Set<String> groups = const {},
}) => Member(
  uid: uid,
  name: name,
  zones: [Zone(serviceType: service, duties: duties)],
  smallGroups: groups,
);

final sunday = Day(2026, 11, 1);

Roster day(List<Duty> duties, {String type = 'sunday'}) => Roster(type: type, day: sunday, duties: duties);

Roster event(List<Duty> duties) => Roster(
  type: 'event',
  day: sunday,
  duties: duties,
  forEvent: RosterEvent(eventId: 'e', title: '聖誕晚會', lastDay: sunday),
);

const piano = Duty(role: '司琴', people: []);

final mei = member('mei', '美玉', duties: ['司琴']);
final hao = member('hao', '小豪', duties: ['司琴']);
final an = member('an', '安安', duties: ['司琴']);
final yu = member('yu', '雨晴', duties: ['司琴']);
final lin = member('lin', '林恩');
final bo = member('bo', '柏宇');

PickList pickList({
  Roster? roster,
  Duty duty = piano,
  List<Member>? members,
  List<PendingMember> pending = const [],
  StaffOrder? order,
  DutyRights rights = const DutyRights(),
  Map<String, UnavailableDays> unavailable = const {},
  Map<String, ServingAround> around = const {},
  List<SmallGroupDetails> smallGroups = const [],
  List<String> guestSuggestions = const [],
  bool onePerson = false,
  bool canSwapDay = false,
  Set<String> undecidedWords = const {},
  Set<String> notFilled = const {},
  String? serviceName,
}) => PickList(
  roster: roster ?? day([duty]),
  duty: duty,
  staff: Staff(members ?? [mei, hao, an, yu, lin, bo], pending: pending),
  order: order ?? StaffOrder(),
  rights: rights,
  unavailableDays: unavailable,
  around: around,
  smallGroups: smallGroups,
  guestSuggestions: guestSuggestions,
  onePerson: onePerson,
  canSwapDay: canSwapDay,
  undecidedWords: undecidedWords,
  notFilled: notFilled,
  serviceName: serviceName,
);

/// The rows as text: a header as `# section`, one that opens with how many
/// it holds and `▸`, open `▾`, a name as its name, ticked with `✓`.
List<String> shown(PickList list) => [
  for (final r in list.rows)
    switch (r) {
      PickHeader(:final section, open: null) => '# ${section.name}',
      PickHeader(:final section, :final count, :final open) => '# ${section.name} $count ${open! ? '▾' : '▸'}',
      PickName(:final name, :final checked) => checked ? '✓$name' : name,
      PickTyped(:final name, :final asStaff) => asStaff ? '+同工 $name' : '+一次 $name',
    },
];

PickName row(PickList list, String name) => list.rows.whereType<PickName>().firstWhere((r) => r.name == name);

UnavailableDays off(Day from, Day to, {String note = ''}) => const UnavailableDays().add(from, to, note: note);

void main() {
  group('建議', () {
    test('those on the duty here, in staff order; the rest of the church only when searched', () {
      final list = pickList(
        order: StaffOrder({
          '司琴': ['雨晴', '美玉'],
        }),
      );
      expect(shown(list), ['# serves', '雨晴', '美玉', '小豪', '安安']);
    });

    test('those on the day first, ticked, in the staff order; then the free, 同一場, 這天不行', () {
      final list = pickList(
        duty: const Duty(role: '司琴', people: ['小豪'], uids: {'小豪': 'hao'}),
        order: StaffOrder({
          '司琴': ['美玉', '小豪', '安安', '雨晴'],
        }),
        around: const {
          'mei': ServingAround(here: ['音控']),
        },
        unavailable: {'an': off(sunday, sunday)},
      );
      expect(shown(list), ['# serves', '✓小豪', '雨晴', '美玉', '安安']);
      expect([for (final r in list.rows.whereType<PickName>()) r.part], [null, null, null, null], reason: 'no drag');
    });

    test('drags each part within itself, for whoever may reorder, ticking several', () {
      final list = pickList(
        duty: const Duty(role: '司琴', people: ['小豪'], uids: {'小豪': 'hao'}),
        rights: const DutyRights(reorders: true),
        around: const {
          'mei': ServingAround(here: ['音控']),
        },
        unavailable: {'an': off(sunday, sunday)},
      );
      expect(
        [for (final r in list.rows.whereType<PickName>()) (r.name, r.part)],
        [('小豪', 0), ('雨晴', 1), ('美玉', 2), ('安安', 3)],
      );
      expect(
        pickList(onePerson: true, rights: const DutyRights(reorders: true)).rows.whereType<PickName>().first.part,
        isNull,
        reason: 'one at a time, a tap picks',
      );
    });

    test('an event roster lists whoever serves the duty in any service', () {
      final other = member('ru', '如意', duties: ['司琴'], service: 'youth');
      final list = pickList(roster: event(const [piano]), members: [mei, other, lin]);
      expect(list.serviceType, isNull);
      expect(shown(list), ['# serves', '美玉', '如意']);
    });

    test('a name on the day off the list: a 同工 picks as one, a guest as a guest', () {
      final list = pickList(
        duty: const Duty(role: '司琴', people: ['林恩', '王牧師'], uids: {'林恩': 'lin'}),
        members: [mei, lin],
      );
      expect(shown(list), ['# serves', '✓林恩', '✓王牧師', '美玉']);
      expect(row(list, '林恩').kind, PickKind.member);
      expect(row(list, '王牧師').kind, PickKind.guest);
      expect(list.initialGuests, {'王牧師'});
    });
  });

  group('what is said under a name', () {
    test('這天不行, with why; 同一場 but not this duty; 這個月另有 N 次; 同一天', () {
      final list = pickList(
        unavailable: {
          'mei': off(sunday, sunday, note: '出國'),
          'lin': off(Day(2026, 11, 2), Day(2026, 11, 3)),
        },
        around: const {
          'hao': ServingAround(
            here: ['司琴', '音控'],
            inMonth: 2,
            sameDay: [
              (name: '青年崇拜', duties: ['領詩']),
            ],
          ),
          'an': ServingAround(here: ['司琴']),
        },
      );
      expect(list.notesOf('美玉')!.unavailable!.note, '出國');
      expect(list.notesOf('林恩'), isNull, reason: 'another day');
      final h = list.notesOf('小豪')!;
      expect(h.sameService, ['音控']);
      expect(h.inMonth, 2);
      expect(h.sameDay.single.name, '青年崇拜');
      expect(list.notesOf('安安'), isNull, reason: 'only this duty');
      expect(row(list, '小豪').notes, same(h));
      expect(list.cannotServe, {'美玉'});
    });

    test('a name kept with spaces around it: its notes and its place as anyone else', () {
      final list = pickList(
        members: [
          member('mei', ' 美玉 ', duties: ['司琴']),
          member('hao', '小豪 ', duties: ['司琴']),
          an,
        ],
        unavailable: {'mei': off(sunday, sunday, note: '出國')},
        around: const {
          'hao': ServingAround(here: ['司琴', '音控']),
        },
      );
      expect(list.notesOf('美玉')!.unavailable!.note, '出國');
      expect(list.notesOf('小豪')!.sameService, ['音控']);
      expect(list.cannotServe, {'美玉'});
      expect(shown(list), ['# serves', '安安', '小豪', '美玉']);
    });

    test('這天不行 for one without an account too, on days someone marked for them', () {
      final list = pickList(
        pending: [
          const PendingMember(
            id: 'p1',
            name: '張豪子',
            zones: [
              Zone(serviceType: 'sunday', duties: ['司琴']),
            ],
          ),
        ],
        unavailable: {
          'p1': UnavailableDays([UnavailableSpan(sunday, sunday, note: '回高雄', by: 'admin', byName: '王牧師')]),
        },
      );
      expect(list.notesOf('張豪子')!.unavailable!.note, '回高雄');
      expect(list.cannotServe, {'張豪子'});
    });
  });

  group('其他同工', () {
    test('found by a search, any width or case; those who cannot serve last', () {
      final list = pickList(
        members: [mei, member('x', 'Amy'), member('y', 'amber'), member('z', 'Ann')],
        unavailable: {'x': off(sunday, sunday)},
      )..query = 'Ａm';
      expect(shown(list), ['# others', 'amber', 'Amy', '+一次 Ａm']);
    });

    test('found by a search written in the other Chinese script, and the typed name still offered (#192)', () {
      final list = pickList(members: [mei, member('chen', '陳大明')])..query = '陈大明';
      expect(shown(list), ['# others', '陳大明', '+一次 陈大明']);
      list.query = '美';
      expect(shown(list).contains('美玉'), isTrue);
    });

    test('everyone from the start while nobody serves the duty', () {
      final list = pickList(members: [lin, bo], unavailable: {'bo': off(sunday, sunday)});
      expect(shown(list), ['# everyone', '林恩', '柏宇']);
    });

    test('picked, a 同工 of the service goes on the list for whoever may put them there; unpicked, off again', () {
      final list = pickList(rights: const DutyRights(putsOnList: true))..query = '林';
      expect(list.tap(row(list, '林恩')), isFalse);
      expect(list.putOnList, [lin]);
      list.query = '';
      expect(shown(list), ['# serves', '美玉', '小豪', '安安', '雨晴', '✓林恩']);
      expect(list.ranking, ['美玉', '小豪', '安安', '雨晴', '林恩']);
      list.tap(row(list, '林恩'));
      expect(list.putOnList, isEmpty);
      expect(list.changed, isFalse, reason: 'back as it opened');
    });

    test('picked without the right: ticked under 其他同工 once the search is cleared', () {
      final list = pickList()..query = '林';
      list.tap(row(list, '林恩'));
      list.query = '';
      expect(shown(list), ['# serves', '美玉', '小豪', '安安', '雨晴', '# others', '✓林恩']);
      expect(list.putOnList, isEmpty);
    });
  });

  group('〇〇的同工, between 建議 and 其他同工 (#194)', () {
    final ting = member('ting', '何宗婷', service: 'youth');
    final en = member('en', '劉志恩', service: 'youth');

    PickList sections({
      List<Member>? members,
      Duty duty = piano,
      DutyRights rights = const DutyRights(),
      Map<String, UnavailableDays> unavailable = const {},
      bool onePerson = false,
    }) => pickList(
      members: members ?? [mei, hao, lin, bo, ting, en],
      duty: duty,
      rights: rights,
      unavailable: unavailable,
      onePerson: onePerson,
      serviceName: '主日崇拜',
    );

    test('the service\'s 同工 off the duty\'s list, then everyone else shut under how many; opened, shown', () {
      for (final onePerson in [true, false]) {
        final list = sections(onePerson: onePerson);
        expect(shown(list), ['# serves', '美玉', '小豪', '# service', '柏宇', '林恩', '# others 2 ▸']);
        list.toggleOthers();
        expect(shown(list).sublist(6), ['# others 2 ▾', '劉志恩', '何宗婷']);
        list.toggleOthers();
        expect(shown(list).last, '# others 2 ▸');
      }
    });

    test('those who cannot serve the day last in each section', () {
      final list = sections(
        unavailable: {
          for (final u in ['mei', 'lin', 'ting']) u: off(sunday, sunday),
        },
      )..toggleOthers();
      expect(shown(list), [
        ...['# serves', '小豪', '美玉', '# service', '柏宇', '林恩', '# others 2 ▾', '劉志恩', '何宗婷'],
      ]);
    });

    test('one on the day is listed first and nowhere else, nor counted', () {
      final list = sections(
        duty: const Duty(role: '司琴', people: ['林恩', '何宗婷'], uids: {'林恩': 'lin', '何宗婷': 'ting'}),
      )..toggleOthers();
      expect(shown(list), [
        ...['# serves', '✓林恩', '✓何宗婷', '美玉', '小豪', '# service', '柏宇', '# others 1 ▾', '劉志恩'],
      ]);
    });

    test('a search looks in every section, each found in its own, 其他同工 open; cleared, shut again', () {
      final list = sections(
        members: [
          mei,
          member('a', '美華'),
          member('b', '美惠', service: 'youth'),
          ting,
        ],
        rights: const DutyRights(addsStaff: true),
      )..query = '美';
      expect(shown(list), ['# serves', '美玉', '# service', '美華', '# others', '美惠', '+同工 美', '+一次 美']);
      list.query = '';
      expect(shown(list).last, '# others 2 ▸');
    });

    test('nobody on the duty\'s list: the service\'s 同工 first; none of them either: everyone, as before', () {
      expect(shown(sections(members: [lin, ting])), ['# service', '林恩', '# others 1 ▸']);
      expect(shown(sections(members: [ting, en])), ['# everyone', '劉志恩', '何宗婷']);
    });

    test('a service with nobody else, or nobody outside it: no empty section', () {
      expect(shown(sections(members: [mei, ting])), ['# serves', '美玉', '# others 1 ▸']);
      expect(shown(sections(members: [mei, lin])), ['# serves', '美玉', '# service', '林恩']);
    });

    test('ticked in a section, a name stays there under the finger, put on the list or not', () {
      final list = sections(rights: const DutyRights(putsOnList: true));
      final before = [for (final r in list.rows) r.key];
      list.tap(row(list, '柏宇'));
      expect([for (final r in list.rows) r.key], before);
      expect(shown(list), ['# serves', '美玉', '小豪', '# service', '✓柏宇', '林恩', '# others 2 ▸']);
      expect(list.putOnList, [bo]);
      expect(list.ranking, ['美玉', '小豪', '柏宇']);
      list.tap(row(list, '柏宇'));
      expect(list.changed, isFalse);

      final nobody = sections(members: [lin, bo, ting], rights: const DutyRights(putsOnList: true));
      nobody.tap(row(nobody, '林恩'));
      expect(shown(nobody), ['# service', '柏宇', '✓林恩', '# others 1 ▸']);
    });

    test('ticked under 其他同工: in sight with it shut', () {
      final list = sections()..query = '何';
      list.tap(row(list, '何宗婷'));
      list.query = '';
      expect(shown(list).sublist(6), ['# others 2 ▸', '✓何宗婷']);
    });

    test('swiped off the list: with the service\'s 同工', () {
      final list = sections(rights: const DutyRights(takesOffList: true))..unlist('小豪');
      expect(shown(list), ['# serves', '美玉', '# service', '柏宇', '林恩', '小豪', '# others 2 ▸']);
    });

    test('an event has no service: as before', () {
      final list = pickList(roster: event(const [piano]), serviceName: '主日崇拜', members: [mei, lin, ting]);
      expect(shown(list), ['# serves', '美玉']);
    });
  });

  group('the duty\'s list', () {
    test('swiped off: listed with everyone else, still picked', () {
      final list = pickList(
        duty: const Duty(role: '司琴', people: ['美玉'], uids: {'美玉': 'mei'}),
        rights: const DutyRights(takesOffList: true),
      );
      expect(row(list, '美玉').swipesOff, isTrue);
      list.unlist('美玉');
      expect(list.takeOffList, [mei]);
      expect(shown(list).take(2), ['# serves', '✓美玉']);
      expect(row(list, '美玉').kind, PickKind.member);
      expect(list.people, ['美玉']);
    });

    test('a drag moves a name within its part, and writes the order', () {
      final list = pickList(rights: const DutyRights(reorders: true));
      list.reorder(list.rows, 4, 1);
      expect(shown(list), ['# serves', '雨晴', '美玉', '小豪', '安安']);
      expect(list.ranking, ['雨晴', '美玉', '小豪', '安安']);
    });
  });

  group('臨時排過的人', () {
    test('names arranged before, and one typed this once', () {
      final list = pickList(guestSuggestions: ['王牧師']);
      expect(shown(list).sublist(5), ['# guests', '王牧師']);
      list.query = '陳';
      expect(shown(list), ['+一次 陳']);
      expect(list.useTyped(), isFalse);
      list.query = '';
      expect(shown(list).sublist(5), ['# guests', '王牧師', '✓陳']);
      expect(list.guestNames, {'陳'});
    });

    test('新增同工 only for whoever adds them, and a name nobody has however written', () {
      final list = pickList(rights: const DutyRights(addsStaff: true))..query = '陳';
      expect(shown(list), ['+同工 陳', '+一次 陳']);
      list.query = ' 林恩x';
      expect(shown(list), ['+同工 林恩x', '+一次 林恩x']);
      list.useTyped(asStaff: true);
      list.query = '';
      expect(shown(list), ['# serves', '美玉', '小豪', '安安', '雨晴', '✓林恩x']);
      expect(list.newStaff, {'林恩x'});
    });

    test('every search lists something, whoever picks, on any roster; a blank one is no search', () {
      // Without any rights (a 事工負責人, say), on an event's roster: still
      // the name as typed.
      final noRights = pickList(roster: event(const [piano]))..query = 'zz';
      expect(shown(noRights), ['+一次 zz']);
      final blank = pickList()..query = ' 　 ';
      expect(shown(blank), ['# serves', '美玉', '小豪', '安安', '雨晴']);
    });

    test('one on the day found by name: listed, and nothing under them', () {
      final list = pickList()..query = '美玉';
      expect(shown(list), ['# serves', '美玉']);
      final onDay = pickList(
        duty: const Duty(role: '司琴', people: ['美玉'], uids: {'美玉': 'mei'}),
      )..query = '美玉';
      expect(shown(onDay), ['# serves', '✓美玉']);
      list.query = 'zz';
      expect(shown(list), ['+一次 zz']);
      list.useTyped();
      list.query = 'zz';
      expect(shown(list), ['# guests', '✓zz']);
    });
  });

  group('小組', () {
    const joy = SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday');
    const hope = SmallGroupDetails(id: 'hope', name: '盼望小組', service: 'sunday');
    const youth = SmallGroupDetails(id: 'yth', name: '青年小組', service: 'youth');
    final members = [
      mei,
      member('a', 'A', groups: {'joy'}),
      member('b', 'B', groups: {'joy', 'yth'}),
    ];

    test('a 聚會 offers its own; an event every one; with how many are in it', () {
      expect(pickList(members: members, smallGroups: [joy, youth, hope]).groups, [
        (id: 'joy', name: '喜樂小組', count: 2),
        (id: 'hope', name: '盼望小組', count: 0),
      ]);
      expect(
        [
          for (final g in pickList(roster: event(const [piano]), members: members, smallGroups: [joy, youth]).groups)
            g.id,
        ],
        ['joy', 'yth'],
      );
    });

    test('another 聚會\'s already on the duty is offered too', () {
      const duty = Duty(role: '司琴', people: ['青年小組'], groups: {'青年小組': 'yth'});
      final list = pickList(duty: duty, members: members, smallGroups: [joy, youth]);
      expect([for (final g in list.groups) g.id], ['joy', 'yth']);
      expect(list.initialGroups, {'青年小組': 'yth'});
      expect(list.initialGuests, isEmpty);
    });

    test('listed only when on the duty, or searched for', () {
      const duty = Duty(role: '司琴', people: ['喜樂小組'], groups: {'喜樂小組': 'joy'});
      final list = pickList(duty: duty, members: members, smallGroups: [joy, hope]);
      expect(shown(list), ['# serves', '美玉', '# groups', '✓喜樂小組']);
      list.query = '盼望';
      expect(shown(list), ['# groups', '盼望小組', '+一次 盼望']);
      final h = row(list, '盼望小組');
      expect((h.groupId, h.groupCount), ('hope', 0));
      list.tap(h);
      list.query = '';
      expect(shown(list), ['# serves', '美玉', '# groups', '✓喜樂小組', '✓盼望小組']);
      expect(list.groupIds, {'喜樂小組': 'joy', '盼望小組': 'hope'});
    });
  });

  group('排太多', () {
    test('前 N 週都有服事 from 4 weeks running; fewer, nothing', () {
      final list = pickList(
        around: const {
          'hao': ServingAround(weeksRunning: 6),
          'an': ServingAround(weeksRunning: 3),
        },
      );
      expect(list.notesOf('小豪')!.weeksRunning, 6);
      expect(list.notesOf('安安'), isNull);
    });
  });

  group('還沒填不能服事的日子', () {
    test('those on the duty\'s list who have not, in its order; nobody else; not while searching', () {
      final list = pickList(
        order: StaffOrder().withRanking('司琴', ['雨晴', '美玉', '小豪', '安安']),
        notFilled: const {'mei', 'yu', 'lin'},
      );
      expect(list.notFilled, ['雨晴', '美玉'], reason: '林恩 is not on the list');
      list.query = '美';
      expect(list.notFilled, isEmpty);
      expect(pickList().notFilled, isEmpty);
    });
  });

  group('a duty of one', () {
    test('a tap puts them there in place of whoever was, and is done', () {
      final list = pickList(
        duty: const Duty(role: '司琴', people: ['美玉'], uids: {'美玉': 'mei'}),
        onePerson: true,
      );
      expect(list.several, isFalse);
      expect(list.tap(row(list, '小豪')), isTrue);
      expect(list.people, ['小豪']);
    });

    test('「選多位」 ticks several', () {
      final list = pickList(onePerson: true)..pickSeveral();
      expect(list.tap(row(list, '小豪')), isFalse);
      expect(list.tap(row(list, '美玉')), isFalse);
      expect(list.people, ['小豪', '美玉']);
      expect(list.several, isTrue);
    });

    test('「選一位」 after several keeps the first only, and a tap is done again', () {
      final list = pickList(onePerson: true)..pickSeveral();
      list.tap(row(list, '小豪'));
      list.tap(row(list, '美玉'));
      list.pickOne();
      expect(list.several, isFalse);
      expect(list.people, ['小豪']);
      expect(list.tap(row(list, '美玉')), isTrue);
      expect(list.people, ['美玉']);
    });

    test('「選一位」 puts the others off: a 新增同工, a one-time name, and a name put on the list', () {
      final list = pickList(onePerson: true, rights: const DutyRights(addsStaff: true))..pickSeveral();
      list.tap(row(list, '小豪'));
      list.query = '林恩x';
      list.useTyped(asStaff: true);
      list.query = '陳';
      list.useTyped();
      list.query = '';
      list.tap(row(list, '美玉'));
      expect(list.newStaff, {'林恩x'});
      expect(list.guestNames, {'陳'});
      list.pickOne();
      expect(list.people, ['小豪']);
      expect(list.guestNames, isEmpty);
      expect(list.newStaff, isEmpty);
      expect(list.putOnList.map((m) => m.name), isNot(contains('美玉')));
      // Typed again as a one-time name, it is not a 新增同工 left over from before.
      list.pickSeveral();
      list.query = '林恩x';
      list.useTyped();
      expect(list.guestNames, {'林恩x'});
      expect(list.newStaff, isEmpty);
    });

    test('a duty of several, or a duty of one with two already, opens on several', () {
      expect(pickList().several, isTrue);
      final two = pickList(
        duty: const Duty(role: '司琴', people: ['美玉', '小豪'], uids: {'美玉': 'mei'}),
        onePerson: true,
      );
      expect(two.several, isTrue);
    });
  });

  group('at the end', () {
    test('和別週交換 before anything is picked; searching leaves the ⋯ as it was', () {
      final list = pickList(
        duty: const Duty(role: '司琴', people: ['美玉'], uids: {'美玉': 'mei'}),
        canSwapDay: true,
      );
      expect((list.offersSwap, list.offersLeaveEmpty, list.offersRemove), (true, true, true));
      list.query = '美';
      expect((list.offersSwap, list.offersLeaveEmpty, list.offersRemove), (true, true, true));
      list.query = '';
      list.tap(row(list, '小豪'));
      expect(list.offersSwap, isFalse);
    });

    test('a duty off the day: 先空著 puts it back, nothing to remove or swap', () {
      final list = pickList(roster: day(const []), canSwapDay: true);
      expect(list.offDay, isTrue);
      expect((list.offersSwap, list.offersLeaveEmpty, list.offersRemove), (false, true, false));
    });

    test('an empty cell offers 先空著, to mark it 待定; one 待定 already does not', () {
      expect(pickList().offersLeaveEmpty, isTrue);
      final held = pickList(duty: const Duty(role: '司琴', undecided: true));
      expect(held.offersLeaveEmpty, isFalse);
      held.query = '美';
      expect(held.offersLeaveEmpty, isFalse);
      held.query = '';
      held.pickSeveral();
      held.tap(row(held, '小豪'));
      expect(held.offersLeaveEmpty, isTrue, reason: 'someone picked: 先空著 takes them off again');
    });

    test('「待定」 typed is no name to arrange: 先空著 is there instead', () {
      final list = pickList(undecidedWords: const {'待定', 'TBD'});
      for (final typed in ['待定', ' tbd ']) {
        list.query = typed;
        expect(shown(list).where((r) => r.startsWith('+')), isEmpty, reason: typed);
        expect(list.offersLeaveEmpty, isTrue);
        expect(list.useTyped(), isFalse);
        expect(list.people, isEmpty);
      }
    });
  });
}
