import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether [v] has been read from this phone's copy: a value, or one that
/// cannot be read (it does not hold a page up). Not one being read again.
bool isRead(AsyncValue<Object?> v) => (v.hasValue || v.hasError) && !v.isReloading;
