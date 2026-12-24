import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../data/backend.dart';
import '../../domain/models.dart';
import '../../domain/name_order.dart';
import '../../domain/staff.dart';
import '../../domain/text.dart' show matchesSearch, nameKey;
import '../../l10n/app_localizations.dart';
import '../../state/church_writes.dart';
import '../../state/staff_actions.dart';
import '../common/church_toast.dart';
import '../common/errors.dart';

/// Who is listed together in the picker, under [header], each with what
/// [subtitles] says of them (「招待 2 次」).
typedef StaffPickSection = ({String? header, List<Member> people, Map<String, String> subtitles});

/// What the picker closes with: everyone ticked (by uid), and [names]
/// typed for someone new, who does not use the app (addByName).
typedef StaffPicked = ({Set<String> uids, List<String> names});

/// A group's 同工 ticked at once (2026-11-27): [staff] ticked at the top,
/// under [staffHeader]; then [sections]; anyone else in [searched] by the
/// search. Those not [movable] stay ticked, greyed. With [byName], a name
/// nobody there has is offered as someone new. Null if closed without 完成.
Future<StaffPicked?> pickStaff(
  BuildContext context, {
  required String title,
  String? staffHeader,
  List<Member> staff = const [],
  required bool Function(Member) movable,
  required List<StaffPickSection> sections,
  required List<Member> searched,
  Staff? byName,
}) => showAppSheet<StaffPicked>(
  context,
  expand: true,
  builder: (_) => _StaffPickSheet(
    title: title,
    staffHeader: staffHeader,
    staff: staff,
    movable: movable,
    sections: sections,
    searched: searched,
    byName: byName,
  ),
);

class _StaffPickSheet extends StatefulWidget {
  const _StaffPickSheet({
    required this.title,
    required this.staffHeader,
    required this.staff,
    required this.movable,
    required this.sections,
    required this.searched,
    required this.byName,
  });

  final String title;
  final String? staffHeader;
  final List<Member> staff;
  final bool Function(Member) movable;
  final List<StaffPickSection> sections;
  final List<Member> searched;
  final Staff? byName;

  @override
  State<_StaffPickSheet> createState() => _StaffPickSheetState();
}

class _StaffPickSheetState extends State<_StaffPickSheet> {
  late final _before = {for (final m in widget.staff) m.uid};
  late final _picked = {..._before};
  final _names = <String>[];
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final byUid = <String, Member>{
      for (final m in widget.staff) m.uid: m,
      for (final s in widget.sections)
        for (final m in s.people) m.uid: m,
      for (final m in widget.searched) m.uid: m,
    };
    final listed = {
      ..._before,
      for (final s in widget.sections)
        for (final m in s.people) m.uid,
    };
    final subtitles = {for (final s in widget.sections) ...s.subtitles};
    // Ticked from a search: kept in sight at the top, ticked or not.
    final asked = [
      for (final m in widget.searched)
        if (_picked.contains(m.uid) && !listed.contains(m.uid)) m,
    ];
    Widget row(Member m) {
      final moves = widget.movable(m);
      return ListRow(
        title: m.name,
        subtitle: subtitles[m.uid],
        selected: _picked.contains(m.uid),
        dimmed: !moves,
        onTap: moves
            ? () => setState(() => _picked.contains(m.uid) ? _picked.remove(m.uid) : _picked.add(m.uid))
            : null,
      );
    }

