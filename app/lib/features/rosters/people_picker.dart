import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/design/components.dart';
import '../../core/perf.dart';
import '../../core/design/tokens.dart';
import '../../domain/pick_list.dart';
import '../../l10n/app_localizations.dart';
import '../../state/duty_pick.dart';

/// What the picker hands back when it closes.
class PickerResult extends DutyPick {
  const PickerResult({
    required super.people,
    super.ranking,
    super.putOnList,
    super.takeOffList,
    super.guestNames,
    super.newStaff,
    super.groupIds,
    this.removeDuty = false,
    this.swapDay = false,
    this.removeFutureGuest,
  });

  /// What [list] hands back as it stands: only someone still picked is put
  /// on the list.
  factory PickerResult.of(PickList list) => PickerResult(
    people: list.people,
    ranking: list.ranking,
    putOnList: list.putOnList,
    takeOffList: list.takeOffList,
    guestNames: list.guestNames,
    newStaff: list.newStaff,
    groupIds: list.groupIds,
  );

  /// A name arranged this once, to take off the days ahead too
  /// (之後都不排), swiped in 臨時排過的人.
  final String? removeFutureGuest;

  /// Take this duty off the day altogether.
  final bool removeDuty;

  /// Trade who is on the duty with another day (#90).
  final bool swapDay;
}

/// Picks the people for one duty on one day: draws [list], the 選人清單
/// (who is listed where, and what picking there changes), and hands back
/// what was picked.
///
/// Picking one of the service's 同工, an admin also gives them the duty,
/// without asking: whoever is scheduled for it once is listed first next
/// time, so nobody has to set duties up beforehand. Swiped away, an admin
/// takes someone off the list again. A typed name nobody has can be
/// a 同工 without an account (新增同工, whose day it is once they join by
/// that name), or used as is, for a visiting speaker. 先空著 in ⋯
/// takes everyone off the day's duty and keeps it. For a duty that takes
/// one person (多人服事 off), picking someone puts them there in place of
/// whoever was, and closes; 「選多位」 in the switch under the title ticks
/// several this once (「選一位」 keeps the first), as a duty of several
/// opens in from the start: a circle before each name, and a
/// handle to drag the list's order by (iOS's edit mode: selecting and
/// reordering, one mode). Nothing is kept until then or 完成: 取消, or
/// closing it any other way after a change, asks to discard it
/// ([UnsavedChanges]).
class PeoplePicker extends StatefulWidget {
  const PeoplePicker({super.key, required this.list, this.day, this.onNotFilled, this.bare = false});

  /// Only the names: no ⋯ (先空著, 這一天沒有這項服事, 和別週交換), which is for a
  /// day of the roster. Where the names are picked for a preview.
  final bool bare;

  /// Who is listed and what picking there changes: one per opening.
  final PickList list;

  /// The day it is for, under the duty's name: opened from a table, or a
  /// cell of a month, nothing else says which.
  final String? day;

  /// Opens 不能服事的日子 over the picker, from the last line naming those
  /// on the list who have not filled theirs in ([PickList.notFilled]);
  /// null, that line is not shown.
  final Future<void> Function()? onNotFilled;

  @override
  State<PeoplePicker> createState() => _PeoplePickerState();
}

class _PeoplePickerState extends State<PeoplePicker> {
  PickList get _list => widget.list;

  @override
  void initState() {
    super.initState();
    perfMark('picker-visible', repeat: true);
  }

  /// The result if the sheet closes now. Only someone still picked is put
  /// on the list.
  PickerResult get result => PickerResult.of(_list);

