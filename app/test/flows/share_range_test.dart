import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/share_changes.dart';
import 'package:martha/domain/share_pages.dart';
import 'package:martha/features/rosters/picture_viewer.dart';
import 'package:martha/features/rosters/roster_image.dart';
import 'package:martha/features/rosters/share_range.dart';
import 'package:martha/features/rosters/share_roster_sheet.dart';
import 'package:martha/l10n/app_localizations.dart';
import 'package:martha/state/export.dart';

import '../support/harness.dart';
import '../support/seed.dart';

// 分享服事表's 範圍 (#320): 下次, a month, three or six, or the days picked,
// as a picture (two for six months) or text; and what sharing them keeps of
// 異動. The tests start on Thursday 1 October 2026: 10/4 and 10/11 are saved.

class Saver implements FileSaver {
  Saver({this.done = true, this.fails = false});

  /// False: the share sheet closed without using it.
  final bool done;
  final bool fails;

  /// Each time's files, by name.
  final shares = <List<String>>[];
  final files = <Uint8List>[];

  @override
  Future<bool> save(String name, Uint8List bytes, String mimeType) => saveAll([(name, bytes)], mimeType, title: name);

  @override
  Future<bool> saveAll(List<(String, Uint8List)> all, String mimeType, {required String title}) async {
    shares.add([for (final (name, _) in all) name]);
    files.addAll([for (final (_, bytes) in all) bytes]);
    if (fails) throw StateError('no share sheet');
    return done;
  }
}

/// A church where some months' last shared cannot be read.
class _Unread extends MemoryBackend {
  _Unread(this.months, {this.until}) : super(clock: testClock);

  /// Emptied, they can be read again.
  final Set<int> months;

  /// Given, they are only slow: read once it completes.
  final Future<void>? until;

  @override
  ChurchData church(String churchId) => _UnreadData(this, churchId);
}

class _UnreadData extends MemoryChurchData {
  _UnreadData(_Unread super.backend, super.churchId) : _months = backend.months, _until = backend.until;

  final Set<int> _months;
  final Future<void>? _until;

  @override
  ShareSnapshotData get shareSnapshots => _UnreadSnapshots(super.shareSnapshots, _months, _until);
}

class _UnreadSnapshots implements ShareSnapshotData {
  _UnreadSnapshots(this._all, this._months, this._until);

  final ShareSnapshotData _all;
  final Set<int> _months;
  final Future<void>? _until;

  @override
  Future<ShareSnapshot?> last(String service, Day month) async {
    if (_months.contains(month.month)) {
      if (_until == null) throw StateError('offline');
      await _until;
    }
    return _all.last(service, month);
  }

  @override
  Future<void> keep(SharedMonth month, {required bool whole}) => _all.keep(month, whole: whole);
}

final shareButton = find.byWidgetPredicate(
  (w) => w is FilledButton && w.child is! Icon,
  description: '分享',
);

FilledButton button(WidgetTester tester) => tester.widget<FilledButton>(find.byType(FilledButton).last);

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await settle(tester);
}

/// Opens 分享服事表 on [month] as whoever is signed in.
Future<void> open(WidgetTester tester, {Day? month, String service = 'sunday'}) async {
  unawaited(
    showShareRoster(
      tester.element(find.byType(Scaffold).last),
      serviceType: service,
      month: month ?? Day(2026, 10, 1),
      everyDuty: true,
    ),
  );
  await settle(tester);
}

/// Picks [range] under 範圍.
Future<void> pick(WidgetTester tester, String range) async {
  await tapText(tester, '範圍');
  await tapText(tester, range);
}

/// Real time, for pictures to be drawn in.
Future<void> drawn(WidgetTester tester, bool Function() until) async {
  for (var i = 0; i < 80 && !until(); i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();
  }
  await settle(tester);
}

Future<void> share(WidgetTester tester, Saver saver) async {
  final before = saver.shares.length;
  await tester.tap(find.byType(FilledButton).last);
  await drawn(tester, () => saver.shares.length > before);
}

final pictures = find.byType(RosterImage);

List<String> textsIn(WidgetTester tester, Finder of) => [
  for (final p in tester.renderObjectList<RenderParagraph>(find.descendant(of: of, matching: find.byType(RichText))))
    p.text.toPlainText(),
];

Roster sunday(int month, int date, List<String> leads, {int year = 2026}) => Roster(
  type: 'sunday',
  day: Day(year, month, date),
  duties: [
    Duty(role: '司會', people: leads),
    const Duty(role: '司琴', people: ['何志誠']),
    const Duty(role: '招待', people: ['游怡柏']),
  ],
);

