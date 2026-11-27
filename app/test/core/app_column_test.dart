import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/app_column.dart';

void main() {
  Future<MediaQueryData> inner(WidgetTester tester, MediaQueryData outer) async {
    late MediaQueryData seen;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: outer,
          child: AppColumn(
            child: Builder(
              builder: (context) {
                seen = MediaQuery.of(context);
                return const SizedBox();
              },
            ),
          ),
        ),
      ),
    );
    return seen;
  }

  testWidgets('a phone on its side gets a 640 column with no side insets left in it', (tester) async {
    const sides = EdgeInsets.fromLTRB(59, 0, 59, 21);
    final mq = await inner(
      tester,
      const MediaQueryData(
        size: Size(874, 402),
        padding: sides,
        viewPadding: sides,
        viewInsets: EdgeInsets.fromLTRB(10, 0, 10, 0),
      ),
    );
    expect(mq.size, const Size(640, 402));
    expect(mq.padding, const EdgeInsets.only(bottom: 21));
    expect(mq.viewPadding, const EdgeInsets.only(bottom: 21));
    expect(mq.viewInsets, EdgeInsets.zero);
  });

  testWidgets('a margin narrower than the side insets leaves the rest of them to the column', (tester) async {
    const sides = EdgeInsets.fromLTRB(48, 0, 48, 0);
    final mq = await inner(
      tester,
      const MediaQueryData(size: Size(700, 400), padding: sides, viewPadding: sides),
    );
    expect(mq.size, const Size(640, 400));
    expect(mq.padding, const EdgeInsets.symmetric(horizontal: 18));
    expect(mq.viewPadding, const EdgeInsets.symmetric(horizontal: 18));
  });

  testWidgets('a window 640 wide or less is passed on as it is', (tester) async {
    const sides = EdgeInsets.fromLTRB(44, 47, 44, 34);
    const outer = MediaQueryData(size: Size(640, 900), padding: sides, viewPadding: sides);
    final mq = await inner(tester, outer);
    expect(mq.size, const Size(640, 900));
    expect(mq.padding, sides);
    expect(mq.viewPadding, sides);
  });
}
