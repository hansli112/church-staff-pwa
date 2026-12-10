import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/firebase/codec.dart';
import 'package:martha/domain/identities.dart';

/// A member doc holding 攝影 for a day (noted) and 音控 (given by an admin).
Json _doc({Map<String, String> notes = const {'sunday/攝影': '2030-10-06'}}) => {
  'name': '美玉',
  'role': 'staff',
  'identities': [const DutyLead('sunday', '攝影').toJson(), const DutyLead('sunday', '音控').toJson()],
  if (notes.isNotEmpty) 'tempDutyLeads': notes,
};

void main() {
  test('a name an admin takes out loses its note', () {
    final current = _doc();
    final after = memberFromJson('m', current).withIdentities([const DutyLead('sunday', '音控')]);
    final out = tempDutyLeadsAfterSave(current, after);
    expect(out['tempDutyLeads'], isA<FieldValue>());
    expect(out['tempDutyLeadsEnd'], isA<FieldValue>());
  });

  test('a name an admin gives while a note of it is left over loses the note', () {
    final stale = _doc()..['identities'] = [const DutyLead('sunday', '音控').toJson()];
    final given = memberFromJson(
      'm',
      stale,
    ).withIdentities([const DutyLead('sunday', '攝影'), const DutyLead('sunday', '音控')]);
    expect(tempDutyLeadsAfterSave(stale, given)['tempDutyLeads'], isA<FieldValue>());
  });

  test('a name held both before and after the save keeps its note', () {
    final current = _doc();
    final after = memberFromJson('m', current).copyWith(name: '美玉玉');
    expect(tempDutyLeadsAfterSave(current, after), isEmpty);
  });

  test('only the notes of the names changed go, the rest stay', () {
    final current = _doc(notes: {'sunday/攝影': '2030-10-06', 'sunday/音控': '2030-10-13'});
    final after = memberFromJson('m', current).withIdentities([const DutyLead('sunday', '音控')]);
    expect(tempDutyLeadsAfterSave(current, after), {
      'tempDutyLeads': {'sunday/音控': '2030-10-13'},
      'tempDutyLeadsEnd': '2030-10-13',
    });
  });

  test('a doc with no notes is left alone', () {
    final current = _doc(notes: const {});
    final after = memberFromJson('m', current).withIdentities(const []);
    expect(tempDutyLeadsAfterSave(current, after), isEmpty);
  });
}
