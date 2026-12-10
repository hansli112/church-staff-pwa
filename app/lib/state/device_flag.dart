import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';

/// Something done once on this device, such as a reminder dismissed. Starts
/// false; once [mark]ed it stays true here for good.
class DeviceFlag extends Notifier<bool> {
  DeviceFlag(this._key);

  final String _key;

  @override
  bool build() => ref.watch(prefsProvider).getBool(_key) ?? false;

  void mark() {
    state = true;
    ref.read(prefsProvider).setBool(_key, true);
  }
}

/// Something dismissed on this device that comes back after [returnsAfter].
/// A permanent [DeviceFlag] saved under [legacyKey] counts as dismissed
/// now, so nobody who tapped ✕ before sees it again at once.
class DeviceDismissedAt extends Notifier<DateTime?> {
  DeviceDismissedAt(this._key, {required this.returnsAfter, this.legacyKey});

  final String _key;
  final Duration returnsAfter;
  final String? legacyKey;

  @override
  DateTime? build() {
    final prefs = ref.watch(prefsProvider);
    final saved = prefs.getInt(_key);
    if (saved != null) return DateTime.fromMillisecondsSinceEpoch(saved, isUtc: true);
    final legacy = legacyKey;
    if (legacy != null && prefs.getBool(legacy) == true) {
      final now = ref.read(clockProvider)();
      prefs.setInt(_key, now.millisecondsSinceEpoch);
      prefs.remove(legacy);
      return now;
    }
    return null;
  }

  void dismiss() {
    final now = ref.read(clockProvider)();
    state = now;
    ref.read(prefsProvider).setInt(_key, now.millisecondsSinceEpoch);
  }

  /// Whether it is still dismissed at [now].
  bool hiddenAt(DateTime now) {
    final at = state;
    return at != null && now.isBefore(at.add(returnsAfter));
  }
}
