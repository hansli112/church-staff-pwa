import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/design/delayed_spinner.dart';

void main() {
  Future<void> pumpSpinner(WidgetTester tester) =>
      tester.pumpWidget(const Directionality(textDirection: TextDirection.ltr, child: DelayedSpinner()));

  testWidgets('nothing for the first second', (tester) async {
    await pumpSpinner(tester);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.pump(const Duration(milliseconds: 999));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('after a second, a spinner in the middle', (tester) async {
    await pumpSpinner(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(tester.getCenter(find.byType(CircularProgressIndicator)), tester.getCenter(find.byType(DelayedSpinner)));
    await tester.pumpWidget(const SizedBox());
  });

  // Ending with the timer still pending would fail the test itself.
  testWidgets('gone before the second is up: its timer goes with it', (tester) async {
    await pumpSpinner(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpWidget(const SizedBox());
  });
}