    Widget named(String name) => ListRow(
      title: name,
      subtitle: l10n.noAccount,
      selected: true,
      onTap: () => setState(() => _names.remove(name)),
    );
    final typed = _query.trim();
    final offersName =
        widget.byName != null &&
        typed.isNotEmpty &&
        !widget.byName!.hasName(typed) &&
        !_names.any((n) => nameKey(n) == nameKey(typed));
    final searching = typed.isNotEmpty;
    // Everyone the search can find is already in a part (事工, a service):
    // searched, the parts stay, each cut to who it finds. Else (a 小組's others
    // are found by the search alone) one list by name, so a tick moves no row.
    final byParts = widget.searched.every((m) => listed.contains(m.uid));
    List<Member> matching(Iterable<Member> people) => [
      for (final m in people)
        if (matchesSearch(m.name, typed)) m,
    ];
    final found = searching && !byParts
        ? [
            for (final m in byUid.values.toList()..sort((a, b) => compareNames(a.name, b.name)))
              if (matchesSearch(m.name, typed)) m,
          ]
        : const <Member>[];
    final namesFound = [
      for (final n in _names)
        if (searching && matchesSearch(n, typed)) n,
    ];
    final staffFound = searching && byParts ? matching(widget.staff) : const <Member>[];
    final askedFound = searching && byParts ? matching(asked) : const <Member>[];
    final sectionsFound = [
      for (final s in widget.sections)
        (header: s.header, people: searching && byParts ? matching(s.people) : const <Member>[]),
    ];
    final anyFound =
        found.isNotEmpty ||
        namesFound.isNotEmpty ||
        staffFound.isNotEmpty ||
        askedFound.isNotEmpty ||
        sectionsFound.any((s) => s.people.isNotEmpty);
    final newName = ListRow(
      title: l10n.pickerAddStaff(typed),
      subtitle: l10n.noAccount,
      leading: const Icon(Symbols.add_rounded),
      chevron: false,
      onTap: () => setState(() => _names.add(typed)),
    );
    return UnsavedChanges(
      changed: () => !setEquals(_picked, _before) || _names.isNotEmpty,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetBar(
              title: widget.title,
              actions: [
                SecondaryButton(
                  label: l10n.done,
                  onPressed: () => Navigator.pop<StaffPicked>(context, (uids: {..._picked}, names: [..._names])),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.s),
              child: SearchField(
                hint: widget.byName != null ? l10n.pickerSearchAddHint : l10n.searchMembers,
                onChanged: (q) => setState(() => _query = q),
              ),
            ),
            Expanded(
              child: ListView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  if (searching && !byParts)
                    ListSection(
                      footer: found.isEmpty && !offersName ? l10n.noMembersFound : null,
                      children: [
                        for (final m in found) row(m),
                        for (final n in namesFound) named(n),
                        if (offersName) newName,
                      ],
                    )
                  else if (searching) ...[
                    if (staffFound.isNotEmpty || askedFound.isNotEmpty || namesFound.isNotEmpty)
                      ListSection(
                        header: widget.staff.isEmpty ? null : widget.staffHeader,
                        children: [
                          for (final m in staffFound) row(m),
                          for (final m in askedFound) row(m),
                          for (final n in namesFound) named(n),
                        ],
                      ),
                    for (final s in sectionsFound)
                      if (s.people.isNotEmpty)
                        ListSection(header: s.header, children: [for (final m in s.people) row(m)]),
                    if (offersName || !anyFound)
                      ListSection(
                        footer: anyFound || offersName ? null : l10n.noMembersFound,
                        children: [if (offersName) newName],
                      ),
                  ] else ...[
                    if (widget.staff.isNotEmpty || asked.isNotEmpty || _names.isNotEmpty)
                      ListSection(
                        header: widget.staff.isEmpty ? null : widget.staffHeader,
                        children: [
                          for (final m in widget.staff) row(m),
                          for (final m in asked) row(m),
                          for (final n in _names) named(n),
                        ],
                      ),
                    for (final s in widget.sections)
                      if (s.people.isNotEmpty)
                        ListSection(header: s.header, children: [for (final m in s.people) row(m)]),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One 同工 added to a group ([member] true, a service's with [duties]) or
/// taken out of it.
typedef StaffChange = ({Member who, bool member, List<String> duties});

/// Saves [changes] to [group] (named [name]) and adds [names] to it by
/// name, each through the backend at once; there is no batch write. All
/// saved, one toast says so, with 復原 for all (none once someone new is
/// added: they stay). One not saved is said, with 重試 for those not saved
/// when trying again may help; those saved stay, and 復原 after the retry
/// takes them back too. Who was added, every change saved; else none.
Future<List<Member>> saveGroupStaff(
  BuildContext context,
  WidgetRef ref,
  ChurchGroup group,
  String name,
  List<StaffChange> changes, {
  List<String> names = const [],
}) => _save(
  (
    scope: ref.read(churchWritesProvider).scope(),
    feedback: Navigator.of(context).context,
    writes: ref.read(churchWritesProvider),
    actions: ref.read(staffActionsProvider),
    group: group,
    name: name,
  ),
  changes,
  names,
);

bool _retries(Object error) =>
    error is! CloudException || const {CloudErrorCode.unavailable, CloudErrorCode.unknown}.contains(error.code);

/// What a save, and its 重試, is made with: read before, as the page may
/// be gone by then.
typedef _SaveWith = ({
  WriteScope scope,
  BuildContext feedback,
  ChurchWrites writes,
  StaffActions actions,
  ChurchGroup group,
  String name,
});

Future<List<Member>> _save(
  _SaveWith using,
  List<StaffChange> changes,
  List<String> names, {
  List<ChurchWrite> savedBefore = const [],
  bool namedBefore = false,
}) async {
  final (:scope, :feedback, :writes, :actions, :group, :name) = using;
  final l10n = L10n.of(feedback);
  final saved = <ChurchWrite>[...savedBefore];
  final failed = <StaffChange>[];
  final failedNames = <String>[];
  final added = <Member>[];
  var named = namedBefore;
  String? said;
  var retry = false;
  void fail(Object e, String text) {
    said ??= text;
    retry = retry || _retries(e);
  }

  // Issued in order, saved alongside.
  await Future.wait([
    for (final c in changes)
      () async {
        try {
          final w = writes.groupMember(c.who, group, member: c.member, duties: c.duties);
          await w.done;
          saved.add(w);
          if (c.member) added.add(c.who);
        } catch (e) {
          failed.add(c);
          fail(e, saveErrorText(l10n, e));
        }
      }(),
    for (final typed in names)
      () async {
        try {
          final id = await actions.add(typed, group);
          named = true;
          added.add(Member(uid: id, name: typed));
        } catch (e) {
          // Someone added them meanwhile, or the list was not up to date.
          if (_retries(e)) failedNames.add(typed);
          fail(e, nameErrorText(l10n, e, typed));
        }
      }(),
  ]);
  if (!feedback.mounted) return const [];
  if (said case final said?) {
    final again = retry && (failed.isNotEmpty || failedNames.isNotEmpty);
    showChurchToast(
      scope,
      feedback,
      said,
      duration: Duration(seconds: again ? 8 : 5),
      onRetry: again
          ? () => _save(
              using,
              failed,
              failedNames,
              savedBefore: saved,
              namedBefore: named,
            )
          : null,
    );
    return const [];
  }
  if (saved.isEmpty && !named) return const [];
  final message = switch ((changes, names)) {
    _ when savedBefore.isNotEmpty || namedBefore => l10n.saved,
    ([final c], []) when c.member => l10n.addedToGroup(c.who.name, name),
    ([final c], []) => l10n.removedFromGroup(c.who.name, name),
    ([], [final typed]) => l10n.addedToGroup(typed, name),
    _ => l10n.saved,
  };
  showChurchToast(
    scope,
    feedback,
    message,
    onUndo: named ? null : () => Future.wait([for (final w in saved) w.undo()]),
  );
  return added;
}
