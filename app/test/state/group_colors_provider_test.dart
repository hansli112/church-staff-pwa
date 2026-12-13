import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/state/providers.dart';

import '../support/harness.dart';
import '../support/seed.dart';

void main() {
  test('the group colors are worked out once, until a setting they come from changes', () async {
    final b = seededChurch();
    b.ministries['grace'] = const MinistrySettings(
      ministries: [
        Ministry(id: 'worship', name: '敬拜團'),
        Ministry(id: 'media', name: '多媒體'),
      ],
      ids: ['worship', 'media'],
    );
    final container = ProviderContainer(overrides: await testOverrides(b), retry: (_, _) => null);
    addTearDown(container.dispose);
    container.listen(appStageProvider, (_, _) {});
    container.listen(meProvider, (_, _) {});
    container.listen(groupColorsProvider, (_, _) {});
    await pumpEventQueue();
    await pumpEventQueue();

    final first = container.read(groupColorsProvider);
    expect(first.colorOfMinistry('worship'), 0);
    expect(first.colorOfMinistry('media'), 1);
    expect(identical(container.read(groupColorsProvider), first), isTrue);

    await b.church('grace').setMinistryColor('worship', 7);
    await pumpEventQueue();
    await pumpEventQueue();
    final next = container.read(groupColorsProvider);
    expect(identical(next, first), isFalse);
    expect(next.colorOfMinistry('worship'), 7);
  });
}
