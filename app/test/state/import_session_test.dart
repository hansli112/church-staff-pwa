import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/photo_events.dart';
import 'package:martha/domain/roster_import.dart';
import 'package:martha/state/import_session.dart';
import 'package:martha/state/providers.dart';
import 'package:martha/state/session.dart';

import '../support/harness.dart';
import '../support/seed.dart';

final _rows = [
  {
    'date': '2026-10-11',
    'duties': [
      {
        'role': '司琴',
        'people': ['李美玉'],
      },
    ],
  },
];

Future<ProviderContainer> opened(MemoryBackend b) async {
  final container = ProviderContainer(overrides: await testOverrides(b));
  addTearDown(container.dispose);
  container.listen(appStageProvider, (_, _) {});
  container.listen(importPlanProvider('sunday'), (_, _) {});
  container.listen(importEventsProvider('sunday'), (_, _) {});
  await pumpEventQueue();
  return container;
}

ImportSession session(ProviderContainer c) => c.read(importSessionProvider('sunday').notifier);

ImportPlan plan(ProviderContainer c) => c.read(importPlanProvider('sunday'))!;

void main() {
  test('loaded rows are planned against the rosters as they are now, and planned again when one changes', () async {
    final b = seededChurch();
    final c = await opened(b);
    expect(c.read(importPlanProvider('sunday')), isNull, reason: 'nothing loaded yet');
    session(c).load(_rows);
    expect(plan(c).changes.values.single.before, savedDay(b, 11));

    final day = savedDay(b, 11);
    final newer = day.copyWith(events: const [EventTag(name: '聖餐', color: 0)]);
    b.rosters['grace']![day.id] = newer;
    b.notify();
    await pumpEventQueue();
    expect(plan(c).changes.values.single.before, newer);
  });

  test('a kept change is left as saved, still listed, and loading new rows forgets it', () async {
    final b = seededChurch();
    final c = await opened(b);
    session(c).load(_rows);
    final item = ImportItem(Day(2026, 10, 11), ImportItemKind.duty, '司琴');
    session(c).setKept([item], kept: true);
    expect(plan(c).changes, isEmpty);
    expect(plan(c).proposed, hasLength(1), reason: 'still listed, to tick again');
    session(c).setKept([item], kept: false);
    expect(plan(c).changes, hasLength(1));
    session(c).setKept([item], kept: true);
    session(c).load(_rows);
    expect(c.read(importSessionProvider('sunday')).keep, isEmpty);
  });

  test('a kept item follows its row when the date is edited', () async {
    final b = seededChurch();
    final c = await opened(b);
    session(c).load(_rows);
    session(c).setKept([ImportItem(Day(2026, 10, 11), ImportItemKind.duty, '司琴')], kept: true);
    session(c).setDate(0, Day(2026, 10, 18));
    expect(c.read(importSessionProvider('sunday')).keep, {ImportItem(Day(2026, 10, 18), ImportItemKind.duty, '司琴')});
  });

  test('switching account drops the draft and says so', () async {
    final b = seededChurch();
    final c = await opened(b);
    session(c).load(_rows);
    b.auth.signInAs('editor@example.com', uid: 'editor', name: '林同工');
    await pumpEventQueue();
    final draft = c.read(importSessionProvider('sunday'));
    expect(draft.rows.isEmpty, isTrue);
    expect(draft.scopeChanged, isTrue);
    expect(c.read(importPlanProvider('sunday')), isNull);
    session(c).load(_rows);
    expect(c.read(importSessionProvider('sunday')).scopeChanged, isFalse, reason: 'said until new rows come');
  });

  test('photos recognized after switching account never reach the new draft', () async {
    final held = Completer<void>();
    final b = seededChurch()
      ..recognized = _rows
      ..recognizing = held.future;
    final c = await opened(b);
    final reading = session(c).recognize(const [
      PhotoInput(mimeType: 'image/jpeg', bytes: [1, 2, 3]),
    ]);
    b.auth.signInAs('editor@example.com', uid: 'editor', name: '林同工');
    await pumpEventQueue();
    held.complete();
    await reading;
    await pumpEventQueue();
    expect(c.read(importSessionProvider('sunday')).rows.isEmpty, isTrue);
  });

  test('who a name is survives editing the rows, not loading new ones', () async {
    final b = seededChurch();
    final c = await opened(b);
    session(c).load(_rows);
    session(c).choose('李美玉', const ImportPersonChoice.guest());
    session(c).setDate(0, Day(2026, 10, 18));
    expect(c.read(importSessionProvider('sunday')).people, {'李美玉': const ImportPersonChoice.guest()});
    expect(plan(c).changes.values.single.after.duties.firstWhere((d) => d.role == '司琴').uids, isEmpty);
    session(c).load(_rows);
    expect(c.read(importSessionProvider('sunday')).people, isEmpty);
  });

  test('adding a missing duty to the service plans the import again', () async {
    final b = seededChurch();
    final c = await opened(b);
    session(c).load([
      {
        'date': '2026-10-18',
        'duties': [
          {
            'role': '鼓',
            'people': ['陳志豪'],
          },
        ],
      },
    ]);
    expect(plan(c).report.unknownDuties, ['鼓']);
    await session(c).addDuty('鼓')!.done;
    await pumpEventQueue();
    expect(b.services['grace']!.byId('sunday')!.duties, contains('鼓'));
    expect(plan(c).report.unknownDuties, isEmpty);
  });

  test('applying checks the preview that was shown, not a newer one', () async {
    final b = seededChurch();
    final c = await opened(b);
    session(c).load(_rows);
    final shown = plan(c);
    final day = savedDay(b, 11);
    b.rosters['grace']![day.id] = day.copyWith(events: const [EventTag(name: '聖餐', color: 0)]);
    b.notify();
    await pumpEventQueue();
    await expectLater(
      Future<void>.sync(() => session(c).apply(shown).done),
      throwsA(isA<CloudException>().having((e) => e.code, 'code', CloudErrorCode.conflict)),
    );
    await session(c).apply(plan(c)).done;
    expect(savedDay(b, 11).duties.firstWhere((d) => d.role == '司琴').people, ['李美玉']);
  });

  group('applyShown', () {
    // 陳志豪 serves 招待 only: 司琴 for him is a duty to remember.
    final remembering = [
      {
        'date': '2026-10-18',
        'duties': [
          {
            'role': '司琴',
            'people': ['陳志豪'],
          },
        ],
      },
    ];

    MemoryBackend church({Member as = pastor, List<dynamic> events = const []}) {
      final b = seededChurch(as: as);
      b.connectCalendar('grace', calendarName: '教會行事曆');
      b.recognizedEvents = events;
      return b;
    }

    Future<void> photoAgain(ProviderContainer c) async {
      await session(c).recognize(const [
        PhotoInput(mimeType: 'image/jpeg', bytes: [1, 2, 3]),
      ]);
      await pumpEventQueue();
    }

    Future<ProviderContainer> photoLoaded(MemoryBackend b, List<dynamic> rows) async {
      b.recognized = rows;
      final c = await opened(b);
      await photoAgain(c);
      return c;
    }

    const baptism = {'title': '受洗', 'date': '2026-10-25', 'allDay': true, 'confidence': 'high'};
    List<String> titles(MemoryBackend b) => [for (final e in b.calendarEvents['grace'] ?? <CalendarEvent>[]) e.title];
    List<String> haoSunday(MemoryBackend b) => [
      for (final z in b.members['grace']!['hao']!.zones)
        if (z.serviceType == 'sunday') ...z.duties,
    ];
    List<ImportEvent> ticked(ProviderContainer c) => [
      for (final r in c.read(importEventsProvider('sunday')))
        if (r.checked) r.event,
    ];
    Future<ImportApplied> applyShown(ProviderContainer c) => session(c).applyShown(plan(c), ticked(c));
    ImportEvent notMine() => ImportEvent(title: '受洗', day: Day(2026, 10, 25), group: 'service:youth');

    test('days only: written, with an undo, and no event made', () async {
      final b = church();
      final c = await photoLoaded(b, _rows);
      final applied = await applyShown(c);
      expect(applied.outcome, ImportOutcome.daysOnly);
      expect((applied.days, applied.eventsMade), (1, 0));
      expect(applied.eventsFailed, isEmpty);
      expect(applied.undo, isNotNull);
      expect(savedDay(b, 11).duties.firstWhere((d) => d.role == '司琴').people, ['李美玉']);
      expect(titles(b), isEmpty);
    });

    test('days and events: the events are made once the days are written', () async {
      final b = church(events: const [baptism]);
      final c = await photoLoaded(b, _rows);
      final applied = await applyShown(c);
      expect(applied.outcome, ImportOutcome.daysAndEvents);
      expect((applied.days, applied.eventsMade), (1, 1));
      expect(titles(b), ['受洗']);
    });

    test('gone to another church while the events are made: the rest are not made there', () async {
      final b = church(
        events: const [
          baptism,
          {'title': '野餐', 'date': '2026-10-26', 'allDay': true, 'confidence': 'high'},
        ],
      );
      seededChurch(id: 'north', into: b);
      final c = await photoLoaded(b, _rows);
      final held = b.calendarSaveHeld = Completer<void>();
      final applying = applyShown(c);
      await pumpEventQueue();
      c.read(selectedChurchProvider.notifier).select('north');
      await pumpEventQueue();
      b.calendarSaveHeld = null;
      held.complete();
      final applied = await applying;
      expect(titles(b), ['受洗']);
      expect(applied.eventsFailed, ['野餐']);
      expect(b.calendarEvents['north'] ?? const [], isEmpty);
    });

    test('gone to another church while the events are made: no duty is remembered there', () async {
      final b = church(events: const [baptism]);
      seededChurch(id: 'north', into: b);
      final c = await photoLoaded(b, remembering);
      final held = b.calendarSaveHeld = Completer<void>();
      final applying = applyShown(c);
      await pumpEventQueue();
      c.read(selectedChurchProvider.notifier).select('north');
      await pumpEventQueue();
      b.calendarSaveHeld = null;
      held.complete();
      await applying;
      await pumpEventQueue();
      expect(
        [
          for (final z in b.members['north']!['hao']!.zones)
            if (z.serviceType == 'sunday') ...z.duties,
        ],
        ['招待'],
      );
    });

    test('an event made whose answer got lost is not made twice by importing the photo again', () async {
      final b = church(events: const [baptism]);
      final c = await photoLoaded(b, const []);
      b.calendarAnswerLost = true;
      final first = await applyShown(c);
      expect(first.eventsFailed, ['受洗']);
      expect(titles(b), ['受洗']);
      final again = ticked(c);
      // The page closes after an import: this is a new draft.
      c.invalidate(importSessionProvider('sunday'));
      await photoAgain(c);
      expect(ticked(c), hasLength(again.length));
      final second = await session(c).applyShown(plan(c), ticked(c));
      expect(second.eventsMade, 1);
      expect(titles(b), ['受洗']);
    });

    test('one event read three times is shown once, with the time one of them had', () async {
      final b = church(
        events: [
          baptism,
          {...baptism, 'allDay': false, 'startTime': '09:30', 'endTime': '11:00'},
          baptism,
        ],
      );
      final c = await photoLoaded(b, const []);
      final [only] = ticked(c);
      expect((only.title, only.allDay, only.startTime), ('受洗', false, (hour: 9, minute: 30)));
    });

    // Two the person made alike themselves are two events.
    Future<ProviderContainer> alike(MemoryBackend b) async {
      final c = await photoLoaded(b, const []);
      final [first, second] = [for (final d in c.read(importSessionProvider('sunday')).events) d.event];
      session(c).editCalendarEvent(1, second.copyWith(startTime: first.startTime));
      return c;
    }

    final early = {...baptism, 'allDay': false, 'startTime': '09:00'};
    final late = {...baptism, 'allDay': false, 'startTime': '10:00'};

    test('two alike but for their notes: the one not made yet is made', () async {
      final b = church(
        events: [
          {...early, 'notes': '第一梯'},
          {...late, 'notes': '第二梯'},
        ],
      );
      final c = await alike(b);
      final both = ticked(c);
      b.calendarAnswerLost = true;
      await session(c).applyShown(plan(c), [both.first]);
      await session(c).applyShown(plan(c), [both.last]);
      expect([for (final e in b.calendarEvents['grace']!) e.description], ['第一梯', '第二梯']);
    });

    test('two made alike by editing are both made', () async {
      final b = church(events: [early, late]);
      final c = await alike(b);
      b.calendarAnswerLost = true;
      await applyShown(c);
      expect(titles(b), ['受洗', '受洗']);
    });

    test('an event made, its answer lost, and deleted since: importing it again makes it', () async {
      final b = church(events: const [baptism]);
      final c = await photoLoaded(b, const []);
      b.calendarAnswerLost = true;
      final events = ticked(c);
      await session(c).applyShown(plan(c), events);
      b.calendarEvents['grace']!.clear();
      final applied = await session(c).applyShown(plan(c), events);
      expect(applied.eventsMade, 1);
      expect(titles(b), ['受洗']);
    });

    test('only events: no days are written and there is nothing to undo', () async {
      final b = church(events: const [baptism]);
      final c = await photoLoaded(b, const []);
      final shown = plan(c);
      expect(ImportSession.eventsOnly(shown, ticked(c)), isTrue);
      final applied = await session(c).applyShown(shown, ticked(c));
      expect(applied.outcome, ImportOutcome.eventsOnly);
      expect((applied.days, applied.eventsMade), (0, 1));
      expect(applied.undo, isNull, reason: 'events are not undone');
      expect(titles(b), ['受洗']);
    });

    test('only events, none made: the failed ones are named', () async {
      final b = church(as: editor, events: const [baptism]);
      final c = await photoLoaded(b, const []);
      session(c).editCalendarEvent(0, notMine());
      final applied = await applyShown(c);
      expect(applied.outcome, ImportOutcome.nothingDone);
      expect(applied.eventsFailed, ['受洗']);
      expect(titles(b), isEmpty);
    });

    test('days with every event failed are just the days; some made are both', () async {
      final b = church(
        as: editor,
        events: const [
          baptism,
          {'title': '野餐', 'date': '2026-10-26', 'allDay': true, 'confidence': 'high'},
        ],
      );
      final c = await photoLoaded(b, _rows);
      session(c).editCalendarEvent(0, notMine());
      session(c).editCalendarEvent(1, ImportEvent(title: '野餐', day: Day(2026, 10, 26), group: 'service:sunday'));
      var applied = await applyShown(c);
      expect(applied.outcome, ImportOutcome.daysAndEvents);
      expect(applied.eventsMade, 1);
      expect(applied.eventsFailed, ['受洗']);
      expect(titles(b), ['野餐']);

      final c2 = await photoLoaded(church(as: editor, events: const [baptism]), _rows);
      session(c2).editCalendarEvent(0, notMine());
      applied = await applyShown(c2);
      expect(applied.outcome, ImportOutcome.daysOnly);
      expect(applied.eventsFailed, ['受洗']);
    });

    test('an admin has the duties scheduled for remembered, and undo takes them back with the days', () async {
      final b = church();
      final c = await photoLoaded(b, remembering);
      final applied = await applyShown(c);
      await pumpEventQueue();
      expect(haoSunday(b), containsAll(['司琴', '招待']));
      await applied.undo!();
      await pumpEventQueue();
      expect(haoSunday(b), ['招待']);
    });

    test('someone who may not change the service settings remembers nothing', () async {
      final b = church(as: editor);
      final c = await photoLoaded(b, remembering);
      await applyShown(c);
      await pumpEventQueue();
      expect(haoSunday(b), ['招待']);
    });

    test('rosters changed since the preview: a conflict, and no event made', () async {
      final b = church(events: const [baptism]);
      final c = await photoLoaded(b, _rows);
      final shown = plan(c);
      final day = savedDay(b, 11);
      b.rosters['grace']![day.id] = day.copyWith(events: const [EventTag(name: '聖餐', color: 0)]);
      b.notify();
      await pumpEventQueue();
      await expectLater(
        session(c).applyShown(shown, ticked(c)),
        throwsA(isA<CloudException>().having((e) => e.code, 'code', CloudErrorCode.conflict)),
      );
      expect(titles(b), isEmpty, reason: 'events wait for the days');
    });
  });

  group('a draft left', () {
    ImportDraft again(ProviderContainer c) => c.read(importSessionProvider('sunday'));

    /// A container nobody watches the import from, as after leaving its page.
    Future<ProviderContainer> left(MemoryBackend b) async {
      final c = ProviderContainer(overrides: await testOverrides(b));
      addTearDown(c.dispose);
      // The app root, which says when an account or church is left.
      c.listen(sessionEffectsProvider, (_, _) {});
      c.listen(appStageProvider, (_, _) {});
      await pumpEventQueue();
      final page = c.listen(importSessionProvider('sunday'), (_, _) {});
      session(c).load(_rows);
      page.close();
      await pumpEventQueue();
      return c;
    }

    test('stays, pasted rows too, until it is imported', () async {
      final c = await left(seededChurch());
      expect(again(c).hasDraft, isTrue);
      session(c).finish();
      await pumpEventQueue();
      expect(again(c).hasDraft, isFalse);
    });

    test('is gone once signed out, also for the same account signing in again', () async {
      final b = seededChurch(as: editor);
      final c = await left(b);
      await b.auth.signOut();
      await pumpEventQueue();
      b.auth.signInAs('editor@example.com', uid: editor.uid, name: editor.name);
      await pumpEventQueue();
      expect(again(c).hasDraft, isFalse);
    });

    test('is gone once another church is opened, also back in the first', () async {
      final b = seededChurch(as: editor);
      b.addChurch('另一間教會', id: 'other');
      b.addMember('other', editor);
      final c = await left(b);
      c.read(selectedChurchProvider.notifier).select('other');
      await pumpEventQueue();
      c.read(selectedChurchProvider.notifier).select('grace');
      await pumpEventQueue();
      expect(again(c).hasDraft, isFalse);
    });
  });

  group('a duty the service lacks', () {
    final unknown = [
      for (final date in ['2026-10-11', '2026-10-18'])
        {
          'date': date,
          'duties': [
            {
              'role': '招待組',
              'people': ['李美玉'],
            },
          ],
        },
    ];

    List<String> roles(ProviderContainer c) => [
      for (final row in c.read(importSessionProvider('sunday')).effective.items) row.duties!.single.role!,
    ];

    test('answered once it is that one on every day, the answer changed or taken back', () async {
      final c = await opened(seededChurch());
      session(c).load(unknown);
      final answered = session(c).answerDuty('招待組', '招待');
      expect(answered.days, 2);
      expect(roles(c), ['招待', '招待']);
      expect(plan(c).report.unknownDuties, isEmpty);
      session(c).answerDuty('招待組', '司琴');
      expect(roles(c), ['司琴', '司琴']);
      await expectLater(answered.undo(), throwsA(isA<CloudException>()), reason: 'answered again since');
      final again = session(c).answerDuty('招待組', '招待');
      await again.undo();
      expect(roles(c), ['司琴', '司琴']);
    });

    test('a day edited after the answer is edited as it shows', () async {
      final c = await opened(seededChurch());
      session(c).load(unknown);
      session(c).answerDuty('招待組', '招待');
      session(c).putDuty(0, 0, role: '招待', people: const ['陳志豪']);
      expect(plan(c).changes.values.first.after.duties.firstWhere((d) => d.role == '招待').people, ['陳志豪']);
      expect(roles(c), ['招待', '招待']);
    });
  });

  group('an answer and what was done since', () {
    Map<String, Object> day(int day, Map<String, List<String>> duties) => {
      'date': '2026-10-$day',
      'duties': [
        for (final MapEntry(:key, :value) in duties.entries) {'role': key, 'people': value},
      ],
    };
    // 10/11 is saved with 王牧師 on 司會, nobody on 司琴, 李美玉 on 招待.
    final rows = [
      day(11, {
        '司會': ['陳志豪'],
        '招待組': ['吳小芬'],
      }),
      day(18, {
        '招待組': ['吳小芬'],
      }),
    ];
    final merged = [
      day(11, {
        '招待': ['陳志豪'],
        '招待組': ['吳小芬'],
      }),
    ];

    /// Who [role] would be on the [date] of October, as imported.
    List<String>? written(ProviderContainer c, int date, String role) => plan(c).rosters
        .where((r) => r.day == Day(2026, 10, date))
        .firstOrNull
        ?.duties
        .where((d) => d.role == role)
        .firstOrNull
        ?.people;

    ImportItem item(int date, String role) => ImportItem(Day(2026, 10, date), ImportItemKind.duty, role);

    Future<ProviderContainer> loaded(List<Object> rows) async {
      final c = await opened(seededChurch());
      session(c).load(rows);
      return c;
    }

    test('a day edited, then answered again: every day follows', () async {
      final c = await loaded(rows);
      session(c).answerDuty('招待組', '招待');
      session(c).putDuty(0, 0, role: '司會', people: const ['王牧師']);
      session(c).answerDuty('招待組', '司琴');
      expect(written(c, 11, '司琴'), ['吳小芬']);
      expect(written(c, 11, '招待'), ['李美玉'], reason: 'as saved');
      expect(written(c, 18, '司琴'), ['吳小芬']);
    });

    test('a day edited, then the answer taken back: the sheet is as written', () async {
      final c = await loaded(rows);
      final answered = session(c).answerDuty('招待組', '招待');
      session(c).putDuty(0, 0, role: '司會', people: const ['王牧師']);
      await answered.undo();
      expect(plan(c).report.unknownDuties, {'招待組'});
      expect(written(c, 11, '招待組'), ['吳小芬']);
      expect(written(c, 11, '招待'), ['李美玉'], reason: 'as saved');
    });

    test('two made one and edited: each keeps its own again when answered apart', () async {
      final c = await loaded(merged);
      session(c).answerDuty('招待組', '招待');
      session(c).putDuty(0, 0, role: '招待', people: const ['陳志豪', '吳小芬', '林同工']);
      expect(written(c, 11, '招待'), unorderedEquals(['陳志豪', '吳小芬', '林同工']));
      session(c).answerDuty('招待組', '司琴');
      expect(written(c, 11, '招待'), ['陳志豪', '林同工']);
      expect(written(c, 11, '司琴'), ['吳小芬']);
    });

    test('two made one, a name taken off: off the one that had it', () async {
      final c = await loaded(merged);
      session(c).answerDuty('招待組', '招待');
      session(c).putDuty(0, 0, role: '招待', people: const ['陳志豪']);
      session(c).answerDuty('招待組', '司琴');
      expect(written(c, 11, '招待'), ['陳志豪']);
      expect(written(c, 11, '司琴'), isEmpty, reason: 'as saved: nothing of the sheet is left for it');
    });

    test('two made one, taken off: both gone', () async {
      final c = await loaded(merged);
      session(c).answerDuty('招待組', '招待');
      session(c).removeDuty(0, 0);
      expect(c.read(importSessionProvider('sunday')).rows.items.single.duties, isEmpty);
    });

    test('an unticked duty taken off takes its unticking with it', () async {
      final c = await loaded([
        day(11, {
          '招待': ['陳志豪'],
          '招待組': ['吳小芬'],
          '司琴': ['林同工'],
        }),
      ]);
      session(c).answerDuty('招待組', '招待');
      session(c).setKept([item(11, '招待')], kept: true);
      session(c).putDuty(0, 0, role: '招待', people: const ['陳志豪']);
      session(c).answerDuty('招待組', '司琴');
      expect(written(c, 11, '司琴'), ['林同工']);
      expect(written(c, 11, '招待'), ['李美玉'], reason: 'still unticked');
    });

    test('an unticked duty renamed in the JSON stays unticked, under its new name', () async {
      final c = await loaded(rows);
      session(c).answerDuty('招待組', '招待');
      session(c).setKept([item(11, '招待')], kept: true);
      final json = c.read(importSessionProvider('sunday')).rows.toJson();
      (((json.first as Map)['duties'] as List)[1] as Map)['role'] = '招待';
      session(c).edit(json);
      session(c).answerDuty('招待組', '司會');
      expect(written(c, 11, '招待'), ['李美玉'], reason: 'still unticked');
      expect(written(c, 11, '司會'), ['陳志豪'], reason: 'never unticked');
    });

    test('unticked stays with what the sheet wrote, whatever it is answered next', () async {
      final c = await loaded(rows);
      session(c).setKept([item(11, '司會')], kept: true);
      session(c).answerDuty('招待組', '司會');
      session(c).answerDuty('招待組', '司琴');
      expect(written(c, 11, '司會'), ['王牧師'], reason: 'still unticked');
      expect(written(c, 11, '司琴'), ['吳小芬']);
    });

    test('unticked under an answer stays unticked when the duty is added instead', () async {
      final c = await loaded(rows);
      session(c).answerDuty('招待組', '招待');
      session(c).setKept([item(11, '招待')], kept: true);
      await session(c).addDuty('招待組')!.done;
      await pumpEventQueue();
      expect(written(c, 11, '招待組'), isNot(['吳小芬']));
      expect(written(c, 18, '招待組'), ['吳小芬']);
    });

    test('復原 of the answer leaves what was unticked since', () async {
      final c = await loaded(rows);
      final answered = session(c).answerDuty('招待組', '招待');
      session(c).setKept([item(11, '司會')], kept: true);
      await answered.undo();
      expect(written(c, 11, '司會'), ['王牧師']);
    });

    test('two unticked as one are both written or both not', () async {
      final c = await loaded(merged);
      session(c).setKept([item(11, '招待')], kept: true);
      session(c).answerDuty('招待組', '招待');
      expect(written(c, 11, '招待'), anyOf(isNull, ['李美玉']), reason: 'shown unticked, so not written');
      session(c).setKept([item(11, '招待')], kept: false);
      expect(written(c, 11, '招待'), ['陳志豪', '吳小芬']);
    });
  });

  test('an answered duty gone from the service is answered again, from what the sheet wrote', () async {
    final b = seededChurch();
    final c = await opened(b);
    session(c).load([
      {
        'date': '2026-10-11',
        'duties': [
          {
            'role': '招待組',
            'people': ['吳小芬'],
          },
        ],
      },
    ]);
    session(c).answerDuty('招待組', '招待');
    b.setServices('grace', [
      sundayService.copyWith(duties: ['司會', '司琴']),
    ]);
    await pumpEventQueue();
    expect(plan(c).report.unknownDuties, {'招待'});
    session(c).answerDuty('招待', '司琴');
    expect(plan(c).report.unknownDuties, isEmpty);
    expect(c.read(importSessionProvider('sunday')).effective.items.single.duties!.single.role, '司琴');
  });

  test('a draft gone on with after my rights shrank holds only what I still arrange', () async {
    final b = seededChurch(as: editor);
    final c = ProviderContainer(overrides: await testOverrides(b));
    addTearDown(c.dispose);
    c.listen(appStageProvider, (_, _) {});
    await pumpEventQueue();
    var page = c.listen(importPlanProvider('sunday'), (_, _) {});
    await pumpEventQueue();
    session(c).load([
      {
        'date': '2026-10-11',
        'duties': [
          {
            'role': '司會',
            'people': ['陳志豪'],
          },
          {
            'role': '招待',
            'people': ['陳志豪'],
          },
        ],
      },
    ]);
    page.close();
    await pumpEventQueue();
    b.addMember(
      'grace',
      const Member(uid: 'editor', name: '林同工').withIdentities(const [DutyLead('sunday', '招待')]),
    );
    await pumpEventQueue();
    page = c.listen(importPlanProvider('sunday'), (_, _) {});
    await pumpEventQueue();
    final draft = c.read(importSessionProvider('sunday'));
    expect([for (final d in draft.rows.items.single.duties!) d.role], ['招待']);
    expect(plan(c).rosters.single.duties.firstWhere((d) => d.role == '司會').people, ['王牧師']);
  });

  test('a write that lands after other rows were loaded leaves them to be imported', () async {
    final b = seededChurch();
    final c = await opened(b);
    session(c).load(_rows);
    b.writeHeld = Completer();
    final applying = session(c).applyShown(plan(c), const []);
    session(c).load(_rows);
    b.writeHeld!.complete();
    await applying;
    expect(c.read(importSessionProvider('sunday')).hasDraft, isTrue);
  });

  group('a duty not imported', () {
    final rows = [
      {
        'date': '2026-10-11',
        'duties': [
          {
            'role': '備註',
            'people': ['聖餐'],
          },
          {
            'role': '招待組',
            'people': ['吳小芬'],
          },
          {
            'role': '司會',
            'people': ['陳志豪'],
          },
        ],
      },
    ];

    List<String> roles(ProviderContainer c) => [
      for (final d in c.read(importSessionProvider('sunday')).effective.items.single.duties!) d.role!,
    ];

    Future<ProviderContainer> skipped() async {
      final c = await opened(seededChurch());
      session(c).load(rows);
      session(c).answerDuty('招待組', '招待');
      session(c).setKept([ImportItem(Day(2026, 10, 11), ImportItemKind.duty, '司會')], kept: true);
      session(c).answerDuty('備註', notImported);
      return c;
    }

    test('leaves other answers and unticks alone, also once the day is edited and it is picked again', () async {
      final c = await skipped();
      expect(roles(c), ['招待', '司會']);
      session(c).putDuty(0, 0, role: '招待', people: const ['林同工']);
      expect(roles(c), ['招待', '司會']);
      expect(c.read(importSessionProvider('sunday')).rows.items.single.duties!.first.names, ['聖餐']);
      session(c).answerDuty('備註', '司琴');
      expect(roles(c), ['司琴', '招待', '司會']);
      final day = plan(c).rosters.single;
      expect(day.duties.firstWhere((d) => d.role == '招待').people, ['林同工']);
      expect(day.duties.firstWhere((d) => d.role == '司會').people, ['王牧師'], reason: 'still unticked');
    });

    test('a duty put on by that name is asked about again, not hidden', () async {
      final c = await skipped();
      session(c).putDuty(0, null, role: '備註', people: const ['林同工']);
      expect(plan(c).report.unknownDuties, {'備註'});
    });

    /// 備註 not imported on a day with nothing else answered.
    Future<ProviderContainer> alone() async {
      final c = await opened(seededChurch());
      session(c).load([
        {
          'date': '2026-10-11',
          'duties': [
            {
              'role': '備註',
              'people': ['聖餐'],
            },
            {
              'role': '司琴',
              'people': ['李美玉'],
            },
          ],
        },
      ]);
      session(c).setKept([ImportItem(Day(2026, 10, 11), ImportItemKind.duty, '備註')], kept: true);
      session(c).answerDuty('備註', notImported);
      return c;
    }

    List<(String, List<String>)> onSheet(ProviderContainer c) => [
      for (final d in c.read(importSessionProvider('sunday')).rows.items.single.duties!) (d.role!, d.names),
    ];

    test('added by hand, it takes the place of the one left out', () async {
      final c = await alone();
      session(c).putDuty(0, null, role: '備註', people: const ['林同工']);
      expect(plan(c).report.badRows, isEmpty);
      expect([for (final (role, _) in onSheet(c)) role], ['司琴', '備註']);
      expect(plan(c).rosters.single.duties.firstWhere((d) => d.role == '備註').people, ['林同工']);
    });

    test('another renamed to it takes the place of the one left out', () async {
      final c = await alone();
      session(c).putDuty(0, 0, role: '備註', people: const ['李美玉']);
      expect(plan(c).report.badRows, isEmpty);
      expect([for (final (role, _) in onSheet(c)) role], ['備註']);
      expect(plan(c).rosters.single.duties.firstWhere((d) => d.role == '備註').people, ['李美玉']);
    });

    test('a name left blank in the JSON is not taken for one left out', () async {
      final c = await alone();
      List<dynamic> renamed(String from, String to) {
        final json = c.read(importSessionProvider('sunday')).rows.toJson();
        for (final d in (json.single as Map)['duties'] as List) {
          if ((d as Map)['role'] == from) d['role'] = to;
        }
        return json;
      }

      session(c).edit(renamed('司琴', ''));
      // Named again on its day: 備註, the only one hidden, is effective none.
      session(c).putDuty(0, 0, role: '司琴', people: const ['李美玉']);
      expect(plan(c).rosters.single.duties.firstWhere((d) => d.role == '司琴').people, ['李美玉']);
    });

    test('the date changed in the JSON, what was unticked goes with it', () async {
      final c = await opened(seededChurch());
      session(c).load(_rows);
      session(c).setKept([ImportItem(Day(2026, 10, 11), ImportItemKind.duty, '司琴')], kept: true);
      final json = c.read(importSessionProvider('sunday')).rows.toJson();
      (json.single as Map)['date'] = '2026-10-18';
      session(c).edit(json);
      expect(c.read(importSessionProvider('sunday')).keep, {ImportItem(Day(2026, 10, 18), ImportItemKind.duty, '司琴')});
    });

    test('a saved day with nothing else is not written', () async {
      final c = await opened(seededChurch());
      session(c).load([
        {
          'date': '2026-10-11',
          'duties': [
            {
              'role': '備註',
              'people': ['聖餐'],
            },
          ],
        },
      ]);
      session(c).answerDuty('備註', notImported);
      expect(plan(c).rosters, isEmpty);
      expect(plan(c).report.unresolved, isEmpty);
    });
  });

  group('dates changed together in the JSON', () {
    Map<String, Object> day(int day, String role, String name) => {
      'date': '2026-10-$day',
      'duties': [
        {
          'role': role,
          'people': [name],
        },
      ],
    };

    ImportItem item(int date, String role) => ImportItem(Day(2026, 10, date), ImportItemKind.duty, role);

    /// 10/11 and 10/18 with [unticked] kept, then dated [first] and [second].
    Future<Set<ImportItem>> redated(ImportItem unticked, int first, int second) async {
      final c = await opened(seededChurch());
      session(c).load([day(11, '司琴', '李美玉'), day(18, '招待', '陳志豪')]);
      session(c).setKept([unticked], kept: true);
      final json = c.read(importSessionProvider('sunday')).rows.toJson();
      (json[0] as Map)['date'] = '2026-10-$first';
      (json[1] as Map)['date'] = '2026-10-$second';
      session(c).edit(json);
      return c.read(importSessionProvider('sunday')).keep;
    }

    test('a week later: the first day\'s unticking goes along', () async {
      expect(await redated(item(11, '司琴'), 18, 25), {item(18, '司琴')});
    });

    test('a week later: the second day\'s unticking goes along', () async {
      expect(await redated(item(18, '招待'), 18, 25), {item(25, '招待')});
    });

    test('the two swapped: each unticking goes along', () async {
      expect(await redated(item(11, '司琴'), 18, 11), {item(18, '司琴')});
    });
  });

  group('editing a row', () {
    test('a date picked is the day the row is for', () async {
      final c = await opened(seededChurch());
      session(c).load(_rows);
      session(c).setDate(0, Day(2026, 10, 18));
      expect((c.read(importSessionProvider('sunday')).rows.toJson().single as Map)['date'], '2026-10-18');
      expect(plan(c).changes.keys.single, contains('2026-10-18'));
    });

    test('a duty is added, changed and taken away; its people trimmed, blank lines left out', () async {
      final c = await opened(seededChurch());
      session(c).load(_rows);
      session(c).putDuty(0, null, role: ' 招待 ', people: const ['陳志豪', '  ', ' 李美玉 ']);
      session(c).putDuty(0, 0, role: '司琴', people: const ['王小明']);
      expect((c.read(importSessionProvider('sunday')).rows.toJson().single as Map)['duties'], [
        {
          'role': '司琴',
          'people': ['王小明'],
        },
        {
          'role': '招待',
          'people': ['陳志豪', '李美玉'],
        },
      ]);
      session(c).removeDuty(0, 0);
      expect(
        ((c.read(importSessionProvider('sunday')).rows.toJson().single as Map)['duties'] as List).single['role'],
        '招待',
      );
    });

    test('a 特別活動 is added with its color, changed and taken away', () async {
      final c = await opened(seededChurch());
      session(c).load(_rows);
      session(c).putEvent(0, null, name: ' 聖餐 ', color: 2);
      session(c).putEvent(0, 0, name: '浸禮', color: 4);
      session(c).putEvent(0, null, name: '愛宴', color: 1);
      expect((c.read(importSessionProvider('sunday')).rows.toJson().single as Map)['events'], [
        {'name': '浸禮', 'color': 4},
        {'name': '愛宴', 'color': 1},
      ]);
      session(c).removeEvent(0, 1);
      expect((c.read(importSessionProvider('sunday')).rows.toJson().single as Map)['events'], [
        {'name': '浸禮', 'color': 4},
      ]);
    });

    test('pasted JSON with a whole-number colour as a double is read as an int', () async {
      final c = await opened(seededChurch());
      session(c).paste('[{"date": "2026-10-11", "duties": [], "events": [{"name": "聖餐", "color": 4.0}]}]');
      final row = c.read(importSessionProvider('sunday')).rows.items.single;
      expect(row.events!.single.rawColor, isA<int>());
      expect(row.issues, isEmpty);
    });

    test('a row is changed as it is now, not as the sheet saw it', () async {
      final c = await opened(seededChurch());
      session(c).load(_rows);
      session(c).putEvent(0, null, name: '聖餐', color: 0);
      session(c).setDate(0, Day(2026, 10, 18));
      final row = c.read(importSessionProvider('sunday')).rows.toJson().single as Map;
      expect(row['events'], isNotEmpty, reason: 'the date kept what was added before');
      expect(row['duties'], isNotEmpty);
    });
  });
}
