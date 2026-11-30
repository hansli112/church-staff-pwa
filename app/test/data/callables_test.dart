import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/languages.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/firebase/codec.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/models.dart';

/// The rows functions/test/callables.test.ts runs too: the memory backend
/// decides each callable as the functions do.
final _table = jsonDecode(File('../testdata/callables.json').readAsStringSync()) as Map<String, dynamic>;

List<Map<String, dynamic>> _rows(String name) => (_table[name] as List).cast<Map<String, dynamic>>();

const _cid = 'grace';

Map<String, dynamic>? _doc(Object? v) => v == null ? null : Map<String, dynamic>.from(v as Map);

/// A church as every row has it, with row [r]'s caller (me), member and
/// pending member (them); signed in as [email] unless not to [signIn].
MemoryBackend _church(
  Map<String, dynamic> r, {
  String email = 'me@example.com',
  bool signIn = true,
  String memberUid = 'them',
  String pendingId = 'them',
}) {
  final b = MemoryBackend(clock: () => DateTime.utc(2026, 11, 1));
  b.addChurch('恩典堂', id: _cid);
  final services = (_table['services'] as List).cast<Map<String, dynamic>>();
  b.services[_cid] = serviceSettingsFromJson({
    'services': services,
    'ids': [for (final s in services) s['id']],
  });
  b.smallGroups[_cid] = {
    for (final MapEntry(:key, :value) in (_table['smallGroups'] as Map<String, dynamic>).entries)
      key: smallGroupFromJson(key, Map<String, dynamic>.from(value as Map)),
  };
  if (_doc(r['caller']) case final caller?) b.addMember(_cid, memberFromJson('me', {'name': '我', ...caller}));
  if (signIn) b.auth.signInAs(email, uid: 'me');
  if (_doc(r['member']) case final member?) {
    b.addMember(_cid, memberFromJson(memberUid, {'name': '他', ...member}));
  }
  if (_doc(r['pending']) case final pending?) {
    b.addPending(_cid, pendingMemberFromJson(pendingId, {'name': '他', ...pending}));
  }
  return b;
}

/// [m] as the fields a row's `after` names.
Map<String, dynamic> _memberFields(Member m) => {
  ...memberToJson(m),
  'muted': mutedToJson(m.mutedNotifications),
};

Map<String, dynamic> _pendingFields(PendingMember p) => {
  ..._memberFields(p.asMember(const [])),
  'name': p.name,
  'muted': mutedToJson(p.mutedNotifications),
};

const _sets = {'smallGroups', 'muted'};

Object? _comparable(String key, Object? v) => _sets.contains(key) ? ([...(v as List).cast<String>()]..sort()) : v;

/// Those fields of [doc] that [after] names, as the row says them.
void _expectAfter(Map<String, dynamic> doc, Map<String, dynamic> after, String why) {
  expect(
    {for (final k in after.keys) k: _comparable(k, jsonDecode(jsonEncode(doc[k])))},
    {for (final MapEntry(:key, :value) in after.entries) key: _comparable(key, value)},
    reason: why,
  );
}

/// Runs [call] for row [r]: refused for the reason it says, or [after]
/// written, as [written] reads it.
Future<void> _check(
  Map<String, dynamic> r,
  Future<void> Function() call,
  Map<String, dynamic> Function() written,
) async {
  final refused = r['refused'] as String?;
  if (refused != null) {
    await expectLater(call(), throwsA(isA<CloudException>().having((e) => e.code.name, 'reason', refused)));
    return;
  }
  await call();
  _expectAfter(written(), _doc(r['after'])!, r['why'] as String);
}

/// Them as written: the member, else the pending member.
Map<String, dynamic> _them(MemoryBackend b) => switch (b.members[_cid]!['them']) {
  final m? => _memberFields(m),
  null => _pendingFields(b.pendingMembers[_cid]!['them']!),
};

void main() {
  group('setGroupMember', () {
    for (final r in _rows('setGroupMember')) {
      test(r['why'] as String, () async {
        final b = _church(r);
        final ask = r['request'] as Map<String, dynamic>;
        final ChurchGroup group = ask['service'] is String
            ? ServiceGroup(ask['service'] as String)
            : SmallGroup(ask['smallGroup'] as String);
        await _check(
          r,
          () => b
              .church(_cid)
              .run(
                SetGroupMember(
                  'them',
                  group,
                  member: ask['member'] as bool,
                  duties: [...(ask['duties'] as List? ?? const []).cast<String>()],
                  smallGroups: [...(ask['smallGroups'] as List? ?? const []).cast<String>()],
                ),
              ),
          () => _them(b),
        );
      });
    }
  });

  group('setDuty', () {
    for (final r in _rows('setDuty')) {
      test(r['why'] as String, () async {
        final b = _church(r);
        final ask = r['request'] as Map<String, dynamic>;
        await _check(
          r,
          () => b
              .church(_cid)
              .run(SetDuty('them', ask['service'] as String, ask['duty'] as String, on: ask['on'] as bool)),
          () => _them(b),
        );
      });
    }
  });

  group('addByName', () {
    for (final r in _rows('addByName')) {
      test(r['why'] as String, () async {
        final b = _church(r);
        final names = _doc(r['names']) ?? const {};
        for (final (i, n) in (names['members'] as List? ?? const []).cast<String>().indexed) {
          b.addMember(_cid, Member(uid: 'm$i', name: n));
        }
        for (final (i, n) in (names['pending'] as List? ?? const []).cast<String>().indexed) {
          b.addPending(_cid, PendingMember(id: 'p$i', name: n));
        }
        final ask = r['request'] as Map<String, dynamic>;
        var id = '';
        await _check(
          r,
          () async => id = await b.church(_cid).run(AddByName(ask['name'] as String, ask['service'] as String)),
          () => _pendingFields(b.pendingMembers[_cid]![id]!),
        );
      });
    }
  });

  group('claimPending', () {
    for (final r in _rows('claimPending')) {
      test(r['why'] as String, () async {
        final email = r['email'] as String;
        final verified = r['verified'] != false;
        final b = _church(r, email: email, signIn: verified, memberUid: 'me', pendingId: 'old');
        // A password account not verified yet, nothing linked to vouch for it.
        if (!verified) await b.auth.registerWithEmail('', email, 'secret1', AppLanguage.values.first);
        await _check(r, () => b.cloud.claimPending(_cid, 'old'), () => _memberFields(b.members[_cid]!['me']!));
      });
    }
  });

  group('mergePending', () {
    for (final r in _rows('mergePending')) {
      test(r['why'] as String, () async {
        final b = _church(r, pendingId: 'old');
        await _check(
          r,
          () => b.church(_cid).run(const MergePending('old', 'them')),
          () => _memberFields(b.members[_cid]!['them']!),
        );
      });
    }
  });
}
