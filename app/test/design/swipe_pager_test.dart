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
}
