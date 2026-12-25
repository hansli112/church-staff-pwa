import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/backend.dart';
import '../data/phone_files.dart';
import '../domain/limits.dart';
import '../domain/photo_type.dart';
import '../domain/roster_file.dart';
import 'providers.dart';

/// Images (#222), or one PDF, Word or Excel file (#270), shared to the app
/// from another app's share sheet, to import into a roster.
@immutable
class SharedBatch {
  const SharedBatch({
    required this.id,
    required this.at,
    this.images = const [],
    this.file,
    this.extra = 0,
    this.unreadable = 0,
  });

  /// Which share it was: [at], in milliseconds.
  final int id;

  /// When they were shared.
  final DateTime at;

  /// At most [sharedImagesMost], each of a type and size the backend reads.
  /// Empty with a [file].
  final List<PhotoInput> images;

  /// The one file shared, taken over any images shared with it. Read only
  /// once it is to be recognized.
  final RosterFile? file;

  /// How many more were shared than are taken.
  final int extra;

  /// How many could not be read as an image.
  final int unreadable;

  /// This, holding what is in [file] once it was read, for as long as the
  /// batch is: another share takes its place on the phone meanwhile, and a
  /// failed recognition is tried again.
  SharedBatch keepingFile() {
    final file = this.file;
    if (file == null) return this;
    Uint8List? kept;
    return SharedBatch(
      id: id,
      at: at,
      file: (
        name: file.name,
        length: () async => kept?.length ?? await file.length(),
        read: () async => kept ??= await file.read(),
        discard: file.discard,
      ),
      images: images,
      extra: extra,
      unreadable: unreadable,
    );
  }
}

/// The most images taken at once: as many as one recognition reads.
const sharedImagesMost = 3;

/// How long shared images wait for the app to be opened. Opened after it,
/// the app deletes them: opened for something else, the app would come up on an import
/// the person has long forgotten.
const sharedImagesWait = Duration(minutes: 30);

/// The images the phone keeps for the app: put there by the iPhone's share
/// extension, or by Android's share activity.
abstract interface class SharedImages {
  /// Those waiting, or null.
  Future<SharedBatch?> waiting();

  /// Deletes those of the share [id], or whatever is there.
  Future<void> clear([int? id]);
}

/// The web build is not in any share sheet.
class NoSharedImages implements SharedImages {
  const NoSharedImages();

  @override
  Future<SharedBatch?> waiting() async => null;

  @override
  Future<void> clear([int? id]) async {}
}

/// Through the native side. A Shorebird patch also reaches store versions
/// from before it had one: there, nothing is ever waiting.
class PhoneSharedImages implements SharedImages {
  const PhoneSharedImages();

  static const _channel = MethodChannel('martha/shared_images');

  @override
  Future<SharedBatch?> waiting() async {
    final Map<Object?, Object?>? found;
    try {
      found = await _channel.invokeMapMethod<Object?, Object?>('waiting');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
    if (found == null) return null;
    final id = found['at'] as int? ?? 0;
    if (found['file'] case final Map<Object?, Object?> file) {
      final path = file['path']! as String, name = file['name']! as String;
      if (RosterFileKind.of(name) == null) {
        await clear(id);
        return null;
      }
      return SharedBatch(
        id: id,
        at: DateTime.fromMillisecondsSinceEpoch(id),
        // Its path, not what is in it: 20 MB is a lot to pass over.
        file: (
          name: name,
          length: () => phoneFileLength(path),
          read: () => readPhoneFile(path),
          // Waits for the import: [clear].
          discard: null,
        ),
        extra: found['extra'] as int? ?? 0,
      );
    }
    final files = [for (final f in found['images'] as List<Object?>? ?? const []) ?f as Uint8List?];
    final images = [
      for (final bytes in files)
        if (bytes.length <= Limits.photoBytes)
          if (photoMimeType(bytes) case final type?) PhotoInput(mimeType: type, bytes: bytes),
    ];
    if (images.isEmpty) {
      await clear(id);
      return null;
    }
    final taken = images.take(sharedImagesMost).toList();
    return SharedBatch(
      id: id,
      at: DateTime.fromMillisecondsSinceEpoch(id),
      images: taken,
      extra: (found['extra'] as int? ?? 0) + images.length - taken.length,
      unreadable: (found['unreadable'] as int? ?? 0) + files.length - images.length,
    );
  }

  @override
  Future<void> clear([int? id]) async {
    try {
      await _channel.invokeMethod<void>('clear', id);
    } on MissingPluginException {
      // Nothing was ever put there.
    } on PlatformException {
      // Tried again the next time they are looked at.
    }
  }
}

final sharedImagesProvider = Provider<SharedImages>(
  (ref) => ref.watch(isWebProvider) ? const NoSharedImages() : const PhoneSharedImages(),
);

/// Whose phone it was last, in the preferences: images shared while one
/// account was signed in are not shown to the next.
const _lastAccountPref = 'sharedImagesAccount';

/// The images waiting to be imported, or null. Looked for when the app
/// starts and each time it comes to the front; the app root opens their
/// page (`/import`).
class SharedImport extends Notifier<SharedBatch?> {
  /// Which images are meant: a look begun before they were dropped brings
  /// nothing back.
  int _generation = 0;

