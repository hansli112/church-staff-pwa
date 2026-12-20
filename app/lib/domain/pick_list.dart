/// 選人清單: who the picker lists for a duty on a day, in which section and
/// order, with what is said under each name; and what picking there
/// changes (#82, #90, #91, 服事交給小組).
library;

import 'package:flutter/foundation.dart' show listEquals, mapEquals, setEquals;

import 'models.dart';
import 'name_order.dart';
import 'serving_around.dart';
import 'staff.dart';
import 'staff_order.dart';
import 'stand_in.dart';
import 'text.dart' show nameKey, searchKey;

/// What is said under a member's name: why they may not be the one to
/// pick. Empty, nothing.
class PickNotes {
  const PickNotes({
    this.unavailable,
    this.sameService = const [],
    this.inMonth = 0,
    this.sameDay = const [],
    this.weeksRunning = 0,
  });

  /// 這天不行: the stretch of 不能服事的日子 the day is in (#91).
  final UnavailableSpan? unavailable;

  /// 同一場: their other duties at the same service (#90).
  final List<String> sameService;

  /// 這個月另有 N 次 ([ServingAround.inMonth]).
  final int inMonth;

  /// 同一天: elsewhere on the day, and their duties there.
  final List<({String name, List<String> duties})> sameDay;

  /// 前 N 週都有服事: the weeks running before the day they served, from
  /// [longRunWeeks]; 0 for fewer.
  final int weeksRunning;

  bool get isEmpty =>
      unavailable == null && sameService.isEmpty && inMonth == 0 && sameDay.isEmpty && weeksRunning == 0;
}

/// A section of the picker, under its header.
enum PickSection {
  /// 這項服事: on the duty that day, its list, 新增同工.
  serves,

  /// 〇〇的同工: the service's 同工 not on the duty's list (#194).
  service,

  /// 其他同工: everyone else in the church.
  others,

  /// 全部同工: everyone, while nobody serves the duty yet.
  everyone,

  /// 臨時排過的人.
  guests,

  /// 小組 (服事交給小組).
  groups,
}

/// What tapping a name picks.
enum PickKind {
  /// One on the duty's list.
  listed,

  /// A 同工 off the duty's list: picking may put them on it.
  member,

  /// A name typed as 新增同工.
  added,

  /// A name arranged this once (臨時排的名字).
  guest,

  /// A 小組.
  group,
}

/// One row of the picker. [key] tells it from the others, kept across
/// searches and picks.
sealed class PickRow {
  const PickRow(this.key);
  final String key;
}

/// A section's header.
final class PickHeader extends PickRow {
  const PickHeader(super.key, this.section, {this.count = 0, this.open});
  final PickSection section;

  /// How many the section holds, for one that opens and shuts.
  final int count;

  /// Whether the section is open ([PickList.toggleOthers]); null for one
  /// that is always.
  final bool? open;
}

/// A name to pick: a 同工, a guest, a 小組.
final class PickName extends PickRow {
  const PickName(
    super.key,
    this.name,
    this.kind, {
    this.checked = false,
    this.notes,
    this.member,
    this.groupId,
    this.groupCount = 0,
    this.part,
    this.swipesOff = false,
  });

  final String name;
  final PickKind kind;

  /// Picked.
  final bool checked;

  /// Said under the name, for a 同工; null for nothing.
  final PickNotes? notes;

  /// The 同工, for [PickKind.member].
  final Member? member;

  /// The 小組's id and how many are in it, for [PickKind.group].
  final String? groupId;
  final int groupCount;

  /// Where it drags within, for a name on the duty's list that drags: the
  /// run of rows sharing it. Null, it does not drag.
  final int? part;

  /// Swiped to the end, taken off the duty's list.
  final bool swipesOff;
}

/// A name typed nobody has: made a 同工 ([asStaff], 新增同工) or used this
/// once.
final class PickTyped extends PickRow {
  const PickTyped(super.key, this.name, {this.asStaff = false});
  final String name;
  final bool asStaff;
}