/// What October and November were shared as on 20 September.
void sharedBefore(MemoryBackend b, List<Roster> days, {Set<int> months = const {10, 11, 12}}) {
  final kept = b.shareSnapshots['grace'] ??= {};
  for (final m in months) {
    final own = [
      for (final d in days)
        if (d.day.month == m) d,
    ];
    final month = SharedMonth.of(
      service: 'sunday',
      month: Day(2026, m, 1),
      duties: sundayService.duties,
      days: own,
    );
    kept[month.id] = ShareSnapshot(month: month, at: DateTime.utc(2026, 9, 20, 4), by: 'editor');
  }
}

List<String> on(ShareSnapshot? s, String date, [String duty = '司會']) => [
  for (final p in s?.month.days[date]?[duty] ?? const <SharedName>[]) p.name,
];

void main() {
  group('the menu', () {
    testWidgets('下次 with its date, the months by name, 自訂; no 接下來 7 天 for one meeting a week', (tester) async {
      await pumpApp(tester, seededChurch());
      await open(tester);
      expect(find.text('1 個月'), findsOneWidget, reason: 'a month at first');
      await tapText(tester, '範圍');
      for (final label in ['下次・10月4日', '1 個月', '3 個月', '6 個月', '自訂']) {
        expect(find.widgetWithText(PopupMenuItem<RosterRange>, label), findsOneWidget, reason: label);
      }
      expect(find.text('接下來 7 天'), findsNothing);
    });

    testWidgets('from another month: how long just the same, the months said by ‹ ›', (tester) async {
      await pumpApp(tester, seededChurch());
      await open(tester, month: Day(2027, 1, 1));
      for (final format in ['圖片', '文字']) {
        await tapText(tester, format);
        for (final (range, months) in [
          ('3 個月', '2027年1月到3月'),
          ('6 個月', '2027年1月到6月'),
          ('1 個月', '2027年1月'),
        ]) {
          await pick(tester, range);
          expect(find.text(range), findsOneWidget, reason: '$format closed says $range');
          final said = find.descendant(of: find.byType(ShareMonths), matching: find.text(months));
          expect(said.hitTestable(), findsOneWidget, reason: '$format $range');
        }
        expect(find.text('這個月'), findsNothing);
      }
    });

    testWidgets('‹ › turn as many months as show, and say so', (tester) async {
      await pumpApp(tester, seededChurch());
      await open(tester);
      await pick(tester, '3 個月');
      expect(find.text('2026年10月到12月'), findsWidgets);
      await tester.tap(find.byTooltip('後 3 個月'));
      await settle(tester);
      expect(find.text('2027年1月到3月'), findsWidgets);
      await tester.tap(find.byTooltip('前 3 個月'));
      await settle(tester);
      await pick(tester, '6 個月');
      expect(find.byTooltip('後 6 個月'), findsOneWidget);
      expect(find.text('2026年10月到2027年3月'), findsOneWidget);
    });

    testWidgets('文字 goes on from the month and the days of 圖片', (tester) async {
      await pumpApp(tester, seededChurch());
      await open(tester);
      await tester.tap(find.byTooltip('下個月'));
      await settle(tester);
      await pick(tester, '自訂');
      await tapText(tester, '10月18日');
      await tapText(tester, '文字');
      await tapText(tester, '範圍');
      expect(find.text('3 個月'), findsOneWidget);
      await tapText(tester, '自訂');
      final text = tester.widget<Text>(
        find.descendant(of: find.byKey(const ValueKey('copy-preview')), matching: find.byType(Text)),
      );
      expect(text.data, startsWith('主日崇拜服事表\n\n10月18日 週日'));
    });
  });

  group('each keeps the 範圍 shared last', () {
    testWidgets('圖片 its own, 文字 its own', (tester) async {
      captureOutbox(tester);
      final saver = Saver();
      await pumpApp(tester, seededChurch(), overrides: [fileSaverProvider.overrideWithValue(saver)]);
      await open(tester);
      await pick(tester, '3 個月');
      await share(tester, saver);
      await tapText(tester, '文字');
      expect(find.text('下次・10月4日'), findsOneWidget, reason: '文字 at first');
      await pick(tester, '1 個月');
      await tapText(tester, '複製');

      await open(tester);
      expect(find.text('1 個月'), findsOneWidget, reason: '文字, which was last');
      await tapText(tester, '圖片');
      expect(find.text('3 個月'), findsOneWidget);
    });

    testWidgets('下次 kept, opened from another month: that month instead', (tester) async {
      await pumpApp(tester, seededChurch(), savedPrefs: {'rosterShare.imageRange': 'next'});
      await open(tester, month: Day(2026, 11, 1));
      expect(find.text('2026年11月'), findsNWidgets(2), reason: 'the picture’s and the one over the arrows');
    });

    testWidgets('接下來 7 天 kept, a service that meets once a week: 下次', (tester) async {
      await pumpApp(tester, seededChurch(), savedPrefs: {'rosterShare.imageRange': 'week'});
      await open(tester);
      expect(find.text('下次・10月4日'), findsOneWidget);
    });
  });

  group('one day', () {
    testWidgets('its duties a line each, named for the day', (tester) async {
      final saver = Saver();
      await pumpApp(tester, seededChurch(), overrides: [fileSaverProvider.overrideWithValue(saver)]);
      await open(tester);
      await pick(tester, '下次・10月4日');
      final texts = textsIn(tester, pictures);
      expect(texts, containsAllInOrder(['恩典堂', '主日崇拜', '10月4日 週日', '聖餐', '司會', '林同工', '司琴', '李美玉', '招待']));
      expect(find.byTooltip('下個月'), findsNothing);
      await share(tester, saver);
      expect(saver.shares, [
        ['主日崇拜 2026年10月4日.png'],
      ]);
    });

    testWidgets('自訂 by how many days: none said, one a list, more a table, six a day a row', (tester) async {
      final saver = Saver();
      await pumpApp(tester, seededChurch(), overrides: [fileSaverProvider.overrideWithValue(saver)]);
      await open(tester);
      await pick(tester, '自訂');
      expect(find.text('還沒選日期'), findsOneWidget);
      expect(button(tester).onPressed, isNull);
      Future<void> tick(String day) async {
        final row = find.text(day).first;
        await tester.scrollUntilVisible(row, 60, scrollable: find.byType(Scrollable).last);
        await tester.tap(row);
        await settle(tester);
      }

      PictureLayout layout() => tester.widget<RosterImage>(pictures).layout;
      await tick('10月4日');
      expect(layout(), PictureLayout.list);
      await tick('10月11日');
      expect(layout(), PictureLayout.dayColumns);
      expect(textsIn(tester, pictures), contains('2026年10月4日－10月11日'));
      for (final d in ['10月18日', '10月25日', '11月1日']) {
        await tick(d);
      }
      expect(layout(), PictureLayout.dayColumns);
      await tick('11月8日');
      expect(layout(), PictureLayout.dayRows);
      await share(tester, saver);
      expect(saver.shares.single, ['主日崇拜 2026年10月4日－11月8日.png']);
    });
  });

  group('a service that meets more than once a week', () {
    MemoryBackend church(List<int> weekdays) {
      final b = seededChurch();
      b.setServices('grace', [
        Service(id: 'sunday', name: '晨禱', weekdays: weekdays, duties: const ['司會']),
      ]);
      return b;
    }

    testWidgets('接下來 7 天 has them, the weekday under each date', (tester) async {
      await pumpApp(tester, church(const [DateTime.monday, DateTime.wednesday, DateTime.friday]));
      await open(tester);
      await pick(tester, '接下來 7 天');
      final texts = textsIn(tester, pictures);
      expect(texts, containsAllInOrder(['10月2日', '週五', '10月4日', '週日', '10月5日', '週一', '10月7日', '週三']));
      expect(texts, isNot(contains('10月9日')));
    });

    testWidgets('every weekday for six months: too many, said, and not shared', (tester) async {
      await pumpApp(tester, church(const [1, 2, 3, 4, 5]));
      await open(tester);
      await pick(tester, '6 個月');
      expect(find.text('天數太多，請選短一點的範圍'), findsOneWidget);
      expect(pictures, findsNothing);
      expect(button(tester).onPressed, isNull);
    });
  });

  group('six months', () {
    testWidgets('two pictures at once, in order, each saying which', (tester) async {
      final saver = Saver();
      await pumpApp(tester, seededChurch(), overrides: [fileSaverProvider.overrideWithValue(saver)]);
      await open(tester);
      await pick(tester, '6 個月');
      expect(pictures, findsNWidgets(2));
      expect(find.text('2026年10月到12月（1/2）'), findsOneWidget);
      expect(find.text('2027年1月到3月（2/2）'), findsOneWidget);
      expect(
        tester.getTopLeft(pictures.first).dx,
        lessThan(tester.getTopLeft(pictures.last).dx),
        reason: 'side by side',
      );
      expect(find.widgetWithText(FilledButton, '分享 2 張'), findsOneWidget);
      await share(tester, saver);
      expect(saver.shares, [
        ['主日崇拜 2026年10月到12月.png', '主日崇拜 2027年1月到3月.png'],
      ]);
      expect(saver.files.toSet(), hasLength(2));
    });

    testWidgets('read out: each preview says which it is', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpApp(tester, seededChurch());
      await open(tester);
      await pick(tester, '6 個月');
      for (final which in ['主日崇拜 2026年10月到12月（1/2）', '主日崇拜 2027年1月到3月（2/2）']) {
        final label = '$which\n以全螢幕檢視';
        expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
      }
      semantics.dispose();
    });

    testWidgets('a phone’s browser has both drawn before the tap', (tester) async {
      final saver = Saver();
      await pumpApp(
        tester,
        seededChurch(),
        overrides: [
          fileSaverProvider.overrideWithValue(saver),
          drawsBeforeTapProvider.overrideWithValue(true),
        ],
      );
      await open(tester);
      await pick(tester, '6 個月');
      for (var i = 0; i < 30; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump();
      }
      await tester.tap(find.byType(FilledButton).last);
      expect(saver.shares.single, hasLength(2), reason: 'in the tap itself');
      await settle(tester);
    });

    testWidgets('none of its months with a meeting: said, and not shared', (tester) async {
      final b = seededChurch();
      b.rosters['grace']!.clear();
      b.setServices('grace', const [
        Service(id: 'sunday', name: '特會', weekdays: [], duties: ['司會']),
      ]);
      await pumpApp(tester, b);
      await open(tester);
      for (final range in ['3 個月', '6 個月']) {
        await pick(tester, range);
        expect(find.text('這段時間沒有服事表'), findsOneWidget);
        expect(button(tester).onPressed, isNull);
      }
      await tapText(tester, '文字');
      await pick(tester, '3 個月');
      expect(find.text('這段時間沒有服事表'), findsOneWidget);
    });
  });

  group('while it is being shared', () {
    /// Six months with [saver], 分享 tapped and nothing drawn yet.
    Future<MemoryBackend> sharing(WidgetTester tester, Saver saver, {MemoryBackend? church}) async {
      final b = church ?? seededChurch();
      await pumpApp(tester, b, overrides: [fileSaverProvider.overrideWithValue(saver)]);
      await open(tester);
      await pick(tester, '6 個月');
      await tester.tap(find.byType(FilledButton).last);
      await tester.pump();
      return b;
    }

    testWidgets('neither the months, the 範圍, 標出異動 nor the format change', (tester) async {
      final b = seededChurch();
      b.rosters['grace']!['2026-10-04_sunday'] = sunday(10, 4, ['林同工']);
      b.rosters['grace']!['2026-10-11_sunday'] = sunday(10, 11, ['王牧師']);
      sharedBefore(
        b,
        [
          sunday(10, 4, ['陳志豪']),
          sunday(10, 11, ['王牧師']),
        ],
        months: const {10},
      );
      final saver = Saver();
      await sharing(tester, saver, church: b);
      final marking = find.text('標出 9月20日分享後的異動');
      expect(marking, findsOneWidget);
      for (final what in [
        find.byTooltip('後 6 個月'),
        marking,
        find.text('範圍'),
        find.text('文字'),
        pictures.first,
      ]) {
        await tester.tap(what, warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.fling(pictures.first, const Offset(-300, 0), 1500, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 50));
      expect(saver.shares, isEmpty, reason: 'still drawing');
      expect(find.text('2026年10月到2027年3月'), findsOneWidget);
      expect(tester.widget<SwitchRow>(find.byType(SwitchRow)).value, isTrue);
      expect(find.text('自訂'), findsNothing, reason: 'no menu');
      expect(find.byType(PictureViewer), findsNothing);
      expect(find.byKey(const ValueKey('copy-preview'), skipOffstage: false), findsNothing);
      await drawn(tester, () => saver.shares.isNotEmpty);
      expect(saver.shares.single, ['主日崇拜 2026年10月到12月.png', '主日崇拜 2027年1月到3月.png']);

      await tester.tap(find.byTooltip('後 6 個月'));
      await settle(tester);
      expect(find.text('2027年4月到9月'), findsOneWidget, reason: 'and again once shared');
    });

    testWidgets('someone changes the roster: drawn again, the same in the picture as kept', (tester) async {
      final saver = Saver();
      final b = await sharing(tester, saver);
      // The first of the two drawn, the change comes before the second is.
      b.rosters['grace']!['2026-10-04_sunday'] = sunday(10, 4, ['陳志豪']);
      b.notify();
      await settle(tester);
      await drawn(tester, () => saver.shares.isNotEmpty);
      expect(on(b.shareSnapshots['grace']!['sunday_2026-10'], '2026-10-04'), ['陳志豪']);
      // Nothing changed since: shared again, the same pictures.
      expect(textsIn(tester, pictures).where((t) => t.contains('異動')), isEmpty);
      await share(tester, saver);
      expect(saver.files, hasLength(4));
      expect(listEquals(saver.files[0], saver.files[2]), isTrue);
      expect(listEquals(saver.files[1], saver.files[3]), isTrue);
    });

    testWidgets('read again and only frames later there: waited for, shared as it is now', (tester) async {
      const lead = Member(uid: 'mei', name: '李美玉', identities: [DutyLead('sunday', '司會')]);
      final slow = <int>{};
      final read = Completer<void>();
      final b = seededChurch(
        as: lead,
        into: _Unread(slow, until: read.future),
      );
      final saver = Saver();
      await sharing(tester, saver, church: b);
      // Now arranging all of it, what was last shared is read again.
      slow.add(10);
      b.members['grace']!['mei'] = const Member(uid: 'mei', name: '李美玉', role: Role.admin);
      b.rosters['grace']!['2026-10-04_sunday'] = sunday(10, 4, ['陳志豪']);
      b.notify();
      final failed = find.text('發生錯誤，請再試一次');
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump();
        expect(failed, findsNothing, reason: 'frame $i');
      }
      expect(saver.shares, isEmpty, reason: 'still being read');
      read.complete();
      await drawn(tester, () => saver.shares.isNotEmpty);
      expect(failed, findsNothing);
      expect(saver.shares, hasLength(1));
      final kept = b.shareSnapshots['grace']!['sunday_2026-10']!;
      expect(on(kept, '2026-10-04'), ['陳志豪']);
      // Nothing changed since: the same pictures, so those had it too.
      await share(tester, saver);
      expect(listEquals(saver.files[0], saver.files[2]), isTrue);
    });

    testWidgets('nothing left to draw: said, nothing shared nor kept', (tester) async {
      final saver = Saver();
      final b = await sharing(tester, saver);
      b.rosters['grace']!.clear();
      b.setServices('grace', const [
        Service(id: 'sunday', name: '主日崇拜', weekdays: [], duties: ['司會']),
      ]);
      await settle(tester);
      final said = find.text('發生錯誤，請再試一次');
      await drawn(tester, () => said.evaluate().isNotEmpty);
      expect(said, findsOneWidget);
      expect(saver.shares, isEmpty);
      expect(b.shareSnapshots['grace'] ?? const {}, isEmpty);
    });
  });

  testWidgets('a month of many duties: three pixels a point as ever, however large', (tester) async {
    final duties = [for (var i = 1; i <= 60; i++) '服事項目$i'];
    final b = seededChurch();
    b.setServices('grace', [
      Service(id: 'sunday', name: '主日崇拜', weekdays: const [DateTime.sunday], duties: duties),
    ]);
    b.rosters['grace']!['2026-10-04_sunday'] = Roster(
      type: 'sunday',
      day: Day(2026, 10, 4),
      duties: [
        for (final d in duties) Duty(role: d, people: const ['陳志玲', '游怡柏']),
      ],
    );
    final saver = Saver();
    await pumpApp(tester, b, overrides: [fileSaverProvider.overrideWithValue(saver)]);
    await open(tester);
    await share(tester, saver);
    final size = tester.renderObject<RenderBox>(pictures).size;
    expect(size.width * size.height * 9, greaterThan(12e6), reason: 'larger than a season may be');
    // A PNG's width and height, after its first 16 bytes.
    final png = ByteData.sublistView(saver.files.single);
    expect(png.getUint32(16), (size.width * 3).ceil());
    expect(png.getUint32(20), (size.height * 3).ceil());
  });

  group('異動 kept', () {
    final days = [
      sunday(10, 4, ['林同工']),
      sunday(10, 11, ['王牧師']),
      sunday(10, 18, ['陳志豪']),
      sunday(11, 1, ['李美玉']),
      sunday(11, 8, ['林同工']),
      sunday(12, 6, ['王牧師']),
      sunday(12, 13, ['陳志豪']),
    ];
    final now = {
      ...{for (final d in days) d.id: d},
      '2026-10-04_sunday': sunday(10, 4, ['李美玉']),
      '2026-10-11_sunday': sunday(10, 11, ['李美玉']),
      '2026-11-01_sunday': sunday(11, 1, ['陳志豪']),
    };

    MemoryBackend church({MemoryBackend? into, Set<int> shared = const {10, 11, 12}}) {
      final b = seededChurch(into: into);
      b.rosters['grace']!
        ..clear()
        ..addAll(now);
      sharedBefore(b, days, months: shared);
      return b;
    }

    Future<Saver> openWith(WidgetTester tester, MemoryBackend b, {Saver? saver}) async {
      final s = saver ?? Saver();
      await pumpApp(tester, b, overrides: [fileSaverProvider.overrideWithValue(s)]);
      await open(tester);
      return s;
    }

    ShareSnapshot? kept(MemoryBackend b, int month) => b.shareSnapshots['grace']!['sunday_2026-$month'];

    testWidgets('下次: only that day, the month’s others still marked against 20 September', (tester) async {
      final b = church();
      final saver = await openWith(tester, b);
      await pick(tester, '下次・10月4日');
      expect(textsIn(tester, pictures), contains('9月20日分享後有 1 處異動'));
      await share(tester, saver);
      expect(on(kept(b, 10), '2026-10-04'), ['李美玉']);
      expect(on(kept(b, 10), '2026-10-11'), ['王牧師'], reason: 'as it was last sent');
      expect(on(kept(b, 10), '2026-10-18'), ['陳志豪']);
      expect(kept(b, 10)!.atOf('2026-10-11'), DateTime.utc(2026, 9, 20, 4));
      expect(kept(b, 10)!.atOf('2026-10-04'), testNow);

      await pick(tester, '1 個月');
      expect(textsIn(tester, pictures), contains('9月20日分享後有 1 處異動'), reason: 'the 11th only');
    });

    testWidgets('自訂 over two months: a day of each', (tester) async {
      final b = church();
      final saver = await openWith(tester, b);
      await pick(tester, '自訂');
      for (final d in ['10月11日', '11月1日']) {
        final row = find.text(d).first;
        await tester.scrollUntilVisible(row, 60, scrollable: find.byType(Scrollable).last);
        await tester.tap(row);
        await settle(tester);
      }
      await share(tester, saver);
      expect(on(kept(b, 10), '2026-10-04'), ['林同工']);
      expect(on(kept(b, 10), '2026-10-11'), ['李美玉']);
      expect(on(kept(b, 11), '2026-11-01'), ['陳志豪']);
      expect(on(kept(b, 11), '2026-11-08'), ['林同工']);
      expect(kept(b, 12)!.at, DateTime.utc(2026, 9, 20, 4), reason: 'not touched');
    });

    testWidgets('three months: each its own', (tester) async {
      final b = church();
      final saver = await openWith(tester, b);
      await pick(tester, '3 個月');
      expect(textsIn(tester, pictures), contains('9月20日分享後有 3 處異動'));
      expect(find.text('標出 9月20日分享後的異動'), findsOneWidget);
      await share(tester, saver);
      for (final m in [10, 11, 12]) {
        expect(kept(b, m)!.at, testNow, reason: '$m');
      }
      expect(on(kept(b, 10), '2026-10-04'), ['李美玉']);
      expect(on(kept(b, 11), '2026-11-01'), ['陳志豪']);
      expect(textsIn(tester, pictures).where((t) => t.contains('異動')), isEmpty);
    });

    testWidgets('one month of three that cannot be read is left as it is', (tester) async {
      final into = _Unread({11});
      final b = church(into: into);
      final saver = await openWith(tester, b);
      await pick(tester, '3 個月');
      expect(textsIn(tester, pictures), contains('9月20日分享後有 2 處異動'), reason: 'October’s');
      await share(tester, saver);
      expect(saver.shares, hasLength(1), reason: 'shared all the same');
      expect(kept(b, 10)!.at, testNow);
      expect(kept(b, 12)!.at, testNow);
      expect(kept(b, 11)!.at, DateTime.utc(2026, 9, 20, 4));
      expect(on(kept(b, 11), '2026-11-01'), ['李美玉']);
    });

    testWidgets('someone else shared it meanwhile: theirs stays for the days not on mine', (tester) async {
      final b = church();
      final saver = await openWith(tester, b);
      await pick(tester, '下次・10月4日');
      final theirs = SharedMonth.of(
        service: 'sunday',
        month: Day(2026, 10, 1),
        duties: sundayService.duties,
        days: [
          sunday(10, 4, ['林同工']),
          sunday(10, 11, ['李美玉']),
        ],
      );
      final at = DateTime.utc(2026, 9, 28, 4);
      b.shareSnapshots['grace']![theirs.id] = ShareSnapshot(month: theirs, at: at, by: 'pastor');
      await share(tester, saver);
      expect(on(kept(b, 10), '2026-10-04'), ['李美玉']);
      expect(on(kept(b, 10), '2026-10-11'), ['李美玉'], reason: 'as they sent it');
      expect(kept(b, 10)!.atOf('2026-10-11'), at);
    });

    testWidgets('a month not read when shown is left alone, though it can be read by now', (tester) async {
      final into = _Unread({11});
      final b = church(into: into);
      final saver = await openWith(tester, b);
      await pick(tester, '3 個月');
      into.months.clear();
      await share(tester, saver);
      expect(kept(b, 10)!.at, testNow);
      expect(kept(b, 11)!.at, DateTime.utc(2026, 9, 20, 4), reason: 'its changes were not marked');
      expect(on(kept(b, 11), '2026-11-01'), ['李美玉']);
    });

    testWidgets('closed unused, or failed: nothing kept, nor the 範圍', (tester) async {
      for (final saver in [Saver(done: false), Saver(fails: true)]) {
        final b = church();
        await openWith(tester, b, saver: saver);
        await pick(tester, '3 個月');
        await share(tester, saver);
        expect(saver.shares, hasLength(1));
        for (final m in [10, 11, 12]) {
          expect(kept(b, m)!.at, DateTime.utc(2026, 9, 20, 4), reason: '$m');
        }
        expect(await phonePrefs(), isNot(contains('rosterShare.imageRange')));
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('one switch for both pictures of six months, each with its own count', (tester) async {
      final b = church();
      b.rosters['grace']!['2027-01-03_sunday'] = sunday(1, 3, ['李美玉'], year: 2027);
      final january = SharedMonth.of(
        service: 'sunday',
        month: Day(2027, 1, 1),
        duties: sundayService.duties,
        days: [
          sunday(1, 3, ['林同工'], year: 2027),
          sunday(1, 10, ['王牧師'], year: 2027),
        ],
      );
      b.rosters['grace']!['2027-01-10_sunday'] = sunday(1, 10, ['王牧師'], year: 2027);
      b.shareSnapshots['grace']![january.id] = ShareSnapshot(
        month: january,
        at: DateTime.utc(2026, 9, 25, 4),
        by: 'editor',
      );
      await openWith(tester, b);
      await pick(tester, '6 個月');
      expect(find.text('9月20日分享後有 3 處異動'), findsOneWidget);
      expect(find.text('9月25日分享後有 1 處異動'), findsOneWidget);
      await tapText(tester, '標出 9月20日分享後的異動');
      expect(find.byType(MarkedName), findsNothing);
      expect(find.textContaining('處異動'), findsNothing);
    });
  });

  group('full screen', () {
    testWidgets('tapped, the very file that is shared; closed again', (tester) async {
      final saver = Saver();
      await pumpApp(tester, seededChurch(), overrides: [fileSaverProvider.overrideWithValue(saver)]);
      await open(tester);
      expect(find.bySemanticsLabel('以全螢幕檢視'), findsOneWidget);
      await tester.tap(find.byType(RosterImage), warnIfMissed: false);
      await settle(tester);
      final image = find.descendant(of: find.byType(PictureViewer), matching: find.byType(Image));
      await drawn(tester, () => image.evaluate().isNotEmpty);
      final looked = (tester.widget<Image>(image).image as MemoryImage).bytes;
      await tester.tap(find.byTooltip('關閉'));
      await settle(tester);
      expect(find.byType(PictureViewer), findsNothing);
      await share(tester, saver);
      expect(identical(saver.files.single, looked), isTrue);
    });

    testWidgets('the second of two opens on it', (tester) async {
      await pumpApp(tester, seededChurch());
      await open(tester);
      await pick(tester, '6 個月');
      await tester.tap(pictures.last, warnIfMissed: false);
      await settle(tester);
      expect(find.text('2/2'), findsOneWidget);
      await drawn(tester, () => find.byType(Image).evaluate().length >= 2);
    });
  });

  for (final scale in [1.0, 1.5]) {
    testWidgets('390 wide, text ×$scale: 14 duties of three, six months; nothing overflows', (tester) async {
      final duties = [for (var i = 1; i <= 14; i++) '服事項目$i'];
      final b = seededChurch();
      b.setServices('grace', [
        Service(id: 'sunday', name: '主日崇拜', weekdays: const [DateTime.sunday], duties: duties),
      ]);
      b.rosters['grace']!.clear();
      for (var d = Day(2026, 11, 1); d.isBefore(Day(2027, 5, 1)); d = d.addDays(7)) {
        b.rosters['grace']!['${d.key}_sunday'] = Roster(
          type: 'sunday',
          day: d,
          duties: [
            for (final duty in duties) Duty(role: duty, people: const ['陳志玲', '游怡柏', '楊豪惠']),
          ],
        );
      }
      await pumpApp(tester, b, textScale: scale);
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      await settle(tester);
      await open(tester, month: Day(2026, 11, 1));
      for (final range in ['3 個月', '6 個月']) {
        await pick(tester, range);
        expect(tester.takeException(), isNull, reason: range);
        expect(tester.getRect(find.byType(FilledButton).last).bottom, lessThanOrEqualTo(844), reason: range);
        for (final p in tester.renderObjectList<RenderParagraph>(
          find.descendant(of: pictures, matching: find.byType(RichText)),
        )) {
          if (p.text.toPlainText() case '陳志玲' || '游怡柏' || '楊豪惠') {
            expect(p.size.width, greaterThanOrEqualTo(p.getMaxIntrinsicWidth(double.infinity)));
          }
        }
        expect(find.descendant(of: pictures, matching: find.text('陳志玲')), findsWidgets);
      }
      await tapText(tester, '文字');
      await pick(tester, '3 個月');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('in English: the year after the months', (tester) async {
    await pumpApp(tester, seededChurch(), deviceLocales: const [Locale('en', 'US')]);
    await open(tester);
    await tapText(tester, 'Range');
    expect(find.text('Next · Oct 4'), findsOneWidget);
    await tapText(tester, '3 months');
    expect(find.text('October to December 2026'), findsWidgets);
    expect(find.byTooltip('Next 3 months'), findsOneWidget);
    await tapText(tester, 'Range');
    await tapText(tester, '6 months');
    expect(find.text('October 2026 to March 2027'), findsOneWidget);
    expect(find.text('Share 2 images'), findsOneWidget);
  });

  for (final locale in L10n.supportedLocales) {
    testWidgets('390 wide in $locale: the menu and the months whole', (tester) async {
      final l10n = lookupL10n(locale);
      await pumpApp(tester, seededChurch(), deviceLocales: [locale]);
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      await settle(tester);
      // From November: the longest names, over two years.
      await open(tester, month: Day(2026, 11, 1));
      final row = find.byType(ShareRange<RosterRange>);
      void whole(Finder of) {
        for (final p in tester.renderObjectList<RenderParagraph>(
          find.descendant(of: of, matching: find.byType(RichText)),
        )) {
          expect(p.didExceedMaxLines, isFalse, reason: p.text.toPlainText());
          expect(p.size.width, greaterThanOrEqualTo(p.getMinIntrinsicWidth(double.infinity)));
        }
        expect(tester.takeException(), isNull);
      }

      for (final months in [3, 6, 1]) {
        await tester.tap(row);
        await settle(tester);
        final item = find.widgetWithText(PopupMenuItem<RosterRange>, l10n.shareRosterMonths(months));
        expect(item, findsOneWidget);
        expect(
          tester.renderObject<RenderBox>(find.descendant(of: item, matching: find.byType(Text))).size.height,
          lessThan(30),
        );
        whole(item);
        await tester.tap(item);
        await settle(tester);
        expect(find.descendant(of: row, matching: find.text(l10n.shareRosterMonths(months))), findsOneWidget);
        final said = find.descendant(of: find.byType(ShareMonths), matching: find.byType(Text));
        expect(said, findsOneWidget);
        whole(find.byType(ShareMonths));
      }
    });
  }

  test('1 month, 3 months: each language’s own', () {
    List<String> of(String code) => [
      for (final n in [1, 3, 6]) lookupL10n(Locale(code)).shareRosterMonths(n),
    ];
    expect(of('zh'), ['1 個月', '3 個月', '6 個月']);
    expect(of('en'), ['1 month', '3 months', '6 months']);
    expect(of('de'), ['1 Monat', '3 Monate', '6 Monate']);
    expect(of('es'), ['1 mes', '3 meses', '6 meses']);
    expect(of('it'), ['1 mese', '3 mesi', '6 mesi']);
    expect(of('pt'), ['1 mês', '3 meses', '6 meses']);
    expect(of('ja'), ['1か月', '3か月', '6か月']);
    expect(of('ko'), ['1개월', '3개월', '6개월']);
    expect(
      lookupL10n(const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans')).shareRosterMonths(3),
      '3 个月',
    );
  });

  test('two sentences end each with its full stop, one with none', () {
    for (final locale in L10n.supportedLocales) {
      final said = lookupL10n(locale).shareRosterTooMany;
      final stops = RegExp('[.。]').allMatches(said).length;
      expect(stops, locale.languageCode == 'zh' ? 0 : 2, reason: '$locale: $said');
    }
  });
}
