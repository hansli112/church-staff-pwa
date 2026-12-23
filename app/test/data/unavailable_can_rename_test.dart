import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/firebase/codec.dart';
import 'package:martha/domain/service_changes.dart';

import '../support/seed.dart';

// 「這天還可以做」(#250d) as it is read and kept: by duty name, which moves
// with a rename.

void main() {
  test('the codec reads the duties ticked, sorted; a stretch from before has none', () {
    final days = unavailableDaysFromJson({
      'spans': [
        {
          'from': '2026-12-20',
          'to': '2026-12-20',
          'note': '',
          'can': ['sunday/操作投影', 'sunday/司琴', 3],
        },
        {'from': '2026-12-27', 'to': '2026-12-27', 'note': ''},
      ],
    });
    expect(days.spans.map((s) => s.can), [
      ['sunday/司琴', 'sunday/操作投影'],
      isEmpty,
    ]);
  });

  test('a duty renamed is ticked under its new name, only in that service', () async {
    final b = seededChurch();
    final church = b.church('grace');
    final service = b.services['grace']!.byId('sunday')!;
    final from = service.duties.first;
    b.unavailable['grace'] = {
      'mei': unavailableDaysFromJson({
        'spans': [
          {
            'from': '2026-10-04',
            'to': '2026-10-04',
            'note': '',
            'can': ['sunday/$from', 'sunday/招待新人', 'youth/$from'],
          },
        ],
      }),
    };
    await church.compareAndSetService(
      before: service,
      after: service.withDutyRenamed(from, '招待新人'),
      dutyRename: (from: from, to: '招待新人'),
    );
    final span = b.unavailable['grace']!['mei']!.spans.single;
    expect(span.can, ['sunday/招待新人', 'youth/$from']);
    expect(b.unavailable['grace']!['mei']!.updatedAt, isNotNull);
  });
}