/// A 小組 a duty can be given to, with how many are in it.
typedef PickGroup = ({String id, String name, int count});

/// The 選人清單 for one duty on one day, from the picker's opening to its
/// closing: one per opening, changed by what is picked there.
///
/// Like self-host it lists first the people who serve this duty here, in
/// staff order: those on the day, then those free, those on another duty
/// at the same service (同一場), those who cannot serve the day (這天不行),
/// last. Then the service's other 同工 (〇〇的同工), and everyone else under
/// 其他同工, shut until tapped (#194); where [PickList.serviceName] is not
/// given, and on an event's roster, they are found by a search only. A
/// search over the whole church (part of a name, any width or case) shows
/// whoever it finds, each in their section. While nobody serves the duty
/// yet, nor is a 同工 of the service, everyone is there from the start. Then
/// 臨時排過的人, and the 小組: those on the duty, or found by a search; a
/// 聚會's roster offers only its own (and any on the duty already), an
/// event's every one.
class PickList {
  PickList({
    required Roster roster,
    required Duty duty,
    required Staff staff,
    required StaffOrder order,
    this.rights = const DutyRights(),
    Map<String, UnavailableDays> unavailableDays = const {},
    Map<String, ServingAround> around = const {},
    Iterable<SmallGroupDetails> smallGroups = const [],
    List<String> guestSuggestions = const [],
    this.onePerson = false,
    bool canSwapDay = false,
    Set<String> undecidedWords = const {},
    Set<String> notFilled = const {},
    this.serviceName,
  }) : role = duty.role,
       initialUndecided = duty.undecided && duty.people.isEmpty,
       _undecidedWords = {for (final w in undecidedWords) nameKey(w)},
       _notFilledUids = notFilled,
       serviceType = roster.isEvent ? null : roster.type,
       initial = duty.people,
       initialGuests = {
         for (final name in duty.people)
           if (!duty.uids.containsKey(name) && duty.groupOf(name) == null) name,
       },
       initialGroups = {for (final name in duty.people) name: ?duty.groupOf(name)},
       offDay = !roster.duties.any((d) => d.role == duty.role),
       _staff = staff,
       _guestSuggestions = guestSuggestions {
    _canSwapDay = canSwapDay && !offDay;
    final members = staff.all;
    final unavailable = unavailableOn(roster, unavailableDays);
    final standIns = StandIns(
      roster: roster,
      duty: role,
      order: order,
      unavailable: unavailableDays,
      here: {for (final MapEntry(:key, :value) in around.entries) key: value.here},
    );
    for (final m in members) {
      final a = around[m.uid];
      final notes = PickNotes(
        unavailable: unavailable[m.uid],
        sameService: [
          for (final d in a?.here ?? const <String>[])
            if (d != role) d,
        ],
        inMonth: a?.inMonth ?? 0,
        sameDay: a?.sameDay ?? const [],
        weeksRunning: (a?.weeksRunning ?? 0) >= longRunWeeks ? a!.weeksRunning : 0,
      );
      if (!notes.isEmpty) _notes[m.name.trim()] = notes;
      switch (standIns.standingOf(m.uid)) {
        case Standing.cannotServe:
          cannotServe.add(m.name.trim());
        case Standing.sameService:
          _busy.add(m.name.trim());
        case Standing.free:
      }
    }
    final groupsOnDuty = {for (final name in duty.people) ?duty.groupOf(name)};
    groups = [
      for (final g in smallGroups)
        if (roster.isEvent || g.service == roster.type || groupsOnDuty.contains(g.id))
          (id: g.id, name: g.name, count: members.where((m) => m.smallGroups.contains(g.id)).length),
    ];
    _groupsOnDay = {
      for (final g in groups)
        if (initialGroups[g.name] == g.id) g.name,
    };
    final servingSet = <String>{};
    final serving = <String>[];
    final others = <Member>[];
    for (final m in members) {
      final name = m.name.trim();
      if (name.isEmpty) continue;
      if (standIns.lists(m)) {
        if (servingSet.add(name)) serving.add(name);
        (_servingMembers[name] ??= []).add(m);
      } else {
        others.add(m);
      }
    }
    _serving = _servingAtOpen = standIns.listOrder(serving, (n) => n);
    others.sort((a, b) => compareNames(a.name, b.name));
    _others = others;
    _selected = [...initial];
    _guests = {...initialGuests};
    _groups = {...initialGroups};
    _tapReplaces = onePerson && initial.length < 2;
  }

