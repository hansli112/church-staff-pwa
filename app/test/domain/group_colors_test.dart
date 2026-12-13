import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/design/tokens.dart';
import 'package:martha/domain/group_colors.dart';
import 'package:martha/domain/models.dart';

Service _service(String id, {int? color}) => Service(id: id, name: id, weekdays: const [DateTime.sunday], color: color);

SmallGroupDetails _small(String id, String service) => SmallGroupDetails(id: id, name: id, service: service);

void main() {
  test('a service shows its own color; one without falls back from the end of the palette by its ID order', () {
    final colors = GroupColors(
      services: const ServiceSettings(
        services: [],
      ).withServices([_service('a', color: 4), _service('b'), _service('c')]),
    );
    expect(colors.colorOfService('a'), 4);
    expect(colors.colorOfService('b'), 5, reason: 'second ID: from the end, 4 being stored');
    expect(colors.colorOfService('c'), 3, reason: 'third ID: next from the end');
    expect(colors.colorOfService('gone'), isNull);
  });

  test('a service without a color does not fall on the first colors, where a 事工 without one starts', () {
    final colors = GroupColors(
      services: const ServiceSettings(services: []).withServices([_service('a')]),
      ministries: const MinistrySettings().withMinistries([const Ministry(id: 'm', name: 'M')]),
    );
    expect(colors.colorOfGroup('ministry:m'), 0);
    expect(colors.colorOfGroup('service:a'), 5);
  });

  test('a service or 事工 without a color avoids the colors already stored', () {
    final colors = GroupColors(
      services: const ServiceSettings(
        services: [],
      ).withServices([_service('a', color: 4), _service('b'), _service('c')]),
      ministries: const MinistrySettings().withMinistries([
        const Ministry(id: 'm', name: 'M', color: 0),
        const Ministry(id: 'n', name: 'N'),
      ]),
    );
    expect(colors.colorOfGroup('service:a'), 4);
    expect(colors.colorOfGroup('service:b'), 5, reason: '4 is a stored one; from the end');
    expect(colors.colorOfGroup('service:c'), 3);
    expect(colors.colorOfGroup('ministry:n'), 1, reason: '0 stored, 3 to 5 taken by services; from the start');
  });

  test('colors without their own do not fall on each other while six colors are enough', () {
    final colors = GroupColors(
      services: const ServiceSettings(services: []).withServices([_service('a'), _service('b'), _service('c')]),
      ministries: const MinistrySettings().withMinistries([
        for (var i = 0; i < 3; i++) Ministry(id: 'm$i', name: 'M$i'),
      ]),
    );
    final all = [
      for (final g in ['service:a', 'service:b', 'service:c', 'ministry:m0', 'ministry:m1', 'ministry:m2'])
        colors.colorOfGroup(g),
    ];
    expect(all.toSet().length, 6);
  });

  test('past six, a color without its own repeats the least used', () {
    final colors = GroupColors(
      ministries: const MinistrySettings().withMinistries([
        for (var i = 0; i < 7; i++) Ministry(id: 'm$i', name: 'M$i'),
      ]),
    );
    expect(colors.colorOfGroup('ministry:m6'), 6, reason: 'the first new color once the old six are used');
  });

  test('the palette has ten colors', () {
    expect(Ministry.colorCount, 10);
    expect(EventColors.count, 10);
  });

  test('ten teams all get different colors; the first six as before', () {
    final colors = GroupColors(
      services: const ServiceSettings(services: []).withServices([_service('a'), _service('b')]),
      ministries: const MinistrySettings().withMinistries([
        for (var i = 0; i < 8; i++) Ministry(id: 'm$i', name: 'M$i'),
      ]),
    );
    final all = [
      colors.colorOfGroup('service:a'),
      colors.colorOfGroup('service:b'),
      for (var i = 0; i < 8; i++) colors.colorOfGroup('ministry:m$i'),
    ];
    expect(all.take(2), [5, 4], reason: 'services from the end of the old six');
    expect(all.skip(2).take(4), [0, 1, 2, 3], reason: '事工 from the start');
    expect(all.toSet().length, 10);
  });

  test('legacy services without a color resolve as before while there are six or fewer', () {
    final colors = GroupColors(
      services: const ServiceSettings(services: []).withServices([for (var i = 0; i < 6; i++) _service('s$i')]),
    );
    expect([for (var i = 0; i < 6; i++) colors.colorOfService('s$i')], [5, 4, 3, 2, 1, 0]);
  });

  test('a new team after the old six are all used gets a new color', () {
    final colors = GroupColors(
      ministries: const MinistrySettings().withMinistries([
        for (var i = 0; i < 6; i++) Ministry(id: 'm$i', name: 'M$i', color: i),
      ]),
    );
    expect(colors.nextColor(), 6);
    final more = GroupColors(
      ministries: const MinistrySettings().withMinistries([
        for (var i = 0; i < 10; i++) Ministry(id: 'm$i', name: 'M$i', color: i),
        const Ministry(id: 'x', name: 'X', color: 9),
      ]),
    );
    expect(more.nextColor(), 0, reason: 'all ten used, 9 twice: the first least used');
  });

  test('a new service or 事工 gets a color neither the services nor the 事工 have, the first free one', () {
    final colors = GroupColors(
      services: const ServiceSettings(services: []).withServices([_service('a', color: 0), _service('b', color: 1)]),
      ministries: const MinistrySettings().withMinistries([const Ministry(id: 'm', name: 'M', color: 2)]),
    );
    expect(colors.nextColor(), 3);
  });

  test('with all ten taken the least used comes first, services and 事工 counted together', () {
    final colors = GroupColors(
      services: const ServiceSettings(
        services: [],
      ).withServices([for (var i = 0; i < 4; i++) _service('s$i', color: i)]),
      ministries: const MinistrySettings().withMinistries([
        for (var i = 0; i < 4; i++) Ministry(id: 'm$i', name: 'M$i', color: (i + 2) % 6),
        for (var i = 6; i < 10; i++) Ministry(id: 'm$i', name: 'M$i', color: i),
      ]),
    );
    // 2 and 3 are used twice; the other eight once.
    expect(colors.nextColor(), 0);
  });

  test("an event shows its group's color: a service's, a 事工's, a 小組's its service's", () {
    final colors = GroupColors(
      services: const ServiceSettings(services: []).withServices([_service('a', color: 1)]),
      ministries: const MinistrySettings().withMinistries([const Ministry(id: 'm', name: 'M', color: 3)]),
      smallGroups: [_small('joy', 'a')],
    );
    expect(colors.colorOfGroup('service:a'), 1);
    expect(colors.colorOfGroup('ministry:m'), 3);
    expect(colors.colorOfGroup('small:joy'), 1);
  });

  test("the whole church's, a gone group's and a 小組 of a gone service are grey", () {
    final colors = GroupColors(
      services: const ServiceSettings(services: []).withServices([_service('a', color: 1)]),
      smallGroups: [_small('lost', 'gone')],
    );
    expect(colors.colorOfGroup(null), isNull);
    expect(colors.colorOfGroup(''), isNull);
    expect(colors.colorOfGroup('service:gone'), isNull);
    expect(colors.colorOfGroup('ministry:gone'), isNull);
    expect(colors.colorOfGroup('small:lost'), isNull);
    expect(colors.colorOfGroup('small:unknown'), isNull);
  });

  test("an event of several groups: the first group's color, and each group's (#87)", () {
    final colors = GroupColors(
      services: const ServiceSettings(services: []).withServices([_service('a', color: 1)]),
      ministries: const MinistrySettings().withMinistries([const Ministry(id: 'm', name: 'M', color: 3)]),
      smallGroups: [_small('joy', 'a')],
    );
    expect(colors.colorOfGroups(['ministry:m', 'service:a']), 3);
    expect(colors.colorOfGroups(['small:x', 'ministry:m']), isNull);
    expect(colors.colorOfGroups(const []), isNull);
    expect(colors.colorsOfGroups(['ministry:m', 'small:x', 'small:joy']), [3, null, 1]);
    expect(colors.colorsOfGroups(['small:x', 'ministry:gone']), isEmpty, reason: 'all grey: nothing to tell apart');
    expect(colors.colorsOfGroups([for (var i = 0; i < 6; i++) 'ministry:m']).length, 4, reason: 'at most four');
  });

  test('GroupColors.none has no group and offers the first color', () {
    const colors = GroupColors.none();
    expect(colors.colorOfGroup('service:a'), isNull);
    expect(colors.colorOfGroup('ministry:m'), isNull);
    expect(colors.nextColor(), 0);
  });
}
