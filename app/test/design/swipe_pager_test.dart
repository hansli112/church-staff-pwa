import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/design/swipe_pager.dart';

// SwipePager on its own: the turns the screens' tests do not reach.

/// Pages 0 to 5, [page] shown, each its number; what it turned to, told.
class _Pages extends StatefulWidget {
  const _Pages({required this.told});

  final List<int> told;

  @override
  State<_Pages> createState() => _PagesState();
}

class _PagesState extends State<_Pages> {
  var page = 0;

  void show(int p) => setState(() => page = p);

  @override
  Widget build(BuildContext context) => SwipePager<int>(
    page: page,
    step: (p, by) => p + by < 0 || p + by > 5 ? null : p + by,
    onChanged: (p) {
      widget.told.add(p);
      setState(() => page = p);
    },
    builder: (context, p) => SizedBox.expand(child: Center(child: Text('page $p'))),
  );
}

Future<(_PagesState, List<int>)> pumpPages(WidgetTester tester) async {
  final told = <int>[];
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: _Pages(told: told)),
    ),
  );
  return (tester.state<_PagesState>(find.byType(_Pages)), told);
}

/// Pages 0 to 5, 2 shown, each counting [built] as it builds; a title
/// told by onTurn with [turn], and pages kept as the pager is built again
/// with [keep], as the calendar has them.
class _Counted extends StatefulWidget {
  const _Counted({required this.built, required this.told, this.turn = false, this.keep = false});

  final List<int> built;
  final List<int> told;
  final bool turn;
  final bool keep;

  @override
  State<_Counted> createState() => _CountedState();
}

class _CountedState extends State<_Counted> {
  var page = 2;
  int? title;

  @override
  Widget build(BuildContext context) {
    int? step(int p, int by) => p + by < 0 || p + by > 5 ? null : p + by;
    void onChanged(int p) {
      widget.told.add(p);
      setState(() => page = p);
    }

    final onTurn = widget.turn ? (int p) => title = p : null;
    Widget builder(BuildContext context, int p) => _CountedPage(p, widget.built);
    return widget.keep
        ? SwipePager<int>(
            page: page,
            step: step,
            onTurn: onTurn,
            onChanged: onChanged,
            builtFrom: 'the same',
            builder: builder,
          )
        : SwipePager<int>(page: page, step: step, onTurn: onTurn, onChanged: onChanged, builder: builder);
  }
}

class _CountedPage extends StatelessWidget {
  const _CountedPage(this.page, this.built);

  final int page;
  final List<int> built;

  @override
  Widget build(BuildContext context) {
    built.add(page);
    return SizedBox.expand(child: Center(child: Text('page $page')));
  }
}

/// Page 2 swiped to 3: [built] and [told] as the finger moves, as it lets
/// go and once it settles; [built] cleared after each.
Future<({List<int> moving, List<int> letGo, List<int> settled})> swipeOn(
  WidgetTester tester,
  List<int> built,
) async {
  await tester.pumpAndSettle();
  built.clear();
  final gesture = await tester.startGesture(const Offset(600, 300));
  for (var i = 1; i <= 10; i++) {
    await gesture.moveBy(const Offset(-50, 0), timeStamp: Duration(milliseconds: 50 * i));
    await tester.pump(const Duration(milliseconds: 16));
  }
  final moving = [...built];
  built.clear();
  await gesture.up(timeStamp: const Duration(milliseconds: 520));
  await tester.pump();
  final letGo = [...built];
  built.clear();
  await tester.pumpAndSettle();
  return (moving: moving, letGo: letGo, settled: [...built]);
}

double opacityOf(WidgetTester tester, String text) => tester
    .widget<FadeTransition>(find.ancestor(of: find.text(text), matching: find.byType(FadeTransition)).first)
    .opacity
    .value;

