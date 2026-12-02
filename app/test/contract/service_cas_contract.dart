import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/domain/models.dart';

import 'contract_suite.dart';
import 'world.dart';

void serviceCasContractTests(Future<ContractWorld> Function() open) {
  test('duty rename atomically moves zone assignments and staff order without rewriting history', () async {
    final g = await Grace.open(await open());
    final oldRoster = sundayOn(
      18,
      duties: const [
        Duty(role: '司會', people: ['林同工']),
      ],
    );
    await g.church.putRoster(oldRoster);
    await g.church.putStaffOrder('sunday', {
      '司會': ['林同工'],
    });
    final next = sunday.copyWith(duties: ['主持', '司琴', '招待']);
    await g.church.compareAndSetService(before: sunday, after: next, dutyRename: (from: '司會', to: '主持'));
    final member = await g.church.member(g.editor).first;
    expect(member!.zones.single.duties, ['主持']);
    final order = await g.church.staffOrder('sunday').first;
    expect(order.rankingOf('主持'), ['林同工']);
    expect(order.rankingOf('司會'), isEmpty);
    expect(await g.church.readOnce.rosters(), [oldRoster]);
    await expectLater(
      g.church.compareAndSetService(before: sunday, after: next),
      fails(CloudErrorCode.conflict),
    );
  });

  test('single-service CAS preserves concurrent changes to other services', () async {
    final g = await Grace.open(await open());
    final changedYouth = youth.copyWith(name: '青年聚會');
    await g.church.putServices([sunday, changedYouth]);
    await g.church.compareAndSetService(
      before: sunday,
      after: sunday.copyWith(name: '主日聚會'),
    );
    final settings = await g.church.services().first;
    expect(settings.byId('sunday')!.name, '主日聚會');
    expect(settings.byId('youth'), changedYouth);
  });

  test('a duty rename that changes any other duty is refused, changing nothing', () async {
    final g = await Grace.open(await open());
    final next = sunday.copyWith(duties: ['主持', '司琴', '招待', '音控']);
    await expectLater(
      g.church.compareAndSetService(before: sunday, after: next, dutyRename: (from: '司會', to: '主持')),
      fails(CloudErrorCode.unknown),
    );
    expect((await g.church.services().first).byId('sunday'), sunday);
    expect((await g.church.member(g.editor).first)!.zones.single.duties, ['司會']);
  });

  test('a service whose 多人服事 names a duty it does not have is refused, changing nothing', () async {
    final g = await Grace.open(await open());
    await expectLater(
      g.church.compareAndSetService(
        before: sunday,
        after: sunday.copyWith(duties: ['司會'], manyDuties: ['招待']),
      ),
      fails(CloudErrorCode.unknown),
    );
    expect((await g.church.services().first).byId('sunday'), sunday);
  });

  test("a service's 負責人 changes its duties and 多人服事, nothing else and no other service's", () async {
    final g = await Grace.open(await open());
    await g.w.signIn(Grace.editorEmail);
    final more = sunday.copyWith(duties: ['司琴', '司會', '招待', '攝影'], manyDuties: ['招待']);
    await g.church.compareAndSetService(before: sunday, after: more);
    expect((await g.church.services().first).byId('sunday'), more);
    for (final next in [more.copyWith(name: '主日聚會'), more.copyWith(events: const [])]) {
      await expectLater(
        g.church.compareAndSetService(before: more, after: next),
        fails(CloudErrorCode.permissionDenied),
      );
    }
    await expectLater(
      g.church.compareAndSetService(
        before: youth,
        after: youth.copyWith(duties: ['司會', '攝影']),
      ),
      fails(CloudErrorCode.permissionDenied),
    );
    final renamed = more.copyWith(duties: ['司琴', '主持', '招待', '攝影']);
    await g.church.compareAndSetService(before: more, after: renamed, dutyRename: (from: '司會', to: '主持'));
    expect((await g.church.member(g.editor).first)!.zones.single.duties, ['主持']);
    final settings = await g.church.services().first;
    expect(settings.byId('sunday'), renamed);
    expect(settings.byId('youth'), youth);
  });

  test("a 同工 changes no service's duties", () async {
    final g = await Grace.open(await open());
    await g.w.signIn(Grace.meiEmail);
    await expectLater(
      g.church.compareAndSetService(
        before: sunday,
        after: sunday.copyWith(duties: ['司會', '司琴', '招待', '攝影']),
      ),
      fails(CloudErrorCode.permissionDenied),
    );
  });

  test('a list of services saved already, sent again as its answer was lost, is saved', () async {
    final g = await Grace.open(await open());
    await g.church.compareAndSetServiceList(before: const [sunday, youth], after: const [youth, sunday]);
    await g.church.compareAndSetServiceList(before: const [sunday, youth], after: const [youth, sunday]);
    expect((await g.church.services().first).services, const [youth, sunday]);
  });

  test('replacing the list of services another admin changed meanwhile is refused', () async {
    final g = await Grace.open(await open());
    final changed = sunday.copyWith(name: '別人改的聚會');
    await g.church.putServices([changed, youth]);
    await expectLater(
      g.church.compareAndSetServiceList(before: const [sunday, youth], after: const [youth, sunday]),
      fails(CloudErrorCode.conflict),
    );
    expect((await g.church.services().first).services, [changed, youth]);
    await g.church.compareAndSetServiceList(before: [changed, youth], after: [youth, changed]);
    expect((await g.church.services().first).services, [youth, changed]);
  });
}
