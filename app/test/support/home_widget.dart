import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:martha/state/home_widget.dart';

/// The phone's home-screen widget: what it was told, in order.
class FakeHomeWidget implements HomeWidget {
  FakeHomeWidget({this.data = '', this.there = true});

  String data;

  /// Whether this store version has one.
  final bool there;

  /// Refuses what it is told.
  bool broken = false;

  /// Cannot be read, as an iPhone's before it is first unlocked.
  bool unread = false;

  /// While set, what it is told waits for this.
  Completer<void>? held;

  final told = <String>[];

  @override
  Future<String?> shown() async {
    if (unread) throw PlatformException(code: 'home_widget');
    return there ? data : null;
  }

  @override
  Future<void> show(String next) async {
    told.add(next);
    await held?.future;
    if (broken) throw PlatformException(code: 'home_widget');
    data = next;
  }

  /// What it shows, read back; null when it was cleared.
  Map<String, dynamic>? get says => data.isEmpty ? null : jsonDecode(data) as Map<String, dynamic>;

  List<Map<String, dynamic>> get services => (says!['services'] as List).cast();
}