  /// Their page is open: they are being dealt with, however long it takes.
  bool _open = false;

  /// An import of these images is under way (being read, or its preview
  /// shown): newer ones wait until it is left.
  bool held = false;

  SharedImages get _phone => ref.read(sharedImagesProvider);

  @override
  SharedBatch? build() {
    if (ref.watch(sharedImagesProvider) is NoSharedImages) return null;
    final lifecycle = AppLifecycleListener(onResume: check);
    ref.onDispose(lifecycle.dispose);
    // Once this is built: both can change it.
    scheduleMicrotask(() {
      if (!ref.mounted) return;
      ref.listen(authUserProvider, (_, next) {
        if (next.hasValue) unawaited(_accountIs(next.value?.uid));
      }, fireImmediately: true);
      unawaited(check());
    });
    return null;
  }

  /// Signed out, or into another account than last time: what was shared is
  /// not this person's. Shared before signing in, it is.
  Future<void> _accountIs(String? uid) async {
    final prefs = ref.read(prefsProvider);
    final last = prefs.getString(_lastAccountPref);
    if (last == uid) return;
    unawaited(uid == null ? prefs.remove(_lastAccountPref) : prefs.setString(_lastAccountPref, uid));
    if (last != null) await _drop();
  }

  /// Looks at what the phone has.
  Future<void> check() async {
    final generation = _generation;
    // Whose they are is settled first.
    if (!ref.read(authUserProvider).hasValue) {
      try {
        await ref.read(authUserProvider.future);
      } catch (_) {
        return;
      }
    }
    if (!ref.mounted) return;
    final found = await _phone.waiting();
    if (!ref.mounted || generation != _generation) return;
    stillWanted();
    if (found == null || found.id == state?.id) return;
    if (_stale(found)) return _phone.clear(found.id);
    if (!held) state = found.keepingFile();
  }

  /// Whether there are images to bring up. Those that waited too long, their
  /// page not open, are deleted instead.
  bool stillWanted() {
    final batch = state;
    if (batch == null) return false;
    if (_open || !_stale(batch)) return true;
    state = null;
    unawaited(_phone.clear(batch.id));
    return false;
  }

  /// Either way round: a phone whose clock was moved back.
  bool _stale(SharedBatch batch) => ref.read(clockProvider)().difference(batch.at).abs() > sharedImagesWait;

  /// Their page opened.
  void opened() => _open = true;

  /// Those of the share [id] were read: the phone's copies are not needed
  /// again.
  Future<void> used(int id) => _phone.clear(id);

  /// Their page was left, imported or not: they are deleted, and any shared
  /// meanwhile come up.
  Future<void> leave() async {
    if (!ref.mounted) return;
    _open = false;
    held = false;
    final batch = state;
    if (batch != null) {
      _generation++;
      state = null;
      await _phone.clear(batch.id);
    }
    if (ref.mounted) await check();
  }

  /// Their page was taken away while the app waits (loading again as someone
  /// signs in, their church not come in), not left: they stay, to come up
  /// again after it.
  void setAside() {
    _open = false;
    held = false;
  }

  Future<void> _drop() async {
    _generation++;
    held = false;
    state = null;
    await _phone.clear();
  }
}

final sharedImportProvider = NotifierProvider<SharedImport, SharedBatch?>(SharedImport.new);
