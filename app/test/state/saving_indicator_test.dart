import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/features/common/saving_indicator.dart';
import 'package:martha/state/providers.dart';

import '../support/harness.dart';
import '../support/seed.dart';

void main() {
  late WidgetRef widgetRef;

  Future<void> open(WidgetTester tester, MemoryBackend backend, Widget Function() child) async {
    await pumpWidgetInApp(
      tester,
      Consumer(
        builder: (context, ref, _) {
          widgetRef = ref;
          ref.watch(profileProvider);
          return child();
        },
      ),
      backend: backend,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a save that is confirmed within a second never shows', (tester) async {
    final b = seededChurch();
    await open(tester, b, () => const Align(alignment: Alignment.topRight, child: SavingIndicator()));
    final profile = widgetRef.read(profileProvider).value!;

    b.writeHeld = Completer();
    final saving = saveProfile(widgetRef.read, profile, name: '李美玉二');
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('儲存中…'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    b.writeHeld!.complete();
    await saving;
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('儲存中…'), findsNothing);
  });

  testWidgets('after a second it says so; a long wait stops spinning and says not saved', (tester) async {
    final b = seededChurch();
    await open(tester, b, () => const Align(alignment: Alignment.topRight, child: SavingIndicator()));
    final profile = widgetRef.read(profileProvider).value!;

    b.writeHeld = Completer();
    final saving = saveProfile(widgetRef.read, profile, name: '李美玉二');
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.text('儲存中…'), findsOneWidget);

    await tester.pump(SavingIndicator.stuckAfter);
    expect(find.text('尚未儲存'), findsOneWidget);
    expect(find.text('儲存中…'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    b.writeHeld!.complete();
    await saving;
    await tester.pump();
    await tester.pump();
    expect(find.text('尚未儲存'), findsNothing);
  });

  testWidgets('appearing takes no room: what is beside it does not move', (tester) async {
    final b = seededChurch();
    await open(
      tester,
      b,
      () => const Row(children: [Text('標題'), Spacer(), SavingIndicator(), Text('完成')]),
    );
    final before = tester.getTopLeft(find.text('完成'));
    final profile = widgetRef.read(profileProvider).value!;
    b.writeHeld = Completer();
    final saving = saveProfile(widgetRef.read, profile, name: '李美玉二');
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.text('儲存中…'), findsOneWidget);
    expect(tester.getTopLeft(find.text('完成')), before);
    b.writeHeld!.complete();
    await saving;
    await tester.pump();
    await tester.pump();
  });

  testWidgets('over a title long enough to reach it, it covers the title rather than printing through it', (
    tester,
  ) async {
    final b = seededChurch();
    await open(
      tester,
      b,
      () => Scaffold(
        appBar: AppBar(title: const Text('青年喜樂敬拜團小組的聚會人數'), actions: const [SavingIndicator()]),
      ),
    );
    final profile = widgetRef.read(profileProvider).value!;
    b.writeHeld = Completer();
    final saving = saveProfile(widgetRef.read, profile, name: '李美玉二');
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1100));
    final bar = tester.widget<Material>(
      find.descendant(of: find.byType(AppBar), matching: find.byType(Material)).first,
    );
    final backing = tester.widget<ColoredBox>(
      find.ancestor(of: find.text('儲存中…'), matching: find.byType(ColoredBox)).first,
    );
    expect(backing.color, bar.color);
    b.writeHeld!.complete();
    await saving;
    await tester.pump();
    await tester.pump();
  });
}