  /// The duty.
  final String role;

  /// The service, or null for an event's roster: then whoever serves the
  /// duty in any service is on its list.
  final String? serviceType;

  /// The service's name, to list its 同工 in a section of their own and
  /// everyone else under 其他同工, shut (#194); null for neither (an import).
  final String? serviceName;

  /// Who is on the duty as it opened.
  final List<String> initial;

  /// Those of [initial] arranged this once (臨時排的名字).
  final Set<String> initialGuests;

  /// The 小組 on the duty as it opened: name → id.
  final Map<String, String> initialGroups;

  /// The duty is not on the day (taken off it): 先空著 puts it back with
  /// nobody yet.
  final bool offDay;

  /// 待定 as it opened: left empty on purpose (先空著).
  final bool initialUndecided;

  /// The words for 待定 (the language's, and 待定 itself): typed, they are
  /// no name to arrange but 先空著.
  final Set<String> _undecidedWords;

  /// Who has not filled in their 不能服事的日子 for the day's month, by uid.
  final Set<String> _notFilledUids;

  /// What picking may change besides who is on the day.
  final DutyRights rights;

  /// The duty takes one person: a tap puts them there in place of whoever
  /// was, and is done.
  final bool onePerson;

  /// Who marked the day as one they cannot serve (#91), by name.
  final Set<String> cannotServe = {};

  /// The 小組 the duty can be given to, in the church's order.
  late final List<PickGroup> groups;

  late final bool _canSwapDay;
  final Staff _staff;
  final List<String> _guestSuggestions;
  final _notes = <String, PickNotes>{};

  /// On another duty at the same service (同一場), by name.
  final _busy = <String>{};

  /// How [name] stands for the duty that day: by any 同工 of that name.
  Standing _standingOf(String name) => cannotServe.contains(name)
      ? Standing.cannotServe
      : _busy.contains(name)
      ? Standing.sameService
      : Standing.free;

  /// The 小組 on the day as it opened that are listed under 小組, by name:
  /// ticked there, not among those on the day.
  late final Set<String> _groupsOnDay;

  late final List<String> _selected;
  late final Set<String> _guests;

  /// The 小組 picked, name → id.
  late final Map<String, String> _groups;

  /// Typed as 新增同工, in the order typed; unticked, still listed.
  final _newStaff = <String>{};
  late bool _tapReplaces;
  bool _othersOpen = false;
  late List<String> _serving;

  /// The duty's list as it opened, to tell a new order from a dragged-back
  /// one.
  late final List<String> _servingAtOpen;
  late final List<Member> _others;

  /// Who serves the duty here, by name, for taking them off the list.
  final _servingMembers = <String, List<Member>>{};
  final _grant = <Member>[];
  final _takeOff = <Member>[];
  List<String>? _ranking;

  /// What is searched for.
  String query = '';

  /// Of the duty's list, in its order, those who have not filled in their
  /// 不能服事的日子 for the day's month: said at the end, not while
  /// searching.
  List<String> get notFilled => _searching || _notFilledUids.isEmpty
      ? const []
      : [
          for (final n in _serving)
            if (_servingMembers[n]?.any((m) => _notFilledUids.contains(m.uid)) ?? false) n,
        ];

  /// What is said under [name], a 同工's: null for nothing.
  PickNotes? notesOf(String name) => _notes[name];