void main() {
  testWidgets('a jump further than one page fades in, without sliding through those between', (tester) async {
    final (pages, told) = await pumpPages(tester);
    pages.show(4);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(find.text('page 4'), findsOneWidget);
    expect(find.text('page 0'), findsNothing);
    expect(find.text('page 3'), findsNothing);
    expect(opacityOf(tester, 'page 4'), inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(opacityOf(tester, 'page 4'), 1);
    expect(told, isEmpty, reason: 'turned from outside: nothing to tell');
  });

  testWidgets('nothing past the last page: a drag that way stays put', (tester) async {
    final (pages, told) = await pumpPages(tester);
    await tester.timedDrag(find.text('page 0'), const Offset(300, 0), const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('page 0'), findsOneWidget);
    expect(tester.getCenter(find.text('page 0')).dx, 400);
    expect(told, isEmpty);
  });

  testWidgets('flicked back toward where it started, it goes back', (tester) async {
    final (_, told) = await pumpPages(tester);
    final gesture = await tester.startGesture(const Offset(600, 300));
    for (var i = 1; i <= 10; i++) {
      await gesture.moveBy(const Offset(-50, 0), timeStamp: Duration(milliseconds: 100 * i));
    }
    // Then quickly back the other way.
    for (var i = 1; i <= 3; i++) {
      await gesture.moveBy(const Offset(30, 0), timeStamp: Duration(milliseconds: 1000 + 10 * i));
    }
    await gesture.up(timeStamp: const Duration(milliseconds: 1040));
    await tester.pumpAndSettle();
    expect(find.text('page 0'), findsOneWidget);
    expect(find.text('page 1'), findsNothing);
    expect(told, isEmpty);
  });

  testWidgets('caught while turning, it follows the finger again from where it is', (tester) async {
    final (pages, told) = await pumpPages(tester);
    pages.show(1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final mid = tester.getCenter(find.text('page 1')).dx;
    expect(mid, inExclusiveRange(400, 1200), reason: 'on its way in');
    // Caught, and pulled back the way it came: page 0 again.
    final gesture = await tester.startGesture(const Offset(400, 300));
    await gesture.moveBy(const Offset(20, 0));
    await tester.pump();
    expect(tester.getCenter(find.text('page 1')).dx, moreOrLessEquals(mid + 20, epsilon: 1), reason: 'stopped');
    for (var i = 1; i <= 10; i++) {
      await gesture.moveBy(const Offset(60, 0), timeStamp: Duration(milliseconds: 100 * i));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('page 0'), findsOneWidget);
    expect(find.text('page 1'), findsNothing);
    expect(told, [0], reason: 'page 1 was asked for; back on 0, it is told');
  });

  testWidgets('‹ › tapped again mid-slide carries on to the page after, without a jump', (tester) async {
    final (pages, _) = await pumpPages(tester);
    pages.show(1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final one = tester.getCenter(find.text('page 1')).dx;
    pages.show(2);
    await tester.pump();
    expect(tester.getCenter(find.text('page 1')).dx, moreOrLessEquals(one, epsilon: 1));
    await tester.pumpAndSettle();
    expect(find.text('page 2'), findsOneWidget);
    expect(find.text('page 1'), findsNothing);
    expect(tester.getCenter(find.text('page 2')).dx, 400);
  });

  // Before the pages were kept (2026-11-30), a swipe built page 2 and 3 as
  // it began, both again as it was let go and 3 once more as it settled:
  // five builds while the pages moved or came to rest.
  testWidgets('a swipe builds no page while the pages move: those beside were built ahead, and are again once it '
      'settles', (tester) async {
    final built = <int>[];
    final told = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: _Counted(built: built, told: told, turn: true, keep: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('page 3'), findsNothing, reason: 'built ahead, out of sight');
    expect(find.text('page 3', skipOffstage: false), findsOneWidget);
    final pages = tester.state<_CountedState>(find.byType(_Counted));

    final swipe = await swipeOn(tester, built);
    expect(swipe.moving, isEmpty, reason: 'page 3 was ready');
    expect(swipe.letGo, isEmpty, reason: 'only the title changes as it is let go');
    expect(pages.title, 3);
    expect(swipe.settled..sort(), [2, 4], reason: 'page 3 kept; 2 and 4 built ahead, 2 afresh');
    expect(told, [3], reason: 'told once it settled');
    expect(find.text('page 3'), findsOneWidget);
    expect(tester.getCenter(find.text('page 3')).dx, 400);
  });

  testWidgets('not told what the pages are built from, the page shown is built again once, as it settles', (
    tester,
  ) async {
    final built = <int>[];
    final told = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: _Counted(built: built, told: told, turn: true),
        ),
      ),
    );
    final swipe = await swipeOn(tester, built);
    expect(swipe.moving, isEmpty);
    expect(swipe.letGo, isEmpty);
    expect(swipe.settled.where((p) => p == 3), hasLength(1));
    expect(told, [3]);
  });

  testWidgets('without onTurn, onChanged is told as the finger lets go', (tester) async {
    final built = <int>[];
    final told = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: _Counted(built: built, told: told),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(const Offset(600, 300));
    for (var i = 1; i <= 10; i++) {
      await gesture.moveBy(const Offset(-50, 0), timeStamp: Duration(milliseconds: 50 * i));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(told, isEmpty);
    await gesture.up(timeStamp: const Duration(milliseconds: 520));
    expect(told, [3]);
    await tester.pumpAndSettle();
    expect(told, [3]);
    expect(find.text('page 3'), findsOneWidget);
  });
}