  /// After a pick: [done], a duty of one picked, closes with it; otherwise
  /// the list is drawn anew.
  void _after(bool done) {
    if (done) return Navigator.pop(context, result);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    return UnsavedChanges(
      changed: () => _list.changed,
      child: Column(
        children: [
          // Nothing is saved until 完成.
          SheetBar(
            title: _list.role,
            subtitle: widget.day,
            actions: [
              if (!widget.bare && (_list.offersSwap || _list.offersLeaveEmpty || _list.offersRemove)) _more(l10n, c),
              // One at a time, a tap is done already: 完成 is for several, or
              // a change to keep (someone swiped off the list).
              if (_list.several || _list.changed)
                SecondaryButton(label: l10n.done, onPressed: () => Navigator.pop(context, result)),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.s),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: false, label: Text(l10n.pickerOne, maxLines: 1)),
                  ButtonSegment(value: true, label: Text(l10n.pickerSeveral, maxLines: 1)),
                ],
                selected: {_list.several},
                onSelectionChanged: (v) => setState(v.first ? _list.pickSeveral : _list.pickOne),
              ),
            ),
          ),
          // At the top, whether or not anyone serves the duty yet: for
          // anyone else in the church, or a name typed.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.m),
            child: SearchField(
              // 新增 only to one offered 新增同工 for a name typed.
              hint: switch ((_list.groups.isEmpty, _list.rights.addsStaff)) {
                (true, true) => l10n.pickerSearchAddHint,
                (true, false) => l10n.pickerSearchHint,
                (false, true) => l10n.pickerSearchAddHintGroups,
                (false, false) => l10n.pickerSearchHintGroups,
              },
              onChanged: (q) => setState(() => _list.query = q),
            ),
          ),
          Expanded(child: _rows(l10n, c)),
        ],
      ),
    );
  }

  /// ⋯ (#128): what is done to the duty's day rather than to who is on it,
  /// only what can be done now.
  Widget _more(L10n l10n, AppColors c) {
    PopupMenuItem<VoidCallback> item(IconData icon, String text, VoidCallback onTap, {Color? color}) => PopupMenuItem(
      value: onTap,
      child: Row(
        children: [
          Icon(icon, size: 22, color: color ?? c.secondaryLabel),
          const SizedBox(width: Space.m),
          Expanded(
            child: Text(text, style: TextStyle(color: color)),
          ),
        ],
      ),
    );
    void close(PickerResult result) => Navigator.pop(context, result);
    return PopupMenuButton<VoidCallback>(
      tooltip: MaterialLocalizations.of(context).moreButtonTooltip,
      icon: const Icon(Symbols.more_horiz_rounded),
      onSelected: (act) => act(),
      itemBuilder: (_) {
        final above = [
          if (_list.offersSwap)
            item(
              Symbols.swap_vert_rounded,
              l10n.pickerSwapDay,
              () => close(PickerResult(people: _list.initial, swapDay: true)),
            ),
          if (_list.offersLeaveEmpty)
            item(
              Symbols.person_off_rounded,
              l10n.pickerLeaveEmpty,
              () => close(PickerResult(people: const [], ranking: _list.ranking, takeOffList: _list.takeOffList)),
            ),
        ];
        return [
          ...above,
          if (_list.offersRemove) ...[
            if (above.isNotEmpty) const PopupMenuDivider(),
            item(
              Symbols.block_rounded,
              l10n.removeDuty,
              () => close(PickerResult(people: _list.initial, removeDuty: true)),
              color: c.destructive,
            ),
          ],
        ];
      },
    );
  }

  Widget _rows(L10n l10n, AppColors c) {
    final rows = _list.rows;
    final notFilled = widget.onNotFilled == null ? const <String>[] : _list.notFilled;
    final entries = <(String, Widget Function(int index))>[
      for (final r in rows) (r.key, (i) => _row(r, i, l10n, c)),
      // 還沒填不能服事的日子: one grey line for them all, under the names.
      if (notFilled.isNotEmpty)
        (
          'not-filled',
          (_) => _NotFilled(
            text: l10n.pickerNotFilled(notFilled.join(l10n.listSeparator)),
            onTap: widget.onNotFilled!,
          ),
        ),
    ];
    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      // The sheet runs on under the keyboard; its end scrolls out above it.
      padding: EdgeInsets.only(bottom: Space.xl + MediaQuery.viewInsetsOf(context).bottom),
      itemCount: entries.length,
      onReorderStart: (_) => Haptics.light(),
      onReorder: (from, to) => setState(() => _list.reorder(rows, from, to)),
      itemBuilder: (_, i) => KeyedSubtree(key: ValueKey(entries[i].$1), child: entries[i].$2(i)),
    );
  }

  Widget _row(PickRow r, int index, L10n l10n, AppColors c) => switch (r) {
    PickHeader(:final count, :final open?) => _OthersHeader(
      text: l10n.pickerOthersCount(count),
      open: open,
      onTap: () => setState(_list.toggleOthers),
    ),
    PickHeader(:final section) => SectionHeader(switch (section) {
      PickSection.serves => l10n.pickerServes,
      PickSection.service => l10n.groupStaffTitle(_list.serviceName!),
      PickSection.others => l10n.pickerOthers,
      PickSection.everyone => l10n.pickerEveryone,
      PickSection.guests => l10n.pickerGuestNames,
      PickSection.groups => l10n.smallGroups,
    }),
    PickName(kind: PickKind.guest) => _guestRow(r, c, l10n),
    PickName(kind: PickKind.group) => _name(r, c, l10n, note: l10n.memberCount(r.groupCount)),
    PickName() => _name(r, c, l10n, note: _notes(r.notes, l10n), dragAt: r.part == null ? null : index),
    PickTyped(:final name, asStaff: true) => ListRow(
      title: l10n.pickerAddStaff(name),
      subtitle: l10n.pickerAddStaffDetail,
      leading: const Icon(Symbols.person_add_rounded),
      // Done at once: nothing further to open.
      chevron: false,
      onTap: () => _after(_list.useTyped(asStaff: true)),
    ),
    PickTyped(:final name) => ListRow(
      title: l10n.pickerOnce(name),
      subtitle: l10n.importOnceDetail,
      leading: const Icon(Symbols.add_rounded),
      // Done at once: nothing further to open.
      chevron: false,
      onTap: () => _after(_list.useTyped()),
    ),
  };

  /// The line under a 同工's name: that they cannot serve the day (#91),
  /// what they already serve around it (#90).
  String? _notes(PickNotes? n, L10n l10n) => n == null
      ? null
      : [
          if (n.unavailable case final span?)
            if (n.canDo)
              span.note.isEmpty ? l10n.pickerCanDo : l10n.pickerCanDoBecause(span.note)
            else
              span.note.isEmpty ? l10n.pickerUnavailable : l10n.pickerUnavailableBecause(span.note),
          if (n.sameService.isNotEmpty) l10n.pickerSameService(n.sameService.join(l10n.listSeparator)),
          if (n.inMonth > 0) l10n.pickerMonthCount(n.inMonth),
          if (n.weeksRunning > 0) l10n.pickerWeeksRunning(n.weeksRunning),
          for (final o in n.sameDay) l10n.pickerSameDay('${o.name} ${o.duties.join(l10n.listSeparator)}'),
        ].join(' · ');

  /// A name arranged before without an account; swiped, 之後都不排.
  Widget _guestRow(PickName r, AppColors c, L10n l10n) {
    final row = _name(r, c, l10n);
    if (!_list.rights.dropsFutureGuests) return row;
    void remove() => Navigator.pop(context, PickerResult(people: _list.initial, removeFutureGuest: r.name));
    return SwipeAction(
      key: ValueKey('guest/${r.name}'),
      label: l10n.rosterRemoveFutureGuest,
      onAction: remove,
      child: row,
    );
  }

  /// One name. Ticking several, a circle before it; one at a time, a check
  /// after the one there. [dragAt] gives it a handle to drag by; swiped to
  /// the end ([PickName.swipesOff]), it comes off the duty's list.
  Widget _name(PickName r, AppColors c, L10n l10n, {String? note, int? dragAt}) {
    final on = r.checked;
    final replaces = _list.tapReplaces;
    Widget row = Semantics(
      selected: on,
      child: Material(
        color: c.surfaceRaised,
        child: ListRow(
          title: r.name,
          subtitle: note,
          leading: replaces
              ? null
              : Icon(
                  on ? Symbols.check_circle_rounded : Symbols.radio_button_unchecked_rounded,
                  fill: on ? 1 : 0,
                  color: on ? c.accent : c.tertiaryLabel,
                  size: 24,
                ),
          selected: replaces ? on : null,
          trailing: dragAt == null
              ? null
              : ReorderableDragStartListener(
                  index: dragAt,
                  child: Icon(Symbols.drag_handle_rounded, color: c.tertiaryLabel),
                ),
          chevron: false,
          onTap: () => _after(_list.tap(r)),
        ),
      ),
    );
    if (!r.swipesOff) return row;
    // Still listed after it, on the day or picked, it stays, off the list.
    return SwipeAction(
      key: ValueKey('off/${r.name}'),
      label: l10n.pickerOffList(_list.role),
      semanticLabel: l10n.pickerTakeOff(r.name, _list.role),
      onAction: () => setState(() => _list.unlist(r.name)),
      child: row,
    );
  }
}