  /// One tap picks a name and is done: a duty of one, in 「選一位」.
  bool get tapReplaces => _tapReplaces;

  /// 「選多位」 is on: taps tick several.
  bool get several => !_tapReplaces;

  /// 「選多位」: ticks several this once.
  void pickSeveral() => _tapReplaces = false;

  /// 「選一位」: back to one at a time; of those picked, only the first stays.
  void pickOne() {
    _tapReplaces = true;
    for (final name in _selected.skip(1).toList()) {
      _toggle(name);
      _newStaff.remove(name);
    }
  }

  /// 其他同工 tapped: opened, or shut again.
  void toggleOthers() => _othersOpen = !_othersOpen;

  /// Who is picked.
  List<String> get people => _selected;

  /// The new staff order for the duty, only if it changed.
  List<String>? get ranking => _ranking;

  /// Picked and put on the duty's list here.
  List<Member> get putOnList => [
    for (final m in _grant)
      if (_selected.contains(m.name)) m,
  ];

  /// Taken off the duty's list.
  List<Member> get takeOffList => _takeOff;

  /// Those picked arranged this once.
  Set<String> get guestNames => _guests.intersection(_selected.toSet());

  /// Those picked typed as 新增同工.
  Set<String> get newStaff => _newStaff.intersection(_selected.toSet());

  /// The 小組 picked, name → id.
  Map<String, String> get groupIds => {
    for (final e in _groups.entries)
      if (_selected.contains(e.key)) e.key: e.value,
  };

  /// Whether closing without 完成 would lose something: who is picked,
  /// or the duty's list or its order.
  bool get changed =>
      !setEquals(_selected.toSet(), initial.toSet()) ||
      !setEquals(guestNames, initialGuests) ||
      !mapEquals(groupIds, initialGroups) ||
      (_ranking != null && !listEquals(_ranking, _servingAtOpen)) ||
      _grant.isNotEmpty ||
      _takeOff.isNotEmpty;

  /// 「和別週交換」 is offered: only before anyone is picked here, as a swap
  /// does not keep picks.
  bool get offersSwap => _canSwapDay && !_searching && listEquals(_selected, initial);

  /// 「先空著」 is offered, searching too (「待定」 typed finds it): to mark it
  /// 待定, unless it is already with nobody picked.
  bool get offersLeaveEmpty => offDay || !initialUndecided || _selected.isNotEmpty;

  /// What is searched for is a word for 待定.
  bool get _typedUndecided => _undecidedWords.contains(nameKey(query));

  /// 「這一天沒有這項服事」 is offered.
  bool get offersRemove => !offDay && !_searching;

  bool get _searching => nameKey(query).isNotEmpty;

  /// The service's 同工 are a section of their own, everyone else shut.
  bool get _sections => serviceName != null && serviceType != null;

  /// Swiped, a name on the list comes off it.
  bool get _swipesOff => rights.putsOnList || rights.takesOffList;

  /// [row] tapped. Whether the picker is done: a duty of one, picked.
  bool tap(PickName row) => switch (row.kind) {
    PickKind.listed => _choose(row.name),
    PickKind.member => _pickOther(row.member!),
    PickKind.added => _choose(row.name, staff: true),
    PickKind.guest => _choose(row.name, guest: true),
    PickKind.group => _choose(row.name, group: row.groupId),
  };

  /// The name searched for, picked as typed: a 同工 to add ([asStaff],
  /// 新增同工), or a name this once. Whether the picker is done.
  bool useTyped({bool asStaff = false}) {
    final name = query.trim();
    if (name.isEmpty || _selected.contains(name) || _typedUndecided) return false;
    return _choose(name, guest: !asStaff, staff: asStaff);
  }

  /// Whether [name] can be taken off the duty's list: on it, not a name
  /// arranged this once, and [rights] allow it.
  bool offersUnlist(String name) => _swipesOff && _servingMembers.containsKey(name) && !initialGuests.contains(name);

