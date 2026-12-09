import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../data/backend.dart';
import '../../domain/day.dart';
import '../../domain/models.dart';
import '../../domain/photo_events.dart';
import '../../domain/roster_import.dart';
import '../../domain/staff.dart';
import '../../l10n/app_localizations.dart';
import '../../state/app_update.dart';
import '../../state/import_session.dart';
import '../../state/providers.dart';
import '../../state/roster_actions.dart';
import '../../state/session.dart';
import '../calendar/calendar_screen.dart' show eventWhen;
import '../calendar/event_sheet.dart' show editImportEvent;
import '../common/errors.dart';
import 'format.dart';
import 'rosters_screen.dart' show rosterScrollRequestProvider, selectedServiceProvider;

final _quotaProvider = FutureProvider.autoDispose<PhotoQuota>((ref) => openChurch(ref).photos.quota());

/// Photos and the documented JSON format enter the same editable preview.
/// What is being imported lives in [importSessionProvider]; this screen
/// shows it and asks.
class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({super.key, required this.serviceType});
  final String serviceType;

  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  bool _ready = false;
  bool _applying = false;
  bool _advanced = false;

  /// Days the person opened or closed, over how they start: open when a
  /// duty already has people.
  final Map<Day, bool> _open = {};

  final _scroll = ScrollController();
  var _fixAt = -1;
  var _fixTries = 0;

  // One key per row, kept: a GlobalObjectKey of a new string would not be found again.
  final _rowKeys = <int, GlobalKey>{};

  GlobalKey _rowKey(int index) => _rowKeys.putIfAbsent(index, GlobalKey.new);

  /// Takes the person to the next row with something to fix, and round to
  /// the first again after the last. The list builds only what is on
  /// screen, so it is walked from the top until the row is built.
  void _fixNext(Iterable<int> rows) {
    final todo = rows.toList()..sort();
    if (todo.isEmpty) return;
    _fixAt = todo.firstWhere((r) => r > _fixAt, orElse: () => todo.first);
    _fixTries = 0;
    _reveal(_fixAt - 1);
  }

  void _reveal(int index) {
    if (!mounted || !_scroll.hasClients) return;
    final context = _rowKey(index).currentContext;
    if (context != null) {
      Scrollable.ensureVisible(context, duration: const Duration(milliseconds: 250), alignment: 0.1);
      return;
    }
    final position = _scroll.position;
    final first = ++_fixTries == 1;
    if (_fixTries > 40 || (!first && position.pixels >= position.maxScrollExtent)) return;
    _scroll.jumpTo(
      first ? 0 : math.min(position.pixels + position.viewportDimension * 0.8, position.maxScrollExtent),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(index));
  }

  TextEditingController _json = TextEditingController();

  ImportSession get _session => ref.read(importSessionProvider(widget.serviceType).notifier);

  ImportDraft get _draft => ref.read(importSessionProvider(widget.serviceType));

  bool get _busy => _draft.busy || _applying;

  @override
  void dispose() {
    _json.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<T> _during<T>(Future<T> Function() work) => ref.read(updateEditLockProvider).during(work);

  /// Whether the draft that was current at [key] still is.
  bool _sameDraft(Object key) => identical(_session.draftKey, key);

  /// The draft this page last showed: a new one (another church or account)
  /// drops the pasted text.
  Object? _shownDraft;

  /// The preview last planned, still shown (its controls off) while the
  /// page cannot edit for a moment: offline, or data reloading.
  ImportPlan? _lastPlan;

  Future<void> _photos(ImageSource source) => _during(() => _readPhotos(source));

  /// Choosing photos and reading them, before recognizing: 拍照 and 選照片
  /// wait for it.
  bool _choosing = false;

  Future<void> _readPhotos(ImageSource source) async {
    if (_choosing) return;
    setState(() => _choosing = true);
    try {
      await _choosePhotos(source);
    } finally {
      if (mounted) setState(() => _choosing = false);
    }
  }

  Future<void> _choosePhotos(ImageSource source) async {
    final key = _session.draftKey;
    if (!await _agreedToPhotoAi()) return;
    try {
      final picker = ImagePicker();
      final files = source == ImageSource.camera
          ? [?await picker.pickImage(source: source, maxWidth: 2400, imageQuality: 85)]
          : await picker.pickMultiImage(maxWidth: 2400, imageQuality: 85, limit: 3);
      if (!(mounted && _sameDraft(key)) || files.isEmpty) return;
      final images = [
        for (final f in files.take(3)) PhotoInput(mimeType: f.mimeType ?? 'image/jpeg', bytes: await f.readAsBytes()),
      ];
      if (!(mounted && _sameDraft(key))) return;
      await _session.recognize(images);
    } catch (e) {
      // The picker or the files failing: nothing was read.
      if (mounted && _sameDraft(key)) _session.fail(e);
    }
    if (mounted) ref.invalidate(_quotaProvider);
  }

  /// Whether this account agreed that recognition sends the photos and the
  /// member list to Google's Gemini (App Store 5.1.2(i)); asks the first
  /// time. Pasting JSON from one's own AI sends nothing and never asks.
  Future<bool> _agreedToPhotoAi() async {
    final l10n = L10n.of(context);
    final UserProfile? profile;
    try {
      profile = await ref.read(savedProfileProvider.future);
    } catch (e) {
      if (mounted) showToast(context, errorText(l10n, e));
      return false;
    }
    if (profile == null || !mounted) return false;
    if (profile.photoAiConsent) return true;
    final yes = await askChoice(
      context,
      title: l10n.photoAiTitle,
      message: l10n.photoAiBody,
      yes: l10n.photoAiAgree,
      no: l10n.cancel,
    );
    if (yes != true || !mounted) return false;
    try {
      await ref.read(backendProvider).profiles.agreeToPhotoAi(profile.uid);
    } catch (e) {
      if (mounted) showToast(context, errorText(l10n, e));
      return false;
    }
    return mounted;
  }

  void _parsePasted() {
    if (!_ready || _busy) return;
    _session.paste(_json.text);
  }

  /// Whether [me] may add a 同工 to the service, as 新增同工 does.
  bool _addsStaff(Member? me) => me?.addsStaffTo(ServiceGroup(widget.serviceType)) ?? false;

  Future<void> _resolveName(String raw) => _during(() => _confirmName(raw));

  /// Asks who [raw] is, as picking someone for a duty does: someone in the
  /// church, a 同工 to add by that name or one typed, or arranged this once.
  Future<void> _confirmName(String raw) async {
    final key = _session.draftKey;
    final who = await showAppSheet<_Who>(
      context,
      expand: true,
      builder: (_) => _WhoSheet(
        name: raw,
        suggested: _session.candidates(raw),
        staff: ref.read(staffProvider).value ?? Staff.empty,
        addsStaff: _addsStaff(ref.read(meProvider).value),
      ),
    );
    if (who == null || !_ready || _busy || !(mounted && _sameDraft(key))) return;
    switch (who) {
      case _Member(:final uid):
        _session.choose(raw, ImportPersonChoice.member(uid));
      case _Once(:final name):
        if (name != raw) _session.rename(raw, name);
        _session.choose(name, const ImportPersonChoice.guest());
      case _Staff(:final name):
        if (!await _addStaff([name], key)) return;
        if (name != raw && mounted && _sameDraft(key)) _session.rename(raw, name);
    }
  }

  /// Adds [names] as 同工 without an account, in turn; one refused says
  /// so, and stops there. Whether all were added.
  Future<bool> _addStaff(List<String> names, Object key) async {
    final l10n = L10n.of(context);
    for (final name in names) {
      try {
        await _session.addStaff(name);
        if (mounted && _sameDraft(key)) _session.chooseStaff(name);
      } catch (e) {
        if (mounted && _sameDraft(key)) showToast(context, nameErrorText(l10n, e, name));
        return false;
      }
      if (!(mounted && _sameDraft(key))) return false;
    }
    return true;
  }

  /// Lists the [names] about to be added as 同工, and adds them once agreed.
  Future<void> _confirmAddAllStaff(List<String> names) async {
    final yes = await showAppSheet<bool>(context, builder: (_) => _AddStaffSheet(names: names));
    if (yes == true && mounted) await _addAllStaff(names);
  }

  Future<void> _addAllStaff(List<String> names) => _during(() async {
    if (!_ready || _busy) return;
    final key = _session.draftKey;
    await _addStaff(names, key);
  });

  Future<_ImportEdit?> _edit({
    required String title,
    required List<_ImportField> fields,
    bool colors = false,
    int? color,
    bool removable = false,
  }) async {
    final key = _session.draftKey;
    final result = await _during(
      () => showAppSheet<_ImportEdit>(
        context,
        builder: (_) => _ImportEditor(title: title, fields: fields, colors: colors, color: color, removable: removable),
      ),
    );
    return mounted && _sameDraft(key) && _ready ? result : null;
  }

  Future<void> _editJson() async {
    final result = await _edit(
      title: L10n.of(context).importJsonEdit,
      fields: [
        _ImportField(
          'JSON',
          const JsonEncoder.withIndent('  ').convert(normalizeImportRows(_draft.rows)),
          lines: 10,
          validate: (text) {
            try {
              if (jsonDecode(text) is List) return null;
            } on FormatException {
              // The field stays open so the entered text can be corrected.
            }
            return L10n.of(context).importJsonArrayRequired;
          },
        ),
      ],
    );
    if (result == null) return;
    _session.edit(normalizeImportRows(jsonDecode(result.values.single) as List<dynamic>));
  }

  Future<void> _editDate(int index, Map<dynamic, dynamic> row) async {
    final key = _session.draftKey;
    final today = ref.read(todayProvider);
    final day = row['date'] is String ? Day.tryParse((row['date'] as String).trim()) : null;
    // From today on: days before it are skipped by the import.
    final picked = await _during(
      () => pickDay(
        context,
        title: L10n.of(context).importEditDate,
        initial: (day ?? today).midnight,
        first: today.midnight,
        last: DateTime.utc(today.year + 2, 12, 31),
      ),
    );
    if (picked == null || !(mounted && _sameDraft(key) && _ready)) return;
    _session.setDate(index, Day(picked.year, picked.month, picked.day));
  }

  Future<void> _editDuty(int index, Map<dynamic, dynamic> row, int? dutyIndex) async {
    final duty = dutyIndex == null ? const <String, dynamic>{} : (row['duties'] as List<dynamic>)[dutyIndex];
    if (duty is! Map) return _editJson();
    final result = await _edit(
      title: dutyIndex == null ? L10n.of(context).addDuty : L10n.of(context).importEditDuty,
      fields: [
        _ImportField(L10n.of(context).importDutyLabel, duty['role'] is String ? duty['role'] as String : ''),
        _ImportField(
          L10n.of(context).importPeopleLines,
          duty['people'] is List ? (duty['people'] as List<dynamic>).join('\n') : '',
          lines: 4,
          validate: (_) => null,
        ),
      ],
      removable: dutyIndex != null,
    );
    if (result == null) return;
    if (result.remove) {
      _session.removeDuty(index, dutyIndex!);
    } else {
      _session.putDuty(index, dutyIndex, role: result.values[0], people: result.values[1].split('\n'));
    }
  }

  Future<void> _editEvent(int index, Map<dynamic, dynamic> row, int? eventIndex) async {
    final event = eventIndex == null ? const <String, dynamic>{} : (row['events'] as List<dynamic>)[eventIndex];
    if (event is! Map) return _editJson();
    final color = event['color'];
    final result = await _edit(
      colors: true,
      title: eventIndex == null ? L10n.of(context).importAddEventAction : L10n.of(context).importEditEvent,
      fields: [_ImportField(L10n.of(context).eventName, event['name'] is String ? event['name'] as String : '')],
      // None on one there: the day's 每週主題.
      color: color is num && color == color.roundToDouble() && color >= 0 && color < EventColors.count
          ? color.toInt()
          : color == null && eventIndex != null
          ? null
          : 0,
      removable: eventIndex != null,
    );
    if (result == null) return;
    if (result.remove) {
      _session.removeEvent(index, eventIndex!);
    } else {
      _session.putEvent(index, eventIndex, name: result.values.single, color: result.color);
    }
  }

  /// Admins: changes the service's settings so the import fits them.
  Future<void> _repair(Future<void> Function() write) => _during(() async {
    if (!_ready || _busy || ref.read(meProvider).value?.editsServiceSettings != true) return;
    final key = _session.draftKey;
    try {
      await write();
    } catch (e) {
      if (mounted && _sameDraft(key)) showToast(context, saveErrorText(L10n.of(context), e));
    }
  });

  Future<void> _apply(ImportPlan shown) => _during(() => _applyShown(shown));

  /// The photo's events the person ticked, as they are now.
  List<ImportEvent> get _ticked => [
    for (final row in ref.read(importEventsProvider(widget.serviceType)))
      if (row.checked) row.event,
  ];

  /// Whether [shown] has no days to write, but is clear of what is wrong
  /// with them: only events are imported.
  bool _eventsOnly(ImportPlan shown) =>
      shown.rosters.isEmpty && shown.report.badRows.isEmpty && shown.report.unresolved.isEmpty && _ticked.isNotEmpty;

  Future<void> _applyShown(ImportPlan shown) async {
    final l10n = L10n.of(context);
    final eventsOnly = _eventsOnly(shown);
    if (!_ready || _busy || !(shown.canApply || eventsOnly)) return;
    final key = _session.draftKey;
    // Taken before the roster is written: the day count and the ticks as
    // the person saw them.
    final events = _ticked;
    setState(() => _applying = true);
    try {
      final write = eventsOnly ? null : _session.apply(shown);
      await write?.done;
      // Only once the days are written; the calendar's permission is checked
      // for each, and those that did not get there are said.
      final failed = events.isEmpty ? const <String>[] : await _session.createEvents(events);
      Future<void> Function()? forget;
      if (!eventsOnly && (ref.read(meProvider).value?.editsServiceSettings ?? false)) {
        // Goes on after this page closes: one that fails only means a
        // search next time, so it is recorded, not shown.
        final telemetry = ref.read(telemetryProvider);
        final remembered = _session.rememberDuties(shown);
        unawaited(remembered.done.catchError((Object e, StackTrace s) => telemetry.recordError(e, s)));
        forget = remembered.undo;
      }
      if (!(mounted && _sameDraft(key))) return;
      final made = events.length - failed.length;
      final days = shown.rosters.length;
      final done = switch ((eventsOnly, made)) {
        (true, 0) => null,
        (true, _) => l10n.importAppliedEvents(made),
        (false, 0) when events.isEmpty || failed.length == events.length => l10n.importApplied(days),
        _ => l10n.importAppliedBoth(days, made),
      };
      final text = [
        ?done,
        if (failed.isNotEmpty) l10n.importEventsFailed(failed.join(l10n.listSeparator)),
      ].join('\n');
      // Events are not undone: the days' 復原 only takes the days back.
      showToast(
        context,
        text,
        onUndo: write == null
            ? null
            : () async {
                await write.undo();
                await forget?.call();
              },
      );
      // 服事表 comes back on this service, at the first day imported.
      ref.read(selectedServiceProvider.notifier).select(widget.serviceType);
      if (shown.rosters.isNotEmpty) {
        final first = shown.rosters.map((r) => r.day).reduce((a, b) => a.isBefore(b) ? a : b);
        ref.read(rosterScrollRequestProvider.notifier).request(widget.serviceType, first);
      }
      Navigator.of(context).pop();
    } on CloudException catch (error) {
      if (mounted && _sameDraft(key)) {
        showToast(context, error.code == CloudErrorCode.conflict ? l10n.importConflict : errorText(l10n, error));
      }
    } catch (_) {
      if (mounted && _sameDraft(key)) showToast(context, l10n.saveFailed);
    } finally {
      if (mounted) setState(() => _applying = false);
    }
  }

  /// Asking the backend for the prompt: one tap, once.
  bool _copying = false;

  /// The backend's photo prompt, for the editor's own AI; its JSON comes
  /// back through 貼上 JSON.
  Future<void> _copyPrompt() async {
    if (_copying) return;
    final l10n = L10n.of(context);
    setState(() => _copying = true);
    try {
      final prompt = await ref.churchData.photos.prompt(widget.serviceType);
      await Clipboard.setData(ClipboardData(text: prompt));
      if (mounted) showToast(context, l10n.importPromptCopied);
    } catch (e) {
      if (mounted) showToast(context, errorText(l10n, e));
    } finally {
      if (mounted) setState(() => _copying = false);
    }
  }

  /// What to say about why the last photos or pasted text gave no rows.
  String? _errorText(ImportDraft draft, L10n l10n) => switch (draft.error) {
    FormatException() => l10n.importJsonSyntaxError,
    CloudException(:final code, :final reason) => switch ((code, reason)) {
      (CloudErrorCode.quotaExceeded, CloudReason.platform) => l10n.photoPlatformOff,
      (CloudErrorCode.quotaExceeded, _) => l10n.photoChurchLimit(ref.read(_quotaProvider).value?.limit ?? 30),
      (_, CloudReason.tooLarge) => l10n.photoTooLarge,
      (_, CloudReason.unparseable) => l10n.importPhotoFormatError,
      (CloudErrorCode.unavailable, CloudReason.offlineReadOnly) => l10n.errOfflineReadOnly,
      (CloudErrorCode.unavailable, _) => l10n.photoUnavailable,
      _ => l10n.photoFailed,
    },
    null => draft.scopeChanged ? l10n.importScopeChanged : null,
    _ => l10n.photoFailed,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final draft = ref.watch(importSessionProvider(widget.serviceType));
    final key = _session.draftKey;
    if (_shownDraft != null && !identical(_shownDraft, key)) {
      _applying = false;
      _lastPlan = null;
      // The old field is removed in this frame; do not notify it mid-build.
      final old = _json;
      _json = TextEditingController();
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
    _shownDraft = key;
    final plan = ref.watch(importPlanProvider(widget.serviceType));
    _ready =
        ref.watch(rosterEditingProvider(widget.serviceType)) &&
        ref.watch(churchOpenProvider) &&
        ref.watch(arrangesProvider(widget.serviceType)).any;
    if (_ready && plan != null && !_applying) _lastPlan = plan;
    if (!draft.loaded) _lastPlan = null;
    final shown = _ready && !_applying ? plan : _lastPlan;
    return Scaffold(
      appBar: AppBar(
        title: Text(shown == null ? l10n.photoImport : l10n.importPreview),
        actions: [
          if (shown != null)
            IconButton(
              tooltip: l10n.importJsonEdit,
              onPressed: _ready && !_busy ? _editJson : null,
              icon: const Icon(Symbols.code_rounded),
            ),
        ],
      ),
      body: shown != null ? _preview(shown, draft, l10n) : _start(draft, l10n, c),
    );
  }

  Widget _start(ImportDraft draft, L10n l10n, AppColors c) {
    final quota = ref.watch(_quotaProvider).value;
    final blocked = !_ready || _choosing || (quota != null && (!quota.platformOpen || quota.remaining <= 0));
    return ListView(
      padding: const EdgeInsets.all(Space.m),
      children: [
        BalancedText(l10n.photoIntro, textAlign: TextAlign.start, style: AppText.body),
        Padding(
          padding: const EdgeInsets.only(top: Space.xs, bottom: Space.m),
          child: BalancedText(
            quota == null
                ? ' '
                : !quota.platformOpen
                ? l10n.photoPlatformOff
                : quota.remaining <= 0
                ? l10n.photoChurchLimit(quota.limit)
                : l10n.photoRemaining(quota.remaining),
            textAlign: TextAlign.start,
            style: AppText.subheadline.copyWith(color: c.secondaryLabel),
          ),
        ),
        if (_busy)
          const _Recognizing()
        else ...[
          PrimaryButton(
            label: l10n.photoTake,
            icon: const Icon(Symbols.photo_camera_rounded),
            onPressed: blocked ? null : () => _photos(ImageSource.camera),
          ),
          const SizedBox(height: Space.s),
          SecondaryButton(
            label: l10n.photoPick,
            expand: true,
            onPressed: blocked ? null : () => _photos(ImageSource.gallery),
          ),
          const SizedBox(height: Space.l),
          // 進階 and what it opens, one card: the row its header.
          ClipRRect(
            borderRadius: BorderRadius.circular(Radii.m),
            child: Material(
              color: c.surface,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ListRow(
                    title: l10n.importAdvanced,
                    trailing: AnimatedRotation(
                      turns: _advanced ? 0.5 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: Icon(Symbols.expand_more_rounded, color: c.tertiaryLabel),
                    ),
                    onTap: () => setState(() => _advanced = !_advanced),
                  ),
                  if (_advanced) ...[
                    Divider(height: 0.5, thickness: 0.5, indent: Space.m, color: c.separator),
                    Padding(
                      padding: const EdgeInsets.all(Space.m),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SecondaryButton(
                            label: l10n.importCopyPrompt,
                            expand: true,
                            onPressed: _ready && !_copying ? _copyPrompt : null,
                          ),
                          const SizedBox(height: Space.s),
                          // The reply pasted straight in: no button to open a field.
                          TextField(
                            controller: _json,
                            maxLines: 6,
                            style: AppText.footnote.copyWith(fontFamily: 'monospace'),
                            decoration: InputDecoration(hintText: l10n.jsonHint),
                            onChanged: (_) => setState(() {}),
                          ),
                          if (_json.text.trim().isNotEmpty) ...[
                            const SizedBox(height: Space.s),
                            SecondaryButton(
                              label: l10n.next2,
                              expand: true,
                              onPressed: _ready && !_busy ? _parsePasted : null,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
        if (_errorText(draft, l10n) case final error?)
          Padding(
            padding: const EdgeInsets.only(top: Space.m),
            child: BalancedText(
              error,
              textAlign: TextAlign.start,
              style: AppText.subheadline.copyWith(color: c.destructive),
            ),
          ),
      ],
    );
  }

  /// What is wrong with a day as a whole ([text]): fixed in its JSON.
  Widget _jsonFixRow(String text, L10n l10n) => ListRow(
    title: l10n.importJsonEdit,
    subtitle: text,
    subtitleAlert: true,
    onTap: _ready && !_busy ? _editJson : null,
  );

  /// One imported day, what is wrong with it ([issues]) said where it is:
  /// tapped, it is fixed there.
  Widget _inputRow(
    int index,
    Map<dynamic, dynamic> row,
    List<ImportIssue> issues,
    ImportPlan plan,
    Set<ImportItem> keep,
    L10n l10n,
  ) {
    final rawDate = row['date'];
    final day = rawDate is String ? Day.tryParse(rawDate) : null;
    // What is saved on this day, shown in place of what the photo says for
    // the duties and events kept as they are.
    final saved = day == null ? null : plan.proposed.values.where((c) => c.after.day == day).firstOrNull?.before;
    bool kept(ImportItemKind kind, Object? name) =>
        day != null && name is String && keep.contains(ImportItem(day, kind, name.trim()));
    final duties = row['duties'];
    final events = row['events'];
    final enabled = _ready && !_busy;
    String? wrong(String place) {
      final texts = [
        for (final issue in issues)
          if (_placeOf(issue) == place) importIssueText(l10n, issue),
      ];
      return texts.isEmpty ? null : texts.join('\n');
    }

    final dateIssue = issues.where((i) => _placeOf(i) == 'date').firstOrNull;
    return ListSection(
      header: day == null ? l10n.importNoDay : dayLabel(l10n, day, ref.read(todayProvider)),
      children: [
        if (wrong('row') case final text?) _jsonFixRow(text, l10n),
        ListRow(
          title: l10n.importDateLabel,
          subtitle: switch (dateIssue?.code) {
            ImportIssueCode.date => l10n.importDateMissing,
            ImportIssueCode.duplicateDate => l10n.importIssueDuplicateDate,
            _ => rawDate is String ? rawDate : l10n.importDateMissing,
          },
          subtitleAlert: dateIssue != null,
          onTap: enabled ? () => _editDate(index, row) : null,
        ),
        if (duties is List)
          for (final (i, duty) in duties.indexed)
            ListRow(
              title: duty is Map && duty['role'] is String ? duty['role'] as String : l10n.importFixDuty,
              subtitle:
                  wrong('duty/${i + 1}') ??
                  (duty is Map && kept(ImportItemKind.duty, duty['role'])
                      ? _savedNames(
                          saved?.duties.where((d) => d.role == (duty['role'] as String).trim()).firstOrNull,
                          l10n,
                        )
                      : duty is Map && duty['people'] is List
                      ? (duty['people'] as List<dynamic>).isEmpty
                            ? l10n.nobodyYet
                            : (duty['people'] as List<dynamic>).join(l10n.listSeparator)
                      : l10n.importPeopleArrayHint),
              subtitleAlert: wrong('duty/${i + 1}') != null,
              onTap: enabled ? () => _editDuty(index, row, i) : null,
            ),
        ListRow(
          title: l10n.addDuty,
          leading: const Icon(Symbols.add_rounded),
          onTap: enabled ? () => _editDuty(index, row, null) : null,
        ),
        if (events is List)
          for (final (i, event) in events.indexed)
            ListRow(
              title: event is Map && event['name'] is String ? event['name'] as String : l10n.importFixEvent,
              // Only ever what is wrong with it.
              subtitle: wrong('event/${i + 1}'),
              subtitleAlert: true,
              leading: switch (_eventColor(
                event,
                saved,
                kept(ImportItemKind.event, event is Map ? event['name'] : null),
              )) {
                final int color when color >= 0 && color < EventColors.count => Tag.event(context, ' ', color),
                // A 每週主題.
                null => Tag.event(context, ' ', null),
                _ => null,
              },
              onTap: enabled ? () => _editEvent(index, row, i) : null,
            ),
        ListRow(
          title: l10n.importAddEventAction,
          leading: const Icon(Symbols.add_rounded),
          onTap: enabled ? () => _editEvent(index, row, null) : null,
        ),
      ],
    );
  }

  /// Who is on [duty] as saved, for a duty of the photo kept as it is.
  String _savedNames(Duty? duty, L10n l10n) =>
      duty == null || duty.people.isEmpty ? l10n.nobodyYet : duty.people.join(l10n.listSeparator);

  /// The colour an input row's 特別活動 shows: as saved when [kept] and
  /// saved on the day, else what the photo says (`null` a 每週主題, any
  /// other non-colour a mistake to fix).
  Object? _eventColor(Object? event, Roster? saved, bool kept) {
    if (event is! Map) return false;
    final name = event['name'];
    if (kept && name is String) {
      final old = saved?.events.where((e) => e.name == name.trim()).firstOrNull;
      if (old != null) return old.color;
    }
    return event['color'];
  }

  /// The circle ticking a row, the same for a day's change and a photo's
  /// event; [label] is what screen readers say it ticks.
  Widget _tick({required bool on, required VoidCallback? onTap, String? label}) {
    final c = AppColors.of(context);
    final circle = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: 48,
        height: 48,
        child: Center(
          child: Icon(
            on ? Symbols.check_circle_rounded : Symbols.radio_button_unchecked_rounded,
            fill: on ? 1 : 0,
            color: on ? c.accent : c.tertiaryLabel,
            size: 24,
          ),
        ),
      ),
    );
    return label == null
        ? circle
        : Semantics(label: label, checked: on, button: true, excludeSemantics: true, onTap: onTap, child: circle);
  }

  /// The days the photo changes: one line each, its date and what it comes
  /// to; a tap opens the day's items, each with a circle. A day with no
  /// meeting, or moved, is left alone until the person says so.
  Widget _changes(ImportPlan plan, ImportDraft draft, L10n l10n) {
    final days = <Day>[];
    for (final row in draft.rows) {
      final day = row is Map && row['date'] is String ? Day.tryParse(row['date'] as String) : null;
      if (day != null &&
          !days.contains(day) &&
          (plan.offDays.containsKey(day) || plan.proposed.containsKey(Roster.idFor(widget.serviceType, day)))) {
        days.add(day);
      }
    }
    if (days.isEmpty) return const SizedBox.shrink();
    return ListSection(
      header: l10n.importChangesHeader,
      children: [for (final day in days) ..._day(day, plan, draft.keep, l10n)],
    );
  }

  List<Widget> _day(Day day, ImportPlan plan, Set<ImportItem> keep, L10n l10n) {
    final c = AppColors.of(context);
    final off = plan.offDays[day];
    final skipped = off != null && !off.applied;
    final change = plan.proposed[Roster.idFor(widget.serviceType, day)];
    final rows = change == null ? const <ImportDiffRow>[] : importDiffRows(change.before, change.after);
    final summary = importDaySummary(rows, keep);
    // Open at first when a duty already has people, whatever is ticked since.
    final warned = importDaySummary(rows, const {}).filled > 0;
    final open = _open[day] ?? (!skipped && warned);
    final enabled = _ready && !_busy;
    final on = !skipped && rows.any((r) => !keep.contains(r.item));
    final filled = !skipped && summary.filled > 0 ? l10n.importSummaryFilled(summary.filled) : null;
    final String line;
    if (skipped) {
      line = off.movedTo != null
          ? l10n.importOffMovedRow(DateFormat.MMMd().format(off.movedTo!.midnight))
          : l10n.noServiceDay;
    } else if (rows.isEmpty) {
      line = l10n.importNoChange;
    } else if (summary.isEmpty && filled == null) {
      line = l10n.importKeepOriginal;
    } else {
      line = [
        if (summary.added > 0) l10n.importSummaryAdd(summary.added),
        if (summary.changed > 0) l10n.importSummaryChange(summary.changed),
      ].join(l10n.listSeparator);
    }
    final subtitle = [if (line.isNotEmpty && !(filled != null && summary.isEmpty)) line, ?filled];
    final warn = EventColors.of(context, 1).fg;
    final subStyle = AppText.subheadline;
    void toggleTick() {
      if (skipped) {
        _session.setApplyOff(day, apply: true);
      } else if (off != null) {
        _session.setApplyOff(day, apply: false);
      } else {
        _session.setKept([for (final r in rows) r.item], kept: on);
      }
    }

    final tag = off == null
        ? null
        : off.movedTo != null
        ? Tag.event(context, l10n.movedTo(dayLabel(l10n, off.movedTo!, ref.read(todayProvider))), null)
        : Tag.event(context, l10n.noService, null);
    final header = InkWell(
      onTap: () => setState(() => _open[day] = !open),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsetsDirectional.only(end: Space.m),
          child: Row(
            children: [
              if (rows.isEmpty && !skipped)
                const SizedBox(width: Space.m)
              else
                _tick(
                  on: on,
                  label: dayLabel(l10n, day, ref.read(todayProvider)),
                  onTap: enabled ? toggleTick : null,
                ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: Space.s,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            dayLabel(l10n, day, ref.read(todayProvider)),
                            style: AppText.body.copyWith(color: c.label),
                          ),
                          ?tag,
                        ],
                      ),
                      if (skipped) ...[
                        Text(line, style: subStyle.copyWith(color: c.secondaryLabel)),
                        Text(l10n.importOffRead(off.nameCount), style: subStyle.copyWith(color: c.secondaryLabel)),
                      ] else if (subtitle.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            subtitle.join(l10n.dotSeparator),
                            style: subStyle.copyWith(color: filled != null ? warn : c.secondaryLabel),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (!(rows.isEmpty && !skipped))
                Icon(open ? Symbols.expand_less_rounded : Symbols.expand_more_rounded, color: c.tertiaryLabel),
            ],
          ),
        ),
      ),
    );
    return [
      Semantics(expanded: open, child: header),
      if (open && skipped) ...[
        for (final duty in off.read)
          ListRow(
            title: duty.role,
            value: duty.names.isEmpty ? l10n.nobodyYet : duty.names.join(l10n.listSeparator),
            chevron: false,
          ),
      ] else if (open)
        for (final row in rows) _diffRow(row, keep.contains(row.item), l10n),
    ];
  }

  Widget _diffRow(ImportDiffRow row, bool kept, L10n l10n) {
    // A 特別活動 with none is a 每週主題.
    String colorName(int? color) => color == null ? l10n.eventTheme : eventColorName(l10n, color);
    String names(Duty? duty) =>
        duty == null || duty.people.isEmpty ? l10n.nobodyYet : duty.people.join(l10n.listSeparator);
    final item = row.item;
    final String title;
    String? subtitle;
    if (item.kind == ImportItemKind.duty) {
      final old = row.oldDuty;
      final now = row.newDuty;
      if (kept) {
        title = l10n.importKeepRowKept(item.name, names(old));
        subtitle = l10n.importKeepOriginal;
      } else if (now == null) {
        title = l10n.importRemoveDuty(item.name, names(old));
      } else {
        title = old == null
            ? l10n.importAddDuty(item.name, names(now))
            : l10n.importChangeDuty(item.name, names(old), names(now));
        subtitle = [
          for (final name in now.people)
            now.uids.containsKey(name) ? l10n.importMemberIdentity(name) : l10n.importGuestIdentity(name),
        ].join(l10n.listSeparator);
      }
    } else {
      final old = row.oldEvent;
      final now = row.newEvent;
      if (kept) {
        title = old == null ? item.name : l10n.importKeepRowKept(item.name, colorName(old.color));
        subtitle = l10n.importKeepOriginal;
      } else if (now == null) {
        title = l10n.importRemoveEvent(item.name);
      } else {
        title = old == null ? l10n.importAddEvent(item.name) : l10n.importChangeEvent(item.name);
        subtitle = old == null
            ? colorName(now.color)
            : l10n.importChangedColor(colorName(old.color), colorName(now.color));
      }
    }
    final enabled = _ready && !_busy;
    void toggle() => _session.setKept([item], kept: !kept);
    return ListRow(
      title: title,
      subtitle: subtitle,
      leading: _tick(on: !kept, label: l10n.importKeepToggleLabel(item.name), onTap: enabled ? toggle : null),
      chevron: false,
      onTap: enabled ? toggle : null,
    );
  }

  /// One event read off the photo: a circle to tick it, the rest opens it.
  /// With no day read, the circle opens it too: it needs one first.
  Widget _eventRow(ImportEventRow row, L10n l10n) {
    final enabled = _ready && !_busy;
    final event = row.event;
    final calendar = event.toCalendar();
    final subtitle = row.duplicate
        ? l10n.importEventOnCalendar
        : calendar == null
        ? l10n.importEventNoDate
        : [dayLabel(l10n, event.day!, ref.read(todayProvider)), eventWhen(l10n, calendar)].join(l10n.dotSeparator);
    return Semantics(
      checked: row.checked,
      child: ListRow(
        title: event.title,
        subtitle: subtitle,
        subtitleAlert: calendar == null,
        leading: _tick(
          on: row.checked,
          onTap: !enabled
              ? null
              : calendar == null
              ? () => _editCalendarEvent(row.index)
              : () => _session.tickCalendarEvent(row.index, !row.checked),
        ),
        chevron: false,
        onTap: enabled ? () => _editCalendarEvent(row.index) : null,
      ),
    );
  }

  Future<void> _editCalendarEvent(int index) async {
    final events = ref.read(importEventsProvider(widget.serviceType));
    if (index >= events.length) return;
    final key = _session.draftKey;
    final result = await _during(() => editImportEvent(context, ref, events[index].event));
    if (result == null || !mounted || !_sameDraft(key) || !_ready) return;
    if (result.drop) {
      _session.dropCalendarEvent(index);
    } else {
      _session.editCalendarEvent(index, result.event!);
    }
  }

  Widget _preview(ImportPlan plan, ImportDraft draft, L10n l10n) {
    final report = plan.report;
    final editsSettings = ref.watch(meProvider).value?.editsServiceSettings ?? false;
    final repairable = _ready && !_busy && editsSettings;
    // Names on the sheet nobody in the church has, nor could be: added at
    // once, the first time a church's rosters come in.
    final staff = ref.watch(staffProvider).value ?? Staff.empty;
    final newStaff = _addsStaff(ref.watch(meProvider).value)
        ? [
            for (final MapEntry(key: name, value: candidates) in report.unresolved.entries)
              if (candidates.isEmpty && !staff.hasName(name)) name,
          ]
        : const <String>[];
    // Ask which member when some are close to the name (even one), but not
    // for an exact name two members share.
    final similar = [
      for (final e in report.unresolved.entries)
        if (e.value.isNotEmpty && !e.value.any((m) => m.name.trim() == e.key)) e,
    ];
    final unmatched = [
      for (final e in report.unresolved.entries)
        if (!similar.contains(e)) e,
    ];
    final toFix = {
      for (final MapEntry(key: row, value: issues) in report.errors.entries)
        for (final issue in issues) (row, _placeOf(issue)),
    }.length;
    final events = ref.watch(importEventsProvider(widget.serviceType));
    final eventsTicked = events.where((e) => e.checked).length;
    final eventsOnly = _eventsOnly(plan);
    return Column(
      children: [
        Expanded(
          // Said while it is applied: the page stays, faded, until it closes.
          child: AnimatedOpacity(
            opacity: _applying ? 0.4 : 1,
            duration: const Duration(milliseconds: 200),
            child: IgnorePointer(
              ignoring: _applying,
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.only(bottom: Space.xl),
                children: [
                  if (draft.rows.isEmpty) EmptyState(message: l10n.importNothing),
                  // A name members are close to: which of them.
                  for (final MapEntry(key: name, value: candidates) in similar)
                    ListSection(
                      header: l10n.importSimilarTitle(name),
                      children: [
                        for (final m in candidates)
                          ListRow(
                            title: l10n.importIsMember(m.name),
                            subtitle: candidates.where((o) => o.name.trim() == m.name.trim()).length > 1
                                ? m.email
                                : null,
                            chevron: false,
                            onTap: _ready && !_busy
                                ? () => _session.choose(name, ImportPersonChoice.member(m.uid))
                                : null,
                          ),
                        ListRow(
                          title: l10n.importIsSomeoneElse,
                          onTap: _ready && !_busy ? () => _resolveName(name) : null,
                        ),
                      ],
                    ),
                  if (unmatched.isNotEmpty)
                    ListSection(
                      header: l10n.importNamesNoMatch,
                      children: [
                        for (final MapEntry(key: name, value: candidates) in unmatched)
                          ListRow(
                            title: name,
                            value: candidates.isEmpty ? l10n.importNoCandidate : null,
                            subtitle: candidates.isEmpty
                                ? null
                                : l10n.importCandidates(candidates.map((m) => m.name).join(l10n.listSeparator)),
                            onTap: _ready && !_busy ? () => _resolveName(name) : null,
                          ),
                        if (newStaff.length > 1)
                          ListRow(
                            title: l10n.importAddAllStaff,
                            leading: const Icon(Symbols.group_add_rounded),
                            tinted: true,
                            chevron: false,
                            onTap: _ready && !_busy ? () => _confirmAddAllStaff(newStaff) : null,
                          ),
                      ],
                    ),
                  // Put on a member by itself, by choice, or arranged for this
                  // once: the photo's name under theirs, open to change.
                  if (report.guessed.isNotEmpty || report.chosen.isNotEmpty || report.once.isNotEmpty)
                    ListSection(
                      header: l10n.importNamesMatched,
                      children: [
                        for (final MapEntry(key: name, value: member) in <MapEntry<String, Member>>[
                          ...report.guessed.entries,
                          ...report.chosen.entries,
                        ])
                          ListRow(
                            title: member.name,
                            subtitle: member.name.trim() == name ? null : l10n.importFromPhoto(name),
                            onTap: _ready && !_busy ? () => _resolveName(name) : null,
                          ),
                        for (final name in report.once)
                          ListRow(
                            title: name,
                            value: l10n.importOnceOnly,
                            onTap: _ready && !_busy ? () => _resolveName(name) : null,
                          ),
                      ],
                    ),
                  // Who was scheduled for a duty they are not on the list for
                  // is put on it when applied (admins), not asked about here.
                  if (report.unknownDuties.isNotEmpty || report.unknownEvents.isNotEmpty)
                    ListSection(
                      header: editsSettings ? l10n.importRepairSettings : l10n.importNoSettingsChange,
                      children: [
                        for (final role in report.unknownDuties)
                          ListRow(
                            title: editsSettings
                                ? l10n.importAddConfiguredDuty(role)
                                : l10n.importUnconfiguredDuty(role),
                            onTap: repairable ? () => _repair(() => _session.addDuty(role)) : null,
                          ),
                        for (final event in report.unknownEvents)
                          ListRow(
                            title: editsSettings
                                ? l10n.importAddCommonEvent(event.name)
                                : l10n.importNotCommonEvent(event.name),
                            onTap: repairable ? () => _repair(() => _session.addCommonEvent(event)) : null,
                          ),
                      ],
                    ),
                  if (report.pastDays.isNotEmpty)
                    ListSection(
                      header: l10n.importPastDays,
                      children: [for (final day in report.pastDays) ListRow(title: day)],
                    ),
                  for (final (i, row) in draft.rows.indexed)
                    if (row is Map)
                      KeyedSubtree(
                        key: _rowKey(i),
                        child: _inputRow(i, row, report.errors[i + 1] ?? const [], plan, draft.keep, l10n),
                      )
                    else
                      KeyedSubtree(
                        key: _rowKey(i),
                        child: ListSection(
                          header: l10n.importRow(i + 1),
                          children: [
                            _jsonFixRow(
                              [
                                for (final issue in report.errors[i + 1] ?? const <ImportIssue>[])
                                  importIssueText(l10n, issue),
                              ].join('\n'),
                              l10n,
                            ),
                          ],
                        ),
                      ),
                  _changes(plan, draft, l10n),
                  if (events.isNotEmpty)
                    ListSection(
                      header: l10n.importEventsHeader(eventsTicked),
                      children: [for (final row in events) _eventRow(row, l10n)],
                    ),
                ],
              ),
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(Space.m),
            child: PrimaryButton(
              // Waiting on something: says so, not only greyed out.
              label: toFix > 0
                  ? l10n.importFixFirst(toFix)
                  : report.unresolved.isNotEmpty
                  ? l10n.importConfirmNamesFirst(report.unresolved.length)
                  : eventsTicked == 0
                  ? l10n.importApply
                  : eventsOnly
                  ? l10n.importApplyEvents(eventsTicked)
                  : l10n.importApplyBoth(plan.rosters.length, eventsTicked),
              busy: _busy,
              // With things to fix it is the way to them, one after another.
              onPressed: toFix > 0
                  ? () => _fixNext([
                      for (final MapEntry(key: row, value: issues) in report.errors.entries)
                        if (row >= 1 && issues.isNotEmpty) row,
                    ])
                  : _ready && (plan.canApply || eventsOnly)
                  ? () => _apply(plan)
                  : null,
            ),
          ),
        ),
      ],
    );
  }
}

class _ImportField {
  const _ImportField(this.label, this.initial, {this.lines = 1, this.validate});
  final String label;
  final String initial;
  final int lines;
  final String? Function(String)? validate;
}

class _ImportEdit {
  const _ImportEdit(this.values, {this.color, this.remove = false});
  final List<String> values;
  final int? color;
  final bool remove;
}

class _ImportEditor extends StatefulWidget {
  const _ImportEditor({
    required this.title,
    required this.fields,
    this.colors = false,
    this.color,
    this.removable = false,
  });
  final String title;
  final List<_ImportField> fields;

  /// A 特別活動's: its colour, or 主題 (none), picked under its name.
  final bool colors;
  final int? color;
  final bool removable;

  @override
  State<_ImportEditor> createState() => _ImportEditorState();
}

class _ImportEditorState extends State<_ImportEditor> {
  final _form = GlobalKey<FormState>();
  late final _controllers = [for (final field in widget.fields) TextEditingController(text: field.initial)];
  late int? _color = widget.color;

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return UnsavedChanges(
      changed: () =>
          _color != widget.color ||
          [for (final (i, f) in widget.fields.indexed) _controllers[i].text != f.initial].any((c) => c),
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SheetBar(
                  title: widget.title,
                  actions: [
                    SecondaryButton(
                      label: l10n.done,
                      onPressed: () {
                        if (_form.currentState!.validate()) {
                          Navigator.pop(
                            context,
                            _ImportEdit([for (final controller in _controllers) controller.text], color: _color),
                          );
                        }
                      },
                    ),
                  ],
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(horizontal: Space.m),
                    children: [
                      for (final (i, field) in widget.fields.indexed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: Space.m),
                          child: TextFormField(
                            controller: _controllers[i],
                            maxLines: field.lines,
                            decoration: InputDecoration(labelText: field.label),
                            autovalidateMode: AutovalidateMode.onUserInteraction,
                            validator: (value) => field.validate != null
                                ? field.validate!(value ?? '')
                                : (value?.trim().isEmpty ?? true)
                                ? l10n.importRequiredField(field.label)
                                : null,
                          ),
                        ),
                      if (widget.colors)
                        Padding(
                          padding: const EdgeInsets.only(bottom: Space.m),
                          child: DropdownButtonFormField<int?>(
                            // The keyboard goes, not left over the colours.
                            onTap: () => FocusScope.of(context).unfocus(),
                            initialValue: _color,
                            decoration: InputDecoration(labelText: l10n.importColor),
                            items: [
                              DropdownMenuItem(value: null, child: Text(l10n.eventTheme)),
                              for (var i = 0; i < EventColors.count; i++)
                                DropdownMenuItem(value: i, child: Text(eventColorName(l10n, i))),
                            ],
                            onChanged: (value) => setState(() => _color = value),
                          ),
                        ),
                      if (widget.removable)
                        SecondaryButton(
                          label: l10n.remove,
                          expand: true,
                          destructive: true,
                          onPressed: () => Navigator.pop(context, const _ImportEdit([], remove: true)),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Presentation belongs here, never in the domain validation contract.
String importIssueText(L10n l10n, ImportIssue issue) {
  int index() => issue.args['index'] as int;
  return switch (issue.code) {
    ImportIssueCode.rowObject => l10n.importIssueRowObject,
    ImportIssueCode.rowFields => l10n.importIssueRowFields,
    ImportIssueCode.date => l10n.importIssueDate,
    ImportIssueCode.duplicateDate => l10n.importIssueDuplicateDate,
    ImportIssueCode.dutiesArray => l10n.importIssueDutiesArray,
    ImportIssueCode.dutyFields => l10n.importIssueDutyFields(index()),
    ImportIssueCode.role => l10n.importIssueRole(index()),
    ImportIssueCode.peopleArray => l10n.importIssuePeopleArray(index()),
    ImportIssueCode.duplicatePeople => l10n.importIssueDuplicatePeople(index()),
    ImportIssueCode.eventsArray => l10n.importIssueEventsArray,
    ImportIssueCode.eventObject => l10n.importIssueEventObject(index()),
    ImportIssueCode.eventName => l10n.importIssueEventName(index()),
    ImportIssueCode.eventColor => l10n.importIssueEventColor(index()),
  };
}

/// Where on its day [issue] is said: its date, its n-th duty or event
/// (one-based, as the issue counts them), or the day as a whole.
String _placeOf(ImportIssue issue) => switch (issue.code) {
  ImportIssueCode.date || ImportIssueCode.duplicateDate => 'date',
  ImportIssueCode.dutyFields ||
  ImportIssueCode.role ||
  ImportIssueCode.peopleArray ||
  ImportIssueCode.duplicatePeople => 'duty/${issue.args['index']}',
  ImportIssueCode.eventObject ||
  ImportIssueCode.eventName ||
  ImportIssueCode.eventColor => 'event/${issue.args['index']}',
  ImportIssueCode.rowObject ||
  ImportIssueCode.rowFields ||
  ImportIssueCode.dutiesArray ||
  ImportIssueCode.eventsArray => 'row',
};

/// Who an imported name is, as [_WhoSheet] closes.
sealed class _Who {
  const _Who();
}

/// Someone in the church.
class _Member extends _Who {
  const _Member(this.uid);
  final String uid;
}

/// [name] arranged this once (臨時排), without an account.
class _Once extends _Who {
  const _Once(this.name);
  final String name;
}

/// [name] made one of the service's 同工 without an account (新增同工).
class _Staff extends _Who {
  const _Staff(this.name);
  final String name;
}

/// Who an imported [name] is, picked as someone is for a duty: those it
/// may be first, then everyone; a search over the church; a name nobody
/// has added as a 同工, or arranged this once, as on the sheet or typed.
class _WhoSheet extends StatefulWidget {
  const _WhoSheet({required this.name, required this.suggested, required this.staff, required this.addsStaff});
  final String name;
  final List<Member> suggested;
  final Staff staff;

  /// May add a 同工 to the service (Member.addsStaffTo).
  final bool addsStaff;

  @override
  State<_WhoSheet> createState() => _WhoSheetState();
}

class _WhoSheetState extends State<_WhoSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final typed = _query.trim();
    final name = typed.isEmpty ? widget.name : typed;
    final suggested = {for (final m in widget.suggested) m.uid};
    int byName(Member a, Member b) => a.name.compareTo(b.name);
    final others = [
      for (final m in widget.staff.all)
        if (!suggested.contains(m.uid)) m,
    ]..sort(byName);
    final found = [...widget.staff.search(_query)]..sort(byName);
    // Nobody in the church by that name, however written: adding would
    // refuse it.
    final nameIsFree = !widget.staff.hasName(name);
    Widget member(Member m, {bool email = false}) => ListRow(
      title: m.name,
      subtitle: email && m.email.isNotEmpty ? m.email : null,
      chevron: false,
      onTap: () => Navigator.pop(context, _Member(m.uid)),
    );
    return Column(
      children: [
        SheetBar(title: l10n.importWhoIs(widget.name), actions: const []),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.m),
          child: SearchField(
            hint: widget.addsStaff ? l10n.pickerSearchAddHint : l10n.pickerSearchHint,
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        Expanded(
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.only(bottom: Space.xl + MediaQuery.viewInsetsOf(context).bottom),
            children: [
              if (typed.isNotEmpty)
                for (final m in found) member(m)
              else ...[
                if (widget.suggested.isNotEmpty) ...[
                  SectionHeader(l10n.pickerServes),
                  for (final m in widget.suggested) member(m, email: true),
                ],
                if (others.isNotEmpty) ...[
                  SectionHeader(widget.suggested.isEmpty ? l10n.pickerEveryone : l10n.pickerOthers),
                  for (final m in others) member(m),
                ],
              ],
              const SizedBox(height: Space.l),
              if (widget.addsStaff && nameIsFree)
                ListRow(
                  title: l10n.pickerAddStaff(name),
                  subtitle: l10n.pickerAddStaffDetail,
                  leading: const Icon(Symbols.person_add_rounded),
                  // Done at once: nothing further to open.
                  chevron: false,
                  onTap: () => Navigator.pop(context, _Staff(name)),
                ),
              // A typed name someone has is them, listed above: not for
              // the whole sheet's 「X」 to lose its link to them.
              if (typed.isEmpty || nameIsFree)
                ListRow(
                  title: l10n.pickerOnce(name),
                  leading: const Icon(Symbols.add_rounded),
                  chevron: false,
                  onTap: () => Navigator.pop(context, _Once(name)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The names to be added as 同工, to look over before they are.
class _AddStaffSheet extends StatelessWidget {
  const _AddStaffSheet({required this.names});
  final List<String> names;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetBar(
          title: l10n.importAddStaffTitle(names.length),
          actions: [SecondaryButton(label: l10n.add, onPressed: () => Navigator.pop(context, true))],
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: Space.l),
            children: [for (final name in names) ListRow(title: name, chevron: false)],
          ),
        ),
      ],
    );
  }
}

/// The spinner while photos are read: about a minute, it says, and once a
/// minute has gone by, that it is still going.
class _Recognizing extends StatefulWidget {
  const _Recognizing();

  @override
  State<_Recognizing> createState() => _RecognizingState();
}

class _RecognizingState extends State<_Recognizing> {
  late final Timer _minute;
  bool _long = false;

  @override
  void initState() {
    super.initState();
    _minute = Timer(const Duration(minutes: 1), () => setState(() => _long = true));
  }

  @override
  void dispose() {
    _minute.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Padding(
      padding: const EdgeInsets.all(Space.l),
      child: Column(
        children: [
          const CircularProgressIndicator.adaptive(),
          const SizedBox(height: Space.m),
          BalancedText(
            _long ? l10n.photoStillRecognizing : l10n.photoRecognizing,
            textAlign: TextAlign.start,
            style: AppText.body.copyWith(color: AppColors.of(context).secondaryLabel),
          ),
        ],
      ),
    );
  }
}
