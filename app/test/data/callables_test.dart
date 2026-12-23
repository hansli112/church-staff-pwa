import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/languages.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/firebase/codec.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/family.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/swap.dart';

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
  b.ministries[_cid] = ministrySettingsFromJson({
    'ministries': _table['ministries'],
    'ids': [for (final m in (_table['ministries'] as List).cast<Map<String, dynamic>>()) m['id']],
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

const _sets = {'smallGroups', 'ministryStaff', 'muted'};

Object? _comparable(String key, Object? v) => _sets.contains(key) ? ([...(v as List).cast<String>()]..sort()) : v;

/// Those fields of [doc] that [after] names, as the row says them.
void _expectAfter(Map<String, dynamic> doc, Map<String, dynamic> after, String why) {
  expect(
    {for (final k in after.keys) k: _comparable(k, jsonDecode(jsonEncode(doc[k])))},
    {for (final MapEntry(:key, :value) in after.entries) key: _comparable(key, value)},
    reason: why,
  );
}

/// Runs [call] for row [r]: refused for the reason it says (and its
/// `detail`, when it names one), or [after] written, as [written] reads
/// it, compared field by field unless by [compare].
Future<void> _check(
  Map<String, dynamic> r,
  Future<void> Function() call,
  Map<String, dynamic> Function() written, {
  void Function(Map<String, dynamic> written, Map<String, dynamic> want)? compare,
}) async {
  final refused = r['refused'] as String?;
  if (refused != null) {
    var refusal = isA<CloudException>().having((e) => e.code.name, 'reason', refused);
    if (r['detail'] case final String detail) refusal = refusal.having((e) => e.reason?.name, 'detail', detail);
    await expectLater(call(), throwsA(refusal));
    return;
  }
  await call();
  final want = _doc(r['after']);
  if (compare != null) return compare(written(), want ?? const {});
  _expectAfter(written(), want!, r['why'] as String);
}

/// [doc] with [patch] over it: a null field is left off.
Map<String, dynamic> _patched(Map<String, dynamic> doc, Map<String, dynamic>? patch) => {
  for (final MapEntry(:key, :value) in {...doc, ...?patch}.entries) key: ?value,
};

/// Them as written: the member, else the pending member.
Map<String, dynamic> _them(MemoryBackend b) => switch (b.members[_cid]!['them']) {
  final m? => _memberFields(m),
  null => _pendingFields(b.pendingMembers[_cid]!['them']!),
};

/// Everyone else named in row [r]'s `names`: members m0…, pending p0….
void _addNames(MemoryBackend b, Map<String, dynamic> r) {
  final names = _doc(r['names']) ?? const {};
  for (final (i, n) in (names['members'] as List? ?? const []).cast<String>().indexed) {
    b.addMember(_cid, Member(uid: 'm$i', name: n));
  }
  for (final (i, n) in (names['pending'] as List? ?? const []).cast<String>().indexed) {
    b.addPending(_cid, PendingMember(id: 'p$i', name: n));
  }
}

/// Row [r]'s `pendingMembers`, by ID.
void _addPending(MemoryBackend b, Map<String, dynamic> r) {
  for (final MapEntry(:key, :value) in (_doc(r['pendingMembers']) ?? const {}).entries) {
    b.addPending(_cid, pendingMemberFromJson(key, Map<String, dynamic>.from(value as Map)));
  }
}

/// Row [r]'s `households`, by ID.
void _addHouseholds(MemoryBackend b, Map<String, dynamic> r) {
  b.households[_cid] = {
    for (final MapEntry(:key, :value) in (_doc(r['households']) ?? const {}).entries)
      key: householdFromJson(key, Map<String, dynamic>.from(value as Map)),
  };
}

/// The group a row's request names: a service, a 事工 or a 小組.
ChurchGroup _askedGroup(Map<String, dynamic> ask) => switch (ask) {
  {'service': final String id} => ServiceGroup(id),
  {'ministry': final String id} => MinistryGroup(id),
  _ => SmallGroup(ask['smallGroup'] as String),
};

/// The first day of month [key] (`YYYY-MM`).
Day _month(Object? key) => Day.parse('$key-01');

void main() {
  group('setGroupMember', () {
    for (final r in _rows('setGroupMember')) {
      test(r['why'] as String, () async {
        final b = _church(r);
        final ask = r['request'] as Map<String, dynamic>;
        final group = _askedGroup(ask);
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
        _addNames(b, r);
        final ask = r['request'] as Map<String, dynamic>;
        var id = '';
        await _check(
          r,
          () async => id = await b.church(_cid).run(AddByName(ask['name'] as String, _askedGroup(ask))),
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

  group('renamePending', () {
    for (final r in _rows('renamePending')) {
      test(r['why'] as String, () async {
        final b = _church(r);
        _addNames(b, r);
        final name = (r['request'] as Map)['name'] as String;
        await _check(r, () => b.church(_cid).run(RenamePending('them', name)), () => _them(b));
      });
    }
  });

  group('renameMember', () {
    for (final r in _rows('renameMember')) {
      test(r['why'] as String, () async {
        final b = _church(r);
        _addNames(b, r);
        final name = (r['request'] as Map)['name'] as String;
        await _check(r, () => b.church(_cid).run(RenameMember('them', name)), () => _them(b));
      });
    }
  });

  group('claimCandidates', () {
    for (final r in _rows('claimCandidates')) {
      test(r['why'] as String, () async {
        final b = _church(r);
        _addPending(b, r);
        final candidates = await b.church(_cid).claims.candidates();
        expect([
          for (final c in candidates) {'pendingId': c.pendingId, 'name': c.name, 'smallGroups': c.smallGroups},
        ], r['candidates']);
      });
    }
  });

  group('askClaim', () {
    for (final r in _rows('askClaim')) {
      test(r['why'] as String, () async {
        final b = _church(r, pendingId: 'old');
        if (_doc(r['ask']) case final ask?) {
          (b.claimAsks[_cid] ??= {})['me'] = ClaimAsk(
            uid: 'me',
            name: b.members[_cid]!['me']!.name,
            pendingId: ask['pendingId'] as String,
            pendingName: ask['pendingName'] as String,
          );
        }
        final pendingId = (r['request'] as Map)['pendingId'] as String?;
        await _check(r, () => b.church(_cid).run(AskClaim(pendingId)), () {
          final ask = b.claimAsks[_cid]?['me'];
          return {
            'ask': ask == null
                ? null
                : {'uid': ask.uid, 'name': ask.name, 'pendingId': ask.pendingId, 'pendingName': ask.pendingName},
          };
        });
      });
    }
  });

  group('redeemInvite', () {
    for (final r in _rows('redeemInvite')) {
      test(r['why'] as String, () async {
        final b = _church(r, signIn: false);
        b.invites['JOIN'] = Invite(
          code: 'JOIN',
          churchId: _cid,
          churchName: '恩典堂',
          expiresAt: DateTime.utc(2027),
          zoneTypes: [...((r['invite'] as Map)['zoneTypes'] as List).cast<String>()],
        );
        if (r['profileName'] case final String name) b.users['me'] = UserProfile(uid: 'me', name: name);
        b.auth.signInAs('me@example.com', uid: 'me', name: r['accountName'] as String);
        await _check(r, () => b.cloud.redeemInvite('JOIN'), () => _memberFields(b.members[_cid]!['me']!));
      });
    }
  });

  group('answerJoinRequest', () {
    for (final r in _rows('answerJoinRequest')) {
      test(r['why'] as String, () async {
        final b = _church(r);
        if (r['closed'] == true) b.churches[_cid] = b.churches[_cid]!.copyWith(takesJoinRequests: false);
        final now = b.clock();
        if (_doc(r['request']) case final ask?) {
          (b.joinRequests[_cid] ??= {})['them'] = JoinRequest(
            uid: 'them',
            name: ask['name'] as String,
            email: ask['email'] as String,
            createdAt: now.subtract(const Duration(hours: 1)),
            rejectedAt: ask['rejected'] == true ? now : null,
          );
        }
        await _check(
          r,
          () => b.church(_cid).run(AnswerJoinRequest('them', allow: r['allow'] as bool)),
          () => {
            'member': switch (b.members[_cid]!['them']) {
              final m? => _memberFields(m),
              null => null,
            },
            'request': b.joinRequests[_cid]?['them']?.stateAt(now)?.name,
          },
          compare: (written, want) {
            expect(written['request'], want['request'], reason: 'request');
            if (_doc(want['member']) case final member?) {
              _expectAfter(_doc(written['member'])!, member, 'member');
            } else {
              expect(written['member'], isNull, reason: 'member');
            }
          },
        );
      });
    }
  });

  group('saveUnavailable', () {
    UnavailableDays days(List<dynamic> spans, [DateTime? at]) => UnavailableDays([
      for (final s in spans.cast<Map<String, dynamic>>())
        UnavailableSpan(
          Day.parse(s['from'] as String),
          Day.parse(s['to'] as String),
          note: s['note'] as String,
          can: [...?(s['can'] as List?)?.cast<String>()],
          by: s['by'] as String?,
          byName: s['byName'] as String? ?? '',
        ),
    ], at);
    for (final r in _rows('saveUnavailable')) {
      // An app from before: the app now always says what is ticked.
      if (r['app'] == false) continue;
      test(r['why'] as String, () async {
        final b = _church({...r, 'caller': r['caller'] ?? <String, dynamic>{}});
        final request = _doc(r['request']) ?? const <String, dynamic>{};
        final uid = request['uid'] as String?;
        if (_doc(r['before']) case final before?) {
          (b.unavailable[_cid] ??= {})[uid ?? 'me'] = days(
            before['spans'] as List,
            DateTime.fromMillisecondsSinceEpoch(before['updatedAt'] as int),
          );
        }
        final since = request['since'] as int?;
        await _check(
          r,
          () => b
              .church(_cid)
              .run(
                SaveUnavailable(
                  days(r['spans'] as List),
                  uid: uid,
                  since: since == null ? null : DateTime.fromMillisecondsSinceEpoch(since),
                ),
              ),
          () => {
            'spans': [
              for (final s in b.unavailable[_cid]?[uid ?? 'me']?.spans ?? const <UnavailableSpan>[])
                {
                  'from': s.from.key,
                  'to': s.to.key,
                  'note': s.note,
                  if (s.can.isNotEmpty) 'can': s.can,
                  'by': ?s.by,
                  if (s.by != null && s.byName.isNotEmpty) 'byName': s.byName,
                },
            ],
          },
        );
      });
    }
  });

  group('sendUnavailable', () {
    for (final r in _rows('sendUnavailable')) {
      test(r['why'] as String, () async {
        final b = _church({...r, 'caller': r['caller'] ?? <String, dynamic>{}});
        if (_doc(r['asked']) case final asked?) {
          (b.unavailableAsked[_cid] ??= {})['me'] = (
            at: b.clock(),
            from: _month(asked['from']),
            to: _month(asked['to']),
          );
        }
        if (_doc(r['before']) case final before?) {
          (b.unavailableSent[_cid] ??= {})['me'] = sentMonthsFromJson(before);
        }
        String month(Day d) => d.key.substring(0, 7);
        // sentThrough is only for apps from before: the memory backend does not keep it for one month.
        final only = r['month'] != null;
        await _check(
          only && r['after'] != null
              ? {
                  ...r,
                  'after': {...(r['after'] as Map<String, dynamic>)}..remove('sentThrough'),
                }
              : r,
          () => b.church(_cid).run(SendUnavailable(month: only ? _month(r['month']) : null)),
          () {
            final sent = b.unavailableSent[_cid]?['me'] ?? const SentMonths();
            return {
              'sentMonths': [
                for (final s in sent.stretches) {'from': month(s.from), 'to': month(s.to)},
              ],
              if (!only) 'sentThrough': sent.last == null ? null : month(sent.last!),
            };
          },
        );
      });
    }
  });

  group('askUnavailable', () {
    for (final r in _rows('askUnavailable')) {
      test(r['why'] as String, () async {
        final b = _church(r);
        for (final MapEntry(:key, :value) in (r['members'] as Map<String, dynamic>).entries) {
          b.addMember(_cid, memberFromJson(key, {'name': key, ...Map<String, dynamic>.from(value as Map)}));
        }
        for (final MapEntry(:key, :value) in (_doc(r['theirs']) ?? const {}).entries) {
          final theirs = Map<String, dynamic>.from(value as Map);
          if (_doc(theirs['asked']) case final asked?) {
            (b.unavailableAsked[_cid] ??= {})[key] = (
              at: b.clock(),
              from: _month(asked['from']),
              to: _month(asked['to']),
            );
          }
          if (theirs.containsKey('sentMonths') || theirs.containsKey('sentThrough')) {
            (b.unavailableSent[_cid] ??= {})[key] = sentMonthsFromJson(theirs);
          }
        }
        final ask = r['request'] as Map<String, dynamic>;
        var people = 0;
        await _check(
          r,
          () async => people = await b
              .church(_cid)
              .run(AskUnavailable(ask['service'] as String, from: _month(ask['from']), to: _month(ask['to']))),
          () => {
            'people': people,
            'asked': {
              for (final MapEntry(:key, :value) in (b.unavailableAsked[_cid] ?? const {}).entries)
                key: {'from': value.from.key.substring(0, 7), 'to': value.to.key.substring(0, 7)},
            },
          },
        );
      });
    }
  });

  group('editSmallGroup', () {
    for (final r in _rows('editSmallGroup')) {
      test(r['why'] as String, () async {
        final b = _church(r);
        for (final MapEntry(:key, :value) in (_doc(r['members']) ?? const {}).entries) {
          b.addMember(_cid, memberFromJson(key, Map<String, dynamic>.from(value as Map)));
        }
        _addPending(b, r);
        final ask = r['request'] as Map<String, dynamic>;
        final group = _doc(ask['group']);
        var id = (ask['id'] ?? group?['id'] ?? '') as String;
        final isNew = id.isEmpty;
        final church = b.church(_cid);
        await _check(
          r,
          () async {
            if (ask['op'] == 'delete') return church.run(DeleteSmallGroup(id));
            final before = _doc(ask['before']);
            id = await church.saveSmallGroup(
              smallGroupFromJson(id, group!),
              before: before == null ? null : smallGroupFromJson(id, before),
              leads: (ask['leads'] as List?)?.cast<String>(),
              leadsBefore: (ask['leadsBefore'] as List?)?.cast<String>(),
            );
          },
          () {
            final written = jsonEncode({
              'group': switch (b.smallGroups[_cid]![id]) {
                final g? => smallGroupToJson(g),
                null => null,
              },
              'members': {for (final m in b.members[_cid]!.values) m.uid: _memberFields(m)},
              'pendingMembers': {
                for (final p in (b.pendingMembers[_cid] ?? const <String, PendingMember>{}).values)
                  p.id: _pendingFields(p),
              },
            });
            // A new one's ID is the table's "new".
            return jsonDecode(isNew ? written.replaceAll('"$id"', '"new"') : written) as Map<String, dynamic>;
          },
          compare: (written, want) {
            if (_doc(want['group']) case final group?) {
              _expectAfter(_doc(written['group'])!, group, 'group');
            } else {
              expect(written['group'], isNull, reason: 'group');
            }
            for (final side in ['members', 'pendingMembers']) {
              for (final MapEntry(:key, :value) in (_doc(want[side]) ?? const {}).entries) {
                _expectAfter(_doc((written[side] as Map)[key])!, _doc(value)!, '$side $key');
              }
            }
          },
        );
      });
    }
  });

  group('family', () {
    for (final r in _rows('family')) {
      test(r['why'] as String, () async {
        final b = _church(r);
        for (final MapEntry(:key, :value) in (_doc(r['members']) ?? const {}).entries) {
          b.addMember(_cid, memberFromJson(key, Map<String, dynamic>.from(value as Map)));
        }
        _addPending(b, r);
        _addHouseholds(b, r);
        final ask = r['request'] as Map<String, dynamic>;
        final ChurchCall<void> call = switch (ask['op']) {
          'add' => AddFamily(ask['id'] as String),
          'answer' => AnswerFamily(ask['householdId'] as String, yes: ask['yes'] as bool),
          'remove' => RemoveFamily(ask['id'] as String),
          _ => RemoveFromHousehold(ask['householdId'] as String, ask['id'] as String),
        };
        await _check(
          r,
          () => b.church(_cid).run(call),
          () => {
            'households': {
              // A new one's ID is the table's "new".
              for (final h in (b.households[_cid] ?? const <String, Household>{}).values)
                h.id.startsWith('family') ? 'new' : h.id: {
                  'people': h.people,
                  'noAccount': h.noAccount,
                  'invited': h.invited,
                  'invitedBy': h.invitedBy,
                  'names': h.names,
                },
            },
          },
          compare: (written, want) => expect(jsonDecode(jsonEncode(written)), want),
        );
      });
    }
  });

  group('heardBy', () {
    for (final r in _rows('heardBy')) {
      test(r['why'] as String, () async {
        final b = _church({
          ...r,
          'caller': {'role': 'admin'},
        });
        for (final id in (r['pendingMembers'] as List).cast<String>()) {
          b.addPending(_cid, PendingMember(id: id, name: id));
        }
        _addHouseholds(b, r);
        final pending = await b.church(_cid).pendingMembers().first;
        expect({
          for (final p in pending) p.id: [...p.heardBy]..sort(),
        }, r['heardBy']);
      });
    }
  });

  for (final name in ['askCover', 'askSwap', 'answerSwap', 'withdrawSwap', 'undoSwap']) {
    group(name, () {
      for (final r in _rows(name)) {
        test(r['why'] as String, () async {
          final b = _swapChurch(r);
          final ask = r['request'] as Map<String, dynamic>;
          Roster day(String dateKey) =>
              b.rosters[_cid]!['${dateKey}_sunday'] ??
              rosterFromJson({'type': 'sunday', 'dateKey': dateKey, 'duties': <Object>[]})!;
          final church = b.church(_cid);
          var id = ask['id'] as String? ?? '';
          // undoSwap: taken that many seconds ago, when it says.
          if (ask['takenAgo'] case final int seconds) {
            b.swapTakenAt[id] = b.clock().subtract(Duration(seconds: seconds));
          }
          await _check(
            r,
            () async {
              await switch (ask['op']) {
                'askCover' => church.run(
                  AskCover(day(ask['dateKey'] as String), ask['duty'] as String, to: ask['to'] as String?),
                ),
                'askSwap' => church.run(
                  AskSwap(
                    day(ask['dateKey'] as String),
                    ask['duty'] as String,
                    day(ask['withDateKey'] as String),
                    ask['with'] as String,
                  ),
                ),
                'withdrawSwap' => church.run(WithdrawSwap(id)),
                'undoSwap' => church.run(UndoSwap(id)),
                _ => church.run(AnswerSwap(id, yes: ask['yes'] as bool)),
              };
              if (id.isEmpty) id = b.swapRequests[_cid]!.keys.last;
            },
            () => {
              'request': _swapFields(b.swapRequests[_cid]![id]!),
              'rosters': {
                for (final MapEntry(:key, :value) in b.rosters[_cid]!.entries) key: rosterToJson(value)['duties'],
              },
            },
            compare: (written, want) {
              _expectAfter(_doc(written['request'])!, _doc(want['request'])!, 'request');
              for (final MapEntry(:key, :value) in (_doc(want['rosters']) ?? const {}).entries) {
                expect(jsonDecode(jsonEncode((written['rosters'] as Map)[key])), value, reason: key);
              }
            },
          );
        });
      }
    });
  }

  group('saveRosterNote', () {
    for (final r in _rows('saveRosterNote')) {
      test(r['why'] as String, () async {
        final b = _church(r);
        for (final MapEntry(:key, :value) in (_doc(r['rosters']) ?? const {}).entries) {
          b.rosters[_cid]![key] = rosterFromJson(Map<String, dynamic>.from(value as Map))!;
        }
        final ask = r['request'] as Map<String, dynamic>;
        final id = ask['rosterId'] as String;
        await _check(
          r,
          () => b
              .church(_cid)
              .rosterNotes
              .save(
                id,
                RosterNote(
                  text: ask['text'] as String,
                  files: [
                    for (final f in (ask['files'] as List).cast<Map<String, dynamic>>())
                      NoteFile(
                        id: f['id'] as String,
                        name: f['name'] as String,
                        type: 'application/pdf',
                        size: 1,
                        url: 'u',
                      ),
                  ],
                ),
              ),
          () => {'text': b.rosterNotes[_cid]![id]!.text, 'files': <Object>[]},
        );
      });
    }
  });

  group('editService', () {
    for (final r in _rows('editService')) {
      // Rows only the functions run: the app cannot say what they say.
      if (r['app'] == false) continue;
      test(r['why'] as String, () async {
        final before = _patched(_doc(_table['baseService'])!, _doc(r['before']));
        final after = _patched(before, _doc(r['after']));
        final stored = _patched(before, _doc(r['stored']));
        final b = _church(r);
        final id = before['id'] as String;
        final listed = b.services[_cid]!;
        b.services[_cid] = ServiceSettings(
          services: [for (final s in listed.services) s.id == id ? serviceFromJson(stored) : s],
          ids: listed.ids,
        );
        final rename = _doc(r['dutyRename']);
        final call = b
            .church(_cid)
            .compareAndSetService(
              before: serviceFromJson(before),
              after: serviceFromJson(after),
              dutyRename: rename == null ? null : (from: rename['from'] as String, to: rename['to'] as String),
            );
        if (r['refused'] case final String refused) {
          await expectLater(call, throwsA(isA<CloudException>().having((e) => e.code.name, 'reason', refused)));
          return;
        }
        await call;
        expect(b.services[_cid]!.byId(id), serviceFromJson(after), reason: r['why'] as String);
      });
    }
  });

  group('webhookSave', () {
    for (final r in _rows('webhookSave')) {
      if (r['app'] == false) continue;
      test(r['why'] as String, () async {
        final b = _church(r);
        final ask = _doc(r['request'])!;
        final events = _doc(ask['events']);
        final weekly = _doc(ask['weekly']);
        final hook = ask['url'] == null
            ? null
            : WebhookSettings(
                url: ask['url'] as String,
                calendar: events!['calendar'] == true,
                roster: events['roster'] == true,
                weekly: WeeklyRoster(
                  on: events['weekly'] == true,
                  weekday: weekly!['weekday'] as int,
                  hour: weekly['hour'] as int,
                  skip: (weekly['skip'] as List).cast<String>(),
                ),
                digestHour: ask['digestHour'] as int?,
                calendarGroups: ask['calendarGroups'] is List ? (ask['calendarGroups'] as List).cast<String>() : null,
              );
        await _check(
          r,
          () => b.church(_cid).save(WebhookSetting(hook)),
          () => switch (b.webhooks[_cid]) {
            null => {'webhook': null},
            final w => {
              'webhook': {
                'url': w.url,
                'events': {'calendar': w.calendar, 'roster': w.roster, 'weekly': w.weekly.on},
                'weekly': {'weekday': w.weekly.weekday, 'hour': w.weekly.hour, 'skip': w.weekly.skip},
                'digestHour': w.digestHour,
                'calendarGroups': w.calendarGroups,
              },
            },
          },
          compare: (written, want) => expect(written['webhook'], r['after'], reason: r['why'] as String),
        );
      });
    }
  });

  group('renameChurch', () {
    for (final r in _rows('renameChurch')) {
      test(r['why'] as String, () async {
        final b = _church(r);
        final name = (_doc(r['request'])!)['name'] as String;
        await _check(
          r,
          () => b.church(_cid).run(RenameChurch(name)),
          () => {'name': b.churches[_cid]!.name},
        );
      });
    }
  });
}

/// A church as a swap row [r] has it: its members, rosters (of `sunday`,
/// by ID), 不能服事的日子 and requests.
MemoryBackend _swapChurch(Map<String, dynamic> r) {
  final b = _church(r);
  for (final MapEntry(:key, :value) in (_doc(r['members']) ?? const {}).entries) {
    b.addMember(_cid, memberFromJson(key, Map<String, dynamic>.from(value as Map)));
  }
  for (final MapEntry(:key, :value) in (_doc(r['rosters']) ?? const {}).entries) {
    b.rosters[_cid]![key] = rosterFromJson({'type': 'sunday', 'dateKey': key.split('_').first, 'duties': value})!;
  }
  for (final MapEntry(:key, :value) in (_doc(r['unavailable']) ?? const {}).entries) {
    (b.unavailable[_cid] ??= {})[key] = unavailableDaysFromJson({'spans': value});
  }
  for (final MapEntry(:key, :value) in (_doc(r['requests']) ?? const {}).entries) {
    (b.swapRequests[_cid] ??= {})[key] = swapRequestFromJson(key, Map<String, dynamic>.from(value as Map))!;
  }
  return b;
}

/// Request [r] as swapRequests/{id} has it.
Map<String, dynamic> _swapFields(SwapRequest r) => {
  'kind': r.kind.name,
  'serviceId': r.serviceId,
  'dateKey': r.day.key,
  'rosterId': r.rosterId,
  'duty': r.duty,
  'from': r.from,
  'fromName': r.fromName,
  'status': r.status.name,
  'asked': r.asked,
  'passed': r.passed,
  'to': r.to,
  'toName': r.toName,
  'toDateKey': r.toDay?.key,
  'toRosterId': r.toRosterId,
  'taker': r.taker,
  'takerName': r.takerName,
};
