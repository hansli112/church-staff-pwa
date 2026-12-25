import 'dart:convert';
import 'dart:js_interop';

import 'package:martha/core/languages.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/firebase/codec.dart';
import 'package:martha/data/firebase/firebase_backend.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/env.dart';
import 'package:web/web.dart' as web;

import 'world.dart';

/// The contract world on the local emulators (project demo-martha). What
/// the app cannot do itself goes through the emulators' admin REST APIs,
/// which take `Bearer owner` and skip the security rules.
class FirebaseWorld implements ContractWorld {
  FirebaseWorld(this.backend);

  @override
  final FirebaseBackend backend;

  final _uids = <String, String>{};

  static const _project = 'demo-martha';
  static final _auth = 'http://localhost:${EmulatorPorts.auth}';
  static final _firestore = 'http://localhost:${EmulatorPorts.firestore}';
  static final _functions = 'http://localhost:${EmulatorPorts.functions}';
  static final _documents = '$_firestore/v1/projects/$_project/databases/(default)/documents';

  /// Signs out and empties Auth and Firestore.
  Future<void> reset() async {
    await backend.auth.signOut();
    _uids.clear();
    await _send('DELETE', '$_firestore/emulator/v1/projects/$_project/databases/(default)/documents');
    await _send('DELETE', '$_auth/emulator/v1/projects/$_project/accounts');
  }

  @override
  Future<String> signUp(String email, {String name = '', bool verified = true}) async {
    await backend.auth.registerWithEmail(name, email, contractPassword, AppLanguage.zhHant);
    final uid = backend.auth.currentUser!.uid;
    _uids[email] = uid;
    if (verified) {
      await verify(email);
      await backend.auth.reload();
    }
    return uid;
  }

  @override
  ChurchData anotherDevice(String churchId) => FirebaseBackend(serverReads: true).church(churchId);

  @override
  Future<void> signIn(String email) => backend.auth.signInWithEmail(email, contractPassword);

  @override
  Future<void> signOut() => backend.auth.signOut();

  @override
  Future<void> verify(String email) => _updateAccount(email, {'emailVerified': true});

  @override
  Future<void> makeOperator(String email) async {
    await _updateAccount(email, {
      'customAttributes': jsonEncode({'operator': true}),
    });
    await signIn(email);
    // A new ID token, with the claim.
    await backend.auth.reload();
  }

  @override
  Future<void> addPending(String churchId, PendingMember pending, {List<String> rosterIds = const []}) async {
    final hash = pending.email.isEmpty ? null : await _sha256(pending.email.trim().toLowerCase());
    final member = memberToJson(
      Member(
        uid: pending.id,
        name: pending.name,
        role: pending.role,
        groups: pending.groups,
        zones: pending.zones,
        smallGroups: pending.smallGroups,
      ),
    )..remove('uid');
    await _write('churches/$churchId/pendingMembers/${pending.id}', {
      ...member,
      // Not the Member's own, derived from role and groups: the 身分 set on
      // the pending member (#107).
      'identities': [for (final i in pending.identities) i.toJson()],
      'email': pending.email,
      'emailHash': hash,
      'rosterIds': rosterIds,
    });
    if (hash != null) {
      await _write(
        'pendingIndex/$hash',
        {
          'churches': {churchId: pending.id},
        },
        mask: ['churches.`$churchId`'],
      );
    }
  }

  @override
  Future<void> addSmallGroup(String churchId, SmallGroupDetails group) =>
      _write('churches/$churchId/smallGroups/${group.id}', {'name': group.name, 'service': group.service});

  @override
  Future<void> connectCalendar(String churchId) async {
    await _consent(await backend.church(churchId).calendar.authUrl(), 'good');
    await backend.church(churchId).calendarWrites.select('cal-1', '教會行事曆');
    await _movedIn(churchId);
  }

  @override
  Future<void> takeOverCalendar(String churchId) async =>
      _consent(await backend.church(churchId).calendar.authUrl(takeOver: true), 'another');

  /// The consent screen of [url] agreed to, Google giving [code].
  Future<void> _consent(Uri url, String code) async {
    final state = url.queryParameters['state']!;
    // Where Google's consent screen sends the browser back. The emulator's
    // Google (functions/src/memoryGoogle.ts) grants any code but `used`;
    // the answer is a redirect to the app, so it is not read.
    await web.window
        .fetch(
          '$_functions/$_project/asia-east1/calendarCallback?state=$state&code=$code'.toJS,
          web.RequestInit(mode: 'no-cors'),
        )
        .toDart;
  }