  /// Swiped off the list: [name] listed with everyone else, still picked
  /// for this day.
  void unlist(String name) => _unlist(name);

  void _toggle(String name, {bool guest = false, bool staff = false, String? group}) {
    if (_selected.remove(name)) {
      _guests.remove(name);
      _groups.remove(name);
      // Put on the list by being picked here: unpicked, off it again.
      if (_grant.any((m) => m.name == name)) _unlist(name);
    } else {
      _selected.add(name);
      if (guest) _guests.add(name);
      if (staff) _newStaff.add(name);
      if (group != null) _groups[name] = group;
    }
  }

  /// For a duty of one, [name] in place of whoever was there, and done;
  /// otherwise, or [name] ticked already, picked or unpicked. [group]: the
  /// 小組's id, for one.
  bool _choose(String name, {bool guest = false, bool staff = false, String? group}) {
    if (!_tapReplaces || _selected.contains(name)) {
      _toggle(name, guest: guest, staff: staff, group: group);
      return false;
    }
    _selected
      ..clear()
      ..add(name);
    _guests.clear();
    _newStaff.clear();
    _groups.clear();
    if (guest) _guests.add(name);
    if (staff) _newStaff.add(name);
    if (group != null) _groups[name] = group;
    return true;
  }

  bool _pickOther(Member m) {
    if (_swipesOff && _takeOff.contains(m)) {
      // Swiped off the list and tapped again: back on it, and picked.
      _takeOff.remove(m);
      _putOnList(m);
      if (!_selected.contains(m.name)) return _choose(m.name);
      return false;
    }
    if (_selected.contains(m.name)) return _choose(m.name);
    // Remembered for the duty only if they are one of the service's 同工;
    // someone helping out is scheduled this once (#82), and shows on the
    // service's page to be added as a 同工.
    if (rights.putsOnList && m.zoneTypes.contains(serviceType)) {
      _grant.add(m);
      _putOnList(m);
    }
    return _choose(m.name);
  }

  /// Puts [m] last on the duty's list, and its staff order with it.
  void _putOnList(Member m) {
    (_servingMembers[m.name] ??= []).add(m);
    _serving = [..._serving, m.name];
    if (rights.reorders || rights.putsOnList) _ranking = _serving;
  }

  /// Takes [name] off the duty's list, and its staff order: listed with
  /// everyone else again.
  void _unlist(String name) {
    for (final m in _servingMembers.remove(name) ?? const <Member>[]) {
      // Put on the list in this picker: never written, so nothing to undo.
      if (!_grant.remove(m)) _takeOff.add(m);
      if (!_others.contains(m)) _others.add(m);
    }
    _others.sort((a, b) => compareNames(a.name, b.name));
    _serving = [
      for (final n in _serving)
        if (n != name) n,
    ];
    // The staff order is the whole service's: not a 事工 leader's to write.
    if (rights.reorders || rights.putsOnList) _ranking = _serving;
  }

  /// A row of [rows] dragged from [from] to before [to], kept within its
  /// part of the list. The names of that part take their places in the
  /// duty's order in their new order; everyone else keeps theirs.
  void reorder(List<PickRow> rows, int from, int to) {
    int? partOf(PickRow r) => r is PickName ? r.part : null;
    final part = partOf(rows[from]);
    if (part == null) return;
    final first = rows.indexWhere((e) => partOf(e) == part);
    final last = rows.lastIndexWhere((e) => partOf(e) == part);
    final at = (to > from ? to - 1 : to).clamp(first, last);
    final names = [for (final e in rows.sublist(first, last + 1)) (e as PickName).name];
    names.insert(at - first, names.removeAt(from - first));
    final moved = names.toSet();
    final next = names.iterator;
    _serving = _ranking = [
      for (final n in _serving)
        if (moved.contains(n)) (next..moveNext()).current else n,
    ];
  }

