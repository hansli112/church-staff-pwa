import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/state/session.dart';
import 'package:martha/state/unavailable_draft.dart';

import '../support/harness.dart';
import '../support/seed.dart';
import '../support/telemetry.dart';

// 不能服事的日子 being changed from a page (#104e), without a screen: mine,
// as 李美玉, or someone's an admin keeps for them.

Day _oct(int d) => Day(2026, 10, d);

Future<(ProviderContainer, RecordingTelemetry)> _open(MemoryBackend b, String? owner) async {
  final telemetry = RecordingTelemetry();
  final c = ProviderContainer(
    overrides: [...await testOverrides(b), telemetryProvider.overrideWithValue(telemetry)],
  );
  addTearDown(c.dispose);
  c.listen(unavailableDraftProvider(owner), (_, _) {});
  await pumpEventQueue();
  return (c, telemetry);
}

void main() {
  test('a change shows at once and is kept as mine', () async {
    final b = seededChurch(as: staffMei);
    final (c, telemetry) = await _open(b, null);
    final draft = c.read(unavailableDraftProvider(null).notifier);
    final saving = draft.save(const UnavailableDays().add(_oct(20), _oct(21)));
    expect(c.read(unavailableDraftProvider(null)).spans, [UnavailableSpan(_oct(20), _oct(21))]);
    await saving;
    await pumpEventQueue();
    expect(b.unavailable['grace']!['mei']!.spans, [UnavailableSpan(_oct(20), _oct(21))]);
    expect(c.read(unavailableDraftProvider(null)).spans, [UnavailableSpan(_oct(20), _oct(21))]);
    expect(telemetry.events.map((e) => e.$1), contains('unavailable_set'));
  });

  test('what is past is dropped', () async {
    final b = seededChurch(as: staffMei);
    final (c, _) = await _open(b, null);
    await c
        .read(unavailableDraftProvider(null).notifier)
        .save(const UnavailableDays().add(Day(2026, 9, 20), Day(2026, 9, 25)).add(_oct(20), _oct(20)));
    expect(b.unavailable['grace']!['mei']!.spans, [UnavailableSpan(_oct(20), _oct(20))]);
  });

  test('changed again while the first is on its way: only the later is written', () async {
    final b = seededChurch(as: staffMei);
    final (c, telemetry) = await _open(b, null);
    final draft = c.read(unavailableDraftProvider(null).notifier);
    final first = draft.save(const UnavailableDays().add(_oct(20), _oct(20)));
    final second = draft.save(const UnavailableDays().add(_oct(20), _oct(21)));
    await (first, second).wait;
    expect(b.unavailable['grace']!['mei']!.spans, [UnavailableSpan(_oct(20), _oct(21))]);
    expect(telemetry.events.where((e) => e.$1 == 'unavailable_set'), hasLength(1));
    expect(await draft.written, isTrue);
  });

  test('kept twice before the first comes back: the second is made over the first', () async {
    final b = seededChurch(as: staffMei);
    final (c, _) = await _open(b, null);
    final draft = c.read(unavailableDraftProvider(null).notifier);
    final echo = b.unavailableEchoHeld = Completer<void>();
    await draft.save(const UnavailableDays().add(_oct(20), _oct(20)));
    await draft.save(const UnavailableDays().add(_oct(20), _oct(21)));
    expect(b.unavailable['grace']!['mei']!.spans, [UnavailableSpan(_oct(20), _oct(21))]);
    b.unavailableEchoHeld = null;
    echo.complete();
    b.notify();
    await pumpEventQueue();
    expect(c.read(unavailableDraftProvider(null)).spans, [UnavailableSpan(_oct(20), _oct(21))]);
  });

  test('closed while on its way: still kept', () async {
    final b = seededChurch(as: pastor);
    final c = ProviderContainer(overrides: await testOverrides(b));
    addTearDown(c.dispose);
    final sheet = c.listen(unavailableDraftProvider('mei'), (_, _) {});
    await pumpEventQueue();
    final saving = c
        .read(unavailableDraftProvider('mei').notifier)
        .save(const UnavailableDays().add(_oct(20), _oct(20)));
    sheet.close();
    await pumpEventQueue();
    expect(c.exists(unavailableDraftProvider('mei')), isFalse);
    await saving;
    expect(b.unavailable['grace']!['mei']!.spans, [UnavailableSpan(_oct(20), _oct(20))]);
  });

  test("someone's, kept for them, says who kept them", () async {
    final b = seededChurch(as: pastor);
    final (c, telemetry) = await _open(b, 'mei');
    await c.read(unavailableDraftProvider('mei').notifier).save(const UnavailableDays().add(_oct(20), _oct(20)));
    await pumpEventQueue();
    expect(b.unavailable['grace']!['mei']!.spans.single.by, 'pastor');
    expect(c.read(unavailableDraftProvider('mei')).spans.single.from, _oct(20));
    expect(telemetry.events.map((e) => e.$1), contains('unavailable_set_for'));
  });

  test('kept by someone else meanwhile: refused, and theirs show once known', () async {
    final b = seededChurch(as: staffMei);
    final (c, _) = await _open(b, null);
    final draft = c.read(unavailableDraftProvider(null).notifier);
    final echo = b.unavailableEchoHeld = Completer<void>();
    await draft.save(const UnavailableDays().add(_oct(20), _oct(20)));
    final theirs = UnavailableDays(
      [UnavailableSpan(_oct(25), _oct(25))],
      testNow.add(const Duration(minutes: 1)),
    );
    b.unavailable['grace']!['mei'] = theirs;

    final refused = expectLater(
      draft.save(const UnavailableDays().add(_oct(20), _oct(21))),
      throwsA(isA<CloudException>().having((e) => e.code, 'code', CloudErrorCode.conflict)),
    );
    expect(await draft.written, isFalse);
    await refused;
    b.unavailableEchoHeld = null;
    echo.complete();
    b.notify();
    await pumpEventQueue();
    expect(c.read(unavailableDraftProvider(null)).spans, theirs.spans);
  });

  test(
    'two stretches deleted, the first still on its way, after someone else changed them: both are refused',
    () async {
      final b = seededChurch(as: staffMei);
      final kept = const UnavailableDays().add(_oct(20), _oct(20)).add(_oct(25), _oct(25));
      b.unavailable['grace'] = {'mei': kept};
      final (c, _) = await _open(b, null);
      final draft = c.read(unavailableDraftProvider(null).notifier);
      final theirs = UnavailableDays([...kept.spans, UnavailableSpan(_oct(28), _oct(28))], testNow);
      b.unavailable['grace']!['mei'] = theirs;

      final conflict = throwsA(isA<CloudException>().having((e) => e.code, 'code', CloudErrorCode.conflict));
      final held = b.writeHeld = Completer<void>();
      final first = expectLater(draft.remove(kept.spans.first), conflict);
      await pumpEventQueue();
      final second = expectLater(draft.remove(kept.spans.last), conflict);
      b.writeHeld = null;
      held.complete();
      expect(await draft.written, isFalse);
      await (first, second).wait;
      expect(b.unavailable['grace']!['mei']!.spans, theirs.spans);
    },
  );

  test('two stretches deleted at once: both are gone, neither refused', () async {
    final b = seededChurch(as: staffMei);
    final kept = const UnavailableDays().add(_oct(20), _oct(20)).add(_oct(25), _oct(25));
    b.unavailable['grace'] = {'mei': kept};
    final (c, _) = await _open(b, null);
    final draft = c.read(unavailableDraftProvider(null).notifier);
    await (draft.remove(kept.spans.first), draft.remove(kept.spans.last)).wait;
    expect(b.unavailable['grace']!['mei']!.isEmpty, isTrue);
  });

  test('refused for another reason: what the backend has shows again', () async {
    final b = seededChurch(as: staffHao);
    final (c, _) = await _open(b, 'mei');
    final draft = c.read(unavailableDraftProvider('mei').notifier);
    await expectLater(
      draft.save(const UnavailableDays().add(_oct(20), _oct(20))),
      throwsA(isA<CloudException>().having((e) => e.code, 'code', CloudErrorCode.permissionDenied)),
    );
    expect(c.read(unavailableDraftProvider('mei')).spans, isEmpty);
  });

  test('once kept and come back, changes from elsewhere show', () async {
    final b = seededChurch(as: staffMei);
    final (c, _) = await _open(b, null);
    await c.read(unavailableDraftProvider(null).notifier).save(const UnavailableDays().add(_oct(20), _oct(20)));
    await pumpEventQueue();
    b.unavailable['grace']!['mei'] = UnavailableDays(
      [UnavailableSpan(_oct(25), _oct(25))],
      testNow.add(const Duration(minutes: 1)),
    );
    b.notify();
    await pumpEventQueue();
    expect(c.read(unavailableDraftProvider(null)).spans, [UnavailableSpan(_oct(25), _oct(25))]);
  });

  group('復原 of a stretch deleted, the page still open', () {
    final kept = const UnavailableDays().add(_oct(20), _oct(23));
    final conflict = throwsA(isA<CloudException>().having((e) => e.code, 'code', CloudErrorCode.conflict));

    Future<(MemoryBackend, ProviderContainer, UnavailableDraft, Future<void> Function())> deleted() async {
      final b = seededChurch(as: staffMei);
      b.unavailable['grace'] = {'mei': kept};
      final (c, _) = await _open(b, null);
      final draft = c.read(unavailableDraftProvider(null).notifier);
      final undo = await draft.remove(kept.spans.single);
      await pumpEventQueue();
      return (b, c, draft, undo);
    }

    test('puts it back, nothing changed since', () async {
      final (b, c, _, undo) = await deleted();
      expect(b.unavailable['grace']!['mei']!.isEmpty, isTrue);
      await undo();
      await pumpEventQueue();
      expect(b.unavailable['grace']!['mei']!.spans, kept.spans);
      expect(c.read(unavailableDraftProvider(null)).spans, kept.spans);
    });

    test('is refused once I changed them again: what I changed stays', () async {
      final (b, c, draft, undo) = await deleted();
      await draft.save(const UnavailableDays().add(_oct(28), _oct(28)));
      await pumpEventQueue();
      await expectLater(undo(), conflict);
      await pumpEventQueue();
      expect(b.unavailable['grace']!['mei']!.spans, [UnavailableSpan(_oct(28), _oct(28))]);
      expect(c.read(unavailableDraftProvider(null)).spans, [UnavailableSpan(_oct(28), _oct(28))]);
    });

    test('is refused while changes of mine are on their way: they are all kept', () async {
      final (b, c, draft, undo) = await deleted();
      final held = b.writeHeld = Completer<void>();
      final first = draft.save(const UnavailableDays().add(_oct(28), _oct(28)));
      await pumpEventQueue();
      final second = draft.save(const UnavailableDays().add(_oct(28), _oct(29)));
      final refused = expectLater(undo(), conflict);
      await pumpEventQueue();
      expect(c.read(unavailableDraftProvider(null)).spans, [UnavailableSpan(_oct(28), _oct(29))]);
      b.writeHeld = null;
      held.complete();
      await (first, second, refused).wait;
      expect(b.unavailable['grace']!['mei']!.spans, [UnavailableSpan(_oct(28), _oct(29))]);
    });

    test('is refused once someone else changed them: theirs stay', () async {
      final (b, c, _, undo) = await deleted();
      final theirs = UnavailableDays(
        [UnavailableSpan(_oct(25), _oct(25))],
        testNow.add(const Duration(minutes: 1)),
      );
      b.unavailable['grace']!['mei'] = theirs;
      b.notify();
      await pumpEventQueue();
      await expectLater(undo(), conflict);
      await pumpEventQueue();
      expect(b.unavailable['grace']!['mei']!.spans, theirs.spans);
      expect(c.read(unavailableDraftProvider(null)).spans, theirs.spans);
    });
  });
}
