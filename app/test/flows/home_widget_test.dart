import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/family.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/state/current_church.dart';
import 'package:martha/state/home_widget.dart';

import '../support/harness.dart';
import '../support/home_widget.dart';
import '../support/seed.dart';

// The phone's home-screen widget (#318): what the app gives it to show, and
// when that goes. The tests start on Thursday 1 October 2026.

Future<void> open(
  WidgetTester tester,
  MemoryBackend b,
  FakeHomeWidget widget, {
  List<Locale> locales = const [Locale('zh', 'TW')],
}) => pumpApp(tester, b, overrides: [homeWidgetProvider.overrideWithValue(widget)], deviceLocales: locales);

Future<void> switchTo(WidgetTester tester, String church) async {
  ProviderScope.containerOf(
    tester.element(find.byType(Scaffold).first),
    listen: false,
  ).read(selectedChurchProvider.notifier).select(church);
  await settle(tester);
}

void serve(MemoryBackend b, Day day, {String church = 'grace', List<String> duties = const ['招待']}) {
  b.rosters[church]![Roster.idFor('sunday', day)] = Roster(
    type: 'sunday',
    day: day,
    duties: [
      for (final d in duties) Duty(role: d, people: const ['李美玉'], uids: const {'李美玉': 'mei'}),
    ],
  );
  b.notify();
}