  /// Folded search keys, computed once per name rather than on every
  /// keystroke for the whole church.
  final _keys = <String, String>{};

  bool _matches(String name, String query) =>
      query.isEmpty || _keys.putIfAbsent(name, () => searchKey(name)).contains(query);

  /// Who is on the duty that day, as it opened: listed first, so the ticks
  /// are in sight. Fixed while it is open; a tap moves no row.
  late final _onDay = initial.toSet();

  /// The rows as things stand, searched for [query]: the sections, their
  /// headers, and a name typed nobody has. Ends with what is offered at
  /// the end ([offersSwap], [offersLeaveEmpty], [offersRemove]) left out.
  List<PickRow> get rows {
    final q = searchKey(query);
    // Put on the list by a tap here, they stay in the section they were
    // tapped in: 「選多位」 ticks one after another, and no row moves.
    final putHere = _sections ? {for (final m in _grant) m.name} : const <String>{};
    final serving = [
      for (final n in _serving)
        if (!putHere.contains(n)) n,
    ];
    final servingSet = serving.toSet();
    bool listed(String n) => servingSet.contains(n) && !initialGuests.contains(n);
    // On the day and on the list, in its order (they move with a drag);
    // then those on the day this once.
    final onDayListed = [
      for (final n in serving)
        if (_onDay.contains(n) && listed(n) && _matches(n, q)) n,
    ];
    final onDayOthers = [
      for (final n in initial)
        if (!listed(n) && !_groupsOnDay.contains(n) && _matches(n, q)) n,
    ];
    final rest = [
      for (final n in serving)
        if (_matches(n, q) && !_onDay.contains(n)) n,
    ];
    // The free, then 同一場, then 這天不行, each in the list's order.
    final suggested = StandIns.bySection(rest, _standingOf);
    final searching = q.isNotEmpty;
    bool ofService(Member m) => _sections && m.zoneTypes.contains(serviceType);
    // Nobody serves this duty yet, nor is a 同工 of the service (a new
    // church): everyone, rather than an empty list that only a search would
    // fill.
    final everyone = serving.isEmpty && !_others.any(ofService);
    final offList = [
      for (final m in _others)
        if (!servingSet.contains(m.name) && !_onDay.contains(m.name)) m,
    ];
    // Those who cannot serve the day after the rest.
    List<Member> cannotLast(Iterable<Member> members) => [
      for (final m in members)
        if (!cannotServe.contains(m.name.trim())) m,
      for (final m in members)
        if (cannotServe.contains(m.name.trim())) m,
    ];
    final service = cannotLast([
      for (final m in offList)
        if (ofService(m) && _matches(m.name, q)) m,
    ]);
    // Shut, those picked only: ticked where they were, the search cleared.
    final outside = [
      for (final m in offList)
        if (!ofService(m)) m,
    ];
    final others = cannotLast([
      for (final m in outside)
        if (searching || everyone || _othersOpen ? _matches(m.name, q) : _selected.contains(m.name)) m,
    ]);
    final typed = query.trim();
    // Guests are an explicit separate choice, even when a member shares a name.
    final guests = <String>{
      ..._guestSuggestions,
      ..._guests,
      for (final n in _selected)
        if (!_serving.contains(n) &&
            !_others.any((m) => m.name == n) &&
            !_newStaff.contains(n) &&
            !_groups.containsKey(n))
          n,
    }.where((n) => _matches(n, q) && !_onDay.contains(n)).toList();
    final added = [
      for (final n in _newStaff)
        if (_matches(n, q)) n,
    ];
    // Searched for; otherwise those on the day as it opened, and any
    // picked since, ticked.
    final groupsFound = [
      for (final g in groups)
        if (searching ? _matches(g.name, q) : _groupsOnDay.contains(g.name) || _groups[g.name] == g.id) g,
    ];
    final typedIsKnown =
        typed.isEmpty ||
        _typedUndecided ||
        onDayListed.contains(typed) ||
        onDayOthers.contains(typed) ||
        rest.contains(typed) ||
        service.any((m) => m.name == typed) ||
        others.any((m) => m.name == typed) ||
        guests.contains(typed) ||
        groupsFound.any((g) => g.name == typed) ||
        _newStaff.contains(typed) ||
        _selected.contains(typed);

    // Ticking several, whoever may change the list's order drags it by the
    // handles: each part of it within itself, the day's people too.
    final drags = !_tapReplaces && !searching && (rights.putsOnList || rights.reorders);
    bool on(String n) => _selected.contains(n);
    final rows = <PickRow>[];
    void listRow(String n, int part) => rows.add(
      PickName(
        'serves/$n',
        n,
        PickKind.listed,
        checked: on(n),
        notes: _notes[n],
        part: drags ? part : null,
        swipesOff: _swipesOff,
      ),
    );
    PickName guestRow(String n, {String at = 'guest'}) => PickName('$at/$n', n, PickKind.guest, checked: on(n));
    if (onDayListed.isNotEmpty || onDayOthers.isNotEmpty || rest.isNotEmpty || added.isNotEmpty) {
      rows.add(const PickHeader('h/serves', PickSection.serves));
      for (final n in onDayListed) {
        listRow(n, 0);
      }
      // One of those on the day off the duty's list: a name arranged this
      // once, or another 同工.
      for (final n in onDayOthers) {
        final m = _others.where((m) => m.name == n).firstOrNull;
        rows.add(
          m != null && !initialGuests.contains(n)
              ? PickName('day/$n', n, PickKind.member, checked: on(n), notes: _notes[n], member: m)
              : guestRow(n, at: 'day'),
        );
      }
      // Each section drags within itself.
      for (final n in suggested) {
        listRow(n, 1 + _standingOf(n).index);
      }
      // 新增同工 here: on the list once saved.
      for (final n in added) {
        rows.add(PickName('new/$n', n, PickKind.added, checked: on(n)));
      }
    }
    PickName memberRow(Member m) => PickName(
      'other/${m.uid}',
      m.name,
      PickKind.member,
      checked: on(m.name),
      notes: _notes[m.name.trim()],
      member: m,
    );
    if (service.isNotEmpty) {
      rows.add(const PickHeader('h/service', PickSection.service));
      rows.addAll(service.map(memberRow));
    }
    // Opens and shuts; a search has it open.
    final opens = _sections && !everyone && !searching;
    if (others.isNotEmpty || (opens && outside.isNotEmpty)) {
      rows.add(
        opens
            ? PickHeader('h/others', PickSection.others, count: outside.length, open: _othersOpen)
            // Nobody serves it yet: everyone, not 「other」 than nobody.
            : PickHeader('h/others', everyone ? PickSection.everyone : PickSection.others),
      );
      rows.addAll(others.map(memberRow));
    }
    if (guests.isNotEmpty) {
      rows.add(const PickHeader('h/guests', PickSection.guests));
      for (final name in guests) {
        rows.add(guestRow(name));
      }
    }
    // 服事交給小組: the whole 小組, picked as a person is.
    if (groupsFound.isNotEmpty) {
      rows.add(const PickHeader('h/groups', PickSection.groups));
      for (final g in groupsFound) {
        rows.add(
          PickName('group/${g.id}', g.name, PickKind.group, checked: on(g.name), groupId: g.id, groupCount: g.count),
        );
      }
    }
    // Nobody in the church by that name, however written: adding would
    // refuse it.
    if (!typedIsKnown && rights.addsStaff && !_staff.hasName(typed)) {
      rows.add(PickTyped('typed-staff', typed, asStaff: true));
    }
    // Every search lists something: whoever it finds, or the name as typed
    // (只排這一次, whoever picks); a blank one is no search.
    if (!typedIsKnown) rows.add(PickTyped('typed', typed));
    return rows;
  }
}
