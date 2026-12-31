import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/offering.dart';
import 'package:martha/domain/whats_new.dart';
import 'package:martha/domain/whats_new_list.dart';
import 'package:martha/l10n/app_localizations.dart';

WhatsNew _item(String id, int day, [WhatsNewFor who = WhatsNewFor.everyone]) => WhatsNew(
  id: id,
  date: Day(2026, 12, day),
  who: who,
  text: const WhatsNewText(
    zhHant: ('甲', '甲'),
    zhHans: ('甲', '甲'),
    en: ('a', 'a'),
    ja: ('a', 'a'),
    ko: ('a', 'a'),
    it: ('a', 'a'),
    de: ('a', 'a'),
    es: ('a', 'a'),
    pt: ('a', 'a'),
  ),
);

const _admin = Member(uid: 'a', name: 'A', role: Role.admin);
const _office = Member(uid: 'o', name: 'O', identities: [OfficeIdentity()], groups: {Group.rosterEditors});
const _pastor = Member(uid: 'p', name: 'P', groups: {Group.pastors});
const _lead = Member(uid: 'l', name: 'L', identities: [ServiceLead('sunday')]);
const _dutyLead = Member(uid: 'd', name: 'D', identities: [DutyLead('sunday', '司琴')]);
const _staff = Member(uid: 's', name: 'S');

Set<WhatsNewFor> _usable(
  Member me, {
  OfferingAccess offering = const OfferingAccess(),
  List<String> services = const ['sunday'],
  bool offeringOn = true,
  bool attendanceOn = true,
}) => {
  for (final who in WhatsNewFor.values)
    if (mayUse(
      me,
      who,
      services: services,
      offering: offering,
      offeringOn: offeringOn,
      attendanceOn: attendanceOn,
    ))
      who,
};