  /// Waits for the church's own events to be in the calendar just picked
  /// (functions/src/calendarMove.ts). Each function of the emulator has a
  /// Google of its own: one that disconnects before the move is noted looks
  /// for them in an empty one, and takes them for deleted there.
  Future<void> _movedIn(String churchId) async {
    final events = await _read('churches/$churchId/calendarEvents');
    if ((events['documents'] as List<dynamic>? ?? const []).isEmpty) return;
    for (var i = 0; i < 100; i++) {
      final moves = await _read('calendarMoves');
      for (final d in moves['documents'] as List<dynamic>? ?? const []) {
        final {'name': String name, 'fields': Map<String, dynamic> fields} = d as Map<String, dynamic>;
        if (name.endsWith('/$churchId') && fields.containsKey('pulledAt')) return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    throw StateError('the events of $churchId did not get into its calendar');
  }

  /// Read over REST, not listened for: a listener the Firestore emulator
  /// (v1.19.8) is still opening when a document it matches is written may
  /// never hear of that write (#272). The emulator then sends the result
  /// from before the write mixed with, or after, the one from after it, or
  /// only the former, so the deleted document stays. Seen on its bare gRPC
  /// Listen, with no SDK: 13 of 300 when the delete came within 12 ms of
  /// opening, 0 of 100 when it came 300 ms later.
  @override
  Future<void> openCoversGone(String churchId) async {
    for (var i = 0; i < 100; i++) {
      final rows = await _read('churches/$churchId/openCovers');
      if ((rows['documents'] as List<dynamic>? ?? const []).isEmpty) return;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    throw StateError('the openCovers of $churchId were not taken away');
  }

  /// The documents of collection [path], as REST gives them.
  Future<Map<String, dynamic>> _read(String path) async =>
      jsonDecode(await _send('GET', '$_documents/$path')) as Map<String, dynamic>;

  @override
  Future<void> backdateDeletion(String churchId, Duration ago) =>
      _write('churches/$churchId', {'deletedAt': DateTime.now().subtract(ago)}, mask: ['deletedAt']);

  @override
  Future<void> stopPhotoReading() async {}

  @override
  Future<void> addNotification(String uid, NotificationItem n) => _write('users/$uid/notifications/${n.id}', {
    'cid': n.churchId,
    'kind': n.kind?.name ?? 'later',
    'title': n.title,
    'body': n.body,
    'link': n.link,
    'at': n.at,
  });

  @override
  Future<void> leaveOnlyPushStatus(String uid) async {
    await _send('DELETE', '$_documents/users/$uid');
    await _write(
      'users/$uid',
      {
        'pushStatus': {
          'permission': 'granted',
          'platform': 'iOS',
          'tokenSaved': false,
          'updatedAt': DateTime.now(),
        },
      },
      mask: ['pushStatus'],
    );
  }

  Future<void> _updateAccount(String email, Map<String, Object?> fields) => _send(
    'POST',
    '$_auth/identitytoolkit.googleapis.com/v1/projects/$_project/accounts:update',
    {'localId': _uids[email], ...fields},
  );

  /// Writes the fields of [path] (all of them, or only [mask]).
  Future<void> _write(String path, Map<String, Object?> fields, {List<String>? mask}) {
    final query = mask == null
        ? ''
        : '?${[for (final f in mask) 'updateMask.fieldPaths=${Uri.encodeQueryComponent(f)}'].join('&')}';
    return _send('PATCH', '$_documents/$path$query', {'fields': _fields(fields)});
  }

  static Map<String, Object?> _fields(Map<String, Object?> map) => {
    for (final e in map.entries) e.key: _value(e.value),
  };

  static Map<String, Object?> _value(Object? v) => switch (v) {
    null => {'nullValue': null},
    final bool b => {'booleanValue': b},
    final int i => {'integerValue': '$i'},
    final double d => {'doubleValue': d},
    final String s => {'stringValue': s},
    final DateTime t => {'timestampValue': t.toUtc().toIso8601String()},
    final List<Object?> l => {
      'arrayValue': {'values': l.map(_value).toList()},
    },
    final Map<String, Object?> m => {
      'mapValue': {'fields': _fields(m)},
    },
    _ => throw ArgumentError.value(v, 'value', 'not writable to Firestore'),
  };

  static Future<String> _send(String method, String url, [Object? body]) async {
    final res = await web.window
        .fetch(
          url.toJS,
          web.RequestInit(
            method: method,
            headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer owner'}.jsify()! as web.HeadersInit,
            body: body == null ? null : jsonEncode(body).toJS,
          ),
        )
        .toDart;
    final text = (await res.text().toDart).toDart;
    if (!res.ok) throw StateError('$method $url: ${res.status} $text');
    return text;
  }

  static Future<String> _sha256(String text) async {
    final digest = await web.window.crypto.subtle.digest('SHA-256'.toJS, utf8.encode(text).toJS).toDart;
    return [for (final b in (digest as JSArrayBuffer).toDart.asUint8List()) b.toRadixString(16).padLeft(2, '0')].join();
  }
}