/// 其他同工's header, tapped to open the section or shut it (#194).
class _OthersHeader extends StatelessWidget {
  const _OthersHeader({required this.text, required this.open, required this.onTap});

  final String text;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    // One thing to a screen reader: a header that is a button, open or shut.
    return MergeSemantics(
      child: Semantics(
        button: true,
        expanded: open,
        child: Material(
          color: c.surfaceRaised,
          child: InkWell(
            onTap: onTap,
            child: SectionHeader(
              text,
              trailing: Icon(
                open ? Symbols.expand_less_rounded : Symbols.expand_more_rounded,
                size: 20,
                color: c.tertiaryLabel,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The last line of the names, grey: who on the duty's list has not filled
/// in their 不能服事的日子; tapped, they are all there to see.
class _NotFilled extends StatelessWidget {
  const _NotFilled({required this.text, required this.onTap});

  final String text;
  final Future<void> Function() onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Material(
      color: c.surfaceRaised,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: Space.minTap(Theme.of(context).platform)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.s),
            child: Row(
              children: [
                Expanded(
                  child: Text(text, style: AppText.footnote.copyWith(color: c.secondaryLabel)),
                ),
                const SizedBox(width: Space.xs),
                Icon(Symbols.chevron_right_rounded, size: 18, color: c.tertiaryLabel),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