void main() {
  test('grouped by day, newest first; on one day what everyone may use comes first', () {
    final days = whatsNewByDay([
      _item('old', 21),
      _item('admins', 27, WhatsNewFor.offeringSwitch),
      _item('all', 27),
    ]);
    expect(
      [for (final d in days) '${d.date.day}: ${d.items.map((i) => i.id).join(',')}'],
      ['27: all,admins', '21: old'],
    );
  });

  test('unseen: usable, after the day they joined, not viewed, nor passed over while not theirs', () {
    final items = [
      _item('joined-that-day', 20),
      _item('viewed', 22),
      _item('passed', 23),
      _item('import', 24, WhatsNewFor.rosterImport),
      _item('new', 25),
    ];
    expect(
      unseenWhatsNew(
        items,
        usable: (i) => i.who == WhatsNewFor.everyone,
        viewed: {'viewed'},
        passedOver: {'passed'},
        joined: Day(2026, 12, 20),
      ),
      {'new'},
    );
    // Joined before joining dates were kept: everything is after it.
    expect(
      unseenWhatsNew(items, usable: (_) => true, viewed: const {}, passedOver: const {}, joined: null),
      {'joined-that-day', 'viewed', 'passed', 'import', 'new'},
    );
  });

  test('who may use what, by their real permissions', () {
    expect(_usable(_staff), {WhatsNewFor.everyone});
    expect(_usable(_admin), {...WhatsNewFor.values});
    expect(_usable(_admin, services: const []), {...WhatsNewFor.values});
    expect(_usable(_pastor), {...WhatsNewFor.values});
    // 財務 sees every service's amounts, and no more than that.
    expect(_usable(_staff, offering: const OfferingAccess(finance: ['s'])), {
      WhatsNewFor.everyone,
      WhatsNewFor.offeringAmounts,
    });
    expect(_usable(_office), {WhatsNewFor.everyone, WhatsNewFor.attendanceStats, WhatsNewFor.rosterImport});
    // 行政 switches 奉獻統計 only once the church lets them see the amounts.
    expect(_usable(_office, offering: const OfferingAccess(officeSees: true)), {...WhatsNewFor.values});
    expect(_usable(_lead), {WhatsNewFor.everyone, WhatsNewFor.attendanceStats, WhatsNewFor.rosterImport});
    expect(_usable(_dutyLead), {WhatsNewFor.everyone, WhatsNewFor.rosterImport});
  });

  test('a feature the church has not turned on is the admins\' alone', () {
    final off = [WhatsNewFor.offeringSwitch, WhatsNewFor.offeringAmounts, WhatsNewFor.attendanceStats];
    for (final me in [_pastor, _office, _lead]) {
      final usable = _usable(
        me,
        offering: const OfferingAccess(officeSees: true),
        offeringOn: false,
        attendanceOn: false,
      );
      expect(usable.intersection(off.toSet()), isEmpty, reason: me.name);
      expect(usable, contains(WhatsNewFor.rosterImport));
    }
    expect(_usable(_pastor, offeringOn: false), containsAll([WhatsNewFor.attendanceStats]));
    expect(_usable(_pastor, offeringOn: false), isNot(contains(WhatsNewFor.offeringSwitch)));
    expect(_usable(_pastor, attendanceOn: false), contains(WhatsNewFor.offeringSwitch));
    expect(_usable(_admin, offeringOn: false, attendanceOn: false), {...WhatsNewFor.values});
  });

  test('the list shipped: an id each, its own, and every language filled in', () {
    expect(whatsNewItems, isNotEmpty);
    expect({for (final i in whatsNewItems) i.id}.length, whatsNewItems.length);
    for (final item in whatsNewItems) {
      expect(item.id, matches(RegExp(r'^[a-z0-9-]+$')));
      final t = item.text;
      for (final (name, body) in [t.zhHant, t.zhHans, t.en, t.ja, t.ko, t.it, t.de, t.es, t.pt]) {
        expect(name.trim(), isNotEmpty, reason: item.id);
        expect(body.trim(), isNotEmpty, reason: item.id);
      }
    }
  });

  test('the privacy policy is listed only with its days, on the day it was announced', () {
    expect(whatsNewList().map((i) => i.id), isNot(contains(privacyId)));

    final list = whatsNewList(privacy: (announced: Day(2026, 12, 28), effective: Day(2027, 1, 18)));
    final item = list.singleWhere((i) => i.id == privacyId);
    expect(item.id, matches(RegExp(r'^[a-z0-9-]+$')));
    expect(item.date, Day(2026, 12, 28));
    expect(item.effective, Day(2027, 1, 18));
    expect(item.who, WhatsNewFor.everyone);
    expect(item.page, '/privacy');
    expect(listedWhatsNew(list, Day(2026, 12, 27)).map((i) => i.id), isNot(contains(privacyId)));
    expect(listedWhatsNew(list, Day(2026, 12, 27)).length, list.length - 1);
    expect(listedWhatsNew(list, Day(2026, 12, 28)), list);
    expect(list.where((i) => i.page != null), [item]);
    final days = whatsNewByDay(list).map((d) => d.date).toList();
    expect(days.indexOf(Day(2026, 12, 29)), lessThan(days.indexOf(Day(2026, 12, 28))));
    expect(days.indexOf(Day(2026, 12, 28)), lessThan(days.indexOf(Day(2026, 12, 21))));

    // Named as in 設定, and each language says the day.
    final t = item.text;
    for (final (locale, (name, body)) in [
      (const Locale('zh'), t.zhHant),
      (const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'), t.zhHans),
      (const Locale('en'), t.en),
      (const Locale('ja'), t.ja),
      (const Locale('ko'), t.ko),
      (const Locale('it'), t.it),
      (const Locale('de'), t.de),
      (const Locale('es'), t.es),
      (const Locale('pt'), t.pt),
    ]) {
      expect(name, lookupL10n(locale).privacyPolicy);
      expect(body, contains('{date}'), reason: name);
    }
  });
}
