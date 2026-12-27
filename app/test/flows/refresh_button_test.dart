import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/features/common/refresh_button.dart';
import 'package:martha/l10n/app_localizations.dart';
import 'package:martha/state/providers.dart';

Widget _app(Future<void> Function() onRefresh, {bool web = true, bool hidden = false}) => ProviderScope(
  overrides: [isWebProvider.overrideWithValue(web), hideRefreshProvider.overrideWithValue(hidden)],
  child: MaterialApp(
    locale: const Locale('zh'),
    localizationsDelegates: L10n.localizationsDelegates,
    supportedLocales: L10n.supportedLocales,
    home: Scaffold(
      appBar: AppBar(actions: [RefreshButton(onRefresh: onRefresh)]),
    ),
  ),
);

VoidCallback? _onPressed(WidgetTester tester) => tester.widget<IconButton>(find.byType(IconButton)).onPressed;

void main() {
  testWidgets('重新整理 is off while it reads, and on again after', (tester) async {
    final done = Completer<void>();
    var reads = 0;
    await tester.pumpWidget(
      _app(() {
        reads++;
        return done.future;
      }),
    );
    expect(_onPressed(tester), isNotNull);
    await tester.tap(find.byTooltip('重新整理'));
    await tester.pump();
    expect(_onPressed(tester), isNull);
    done.complete();
    await tester.pump();
    expect(_onPressed(tester), isNotNull);
    expect(reads, 1);
  });

  testWidgets('not in the app', (tester) async {
    await tester.pumpWidget(_app(() async {}, web: false));
    expect(find.byType(IconButton), findsNothing);
  });

  testWidgets('nor on a web build taking the Android screenshots', (tester) async {
    await tester.pumpWidget(_app(() async {}, hidden: true));
    expect(find.byType(IconButton), findsNothing);
  });
}
