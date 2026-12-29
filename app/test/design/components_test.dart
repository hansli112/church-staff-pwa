import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/core/design/theme.dart';
import 'package:martha/core/design/tokens.dart';
import 'package:martha/core/languages.dart';
import 'package:martha/features/dev/component_gallery.dart';
import 'package:martha/l10n/app_localizations.dart';

import '../support/harness.dart';

double _luminance(Color c) {
  double channel(double v) => v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}

double contrast(Color a, Color b) {
  final la = _luminance(a), lb = _luminance(b);
  return (max(la, lb) + 0.05) / (min(la, lb) + 0.05);
}

void main() {
  group('contrast (WCAG, design principles)', () {
    for (final (name, c) in [
      ('light', AppColors.light),
      ('dark', AppColors.dark),
    ]) {
      test('$name text on background and surface is at least 4.5:1', () {
        for (final bg in [c.background, c.surface, c.surfaceRaised]) {
          for (final fg in [
            c.label,
            c.secondaryLabel,
            c.accent,
            c.destructive,
          ]) {
            expect(
              contrast(fg, bg),
              greaterThanOrEqualTo(4.5),
              reason: '$fg on $bg',
            );
          }
        }
        expect(contrast(c.onAccent, c.accent), greaterThanOrEqualTo(4.5));
        expect(contrast(c.accent, c.accentSoft), greaterThanOrEqualTo(4.5));
      });

      test('$name icons that mean something (chevrons) are at least 3:1', () {
        for (final bg in [c.surface, c.surfaceRaised]) {
          expect(contrast(c.tertiaryLabel, bg), greaterThanOrEqualTo(3), reason: 'on $bg');
        }
      });

      test('$name selected segment stands out from its track, its label readable', () {
        expect(c.segment, isNot(c.fill));
        expect(contrast(c.label, c.segment), greaterThanOrEqualTo(4.5));
        expect(contrast(c.label, c.fill), greaterThanOrEqualTo(4.5));
      });
    }

    for (final (name, brightness, c) in [
      ('light', Brightness.light, AppColors.light),
      ('dark', Brightness.dark, AppColors.dark),
    ]) {
      test('$name text field has an outline of 3:1 against every surface it sits on (WCAG 1.4.11)', () {
        final t = buildTheme(brightness).inputDecorationTheme;
        for (final border in [t.enabledBorder, t.border]) {
          final side = (border! as OutlineInputBorder).borderSide;
          expect(side.style, BorderStyle.solid);
          expect(side.width, greaterThanOrEqualTo(1));
          for (final bg in [c.background, c.surface, c.surfaceRaised]) {
            expect(contrast(side.color, bg), greaterThanOrEqualTo(3), reason: '${side.color} on $bg');
          }
        }
      });

      test('$name text field: disabled and focused-error outlines are set', () {
        final t = buildTheme(brightness).inputDecorationTheme;
        expect((t.disabledBorder! as OutlineInputBorder).borderSide.color, c.separator);
        final fe = (t.focusedErrorBorder! as OutlineInputBorder).borderSide;
        expect(fe.color, c.destructive);
        expect(contrast(fe.color, t.fillColor!), greaterThanOrEqualTo(3));
      });

      test('$name text field: typed text and hint are readable on its fill', () {
        final t = buildTheme(brightness).inputDecorationTheme;
        expect(t.filled, isTrue);
        expect(contrast(c.label, t.fillColor!), greaterThanOrEqualTo(4.5));
        expect(contrast(t.hintStyle!.color!, t.fillColor!), greaterThanOrEqualTo(4.5));
        expect(contrast(t.labelStyle!.color!, t.fillColor!), greaterThanOrEqualTo(4.5));
        expect(
          contrast((t.focusedBorder! as OutlineInputBorder).borderSide.color, t.fillColor!),
          greaterThanOrEqualTo(3),
        );
        expect(
          contrast((t.errorBorder! as OutlineInputBorder).borderSide.color, t.fillColor!),
          greaterThanOrEqualTo(3),
        );
      });
    }

    testWidgets('every event tag colour is readable in both appearances', (
      tester,
    ) async {
      for (final brightness in Brightness.values) {
        await pumpWidgetInApp(tester, const SizedBox(), brightness: brightness);
        final context = tester.element(find.byType(SizedBox).first);
        for (var i = 0; i < EventColors.count; i++) {
          final colors = EventColors.of(context, i);
          expect(
            contrast(colors.fg, colors.bg),
            greaterThanOrEqualTo(4.5),
            reason: '$brightness #$i',
          );
        }
      }
    });
  });

  group('tap targets', () {
    for (final (platform, minimum) in [
      (TargetPlatform.iOS, 44.0),
      (TargetPlatform.android, 48.0),
    ]) {
      testWidgets('rows are at least $minimum on $platform', (tester) async {
        await pumpWidgetInApp(
          tester,
          ListSection(
            children: [ListRow(title: '一', onTap: () {})],
          ),
          platform: platform,
        );
        expect(
          tester.getSize(find.byType(ListRow)).height,
          greaterThanOrEqualTo(minimum),
        );
      });
    }

    testWidgets('a two-line row with a button is as tall as one without, its text as far in', (tester) async {
      await pumpWidgetInApp(
        tester,
        ListSection(
          children: [
            const ListRow(title: '青年', subtitle: '還沒填'),
            ListRow(
              title: '成人',
              subtitle: '1 個未填',
              tight: true,
              action: RowButton(compact: true, label: '填寫', onPressed: () {}),
            ),
            ListRow(
              title: '兒童',
              tight: true,
              action: RowButton(compact: true, label: '填寫', onPressed: () {}),
            ),
          ],
        ),
      );
      final rows = find.byType(ListRow);
      expect(tester.getSize(rows.at(0)).height, 66);
      expect(tester.getSize(rows.at(1)).height, 66);
      expect(tester.getTopLeft(findShown('成人')).dy - tester.getTopLeft(rows.at(1)).dy, 11);
      expect(tester.getBottomLeft(rows.at(1)).dy - tester.getBottomLeft(findShown('1 個未填')).dy, 11);
      // One line: the button sets the height.
      expect(tester.getSize(rows.at(2)).height, 52);
    });

    testWidgets('buttons are at least 48 tall', (tester) async {
      await pumpWidgetInApp(
        tester,
        Column(
          children: [
            PrimaryButton(label: '儲存', onPressed: () {}),
            SecondaryButton(label: '取消', onPressed: () {}),
          ],
        ),
      );
      expect(
        tester.getSize(find.byType(FilledButton)).height,
        greaterThanOrEqualTo(48),
      );
      expect(
        tester.getSize(find.byType(TextButton)).height,
        greaterThanOrEqualTo(48),
      );
    });
  });

  group('large text', () {
    const value = '台北（UTC+8）marthasit-dev.web.app/c/grace';

    testWidgets('a row puts its value under the title, whole', (tester) async {
      await pumpWidgetInApp(
        tester,
        ListSection(
          children: [ListRow(title: '主畫面名稱', value: value, onTap: () {})],
        ),
        textScale: 2,
      );
      final text = tester.widget<Text>(find.descendant(of: findShown(value), matching: find.byType(Text)));
      expect(text.maxLines, isNull);
      expect(text.overflow, isNot(TextOverflow.ellipsis));
      expect(
        tester.getTopLeft(findShown(value)).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(findShown('主畫面名稱')).dy),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('at the usual size the value stays on the trailing side', (tester) async {
      await pumpWidgetInApp(
        tester,
        const ListSection(
          children: [ListRow(title: '語言', value: '系統預設')],
        ),
      );
      expect(tester.getCenter(find.text('系統預設')).dy, tester.getCenter(find.text('語言')).dy);
    });

    testWidgets('a value too long for one line beside the title goes under it, whole, at any size', (tester) async {
      const value = '台北（UTC+8）・美國東部（UTC−4）・英國（UTC+1）';
      await pumpWidgetInApp(
        tester,
        const ListSection(
          children: [ListRow(title: '時區', value: value)],
        ),
        textScale: 1.3,
      );
      final text = tester.widget<Text>(find.descendant(of: findShown(value), matching: find.byType(Text)));
      expect(text.maxLines, isNull, reason: 'whole, not cut');
      expect(tester.getTopLeft(findShown(value)).dy, greaterThanOrEqualTo(tester.getBottomLeft(find.text('時區')).dy));
    });
  });

  testWidgets('choice rows keep the check’s place when not ticked, so their values line up', (tester) async {
    await pumpWidgetInApp(
      tester,
      const ListSection(
        children: [
          ListRow(title: '一', value: '這週', selected: true),
          ListRow(title: '二', value: '下週', selected: false),
        ],
      ),
    );
    expect(tester.getTopRight(find.text('這週')).dx, tester.getTopRight(find.text('下週')).dx);
  });

  testWidgets('a row’s leading icon is neutral; the accent is for actions and state', (tester) async {
    await pumpWidgetInApp(
      tester,
      ListRow(title: '通知', leading: const Icon(Symbols.notifications_rounded), onTap: () {}),
    );
    final context = tester.element(find.byIcon(Symbols.notifications_rounded));
    expect(IconTheme.of(context).color, AppColors.light.secondaryLabel);
  });

  test('white icons on the tiles of 我的 are at least 3:1', () {
    for (final tile in [
      TileColors.manage,
      TileColors.church,
      TileColors.support,
      TileColors.line,
      TileColors.neutral,
      TileColors.destructive,
    ]) {
      expect(contrast(const Color(0xFFFFFFFF), tile), greaterThanOrEqualTo(3), reason: '$tile');
    }
  });

  testWidgets('a date block shows month and date, reads the whole day, and only today is filled', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpWidgetInApp(
      tester,
      const Column(
        children: [
          DateBlock(month: '10月', day: 18, today: true, semanticLabel: '今天 · 10月18日 週日'),
          DateBlock(month: '10月', day: 25, today: false, semanticLabel: '10月25日 週日'),
        ],
      ),
    );
    expect(find.text('18'), findsOneWidget);
    expect(find.bySemanticsLabel('今天 · 10月18日 週日'), findsOneWidget);
    expect(find.bySemanticsLabel('10月'), findsNothing, reason: 'not the parts, read apart');
    Color fill(int i) =>
        (tester
                    .widget<Container>(
                      find.descendant(of: find.byType(DateBlock).at(i), matching: find.byType(Container)),
                    )
                    .decoration!
                as BoxDecoration)
            .color!;
    expect(fill(0), AppColors.light.accent);
    expect(fill(1), AppColors.light.fill);
    handle.dispose();
  });

  testWidgets('between rows with tiles the divider starts under the text, as in iOS Settings', (tester) async {
    await pumpWidgetInApp(
      tester,
      const ListSection(
        children: [
          ListRow(
            title: '同工',
            leading: IconTile(Symbols.group_rounded, color: TileColors.manage),
          ),
          ListRow(
            title: '邀請',
            leading: IconTile(Symbols.person_add_rounded, color: TileColors.manage),
          ),
        ],
      ),
    );
    final divider = tester.getTopLeft(find.byType(Divider)).dx;
    expect(divider, moreOrLessEquals(tester.getTopLeft(find.text('邀請')).dx, epsilon: 1));
  });

  testWidgets('a row inside another widget has its line under its text too, and as its leading changes', (
    tester,
  ) async {
    const tile = IconTile(Symbols.group_rounded, color: TileColors.manage);
    Future<void> pump(Widget? leading) => pumpWidgetInApp(
      tester,
      ListSection(
        children: [
          const ListRow(title: '同工', leading: tile),
          Semantics(
            selected: true,
            child: ListRow(title: '青年', leading: leading),
          ),
          SwipeAction(
            onAction: () {},
            child: ListRow(title: '通知', leading: leading),
          ),
          Builder(
            builder: (_) => ListRow(title: '奉獻統計', leading: leading),
          ),
          const TextField(),
        ],
      ),
    );
    List<double> lines() => [
      for (final e in find.byType(Divider).evaluate()) tester.getTopLeft(find.byWidget(e.widget)).dx,
    ];
    double text(String title) => tester.getTopLeft(find.text(title)).dx;

    await pump(tile);
    expect(lines(), [text('青年'), text('通知'), text('奉獻統計'), 32]);
    expect(text('通知'), greaterThan(32), reason: 'the card starts at 16, a row without a leading at 32');
    await pump(null);
    expect(lines(), [32, 32, 32, 32]);
  });

  testWidgets("a sheet's title a little too long for its bar is set smaller, not cut", (tester) async {
    Future<Text> title(String text) async {
      await pumpWidgetInApp(
        tester,
        SheetBar(
          title: text,
          actions: [SecondaryButton(label: '儲存', onPressed: () {})],
        ),
      );
      return tester.widget<Text>(find.text(text));
    }

    bool cut(String text) => tester
        .renderObject<RenderParagraph>(find.descendant(of: find.text(text), matching: find.byType(RichText)))
        .didExceedMaxLines;

    expect((await title('編輯活動')).style!.fontSize, 17);
    final long = '一' * 16;
    expect((await title(long)).style!.fontSize, inExclusiveRange(13, 17));
    expect(cut(long), isFalse);
    // Far too long: cut, rather than too small to read.
    final longest = '一' * 40;
    expect((await title(longest)).style!.fontSize, greaterThanOrEqualTo(13));
    expect(cut(longest), isTrue);
  });

  testWidgets('an avatar shows the first character of the name', (tester) async {
    await pumpWidgetInApp(tester, const Avatar('陳志玲'));
    expect(find.text('陳'), findsOneWidget);
  });

  testWidgets('body text is 17pt', (tester) async {
    await pumpWidgetInApp(tester, const ListRow(title: '內文'));
    final text = tester.widget<Text>(find.text('內文'));
    expect(text.style?.fontSize, 17);
  });

  group('behaviour', () {
    testWidgets('ListRow and SwitchRow respond to taps on the whole row', (
      tester,
    ) async {
      var taps = 0;
      var value = false;
      await pumpWidgetInApp(
        tester,
        StatefulBuilder(
          builder: (context, setState) => ListSection(
            children: [
              ListRow(title: '列', onTap: () => taps++),
              SwitchRow(
                title: '開關',
                value: value,
                onChanged: (v) => setState(() => value = v),
              ),
            ],
          ),
        ),
      );
      await tester.tap(find.text('列'));
      await tester.tap(find.text('開關'));
      await tester.pump();
      expect(taps, 1);
      expect(value, isTrue);
    });

    testWidgets('PrimaryButton ignores taps while busy', (tester) async {
      var taps = 0;
      await pumpWidgetInApp(
        tester,
        PrimaryButton(label: '儲存', busy: true, onPressed: () => taps++),
      );
      await tester.tap(find.byType(FilledButton));
      expect(taps, 0);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('PrimaryButton with hangIcon centres its words, the icon hung before them', (tester) async {
      await pumpWidgetInApp(
        tester,
        SizedBox(
          width: 300,
          child: PrimaryButton(label: '新增項目', icon: const Icon(Symbols.add_rounded), hangIcon: true, onPressed: () {}),
        ),
      );
      final button = tester.getCenter(find.byType(FilledButton)).dx;
      expect(tester.getCenter(find.text('新增項目')).dx, closeTo(button, 0.5));
      expect(tester.getCenter(find.byIcon(Symbols.add_rounded).first).dx, lessThan(button));
    });

    testWidgets('ListSection footerLinks are small links under it, each its own tap', (tester) async {
      final tapped = <String>[];
      await pumpWidgetInApp(
        tester,
        ListSection(
          footerLinks: [
            (label: '服務條款', onPressed: () => tapped.add('terms')),
            (label: '隱私權政策', onPressed: () => tapped.add('privacy')),
          ],
          children: const [ListRow(title: '每月支持')],
        ),
      );
      expect(tester.getTopLeft(find.text('服務條款')).dy, greaterThan(tester.getBottomLeft(find.text('每月支持')).dy));
      await tester.tap(find.text('隱私權政策'));
      await tester.tap(find.text('服務條款'));
      expect(tapped, ['privacy', 'terms']);
    });

    testWidgets('toast offers 復原 and runs it', (tester) async {
      var undone = false;
      await pumpWidgetInApp(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showToast(context, '已刪除', onUndo: () => undone = true),
            child: const Text('go'),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(find.text('已刪除'), findsOneWidget);
      await tester.tap(find.text('復原'));
      expect(undone, isTrue);
    });

    testWidgets('deferred undo commits after the window unless undone', (
      tester,
    ) async {
      var committed = 0;
      var restored = 0;
      await pumpWidgetInApp(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showDeferredUndo(
              context,
              '已移除',
              window: const Duration(seconds: 1),
              commit: () async => committed++,
              onUndo: () => restored++,
            ),
            child: const Text('go'),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('復原'));
      await tester.pumpAndSettle(const Duration(seconds: 2));
      expect((committed, restored), (0, 1));

      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect((committed, restored), (1, 1));
    });

    testWidgets('confirmDestructive has 取消 and the named action', (
      tester,
    ) async {
      bool? result;
      await pumpWidgetInApp(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await confirmDestructive(
              context,
              title: '退出〈恩典堂〉？',
              message: '需要重新邀請才能回來',
              action: '退出',
            ),
            child: const Text('go'),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(find.text('取消'), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(result, isFalse);

      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('退出'));
      await tester.pumpAndSettle();
      expect(result, isTrue);
    });

    for (final (platform, align) in [
      (TargetPlatform.iOS, TextAlign.center),
      (TargetPlatform.android, TextAlign.start),
    ]) {
      testWidgets("a dialog's message is ${align.name} on $platform, as the platform's own alerts", (tester) async {
        await pumpWidgetInApp(
          tester,
          Builder(
            builder: (context) => TextButton(
              onPressed: () => askChoice(context, title: '同一個人？', message: '合併後無法分開', yes: '合併', no: '取消'),
              child: const Text('go'),
            ),
          ),
          platform: platform,
        );
        await tester.tap(find.text('go'));
        await tester.pumpAndSettle();
        expect(tester.widget<BalancedText>(find.byType(BalancedText).last).textAlign, align);
      });
    }

    testWidgets('SearchField clears with its button', (tester) async {
      final seen = <String>[];
      await pumpWidgetInApp(tester, SearchField(onChanged: seen.add));
      await tester.enterText(find.byType(TextField), '王');
      await tester.pump();
      await tester.tap(find.byTooltip('清除'));
      await tester.pump();
      expect(seen, ['王', '']);
    });
  });

  // 安排服事's 完成: 「已儲存」 offering 通知 N 位同工, the longest action a
  // toast has, at 360 and 390 wide with a two-digit count (#197). On
  // Android's Martha Latin, so a Latin label is as wide as on a phone;
  // Chinese, Japanese and Korean are a square each, as their fonts draw them.
  group('toast with a long action, one line', () {
    for (final width in [360.0, 390.0]) {
      for (final language in AppLanguage.values) {
        testWidgets('${language.tag}, ${width.toInt()} wide', (tester) async {
          debugDefaultTargetPlatformOverride = TargetPlatform.android;
          try {
            await tester.runAsync(loadAppFont);
            late L10n l10n;
            await pumpWidgetInApp(
              tester,
              Builder(
                builder: (context) {
                  l10n = L10n.of(context);
                  return TextButton(
                    onPressed: () => showToast(
                      context,
                      l10n.saved,
                      action: (label: l10n.planNotifyAction(88), onPressed: () {}),
                    ),
                    child: const Text('go'),
                  );
                },
              ),
              platform: TargetPlatform.android,
              language: language,
            );
            tester.view.physicalSize = Size(width * 3, 800 * 3);
            await tester.pump();
            await tester.tap(find.text('go'));
            await tester.pumpAndSettle();
            final (saved, action) = (
              tester.getRect(find.text(l10n.saved)),
              tester.getRect(find.text(l10n.planNotifyAction(88))),
            );
            expect(action.left, greaterThan(saved.right), reason: 'beside it, not under it');
            expect(action.center.dy, moreOrLessEquals(saved.center.dy, epsilon: 2), reason: 'on the same line');
            for (final text in [l10n.saved, l10n.planNotifyAction(88)]) {
              final paragraph = tester.renderObject<RenderParagraph>(
                find.descendant(of: find.text(text), matching: find.byType(RichText)),
              );
              expect(paragraph.size.height, lessThan(paragraph.text.style!.fontSize! * 2), reason: '$text in one line');
              expect(paragraph.didExceedMaxLines, isFalse, reason: '$text not cut');
            }
          } finally {
            debugDefaultTargetPlatformOverride = null;
          }
        });
      }
    }
  });

  group('gallery', () {
    for (final brightness in Brightness.values) {
      testWidgets(
        'renders in $brightness at the largest text size without overflow',
        (tester) async {
          await pumpWidgetInApp(
            tester,
            const ComponentGallery(),
            brightness: brightness,
            textScale: 2.0,
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
          await tester.drag(find.byType(ListView), const Offset(0, -3000));
          await tester.pump();
          expect(tester.takeException(), isNull);
        },
      );
    }
  });
}
