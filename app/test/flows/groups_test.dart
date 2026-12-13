import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../support/harness.dart';
import '../support/seed.dart';

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await settle(tester);
}

Future<void> go(WidgetTester tester, String path) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
  await settle(tester);
}

const media = MinistrySettings(
  ministries: [Ministry(id: 'media', name: '多媒體')],
  ids: ['media'],
);

void main() {
  testWidgets('an admin makes a 事工 on 聚會與事工 by its name only; its page has its events, 負責人 and 同工 (#82)', (
    tester,
  ) async {
    final b = seededChurch();
    b.connectCalendar('grace', calendarName: '教會行事曆');
    await pumpApp(tester, b);
    await go(tester, '/me');
    await tapText(tester, '聚會與事工');
    await tester.scrollUntilVisible(find.text('新增事工'), 200, scrollable: find.byType(Scrollable).last);
    await tapText(tester, '新增事工');
    await tester.enterText(find.byType(TextField), '多媒體');
    await tapText(tester, '儲存');

    final ministry = b.ministries['grace']!.ministries.single;
    expect(ministry.name, '多媒體');
    expect(b.members['grace']!.values.expand((m) => m.leadMinistries), isEmpty, reason: 'no 負責人 asked for');
    expect(find.text('李美玉'), findsNothing, reason: 'no list of people to pick a 負責人 from');
    expect(find.text('多媒體'), findsWidgets, reason: 'its page opened');
    expect(find.text('活動'), findsOneWidget);
    expect(find.text('指派負責人'), findsOneWidget);
    expect(findShown('指派之後，負責人可以新增、修改這些活動，排它們的服事'), findsOneWidget);
    expect(find.text('服事項目'), findsNothing, reason: 'it links no duties');
    await tester.scrollUntilVisible(find.text('0 人'), 200, scrollable: find.byType(Scrollable).last);
    expect(find.text('0 人'), findsOneWidget, reason: 'its 同工, none yet');
  });

  testWidgets("a 事工's 同工 are ticked from its page, and 新增同工 adds one without an account", (tester) async {
    final b = seededChurch();
    b.ministries['grace'] = media;
    await pumpApp(tester, b);
    await go(tester, '/me/groups/ministry/media');
    await tester.scrollUntilVisible(find.text('0 人'), 200, scrollable: find.byType(Scrollable).last);
    await tapText(tester, '0 人');
    await tester.enterText(find.byType(TextField).last, '美玉');
    await settle(tester);
    await tapText(tester, '李美玉');
    await tester.enterText(find.byType(TextField).last, '王小明');
    await settle(tester);
    await tapText(tester, '新增「王小明」');
    await tapText(tester, '完成');
    expect(b.members['grace']!['mei']!.ministryStaff, {'media'});
    final added = b.pendingMembers['grace']!.values.singleWhere((p) => p.name == '王小明');
    expect(added.ministryStaff, {'media'});
    expect(added.zones, isEmpty);
  });

  testWidgets(
    "a 事工's 選同工 lists everyone at once: its 同工 first, the others below, 新增 only when the search finds nobody (#74a)",
    (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final b = seededChurch();
      b.ministries['grace'] = media;
      b.members['grace']!['hao'] = const Member(uid: 'hao', name: '陳志豪', ministryStaff: {'media'});
      await pumpApp(tester, b);
      await go(tester, '/me/groups/ministry/media');
      await tester.scrollUntilVisible(find.text('1 人'), 200, scrollable: find.byType(Scrollable).last);
      await tapText(tester, '1 人');
      final sheet = find.byType(ListView).last;
      expect(find.descendant(of: sheet, matching: find.text('多媒體的同工')), findsOneWidget);
      expect(find.descendant(of: sheet, matching: find.text('其他同工')), findsOneWidget);
      for (final name in ['陳志豪', '李美玉']) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find
              .descendant(
                of: find.descendant(of: sheet, matching: find.text(name)),
                matching: find.byType(RichText),
              )
              .first,
        );
        expect(paragraph.didExceedMaxLines, isFalse, reason: '$name is not cut at 390 wide');
      }
      expect(find.text('李美玉'), findsOneWidget, reason: 'not a 同工 yet, listed without a search');
      expect(tester.getTopLeft(find.text('陳志豪').last).dy, lessThan(tester.getTopLeft(find.text('李美玉')).dy));

      await tester.enterText(find.byType(TextField).last, '美玉');
      await settle(tester);
      expect(find.text('李美玉'), findsOneWidget);
      expect(
        find.descendant(of: find.byType(ListView).last, matching: find.text('陳志豪')),
        findsNothing,
        reason: 'the search filters both parts',
      );
      await tester.enterText(find.byType(TextField).last, '李美玉');
      await settle(tester);
      expect(find.text('新增「李美玉」'), findsNothing, reason: 'someone is named just that');

      await tester.enterText(find.byType(TextField).last, '王小明');
      await settle(tester);
      expect(find.text('新增「王小明」'), findsOneWidget);
    },
  );

  testWidgets('a name that only part-matches someone can still be added; 小組 and 事工 alike (#74a)', (tester) async {
    final b = seededChurch();
    b.ministries['grace'] = media;
    b.smallGroups['grace'] = {'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday')};
    await pumpApp(tester, b);
    for (final path in ['/me/groups/ministry/media', '/me/groups/small/joy']) {
      await go(tester, path);
      await tester.scrollUntilVisible(find.text('0 人'), 200, scrollable: find.byType(Scrollable).last);
      await tapText(tester, '0 人');
      await tester.enterText(find.byType(TextField).last, '李美');
      await settle(tester);
      expect(find.text('李美玉'), findsOneWidget, reason: 'found, and');
      expect(find.text('新增「李美」'), findsOneWidget, reason: 'nobody is named just that');
      await tester.tap(find.text('完成').last);
      await settle(tester);
    }
  });

  testWidgets('searching a 小組, ticking and unticking someone leaves the row where it is (#74a)', (tester) async {
    final b = seededChurch();
    b.smallGroups['grace'] = {'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday')};
    b.members['grace']!['hao'] = const Member(uid: 'hao', name: '陳志豪', smallGroups: {'joy'});
    await pumpApp(tester, b);
    await go(tester, '/me/groups/small/joy');
    await tester.scrollUntilVisible(find.text('1 人'), 200, scrollable: find.byType(Scrollable).last);
    await tapText(tester, '1 人');
    await tester.enterText(find.byType(TextField).last, '美');
    await settle(tester);
    final sheet = find.byType(ListView).last;
    final row = find.descendant(of: sheet, matching: find.text('李美玉'));
    final before = tester.getTopLeft(row).dy;
    await tester.tap(row);
    await settle(tester);
    expect(tester.getTopLeft(row).dy, before, reason: 'ticked');
    await tester.tap(row);
    await settle(tester);
    expect(tester.getTopLeft(row).dy, before, reason: 'unticked');
  });

  testWidgets("ticking in a 事工's 選同工 leaves each row in its part, searched or not (#74a)", (tester) async {
    final b = seededChurch();
    b.ministries['grace'] = media;
    b.members['grace']!['hao'] = const Member(uid: 'hao', name: '陳志豪', ministryStaff: {'media'});
    await pumpApp(tester, b);
    await go(tester, '/me/groups/ministry/media');
    await tester.scrollUntilVisible(find.text('1 人'), 200, scrollable: find.byType(Scrollable).last);
    await tapText(tester, '1 人');
    final sheet = find.byType(ListView).last;
    double top(String name) => tester.getTopLeft(find.descendant(of: sheet, matching: find.text(name))).dy;
    final others = top('李美玉');
    final staff = top('陳志豪');
    await tester.tap(find.descendant(of: sheet, matching: find.text('李美玉')));
    await tester.tap(find.descendant(of: sheet, matching: find.text('陳志豪')));
    await settle(tester);
    expect(top('李美玉'), others);
    expect(top('陳志豪'), staff);
    await tester.enterText(find.byType(TextField).last, '美');
    await settle(tester);
    final searched = top('李美玉');
    await tester.tap(find.descendant(of: sheet, matching: find.text('李美玉')));
    await settle(tester);
    expect(top('李美玉'), searched);
  });

  testWidgets("a 事工's 負責人 adds 同工 by name; a 小組's 小組長 too", (tester) async {
    final b = seededChurch(as: staffHao);
    b.ministries['grace'] = media;
    b.smallGroups['grace'] = {'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday')};
    b.members['grace']!['hao'] = staffHao.withIdentities(const [MinistryLead('media'), SmallGroupLead('joy')]);
    await pumpApp(tester, b);
    await go(tester, '/me/groups/ministry/media');
    await tester.scrollUntilVisible(find.text('1 人'), 200, scrollable: find.byType(Scrollable).last);
    await tapText(tester, '1 人');
    await tester.enterText(find.byType(TextField).last, '王小明');
    await settle(tester);
    await tapText(tester, '新增「王小明」');
    await tapText(tester, '完成');
    expect(b.members['grace']!['hao']!.ministryStaff, {'media'}, reason: 'the 負責人 stays one of its 同工');
    expect(b.pendingMembers['grace']!.values.singleWhere((p) => p.name == '王小明').ministryStaff, {'media'});

    await go(tester, '/me/groups/small/joy');
    await tester.scrollUntilVisible(find.text('1 人'), 200, scrollable: find.byType(Scrollable).last);
    await tapText(tester, '1 人');
    await tester.enterText(find.byType(TextField).last, '陳小華');
    await settle(tester);
    await tapText(tester, '新增「陳小華」');
    await tapText(tester, '完成');
    expect(b.pendingMembers['grace']!.values.singleWhere((p) => p.name == '陳小華').smallGroups, {'joy'});
  });

  testWidgets('every 事工 is listed on 聚會與事工, those from before that linked duties too', (tester) async {
    final b = seededChurch();
    b.ministries['grace'] = const MinistrySettings(
      ministries: [
        Ministry(id: 'worship', name: '敬拜團'),
        Ministry(id: 'media', name: '多媒體'),
      ],
      ids: ['worship', 'media'],
    );
    await pumpApp(tester, b);
    await go(tester, '/me/groups');
    await tester.scrollUntilVisible(find.text('多媒體'), 200, scrollable: find.byType(Scrollable).last);
    expect(find.text('敬拜團'), findsOneWidget);
    expect(find.text('多媒體'), findsOneWidget);
    await go(tester, '/me/groups/service/sunday');
    expect(find.text('事工'), findsNothing, reason: 'a service has no 事工 of its own');
  });

  testWidgets('事工 on 聚會與事工 are put in order by holding one; with two or more the note says so', (tester) async {
    final b = seededChurch();
    b.ministries['grace'] = const MinistrySettings(
      ministries: [
        Ministry(id: 'worship', name: '敬拜團', color: 1),
        Ministry(id: 'media', name: '多媒體'),
      ],
      ids: ['worship', 'media'],
    );
    await pumpApp(tester, b);
    await go(tester, '/me/groups');
    await tester.scrollUntilVisible(findShownContaining('時間不固定'), 200, scrollable: find.byType(Scrollable).last);
    expect(findShownContaining('例如多媒體、佈置。按住拖曳排序。'), findsOneWidget);
    await dragRow(tester, '敬拜團', 1);
    final saved = b.ministries['grace']!;
    expect([for (final m in saved.ministries) m.id], ['media', 'worship']);
    expect(saved.ids, ['worship', 'media'], reason: 'ids only grow; the order is the list');
    expect(saved.colorOf('media'), 1, reason: 'a 事工 without a color keeps the one its place in ids gives');
  });

  testWidgets('with one 事工 there is nothing to put in order, so the note stays as it was', (tester) async {
    final b = seededChurch();
    b.ministries['grace'] = media;
    await pumpApp(tester, b);
    await go(tester, '/me/groups');
    await tester.scrollUntilVisible(findShownContaining('時間不固定'), 200, scrollable: find.byType(Scrollable).last);
    expect(findShown('時間不固定、在行事曆上排活動的，例如多媒體、佈置。'), findsOneWidget);
  });

  testWidgets('with none yet, 事工 still shows on 聚會與事工, saying what goes there, with 新增事工', (tester) async {
    final b = seededChurch();
    b.ministries['grace'] = const MinistrySettings();
    await pumpApp(tester, b);
    await go(tester, '/me/groups');
    final footer = find.byWidgetPredicate((w) => w is BalancedText && w.text == '時間不固定、在行事曆上排活動的，例如多媒體、佈置。');
    await tester.scrollUntilVisible(footer, 200, scrollable: find.byType(Scrollable).last);
    expect(find.text('事工'), findsOneWidget);
    expect(find.text('新增事工'), findsOneWidget);
  });

  testWidgets("a 事工's page lists its events ahead; 新增活動 makes one of it", (tester) async {
    final b = seededChurch(
      extra: [
        staffHao.withIdentities(const [MinistryLead('media')]),
      ],
      as: staffHao,
    );
    b.ministries['grace'] = media;
    b.connectCalendar('grace', calendarName: '教會行事曆');
    b.calendarEvents['grace'] = [
      CalendarEvent(
        id: 'train',
        title: '影音訓練',
        start: DateTime(2026, 10, 10, 14),
        end: DateTime(2026, 10, 10, 16),
        group: 'ministry:media',
      ),
      CalendarEvent(id: 'church', title: '全教會禱告會', start: DateTime(2026, 10, 9, 19), end: DateTime(2026, 10, 9, 20)),
    ];
    await pumpApp(tester, b);
    await go(tester, '/me/groups/ministry/media');
    expect(find.text('影音訓練'), findsOneWidget);
    expect(find.text('全教會禱告會'), findsNothing, reason: 'not its');
    expect(findShown('陳志豪可以新增、修改這些活動，排它們的服事'), findsOneWidget);
    await tapText(tester, '新增活動');
    expect(find.text('多媒體'), findsWidgets, reason: 'the new event is its');
  });

  testWidgets('a new 事工 gets a color no other has; the list shows each 事工 with its dot (2026-12-06)', (tester) async {
    final b = seededChurch();
    b.ministries['grace'] = const MinistrySettings(
      ministries: [
        Ministry(id: 'worship', name: '敬拜團', color: 0),
        Ministry(id: 'media', name: '多媒體', color: 1),
      ],
      ids: ['worship', 'media'],
    );
    await pumpApp(tester, b);
    await go(tester, '/me/groups');
    await tester.scrollUntilVisible(find.text('新增事工'), 200, scrollable: find.byType(Scrollable).last);
    expect(find.byType(ColorSwatchDot), findsNWidgets(2));
    await tapText(tester, '新增事工');
    await tester.enterText(find.byType(TextField), '關懷事工');
    await tapText(tester, '儲存');
    final made = b.ministries['grace']!.ministries.last;
    expect(made.name, '關懷事工');
    expect(made.color, 2, reason: 'the first one not used yet');
  });

  testWidgets('an admin picks a 事工 its color: one tap applies it, 復原 gives the old one back (2026-12-06)', (
    tester,
  ) async {
    final b = seededChurch();
    b.ministries['grace'] = const MinistrySettings(
      ministries: [Ministry(id: 'media', name: '多媒體', color: 0)],
      ids: ['media'],
    );
    await pumpApp(tester, b);
    await go(tester, '/me/groups/ministry/media');
    expect(find.text('顏色'), findsOneWidget);
    await tapText(tester, '顏色');
    await tester.tap(find.bySemanticsLabel('藍'));
    await settle(tester);
    expect(b.ministries['grace']!.ministries.single.color, 4);
    expect(find.text('藍'), findsOneWidget, reason: 'sheet closed, the row names it');
    await tester.tap(find.text('復原'));
    await settle(tester);
    expect(b.ministries['grace']!.ministries.single.color, 0);
  });

  testWidgets("a 事工's 負責人 picks its color; anyone else has no 顏色 row (2026-12-06)", (tester) async {
    final lead = staffHao.withIdentities(const [MinistryLead('media')]);
    final b = seededChurch(as: lead, extra: [lead]);
    b.ministries['grace'] = const MinistrySettings(
      ministries: [
        Ministry(id: 'media', name: '多媒體', color: 0),
        Ministry(id: 'care', name: '關懷事工', color: 1),
      ],
      ids: ['media', 'care'],
    );
    await pumpApp(tester, b);
    await go(tester, '/me/groups/ministry/media');
    await tapText(tester, '顏色');
    await tester.tap(find.bySemanticsLabel('綠'));
    await settle(tester);
    expect(b.ministries['grace']!.ministries.first.color, 3);
    await go(tester, '/me/groups/ministry/care');
    expect(find.text('顏色'), findsNothing, reason: 'not its 負責人');
  });

  testWidgets('a new 事工 gets a color no service or 事工 has yet (2026-12-11)', (tester) async {
    final b = seededChurch();
    b.services['grace'] = ServiceSettings(
      services: [sundayService.copyWith(color: 0), youthService.copyWith(color: 1)],
      ids: const ['sunday', 'youth'],
    );
    b.ministries['grace'] = const MinistrySettings(
      ministries: [Ministry(id: 'worship', name: '敬拜團', color: 2)],
      ids: ['worship'],
    );
    await pumpApp(tester, b);
    await go(tester, '/me/groups');
    await tester.scrollUntilVisible(find.text('新增事工'), 200, scrollable: find.byType(Scrollable).last);
    await tapText(tester, '新增事工');
    await tester.enterText(find.byType(TextField), '關懷事工');
    await tapText(tester, '儲存');
    expect(b.ministries['grace']!.ministries.last.color, 3, reason: 'neither the services nor the 事工 use it');
  });

  testWidgets('a new 聚會 gets a color no other service or 事工 has (2026-12-11)', (tester) async {
    final b = seededChurch();
    b.services['grace'] = ServiceSettings(
      services: [sundayService.copyWith(color: 0), youthService.copyWith(color: 1)],
      ids: const ['sunday', 'youth'],
    );
    b.ministries['grace'] = const MinistrySettings(
      ministries: [
        Ministry(id: 'worship', name: '敬拜團', color: 2),
        Ministry(id: 'care', name: '關懷事工', color: 3),
      ],
      ids: ['worship', 'care'],
    );
    await pumpApp(tester, b);
    await go(tester, '/me/groups');
    await tester.scrollUntilVisible(find.text('新增聚會'), 200, scrollable: find.byType(Scrollable).last);
    await tapText(tester, '新增聚會');
    await tester.enterText(find.byType(TextField), '禱告會');
    await tapText(tester, '儲存');
    expect(b.services['grace']!.services.last.name, '禱告會');
    expect(b.services['grace']!.services.last.color, 4, reason: '0 to 3 are taken');
  });

  testWidgets('a 聚會 added right after a 事工, without leaving its page, opens its own page without an error (#121)', (
    tester,
  ) async {
    final b = seededChurch();
    b.services['grace'] = ServiceSettings(
      services: [sundayService.copyWith(color: 0), youthService.copyWith(color: 1)],
      ids: const ['sunday', 'youth'],
    );
    b.ministries['grace'] = const MinistrySettings(
      ministries: [Ministry(id: 'worship', name: '敬拜團', color: 2)],
      ids: ['worship'],
    );
    await pumpApp(tester, b);
    await go(tester, '/me/groups');
    await tester.scrollUntilVisible(find.text('新增事工'), 200, scrollable: find.byType(Scrollable).last);
    await tapText(tester, '新增事工');
    await tester.enterText(find.byType(TextField), '關懷事工');
    await tapText(tester, '儲存');
    expect(b.ministries['grace']!.ministries.last.name, '關懷事工');

    await go(tester, '/me/groups');
    await tester.scrollUntilVisible(find.text('新增聚會'), 200, scrollable: find.byType(Scrollable).last);
    await tapText(tester, '新增聚會');
    await tester.enterText(find.byType(TextField), '禱告會');
    await tapText(tester, '儲存');
    expect(b.services['grace']!.services.last.name, '禱告會');
    expect(b.services['grace']!.services.last.color, 4, reason: 'after the 事工 took 3');
    expect(tester.takeException(), isNull);
  });

  testWidgets('an admin picks a 聚會 its color: one tap applies it, 復原 gives the old one back (2026-12-11)', (
    tester,
  ) async {
    final b = seededChurch();
    b.services['grace'] = ServiceSettings(
      services: [sundayService.copyWith(color: 0), youthService],
      ids: const ['sunday', 'youth'],
    );
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday');
    await tapText(tester, '顏色');
    await tester.tap(find.bySemanticsLabel('藍'));
    await settle(tester);
    expect(b.services['grace']!.byId('sunday')!.color, 4);
    await tester.tap(find.text('復原'));
    await settle(tester);
    expect(b.services['grace']!.byId('sunday')!.color, 0);
  });

  testWidgets("a 聚會's 負責人 picks its color; nothing else of it changes (2026-12-11)", (tester) async {
    final lead = staffHao.withIdentities(const [ServiceLead('sunday')]);
    final b = seededChurch(as: lead, extra: [lead]);
    b.services['grace'] = ServiceSettings(
      services: [sundayService.copyWith(color: 0), youthService.copyWith(color: 1)],
      ids: const ['sunday', 'youth'],
    );
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday');
    await tapText(tester, '顏色');
    await tester.tap(find.bySemanticsLabel('綠'));
    await settle(tester);
    expect(b.services['grace']!.byId('sunday')!.color, 3);
    expect(b.services['grace']!.byId('sunday')!.duties, sundayService.duties, reason: 'nothing else changed');
  });

  testWidgets("a duty's 負責人 puts anyone on the list of their duty, who becomes the service's 同工 (#94)", (tester) async {
    final b = seededChurch(
      as: staffHao,
      extra: [
        staffHao.withIdentities(const [DutyLead('sunday', '司琴')]),
      ],
    );
    await pumpApp(tester, b);
    await go(tester, '/me/groups/duty?service=sunday&name=%E5%8F%B8%E7%90%B4');
    expect(find.text('主日崇拜的同工'), findsOneWidget);
    expect(find.text('其他人'), findsOneWidget);
    expect(find.text('服事項目名稱'), findsNothing, reason: "the duty's name is the admin's");
    expect(find.text('刪除'), findsNothing);
    expect(findShown('陳志豪可以排主日崇拜的司琴，也可以改這一項的名單'), findsOneWidget);

    await tapText(tester, 'John Chen');
    final john = b.members['grace']!['john']!;
    expect(john.serves('sunday', '司琴'), isTrue);
    expect(john.zoneTypes, ['sunday'], reason: "one of 主日崇拜's 同工 now");
    expect(
      tester.getTopLeft(find.text('John Chen')).dy > tester.getTopLeft(find.text('其他人')).dy,
      isTrue,
      reason: 'his row stays where it was tapped',
    );
    // 林同工 leads 主日崇拜: a list gives nothing, so anyone may be on it.
    await tapText(tester, '林同工');
    expect(b.members['grace']!['editor']!.serves('sunday', '司琴'), isTrue);
    await tapText(tester, '李美玉');
    expect(b.members['grace']!['mei']!.serves('sunday', '司琴'), isFalse);
    expect(b.members['grace']!['mei']!.zoneTypes, ['sunday'], reason: 'still one of its 同工');
  });

  testWidgets("but only the list of the duty they lead; another's they only read", (tester) async {
    final b = seededChurch(
      as: staffHao,
      extra: [
        staffHao.withIdentities(const [DutyLead('sunday', '司琴')]),
      ],
    );
    await pumpApp(tester, b);
    await go(tester, '/me/groups/duty?service=sunday&name=%E6%8B%9B%E5%BE%85');
    expect(find.text('其他人'), findsNothing);
    expect(find.text('John Chen'), findsNothing, reason: 'only who is on it');
    await tapText(tester, '李美玉');
    expect(b.members['grace']!['mei']!.serves('sunday', '招待'), isTrue);
    await go(tester, '/me/groups/service/sunday');
    expect(find.text('主日崇拜'), findsNothing, reason: "the service's page is its 負責人's");
  });

  testWidgets("a service's 負責人 edits the list of any of its duties from its page", (tester) async {
    final b = seededChurch(as: editor);
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday');
    await tapText(tester, '服事項目');
    await tapText(tester, '招待');
    await tapText(tester, 'John Chen');
    expect(b.members['grace']!['john']!.serves('sunday', '招待'), isTrue);
    await tapText(tester, '陳志豪');
    expect(b.members['grace']!['hao']!.serves('sunday', '招待'), isFalse);
  });

  testWidgets('on its page an admin sees each duty with its list, and who leads it', (tester) async {
    final b = seededChurch(
      extra: [
        staffMei.withIdentities(const [DutyLead('sunday', '司琴')]),
      ],
    );
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday/duties');
    expect(find.text('2 人'), findsOneWidget, reason: "how many are on 招待's list");
    expect(find.text('李美玉 負責'), findsOneWidget, reason: 'under 司琴');
    await tapText(tester, '司琴');
    expect(find.text('事工'), findsNothing, reason: 'a duty is in no 事工');
  });

  testWidgets('an admin takes out a 負責人 on the page at once, and 復原; a 牧者 stays, said so (#94)', (tester) async {
    final b = seededChurch(
      extra: [
        // Its 牧者 and, from before, its 負責人 too.
        staffHao.withIdentities(const [
          PastorIdentity(['sunday']),
          ServiceLead('sunday'),
        ]),
      ],
    );
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday');
    expect(find.text('牧者'), findsOneWidget, reason: '陳志豪 leads it as its 牧者');
    expect(find.text('移出'), findsOneWidget, reason: "only 林同工's; 陳志豪 is changed on his own page");
    await tapText(tester, '移出');
    expect(b.members['grace']!['editor']!.identities, isEmpty);
    expect(find.text('已移除「主日崇拜 負責人」'), findsOneWidget);
    await tapText(tester, '復原');
    expect(b.members['grace']!['editor']!.identities, const [ServiceLead('sunday')]);
  });

  testWidgets("a service's 負責人 adds a helper to its 同工 with the duties they served", (tester) async {
    final b = seededChurch(as: editor);
    b.rosters['grace']![Roster.idFor('youth', Day(2026, 10, 10))] = Roster(
      type: 'youth',
      day: Day(2026, 10, 10),
      duties: const [
        Duty(role: '司會', people: ['John Chen'], uids: {'John Chen': 'john'}),
      ],
    );
    b.members['grace']!['editor'] = editor.withIdentities(const [ServiceLead('youth')]);
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/youth');
    // Said on the service's page, opening 加入同工 with them ticked.
    expect(findShown('排過青年崇拜的服事，還不是同工'), findsOneWidget);
    await tester.tap(findShown('排過青年崇拜的服事，還不是同工'));
    await settle(tester);
    expect(find.text('加入同工'), findsOneWidget);
    expect(tester.widget<ListRow>(find.widgetWithText(ListRow, 'John Chen')).selected, isTrue);
    expect(b.members['grace']!['john']!.zoneTypes, isEmpty, reason: 'saved on 完成');
    await tapText(tester, '完成');
    final added = b.members['grace']!['john']!;
    expect(added.zoneTypes, ['youth']);
    expect(added.serves('youth', '司會'), isTrue);
  });

  testWidgets('who served a service without being its 同工 is one row on its 同工, opening 加入同工 with them ticked', (
    tester,
  ) async {
    final b = seededChurch(as: editor);
    b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 18))] = Roster(
      type: 'sunday',
      day: Day(2026, 10, 18),
      duties: const [
        Duty(role: '招待', people: ['John Chen'], uids: {'John Chen': 'john'}),
      ],
    );
    b.addMember('grace', const Member(uid: 'amy', name: '王小美'));
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday/staff');
    expect(find.text('John Chen'), findsNothing, reason: 'not listed on the page');
    expect(find.text('加為同工'), findsNothing);
    expect(find.text('1 人'), findsOneWidget);
    await tester.tap(findShown('排過主日崇拜的服事，還不是同工'));
    await settle(tester);
    expect(tester.widget<ListRow>(find.widgetWithText(ListRow, 'John Chen')).selected, isTrue);
    expect(tester.widget<ListRow>(find.widgetWithText(ListRow, '王小美')).selected, isFalse);
    await tapText(tester, '王小美');
    await tapText(tester, '完成');
    expect(b.members['grace']!['john']!.serves('sunday', '招待'), isTrue);
    expect(b.members['grace']!['amy']!.zoneTypes, ['sunday']);
  });

  testWidgets('加入同工 opened with who served it ticked closes without asking when nothing changed', (tester) async {
    final b = seededChurch(as: editor);
    b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 18))] = Roster(
      type: 'sunday',
      day: Day(2026, 10, 18),
      duties: const [
        Duty(role: '招待', people: ['John Chen'], uids: {'John Chen': 'john'}),
      ],
    );
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday/staff');
    await tester.tap(findShown('排過主日崇拜的服事，還不是同工'));
    await settle(tester);
    await tapText(tester, '取消');
    expect(find.text('John Chen'), findsNothing, reason: 'closed at once');
    expect(b.members['grace']!['john']!.zoneTypes, isEmpty);
  });

  testWidgets("a service's page counts its 同工; their own page has 加入同工 first, and a search", (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday');
    await tester.scrollUntilVisible(find.text('3 人'), 200, scrollable: find.byType(Scrollable).last);
    expect(find.text('加入同工'), findsNothing, reason: 'not under a list that may run to a hundred');
    // Clear of the tab bar.
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -200));
    await settle(tester);
    await tapText(tester, '3 人');
    expect(find.text('主日崇拜的同工'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('加入同工')).dy,
      lessThan(tester.getTopLeft(find.text('李美玉')).dy),
      reason: 'in sight as it opens',
    );
    await tester.enterText(find.byType(TextField), '美玉');
    await settle(tester);
    expect(find.text('陳志豪'), findsNothing);
    await tapText(tester, '移出');
    expect(b.members['grace']!['mei']!.zoneTypes, isEmpty);
  });

  testWidgets("a service's 負責人 sets what one of its 同工 serves there, and their 小組, from its 同工", (tester) async {
    final b = seededChurch(as: editor);
    b.smallGroups['grace'] = {'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday')};
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday');
    await tester.scrollUntilVisible(find.text('3 人'), 200, scrollable: find.byType(Scrollable).last);
    await tapText(tester, '3 人');
    await tapText(tester, '李美玉');
    expect(find.text('司琴、招待'), findsWidgets);
    await tapText(tester, '服事項目');
    await tapText(tester, '司會');
    expect(b.members['grace']!['mei']!.serves('sunday', '司會'), isTrue);
    await tapText(tester, '完成');
    await tapText(tester, '小組');
    await tapText(tester, '喜樂小組');
    expect(b.members['grace']!['mei']!.smallGroups, {'joy'});
  });

  testWidgets('加入同工 goes on to what they serve there', (tester) async {
    final b = seededChurch(as: editor);
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday');
    await tester.scrollUntilVisible(find.text('3 人'), 200, scrollable: find.byType(Scrollable).last);
    await tapText(tester, '3 人');
    await tapText(tester, '加入同工');
    await tapText(tester, 'John Chen');
    await tapText(tester, '完成');
    expect(b.members['grace']!['john']!.zoneTypes, ['sunday']);
    await tapText(tester, '服事項目');
    await tapText(tester, '招待');
    expect(b.members['grace']!['john']!.serves('sunday', '招待'), isTrue);
  });

  testWidgets("a duty's list on its service's page: the first three, and how many more", (tester) async {
    final b = seededChurch(
      extra: [
        for (final (uid, name) in [('w1', '王一'), ('w2', '王二'), ('w3', '王三')])
          Member(
            uid: uid,
            name: name,
            zones: const [
              Zone(serviceType: 'sunday', duties: ['招待']),
            ],
          ),
      ],
    );
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday/duties');
    expect(find.text('5 人'), findsOneWidget);
  });

  testWidgets('in 聚會與事工 a service shows only that it opens its page; held, it moves', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/me/groups');
    final row = find.ancestor(of: find.text('主日崇拜'), matching: find.byType(ListRow)).first;
    expect(find.descendant(of: row, matching: find.byIcon(Symbols.chevron_right_rounded)), findsOneWidget);
    expect(find.byIcon(Symbols.drag_handle_rounded), findsNothing);
    await dragRow(tester, '主日崇拜', 1);
    expect([for (final s in b.services['grace']!.services) s.id], ['youth', 'sunday']);
  });

  testWidgets("a service's page says its duties are held to move and swiped to delete, with no handles", (
    tester,
  ) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday/duties');
    expect(find.byIcon(Symbols.drag_handle_rounded), findsNothing);
    expect(findShown('按住拖曳排序，左滑刪除'), findsWidgets);
    await dragRow(tester, '司會', 1);
    expect(b.services['grace']!.byId('sunday')!.duties, ['司琴', '司會', '招待']);
  });

  testWidgets('with one duty there is nothing to put in order: the note only says to swipe', (tester) async {
    await pumpApp(tester, seededChurch());
    await go(tester, '/me/groups/service/youth/duties');
    expect(findShown('左滑刪除'), findsWidgets);
    expect(find.textContaining('按住拖曳排序'), findsNothing);
  });

  testWidgets("行政 moves a service's 同工 on their page; a search with no one says so", (tester) async {
    await pumpApp(tester, seededChurch(as: office, extra: [office]));
    await go(tester, '/me/groups/service/sunday');
    await tester.scrollUntilVisible(find.text('3 人'), 200, scrollable: find.byType(Scrollable).last);
    await tapText(tester, '3 人');
    expect(find.text('李美玉'), findsOneWidget);
    expect(find.text('移出'), findsNWidgets(3));
    expect(find.text('加入同工'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '沒有這個人');
    await settle(tester);
    expect(find.text('找不到這位同工'), findsOneWidget);
  });

  testWidgets('行政 read 聚會與事工: each opens its page, with nothing to add or put in order (2026-12-13)', (tester) async {
    final b = seededChurch(as: office, extra: [office]);
    b.ministries['grace'] = media;
    await pumpApp(tester, b);
    await go(tester, '/me/groups');
    expect(find.text('主日崇拜'), findsOneWidget);
    expect(find.text('多媒體'), findsOneWidget);
    expect(find.text('新增聚會'), findsNothing);
    expect(find.text('新增事工'), findsNothing);
    await tapText(tester, '主日崇拜');
    expect(find.text('服事項目'), findsOneWidget);
  });

  testWidgets("行政 are not told who served a service without being its 同工, on its page or its 同工'", (tester) async {
    final b = seededChurch(as: office, extra: [office]);
    b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 18))] = Roster(
      type: 'sunday',
      day: Day(2026, 10, 18),
      duties: const [
        Duty(role: '招待', people: ['John Chen'], uids: {'John Chen': 'john'}),
      ],
    );
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday');
    await tester.scrollUntilVisible(find.text('同工'), 200, scrollable: find.byType(Scrollable).last);
    expect(findShown('排過主日崇拜的服事，還不是同工'), findsNothing);
    await go(tester, '/me/groups/service/sunday/staff');
    expect(find.text('加入同工'), findsOneWidget, reason: 'they still add by name');
    expect(findShown('排過主日崇拜的服事，還不是同工'), findsNothing);
  });

  testWidgets("a service's page keeps to a screen: each of its lists a row saying how many, opening its own page", (
    tester,
  ) async {
    final b = seededChurch();
    b.smallGroups['grace'] = {'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday')};
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday');
    Finder inRow(String title, String text) => find.descendant(
      of: find.ancestor(of: find.text(title), matching: find.byType(ListRow)),
      matching: find.text(text),
    );
    expect(inRow('服事項目', '3 項'), findsOneWidget);
    expect(inRow('常用特別活動', '1 個'), findsOneWidget);
    expect(inRow('小組', '1 個'), findsOneWidget);
    expect(inRow('同工', '3 人'), findsOneWidget);
    expect(find.text('司琴'), findsNothing, reason: 'on its own page');
    expect(find.text('喜樂小組'), findsNothing);
    expect(tester.getBottomLeft(find.text('刪除聚會')).dy, lessThan(852 - 83), reason: 'above the tab bar, unscrolled');

    await tapText(tester, '服事項目');
    expect(find.text('司琴'), findsOneWidget);
    expect(find.text('2 人'), findsOneWidget, reason: "how many are on 招待's list");
    await tapText(tester, '新增服事項目');
    await tester.enterText(find.byType(TextField), '音控');
    await tapText(tester, '儲存');
    expect(b.services['grace']!.byId('sunday')!.duties, ['司會', '司琴', '招待', '音控']);
    await tester.tap(find.byType(BackButton).last);
    await settle(tester);
    expect(inRow('服事項目', '4 項'), findsOneWidget);

    await tapText(tester, '常用特別活動');
    expect(find.text('聖餐'), findsOneWidget);
    await tester.tap(find.byType(BackButton).last);
    await settle(tester);
    await tapText(tester, '小組');
    expect(find.text('喜樂小組'), findsOneWidget);
  });

  testWidgets("an admin assigns a duty's 負責人 on its page, and 復原", (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/me/groups/duty?service=sunday&name=%E6%8B%9B%E5%BE%85');
    expect(findShown('指派之後，負責人可以排主日崇拜的招待，也可以改這一項的名單'), findsOneWidget);
    await tapText(tester, '指派負責人');
    await tapText(tester, '陳志豪');
    expect(b.members['grace']!['hao']!.identities, const [DutyLead('sunday', '招待')]);
    expect(b.members['grace']!['hao']!.leadTypes, isEmpty, reason: 'not the service’s 負責人');
    expect(b.ministries['grace']?.ministries ?? const [], isEmpty, reason: 'no 事工 made for it');
    expect(findShown('陳志豪可以排主日崇拜的招待，也可以改這一項的名單'), findsOneWidget);
    expect(find.text('已加上「主日崇拜招待 負責人」'), findsOneWidget);
    await tapText(tester, '復原');
    expect(b.members['grace']!['hao']!.identities, isEmpty);
  });

  testWidgets('someone with no account is not offered as a 負責人: a 身分 is held by who signs in', (tester) async {
    final b = seededChurch();
    b.pendingMembers['grace'] = {
      'old-ting': const PendingMember(
        id: 'old-ting',
        name: '林婷',
        zones: [Zone(serviceType: 'sunday')],
      ),
    };
    await pumpApp(tester, b);
    await go(tester, '/me/groups/duty?service=sunday&name=%E6%8B%9B%E5%BE%85');
    final onPage = find.text('林婷').evaluate().length;
    final haoOnPage = find.text('陳志豪').evaluate().length;
    await tapText(tester, '指派負責人');
    expect(find.text('陳志豪').evaluate().length, haoOnPage + 1);
    expect(find.text('林婷').evaluate().length, onPage, reason: 'on the page, not in the 負責人 to pick');
  });

  testWidgets("a duty's page shows its 負責人; one more added leads it too", (tester) async {
    final b = seededChurch(
      extra: [
        staffMei.withIdentities(const [DutyLead('sunday', '司琴')]),
      ],
    );
    await pumpApp(tester, b);
    await go(tester, '/me/groups/duty?service=sunday&name=%E5%8F%B8%E7%90%B4');
    expect(findShown('李美玉可以排主日崇拜的司琴，也可以改這一項的名單'), findsOneWidget);
    expect(find.text('移出'), findsOneWidget);
    await tapText(tester, '再加一位負責人');
    await tapText(tester, '陳志豪');
    expect(b.members['grace']!['hao']!.identities, const [DutyLead('sunday', '司琴')]);
    expect(findShown('李美玉、陳志豪都可以排主日崇拜的司琴，也可以改這一項的名單'), findsOneWidget);
  });

  testWidgets("a service's 負責人 adds, orders, renames and deletes its duties, and sets 多人服事 (2026-12-02)", (
    tester,
  ) async {
    final b = seededChurch(as: editor);
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday/duties');
    expect(findShown('按住拖曳排序，左滑刪除'), findsWidgets);
    await tapText(tester, '新增服事項目');
    await tester.enterText(find.byType(TextField), '音控');
    await tapText(tester, '儲存');
    expect(b.services['grace']!.byId('sunday')!.duties, ['司會', '司琴', '招待', '音控']);
    await dragRow(tester, '司會', 1);
    expect(b.services['grace']!.byId('sunday')!.duties, ['司琴', '司會', '招待', '音控']);

    await tapText(tester, '招待');
    expect(find.text('服事項目名稱'), findsOneWidget);
    expect(find.text('多人服事'), findsOneWidget);
    expect(find.text('刪除'), findsOneWidget);
    expect(find.text('指派負責人'), findsNothing, reason: 'a 身分 is the admin\'s to give');
  });

  testWidgets("行政 and a duty's 負責人 read a service's duties, changing none", (tester) async {
    await pumpApp(tester, seededChurch(as: office, extra: [office]));
    await go(tester, '/me/groups/service/sunday/duties');
    expect(find.text('司琴'), findsOneWidget);
    expect(find.text('新增服事項目'), findsNothing);
    expect(find.textContaining('左滑刪除'), findsNothing);
    await tapText(tester, '招待');
    expect(find.text('服事項目名稱'), findsNothing);
    expect(find.text('多人服事'), findsNothing);
    expect(find.text('刪除'), findsNothing);
  });

  testWidgets("a service's 負責人 assigns no duty's 負責人", (tester) async {
    await pumpApp(tester, seededChurch(as: editor));
    await go(tester, '/me/groups/duty?service=sunday&name=%E6%8B%9B%E5%BE%85');
    expect(find.text('指派負責人'), findsNothing);
    expect(find.text('負責人'), findsNothing, reason: 'it has none to read');
  });

  testWidgets('a 負責人 is a 同工 of what they lead at once: a 事工, a 小組 and a service (2026-12-08)', (tester) async {
    final b = seededChurch();
    b.ministries['grace'] = media;
    b.smallGroups['grace'] = {'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday')};
    await pumpApp(tester, b);

    await go(tester, '/me/groups/ministry/media');
    await tapText(tester, '指派負責人');
    await tapText(tester, '陳志豪');
    expect(b.members['grace']!['hao']!.leadMinistries, ['media']);
    expect(b.members['grace']!['hao']!.ministryStaff, {'media'}, reason: 'not added a second time');
    await tester.scrollUntilVisible(find.text('1 人'), 200, scrollable: find.byType(Scrollable).last);
    expect(find.text('1 人'), findsOneWidget, reason: 'its 同工 list has them');
    await tester.scrollUntilVisible(
      find.bySemanticsLabel('移除「多媒體 負責人」'),
      -200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.bySemanticsLabel('移除「多媒體 負責人」').first);
    await settle(tester);
    expect(b.members['grace']!['hao']!.leadMinistries, isEmpty);
    expect(b.members['grace']!['hao']!.ministryStaff, {'media'}, reason: 'only the 身分 is taken away');

    await go(tester, '/me/groups/small/joy');
    await tapText(tester, '指派小組長');
    await tapText(tester, '李美玉');
    expect(b.members['grace']!['mei']!.leadSmallGroups, ['joy']);
    expect(b.members['grace']!['mei']!.smallGroups, {'joy'});

    await go(tester, '/me/groups/service/sunday');
    await tapText(tester, find.text('指派負責人').evaluate().isEmpty ? '再加一位負責人' : '指派負責人');
    await tapText(tester, 'John Chen');
    expect(b.members['grace']!['john']!.leadTypes, ['sunday']);
    expect(b.members['grace']!['john']!.zoneTypes, ['sunday']);
  });

  testWidgets('a 小組 has as many 小組長 as lead it together: 再加一位, and 移出 with 復原', (tester) async {
    final b = seededChurch(
      extra: [
        staffMei.withIdentities(const [SmallGroupLead('joy')]),
      ],
    );
    b.smallGroups['grace'] = {'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday')};
    await pumpApp(tester, b);
    await go(tester, '/me/groups/small/joy');
    expect(find.text('小組長'), findsOneWidget);
    expect(find.text('李美玉'), findsNWidgets(2), reason: 'as 小組長, and in its 同工 line: a 小組長 is one of them (2026-12-08)');
    await tapText(tester, '再加一位小組長');
    await tapText(tester, '陳志豪');
    expect(b.members['grace']!['hao']!.leadSmallGroups, ['joy']);
    expect(b.members['grace']!['mei']!.leadSmallGroups, ['joy'], reason: 'both lead it');
    await tester.tap(find.bySemanticsLabel('移除「喜樂小組 小組長」').first);
    await settle(tester);
    expect(b.members['grace']!['mei']!.leadSmallGroups, isEmpty);
    await tapText(tester, '復原');
    expect(b.members['grace']!['mei']!.leadSmallGroups, ['joy']);
  });

  testWidgets("a 小組's name and 小組長 are under the service it is part of, with no row for it", (tester) async {
    final b = seededChurch();
    b.smallGroups['grace'] = {'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday')};
    await pumpApp(tester, b);
    await go(tester, '/me/groups/small/joy');
    expect(find.text('主日崇拜的小組'), findsOneWidget);
    expect(find.text('屬於'), findsNothing);
  });
  testWidgets("a 小組's 同工 are one row on its page, their names and how many, opening them to tick", (tester) async {
    final b = seededChurch();
    b.smallGroups['grace'] = {'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday')};
    b.members['grace']!['mei'] = staffMei.copyWith(smallGroups: {'joy'});
    b.members['grace']!['hao'] = staffHao.copyWith(smallGroups: {'joy'});
    await pumpApp(tester, b);
    await go(tester, '/me/groups/small/joy');
    expect(find.text('移出'), findsNothing, reason: 'not listed on the page');
    expect(find.text('李美玉、陳志豪'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('2 人'), 200, scrollable: find.byType(Scrollable).last);
    await tapText(tester, '2 人');
    // Its 同工 ticked first; then its service's others; anyone else searched.
    expect(find.text('喜樂小組的同工'), findsWidgets);
    expect(tester.widget<ListRow>(find.widgetWithText(ListRow, '李美玉')).selected, isTrue);
    expect(tester.widget<ListRow>(find.widgetWithText(ListRow, '林同工')).selected, isFalse);
    expect(
      tester.getTopLeft(find.text('陳志豪')).dy,
      lessThan(tester.getTopLeft(find.text('主日崇拜的同工')).dy),
    );
    expect(
      tester.getTopLeft(find.text('主日崇拜的同工')).dy,
      lessThan(tester.getTopLeft(find.text('林同工')).dy),
    );
    expect(find.text('John Chen'), findsNothing, reason: "not 主日崇拜's: searched");
    await tapText(tester, '李美玉');
    await tapText(tester, '林同工');
    expect(b.members['grace']!['editor']!.smallGroups, isEmpty, reason: 'saved on 完成');
    await tester.enterText(find.byType(TextField).last, 'John');
    await settle(tester);
    await tapText(tester, 'John Chen');
    await tester.enterText(find.byType(TextField).last, '');
    await settle(tester);
    expect(find.text('John Chen'), findsOneWidget, reason: 'ticked from a search, kept in sight');
    await tapText(tester, '完成');
    expect(b.members['grace']!['mei']!.smallGroups, isEmpty);
    expect(b.members['grace']!['editor']!.smallGroups, {'joy'});
    expect(b.members['grace']!['john']!.smallGroups, {'joy'});
    expect(b.members['grace']!['hao']!.smallGroups, {'joy'});
    expect(find.text('已儲存'), findsOneWidget);
    await tapText(tester, '復原');
    expect(b.members['grace']!['mei']!.smallGroups, {'joy'});
    expect(b.members['grace']!['editor']!.smallGroups, isEmpty);
    expect(b.members['grace']!['john']!.smallGroups, isEmpty);
  });

  testWidgets("加入同工 on a service's 同工 ticks several at once, who served it first", (tester) async {
    final b = seededChurch(as: editor);
    b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 18))] = Roster(
      type: 'sunday',
      day: Day(2026, 10, 18),
      duties: const [
        Duty(role: '招待', people: ['John Chen'], uids: {'John Chen': 'john'}),
      ],
    );
    b.addMember('grace', const Member(uid: 'amy', name: '王小美'));
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday/staff');
    await tapText(tester, '加入同工');
    expect(find.text('排過主日崇拜的服事，還不是同工'), findsWidgets);
    expect(find.text('招待 1 次'), findsWidgets);
    expect(
      tester.getTopLeft(find.text('招待 1 次').last).dy,
      lessThan(tester.getTopLeft(find.text('其他同工')).dy),
    );
    expect(
      tester.getTopLeft(find.text('其他同工')).dy,
      lessThan(tester.getTopLeft(find.text('王小美').last).dy),
    );
    await tapText(tester, 'John Chen');
    await tapText(tester, '王小美');
    expect(b.members['grace']!['amy']!.zoneTypes, isEmpty, reason: 'saved on 完成');
    await tapText(tester, '完成');
    expect(b.members['grace']!['john']!.serves('sunday', '招待'), isTrue, reason: 'with what he served');
    expect(b.members['grace']!['amy']!.zoneTypes, ['sunday']);
    expect(find.text('服事項目'), findsNothing, reason: 'two added: what they serve is set on each');
  });

  testWidgets('one of several not saved is said, and 重試 saves it; those saved stay', (tester) async {
    final b = seededChurch();
    b.smallGroups['grace'] = {'joy': const SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday')};
    await pumpApp(tester, b);
    await go(tester, '/me/groups/small/joy');
    await tester.scrollUntilVisible(find.text('0 人'), 200, scrollable: find.byType(Scrollable).last);
    await tapText(tester, '0 人');
    await tapText(tester, '李美玉');
    await tapText(tester, '陳志豪');
    b.failNextWrite = const CloudException(CloudErrorCode.unavailable);
    await tapText(tester, '完成');
    final saved = [
      for (final uid in ['mei', 'hao'])
        if (b.members['grace']![uid]!.smallGroups.contains('joy')) uid,
    ];
    expect(saved, hasLength(1));
    expect(find.text('重試'), findsOneWidget);
    await tapText(tester, '重試');
    expect(b.members['grace']!['mei']!.smallGroups, {'joy'});
    expect(b.members['grace']!['hao']!.smallGroups, {'joy'});
    await tapText(tester, '復原');
    expect(b.members['grace']!['mei']!.smallGroups, isEmpty, reason: 'those saved first come back too');
    expect(b.members['grace']!['hao']!.smallGroups, isEmpty);
  });

  testWidgets('who served a duty since renamed is added with the duties the service still has', (tester) async {
    final b = seededChurch(as: editor);
    b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 18))] = Roster(
      type: 'sunday',
      day: Day(2026, 10, 18),
      duties: const [
        Duty(role: '接待', people: ['John Chen'], uids: {'John Chen': 'john'}),
        Duty(role: '招待', people: ['John Chen'], uids: {'John Chen': 'john'}),
      ],
    );
    await pumpApp(tester, b);
    await go(tester, '/me/groups/service/sunday/staff');
    await tapText(tester, '加入同工');
    await tapText(tester, 'John Chen');
    await tapText(tester, '完成');
    expect(b.members['grace']!['john']!.zones.single.duties, ['招待']);
  });
}
