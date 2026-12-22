import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/firebase/codec.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/offering.dart';

/// The rows functions/test/pastorServices.test.ts and the rules tests run
/// too: all must agree.
final _data = jsonDecode(File('../testdata/pastor_services.json').readAsStringSync()) as Map<String, dynamic>;

const _live = ['sunday', 'youth'];
const _ids = [..._live, 'old'];
const _groups = [
  'service:sunday',
  'service:youth',
  'service:old',
  'small:joy',
  'small:hope',
  'small:lone',
  'small:gone',
  'ministry:worship',
  'gathering:prayer',
];

ChurchGroup _group(String key) => switch (key) {
  'small:joy' => const SmallGroup('joy', service: 'sunday'),
  'small:hope' => const SmallGroup('hope', service: 'youth'),
  'small:lone' => const SmallGroup('lone', service: ''),
  _ => ChurchGroup.parse(key)!,
};

void main() {
  group('what a 牧者 may do (testdata/pastor_services.json)', () {
    for (final r in (_data['rows'] as List).cast<Map<String, dynamic>>()) {
      test(r['why'] as String, () {
        final fields = {...r['member'] as Map<String, dynamic>};
        final finance = fields.remove('finance') == true;
        final me = memberFromJson('u', fields);
        final config = OfferingAccess(finance: finance ? const ['u'] : const []);
        List<String> expected(String name, List<String> all) => [
          for (final k in all)
            if ((r[name] as List).contains(k)) k,
        ];
        expect(_ids.where(me.canEditRosters), expected('rosters', _ids), reason: 'rosters');
        expect(_groups.where((k) => me.readsAttendance(_group(k))), expected('reads', _groups), reason: 'reads');
        expect(_groups.where((k) => me.writesAttendance(_group(k))), expected('writes', _groups), reason: 'writes');
        expect(_ids.where((s) => me.seesOffering(config, s)), expected('offering', _ids), reason: 'offering');
        expect(me.readsMembers(_live), r['members'], reason: 'members');
        expect(me.arrangesRosters(_live), r['unavailable'], reason: 'unavailable');
        expect(me.writesUnavailableFor(pending: true, current: _live), r['keepsPending'], reason: 'keepsPending');
        expect(me.mayEditSmallGroup('', ''), r['editsLone'], reason: 'editsLone');
        for (final kept in (_data['noService'] as List).cast<Map<String, dynamic>>()) {
          final lone = smallGroupFromJson('lone', {'name': '獨立', ...kept}).group;
          expect(me.addsStaffTo(lone), r['movesLone'], reason: 'movesLone, $kept');
          expect(me.writesAttendance(lone), (r['writes'] as List).contains('small:lone'), reason: 'lone, $kept');
        }
      });
    }
  });
}