void main() {
  testWidgets('has my days ahead, each part on its own', (tester) async {
    final widget = FakeHomeWidget();
    await open(tester, seededChurch(as: staffMei), widget);
    final says = widget.says!;
    expect(says['state'], 'services');
    expect(says['zone'], 'Asia/Taipei');
    expect(says['updated'], '2026-10-01');
    expect(says['message'], '接下來沒有你的服事', reason: 'for once they are all past');
    expect(says['stale'], {'message': '打開 App 更新服事', 'note': '上次更新：10月1日'});
    expect(says['church'], {'id': 'grace', 'name': null}, reason: 'in one church, its name says nothing');
    expect(says['text'], {
      'today': '今天',
      'tomorrow': '明天',
      'inDays': '{days} 天後',
      'separator': '、',
      'moreDuties': '{names}等 {count} 項',
      'otherDuties': '另有 {count} 項',
    });
    expect(widget.services, [
      {
        'title': '主日崇拜',
        'duties': ['司琴', '招待'],
        'who': null,
        'link': 'https://marthasit-dev.web.app/c/grace?to=%2Frosters%2Fsunday%2F2026-10-04',
        'days': [
          {'day': '2026-10-04', 'month': '10月', 'weekday': '週日', 'date': '10月4日 週日', 'short': '10/4'},
        ],
      },
      {
        'title': '主日崇拜',
        'duties': ['招待'],
        'who': null,
        'link': 'https://marthasit-dev.web.app/c/grace?to=%2Frosters%2Fsunday%2F2026-10-11',
        'days': [
          {'day': '2026-10-11', 'month': '10月', 'weekday': '週日', 'date': '10月11日 週日', 'short': '10/11'},
        ],
      },
    ]);
  });

  testWidgets('follows a change, and is not told the same twice', (tester) async {
    final b = seededChurch(as: staffMei);
    final widget = FakeHomeWidget();
    await open(tester, b, widget);
    final before = widget.told.length;
    b.notify();
    await settle(tester);
    expect(widget.told, hasLength(before));
    serve(b, Day(2026, 10, 4), duties: ['司會']);
    await settle(tester);
    expect(widget.services.first['duties'], ['司會']);

    // Opened again with nothing new: the widget has it already.
    final again = FakeHomeWidget(data: widget.data);
    await tester.pumpWidget(const SizedBox());
    await open(tester, b, again);
    expect(again.told, isEmpty);
  });

  testWidgets('has enough days for two weeks unopened, and three more, not the whole year', (tester) async {
    final b = seededChurch(as: staffMei);
    for (var day = Day(2026, 10, 18); day.isBefore(Day(2026, 12, 31)); day = day.addDays(7)) {
      serve(b, day);
    }
    final widget = FakeHomeWidget();
    await open(tester, b, widget);
    expect(
      [for (final s in widget.services) (s['days'] as List).single['day']],
      [
        '2026-10-04', '2026-10-11', // within the two weeks, to 15 October
        '2026-10-18', '2026-10-25', '2026-11-01',
      ],
    );
  });

  testWidgets('names my family, and opens an event on its page, a day of it at a time', (tester) async {
    final b = seededChurch(as: staffMei);
    b.households['grace'] = {
      'h': const Household(id: 'h', people: ['mei', 'hao'], names: {'mei': '李美玉', 'hao': '陳志豪'}),
    };
    b.rosters['grace']!['ev_camp'] = Roster(
      type: '',
      day: Day(2026, 9, 30),
      duties: const [
        Duty(role: '報到', people: ['李美玉'], uids: {'李美玉': 'mei'}),
      ],
      forEvent: RosterEvent(eventId: 'camp', title: '秋季退修會', lastDay: Day(2026, 10, 2)),
    );
    final widget = FakeHomeWidget();
    await open(tester, b, widget);
    final [camp, mine, his, ...] = widget.services;
    expect(camp['title'], '秋季退修會');
    expect(camp['link'], endsWith('/c/grace?to=%2Frosters%2Fevent%2Fcamp'));
    expect([for (final d in camp['days'] as List) d['day']], ['2026-10-01', '2026-10-02']);
    expect((mine['who'], his['who']), (null, '陳志豪'));
    expect(his['duties'], ['招待']);
  });

  testWidgets('is in the language of the app', (tester) async {
    final widget = FakeHomeWidget();
    await open(tester, seededChurch(as: staffMei), widget, locales: const [Locale('en', 'US')]);
    expect(widget.says!['text']['inDays'], 'In {days} days');
    expect(widget.says!['text']['moreDuties'], '{names} + {others} more');
    expect((widget.services.first['days'] as List).single, {
      'day': '2026-10-04',
      'month': 'Oct',
      'weekday': 'Sun',
      'date': 'Sun, Oct 4',
      'short': '10/4',
    });
  });

  testWidgets('nothing of mine ahead', (tester) async {
    final widget = FakeHomeWidget();
    await open(tester, seededChurch(as: john), widget);
    expect(widget.says!['state'], 'services');
    expect(widget.services, isEmpty);
  });

  testWidgets('signed out, my days are gone from it', (tester) async {
    final b = seededChurch(as: staffMei);
    final widget = FakeHomeWidget();
    await open(tester, b, widget);
    expect(widget.services, isNotEmpty);
    await b.auth.signOut();
    await settle(tester);
    expect(widget.says, {'state': 'signedOut', 'message': '登入後查看你的服事'});
  });

  testWidgets('out of my only church, so are they', (tester) async {
    final b = seededChurch(as: staffMei);
    final widget = FakeHomeWidget();
    await open(tester, b, widget);
    b.members['grace']!.remove('mei');
    b.notify();
    await settle(tester);
    expect(widget.says, {'state': 'noChurch', 'message': '打開 App 加入教會'});
  });

  testWidgets('the church closed, it is cleared', (tester) async {
    final b = seededChurch(as: staffMei);
    final widget = FakeHomeWidget();
    await open(tester, b, widget);
    b.churches['grace'] = b.churches['grace']!.copyWith(status: ChurchStatus.suspended);
    b.notify();
    await settle(tester);
    expect(widget.says, isNull);
  });

  testWidgets('goes to the other church with the app, by name, never one church under the other', (tester) async {
    final b = MemoryBackend(clock: testClock);
    seededChurch(id: 'north', as: staffMei, into: b);
    seededChurch(as: staffMei, into: b);
    b.rosters['north']!.clear();
    serve(b, Day(2026, 10, 18), church: 'north');
    final widget = FakeHomeWidget();
    await open(tester, b, widget);
    await switchTo(tester, 'grace');
    expect(widget.says!['church'], {'id': 'grace', 'name': '恩典堂'});
    widget.told.clear();
    await switchTo(tester, 'north');
    expect(widget.says!['church']['id'], 'north');
    expect((widget.services.single['days'] as List).single['day'], '2026-10-18');
    for (final told in widget.told) {
      expect(told, isNot(contains('/c/grace')));
      expect(told, isNot(contains('2026-10-04')));
    }
  });

  testWidgets('another church than the one it has, not read yet: cleared meanwhile', (tester) async {
    final widget = FakeHomeWidget(data: '{"state":"services","church":{"id":"left","name":null},"services":[]}');
    await open(tester, seededChurch(as: staffMei), widget);
    expect(widget.says!['church']['id'], 'grace');
  });

  testWidgets('the next day, it is as of that day', (tester) async {
    var now = testNow;
    final b = seededChurch(as: staffMei, clock: () => now);
    final widget = FakeHomeWidget();
    await open(tester, b, widget);
    now = now.add(const Duration(days: 4));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(widget.says!['updated'], '2026-10-05');
    expect((widget.services.first['days'] as List).single['day'], '2026-10-11');
  });

  testWidgets('a store version without one is told nothing', (tester) async {
    final widget = FakeHomeWidget(there: false);
    await open(tester, seededChurch(as: staffMei), widget);
    expect(find.text('我接下來的服事'), findsOneWidget);
    expect(widget.told, isEmpty);
  });

  testWidgets('refused, the app goes on, and it is told again with the next change', (tester) async {
    final b = seededChurch(as: staffMei);
    final widget = FakeHomeWidget()..broken = true;
    await open(tester, b, widget);
    expect(find.text('我接下來的服事'), findsOneWidget);
    expect(widget.told, isNotEmpty);
    widget.broken = false;
    b.notify();
    await b.auth.signOut();
    await settle(tester);
    expect(widget.says!['state'], 'signedOut');
  });
}
