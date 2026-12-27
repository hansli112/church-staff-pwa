import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';

import '../support/harness.dart';
import '../support/seed.dart';

// 再試一次 and 復原 outlive the page they were made on: tapped once it is gone,
// they still do what they say.

const offline = CloudException(CloudErrorCode.unavailable);

Future<void> go(WidgetTester tester, String path) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
  await settle(tester);
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(findShown(text).last);
  await settle(tester);
}

void main() {
  group('my name, not saved', () {
    Future<MemoryBackend> failed(WidgetTester tester) async {
      final b = seededChurch();
      await pumpApp(tester, b);
      await go(tester, '/me/profile/name');
      await tester.enterText(find.byType(TextField), '王大衛');
      await tester.pump();
      b.failNextWrite = offline;
      await tapText(tester, '儲存');
      return b;
    }

    testWidgets('再試一次 saves it, its page closed as it was', (tester) async {
      final b = await failed(tester);
      await tapText(tester, '再試一次');
      expect(b.users['pastor']!.name, '王大衛');
      expect(find.text('已更新名字'), findsOneWidget);
    });

    testWidgets('再試一次 once another account is signed in saves nothing and says nothing', (tester) async {
      final b = await failed(tester);
      final retry = tester.widget<SnackBarAction>(find.byType(SnackBarAction));
      b.auth.signInAs('editor@example.com', uid: 'editor', name: '林同工');
      await settle(tester);
      retry.onPressed();
      await settle(tester);
      expect(b.users['pastor']!.name, '王牧師');
      expect(b.users['editor']?.name, isNot('王大衛'));
      expect(find.text('已更新名字'), findsNothing);
    });

    testWidgets('再試一次 keeps the language picked since', (tester) async {
      final b = await failed(tester);
      await go(tester, '/me/language');
      await tapText(tester, 'English');
      expect(b.users['pastor']!.locale, 'en');
      tester.widget<SnackBarAction>(find.byType(SnackBarAction)).onPressed();
      await settle(tester);
      expect(b.users['pastor']!.name, '王大衛');
      expect(b.users['pastor']!.locale, 'en');
    });

    testWidgets('its toast goes once another account is signed in', (tester) async {
      final b = await failed(tester);
      expect(find.text('再試一次'), findsOneWidget);
      b.auth.signInAs('editor@example.com', uid: 'editor', name: '林同工');
      await settle(tester);
      expect(find.byType(SnackBarAction), findsNothing);
    });
  });

  testWidgets('再試一次 of 刪除事工 deletes it, its page closed as it was', (tester) async {
    final b = seededChurch();
    b.ministries['grace'] = const MinistrySettings(
      ministries: [Ministry(id: 'media', name: '多媒體')],
      ids: ['media'],
    );
    await pumpApp(tester, b);
    await go(tester, '/me/groups/ministry/media');
    await tester.scrollUntilVisible(find.text('刪除事工'), 200, scrollable: find.byType(Scrollable).last);
    b.failNextWrite = offline;
    await tapText(tester, '刪除事工');
    expect(b.ministries['grace']!.ministries, hasLength(1));
    await tapText(tester, '再試一次');
    expect(b.ministries['grace']!.ministries, isEmpty);
  });

  testWidgets("再試一次 of a change to a day saves it, the day's page left", (tester) async {
    final b = seededChurch();
    final day = savedDay(b, 11);
    b.rosters['grace']![day.id] = day.copyWith(noService: true);
    await pumpApp(tester, b);
    await go(tester, '/rosters/sunday/2026-10-11');
    await tester.scrollUntilVisible(find.text('恢復聚會'), 200, scrollable: find.byType(Scrollable).last);
    b.failNextWrite = offline;
    await tapText(tester, '恢復聚會');
    expect(savedDay(b, 11).noService, isTrue);
    await go(tester, '/rosters');
    await tapText(tester, '再試一次');
    expect(savedDay(b, 11).noService, isFalse);
  });

  group('不能服事的日子 deleted', () {
    final kept = const UnavailableDays().add(Day(2026, 10, 20), Day(2026, 10, 23));

    Future<MemoryBackend> deleted(WidgetTester tester) async {
      final b = seededChurch(as: staffMei);
      b.unavailable['grace'] = {'mei': kept};
      await pumpApp(tester, b);
      await go(tester, '/me/unavailable');
      await tester.scrollUntilVisible(find.text('刪除'), 200, scrollable: find.byType(Scrollable).last);
      await tapText(tester, '刪除');
      expect(b.unavailable['grace']!['mei']!.isEmpty, isTrue);
      return b;
    }

    testWidgets('復原 puts them back, the page left', (tester) async {
      final b = await deleted(tester);
      await go(tester, '/me');
      await tapText(tester, '復原');
      expect(b.unavailable['grace']!['mei']!.spans, kept.spans);
      expect(find.text('已復原'), findsOneWidget);
    });

    testWidgets('復原 that is refused says so, not 已復原', (tester) async {
      final b = await deleted(tester);
      b.failNextWrite = offline;
      await tapText(tester, '復原');
      expect(b.unavailable['grace']!['mei']!.isEmpty, isTrue);
      expect(find.text('已復原'), findsNothing);
      expect(find.text('復原失敗，請再試一次'), findsOneWidget);
    });
  });
}
