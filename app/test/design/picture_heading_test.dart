import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/design/tokens.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/share_pages.dart';
import 'package:martha/features/rosters/roster_image.dart';

import '../support/harness.dart';

// A duty's name in the pictures, in Chinese as a phone sets it (#326): an
// iPhone's is 1.021em a character, the test font's just 1em, so these
// characters are loaded that wide. WideHan.ttf has only 敬拜主領奉獻教導兒童日學同工國.

void main() {
  setUpAll(() async {
    final bytes = File('test/support/fonts/WideHan.ttf').readAsBytesSync();
    await (FontLoader(appFontFamily!)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  });

  Future<Size> pump(
    WidgetTester tester,
    PictureLayout layout,
    List<String> duties, {
    String? theme,
    List<String> people = const [],
  }) async {
    await pumpWidgetInApp(
      tester,
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SingleChildScrollView(
          child: RosterImage(
            church: '恩典堂',
            title: '主日崇拜',
            layout: layout,
            days: [
              Roster(
                type: 'sunday',
                day: Day(2027, 1, 3),
                events: [if (theme != null) EventTag(name: theme, color: null)],
                duties: [Duty(role: duties.first, people: people)],
              ),
            ],
            duties: duties,
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    return tester.getSize(find.byType(RosterImage));
  }

  int lines(WidgetTester tester, String text) {
    final p = tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text(text), matching: find.byType(RichText)),
    );
    final boxes = p.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: text.length));
    return {for (final box in boxes) box.top}.length;
  }

  testWidgets('a season with nobody yet: four characters on one line', (tester) async {
    await pump(tester, PictureLayout.dayRows, ['敬拜主領', '奉獻教導']);
    expect(lines(tester, '敬拜主領'), 1);
    expect(lines(tester, '奉獻教導'), 1);
  });

  testWidgets('a longer one is still two lines, the picture hardly wider', (tester) async {
    final four = await pump(tester, PictureLayout.dayRows, List.generate(8, (i) => '敬拜主領$i'.substring(0, 4)));
    final seven = await pump(tester, PictureLayout.dayRows, ['兒童主日學同工', ...List.filled(7, '敬拜主領')]);
    expect(lines(tester, '兒童主日學同工'), 2);
    expect(seven.width, lessThan(four.width + 8));
  });

  testWidgets('a season’s 主題 of five characters is one line', (tester) async {
    await pump(tester, PictureLayout.dayRows, ['敬拜主領'], theme: '敬拜主日學');
    expect(lines(tester, '敬拜主日學'), 1);
  });

  testWidgets('one day: ten characters of names still on one line', (tester) async {
    const names = '敬拜主領奉獻教導兒童';
    await pump(tester, PictureLayout.list, ['敬拜'], people: [names]);
    expect(lines(tester, names), 1);
  });

  testWidgets('one day: six characters on one line', (tester) async {
    await pump(tester, PictureLayout.list, ['兒童主日學同']);
    expect(lines(tester, '兒童主日學同'), 1);
  });
}
