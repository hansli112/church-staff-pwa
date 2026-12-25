import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals, setEquals;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../data/backend.dart';
import '../../data/phone_files.dart';
import '../../domain/day.dart';
import '../../domain/models.dart';
import '../../domain/name_order.dart';
import '../../domain/photo_events.dart';
import '../../domain/pick_list.dart';
import '../../domain/roster_file.dart';
import '../../domain/roster_import.dart';
import '../../domain/staff.dart';
import '../../domain/text.dart' show isNobodyWord;
import '../../l10n/app_localizations.dart';
import '../../state/app_update.dart';
import '../../state/church_writes.dart';
import '../../state/import_session.dart';
import '../../state/providers.dart';
import '../../state/roster_actions.dart';
import '../../state/original_file.dart';
import '../../state/shared_import.dart';
import '../calendar/calendar_screen.dart' show eventWhen;
import '../calendar/event_sheet.dart' show editImportEvent;
import '../common/church_toast.dart';
import '../common/errors.dart';
import 'format.dart';
import 'people_picker.dart';
import 'photo_zoom.dart';
import 'rosters_screen.dart' show rosterScrollRequestProvider, selectedServiceProvider;

/// Picks a PDF, Word or Excel file of a roster; null when cancelled.
/// Overridden in tests.
final rosterFilePickerProvider = Provider<Future<RosterFile?> Function()>(
  (ref) => () async {
    final copies = await PickedCopies.before();
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: [for (final kind in RosterFileKind.values) kind.name],
    );
    if (file == null) return null;
    final path = file.path;
    return (
      name: file.name,
      length: file.length,
      read: file.readAsBytes,
      // On the web there is no copy.
      discard: path == null ? null : () => copies.delete(path),
    );
  },
);

/// What [ImportScreen] needs to import images or a file shared from another
/// app.
@immutable
class SharedIntake {
  const SharedIntake({required this.batch, required this.services, required this.onPick, required this.onDone});

  final SharedBatch batch;

  /// The services they can be for.
  final List<Service> services;
  final ValueChanged<String> onPick;

  /// Imported: where to go from the page.
  final VoidCallback onDone;
}

final _quotaProvider = FutureProvider.autoDispose<PhotoQuota>((ref) => openChurch(ref).photos.quota());

/// Photos and the documented JSON format enter the same editable preview.
/// What is being imported lives in [importSessionProvider]; this screen
/// shows it and asks.
class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({super.key, required this.serviceType, this.shared});

  /// The service imported into. Empty while [shared] still asks which: no
  /// service's id, so nothing can be read or edited.
  final String serviceType;

  /// Images or a file shared from another app, in place of choosing them here.
  final SharedIntake? shared;

  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  final _page = GlobalKey<ScaffoldState>();
  bool _ready = false;
  bool _advanced = false;

  /// Rows the person opened or closed, over how they start: open when
  /// something on the day must be fixed.
  final Map<int, bool> _open = {};

  bool _matchedOpen = false;

  /// The load of rows this page came to and has not gone on with: shown as
  /// 繼續上次的匯入, not as the preview.
  int? _aside;

  final _scroll = ScrollController();

  /// The 活動 section, for 讀到 N 個活動 to lead to.
  final _eventsKey = GlobalKey();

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

  void _showEvents() {
    final context = _eventsKey.currentContext;
    if (context == null) return;
    unawaited(
      Scrollable.ensureVisible(
        context,
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      ),
    );
  }

  /// Calendar icon, how many events were read, and the way down to them.
  Widget _eventsHint(int count, L10n l10n) => ListSection(
    children: [
      ListRow(
        title: l10n.importEventsRead(count),
        leading: const Icon(Symbols.event_rounded),
        // The arrow turned down: a down arrow of its own is a new icon, which
        // a Shorebird patch cannot bring.
        trailing: RotatedBox(
          quarterTurns: 3,
          child: Icon(Icons.arrow_back, size: 22, color: AppColors.of(context).tertiaryLabel),
        ),
        onTap: _showEvents,
      ),
    ],
  );

  TextEditingController _json = TextEditingController();

  ImportSession get _session => ref.read(importSessionProvider(widget.serviceType).notifier);

  ImportDraft get _draft => ref.read(importSessionProvider(widget.serviceType));

  /// Busy with what this page shows: a write left behind does not hold up
  /// another import.
  bool get _busy => _draft.busy || (_draft.write == ImportWrite.writing && _draft.load != _aside);

  /// With shared images: whether this page began the draft shown. One left
  /// from photos read earlier is another import's.
  bool _begun = false;

  /// Begins another import for the shared images, or for what is pasted
  /// instead of them: an earlier draft's rows go once these are read.
  void _begin() {
    if (widget.shared == null) return;
    // At once, not from the next build: none may come up in between.
    ref.read(sharedImportProvider.notifier).held = true;
    _session.supersede();
    _shownDraft = _session.draftKey;
    _aside = _draft.loaded ? _draft.load : null;
    _begun = true;
  }

  /// Whether [draft] has rows this page is to show.
  bool _previews(ImportDraft draft) => draft.loaded && draft.load != _aside && draft.readingSince == null;

  @override
  void initState() {
    super.initState();
    final draft = _draft;
    final resume = _session.takeResume();
    // One being written is not to be applied again from here.
    if (draft.write != null || (!resume && draft.hasDraft)) _aside = draft.load;
  }

  @override
  void didUpdateWidget(ImportScreen old) {
    super.didUpdateWidget(old);
    if (old.serviceType != widget.serviceType || old.shared?.batch.id != widget.shared?.batch.id) {
      // Another service or other images, not another account: what was
      // pasted stays.
      _shownDraft = null;
      _lastPlan = null;
      _begun = false;
      _aside = null;
    }
  }

  /// Running while the rows move up after a suggestion was picked: a
  /// second tap of a double tap is not to reach the row now under it.
  Timer? _settling;

  void _holdStill() {
    _settling?.cancel();
    setState(() => _settling = Timer(const Duration(milliseconds: 500), () => setState(() => _settling = null)));
  }

  @override
  void dispose() {
    _settling?.cancel();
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

  /// Choosing photos or a file and reading them, before recognizing: 拍照,
  /// 選照片 and 選檔案 wait for it.
  bool _choosing = false;

  Future<void> _readPhotos(ImageSource source) => _chooseOne(() => _choosePhotos(source));

  Future<void> _file() => _during(() => _chooseOne(_chooseFile));

  Future<void> _chooseOne(Future<void> Function() choose) async {
    if (_choosing) return;
    setState(() => _choosing = true);
    try {
      await choose();
    } finally {
      if (mounted) setState(() => _choosing = false);
    }
  }

  Future<void> _chooseFile() async {
    final key = _session.draftKey;
    if (!await _agreedToPhotoAi() || !mounted) return;
    final RosterFile picked;
    try {
      final file = await ref.read(rosterFilePickerProvider)();
      if (file == null) return;
      if (!(mounted && _sameDraft(key))) return await file.discard?.call();
      picked = file;
    } catch (_) {
      if (mounted && _sameDraft(key)) _session.fail(_unopenable);
      return;
    }
    await _recognizeFile(picked, () => _sameDraft(key));
    if (mounted) ref.invalidate(_quotaProvider);
  }

  static const _unopenable = CloudException(CloudErrorCode.unknown, reason: CloudReason.unopenable);

  /// Reads [file], picked or shared, and has it recognized, while it is
  /// [still] the one meant.
  Future<void> _recognizeFile(RosterFile file, bool Function() still) async {
    try {
      final photo = await _read(file);
      if (!(mounted && still())) return;
      await _session.recognize([photo], file: file.name);
    } catch (e) {
      // Refused here, or the file failing: nothing was sent.
      final refused = e is RosterFileTooBig || e is CloudException;
      if (mounted && still()) _session.fail(refused ? e : _unopenable, file: file.name);
    }
  }

  /// What is in [file], if it is one that can be recognized. Read or not, a
  /// copy made for it is not needed again.
  Future<PhotoInput> _read(RosterFile file) async {
    try {
      final kind = RosterFileKind.of(file.name);
      if (kind == null) throw _unopenable;
      // Asked before the file is read, then of what was read.
      if ((await file.length() ?? 0) > kind.maxBytes) throw const RosterFileTooBig();
      final bytes = await file.read();
      if (bytes.length > kind.maxBytes) throw const RosterFileTooBig();
      return PhotoInput(mimeType: kind.mimeType, bytes: bytes);
    } finally {
      await file.discard?.call();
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

  Future<void> _readShared() => _during(() async {
    if (!_ready || _busy || _choosing) return;
    final batch = widget.shared!.batch;
    final shared = ref.read(sharedImportProvider.notifier);
    setState(() => _choosing = true);
    try {
      final key = _session.draftKey;
      if (!await _agreedToPhotoAi() || !_sameDraft(key)) return;
      // Others were shared while it asked, and are shown now: 辨識 is
      // pressed again for them.
      if (widget.shared?.batch.id != batch.id) return;
      _begin();
      if (batch.file case final file?) {
        final begun = _session.draftKey;
        await _recognizeFile(file, () => _sameDraft(begun) && widget.shared?.batch.id == batch.id);
      } else {
        await _session.recognize(batch.images);
      }
      if (!mounted) return;
      if (_previews(_draft)) unawaited(shared.used(batch.id));
      ref.invalidate(_quotaProvider);
    } finally {
      if (mounted) setState(() => _choosing = false);
    }
  });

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
    _begin();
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
        suggested: _session.candidates(raw, ref.read(importPlanProvider(widget.serviceType))?.report),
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
      } catch (e) {
        if (mounted && _sameDraft(key)) showToast(context, nameErrorText(l10n, e, name));
        return false;
      }
      if (!(mounted && _sameDraft(key))) return false;
    }
    return true;
  }

  /// Lists the [names] about to be added as 同工, and adds those left
  /// ticked.
  Future<void> _confirmAddAllStaff(List<String> names) async {
    final picked = await showAppSheet<List<String>>(context, builder: (_) => _AddStaffSheet(names: names));
    if (picked != null && mounted) await _addAllStaff(picked);
  }

  Future<void> _addAllStaff(List<String> names) => _during(() async {
    if (!_ready || _busy) return;
    final key = _session.draftKey;
    await _addStaff(names, key);
  });

  /// Asks which of the service's duties [role] of the photo is, once for
  /// every day.
  Future<void> _askDuty(String role) async {
    final key = _session.draftKey;
    final service = ref.read(servicesProvider).value?.byId(widget.serviceType);
    if (service == null) return;
    final arranges = _session.arranges;
    final mine = [
      for (final d in service.duties)
        if (arranges.all || arranges.has(d)) d,
    ];
    final near = [
      for (final d in similarDuties(_draft.rows, service.duties)[role] ?? const <String>[])
        if (mine.contains(d)) d,
    ];
    final answer = await _during(
      () => showAppSheet<_DutyAnswer>(
        context,
        expand: true,
        builder: (_) => _DutySheet(
          role: role,
          service: service.name,
          suggested: near,
          others: [
            for (final d in mine)
              if (!near.contains(d)) d,
          ],
          adds: ref.read(meProvider).value?.editsServiceSettings == true,
        ),
      ),
    );
    if (!mounted || answer == null || !_ready || _busy || !_sameDraft(key)) return;
    _answerDuty(role, answer, service);
  }

  void _answerDuty(String role, _DutyAnswer answer, Service service) {
    final scope = ref.read(churchWritesProvider).scope();
    // Over the preview's button.
    final page = _page.currentContext;
    if (page == null || !page.mounted) return;
    final l10n = L10n.of(page);
    final to = answer.to;
    if (to != null) {
      final answered = _session.answerDuty(role, to);
      showChurchToast(
        scope,
        page,
        switch (to) {
          notImported => l10n.importDutySkipped(answered.days, role),
          _ when to == role => l10n.importOnlyTheseDays(role),
          _ => l10n.importDutyRenamed(answered.days, role, to),
        },
        onUndo: answered.undo,
      );
      return;
    }
    final write = _session.addDuty(role);
    if (write == null) return;
    showChurchToast(scope, page, l10n.importDutyAdded(role, service.name), onUndo: write.undo);
    // Saved in the background; refused, said then.
    unawaited(
      write.done.catchError((Object e) {
        if (mounted && scope.holds) showToast(_page.currentContext ?? context, saveErrorText(l10n, e));
      }),
    );
  }

  /// The one suggestion for a duty, picked on its row: as from the sheet.
  void _pickDuty(String role, String to) {
    final service = ref.read(servicesProvider).value?.byId(widget.serviceType);
    if (service == null || !_ready || _busy) return;
    _holdStill();
    _answerDuty(role, _DutyAnswer(to), service);
  }

  /// The one suggestion for a name, picked on its row: as from the sheet,
  /// and said, since the sheet was never opened.
  void _pickName(String raw, Member member) {
    final l10n = L10n.of(context);
    final page = _page.currentContext;
    if (page == null || !_ready || _busy) return;
    _holdStill();
    final undo = _session.chooseWithUndo(raw, ImportPersonChoice.member(member.uid));
    showChurchToast(
      ref.read(churchWritesProvider).scope(),
      page,
      l10n.importNameChanged(raw, member.name.trim()),
      onUndo: undo,
    );
  }

  /// A name or duty not matched yet with one suggestion: a button that picks
  /// it, the rest of the row asking as ever.
  Widget _suggestionRow(String title, String suggestion, {required VoidCallback onPick, required VoidCallback onTap}) {
    final l10n = L10n.of(context);
    final enabled = _ready && !_busy;
    return ListRow(
      title: title,
      trailing: ConstrainedBox(
        // The rest is the name's.
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.45),
        child: RowButton(
          label: l10n.importPickName(suggestion),
          semanticsLabel: l10n.importPickFor(title, suggestion),
          onPressed: enabled ? onPick : null,
          compact: true,
        ),
      ),
      chevron: true,
      tight: true,
      onTap: enabled ? onTap : null,
    );
  }

  /// Leaving with rows not imported: nothing is asked, they are kept, and
  /// the page gone back to offers to go on.
  void _left() {
    if (widget.shared != null && !_begun) return;
    final draft = _draft;
    if (!draft.hasDraft || draft.write != null || draft.readingSince != null) return;
    final l10n = L10n.of(context);
    final router = GoRouter.of(context);
    final session = _session;
    final type = widget.serviceType;
    showChurchToast(
      ref.read(churchWritesProvider).scope(),
      context,
      l10n.importUnfinished,
      action: (
        label: l10n.importContinue,
        onPressed: () {
          session.resumeNext();
          unawaited(router.push('/rosters/import/$type'));
        },
      ),
    );
  }

  void _showPhotos() => unawaited(
    Navigator.of(
      context,
      rootNavigator: true,
    ).push(MaterialPageRoute<void>(builder: (_) => _PhotoViewer(serviceType: widget.serviceType))),
  );

  bool _openingOriginal = false;

  Future<void> _showOriginal() async {
    if (_openingOriginal) return;
    _openingOriginal = true;
    final l10n = L10n.of(context);
    String? failed;
    try {
      if (!await _session.openOriginal(l10n.originalFile)) failed = l10n.originalFileNoApp;
    } catch (_) {
      // No room for it, or the phone would not.
      failed = l10n.errUnknown;
    } finally {
      _openingOriginal = false;
    }
    final page = _page.currentContext;
    if (failed != null && page != null && page.mounted) showToast(page, failed);
  }

  Future<_ImportEdit?> _edit({
    required String title,
    required List<_ImportField> fields,
    bool colors = false,
    int? color,
    bool removable = false,
    List<String>? people,
    Future<_PickedPeople?> Function(String role, List<String> current)? pickPeople,
  }) async {
    final key = _session.draftKey;
    final result = await _during(
      () => showAppSheet<_ImportEdit>(
        context,
        builder: (_) => _ImportEditor(
          title: title,
          fields: fields,
          colors: colors,
          color: color,
          removable: removable,
          people: people,
          pickPeople: pickPeople,
        ),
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
          // As the sheet wrote it: answers about duties stay answers.
          const JsonEncoder.withIndent('  ').convert(_draft.rows.toJson()),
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
    _session.edit(jsonDecode(result.values.single) as List<dynamic>);
  }

  Future<void> _editDate(int index, ImportRow row) async {
    final key = _session.draftKey;
    final today = ref.read(todayProvider);
    final day = row.trimmedDate;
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

  Future<void> _editDuty(int index, ImportRow row, int? dutyIndex) async {
    final duty = dutyIndex == null ? null : row.duties![dutyIndex];
    if (duty != null && !duty.isObject) return _editJson();
    // Who the row shows: of a blank cell, whoever the day is written with.
    var shown = duty?.names ?? const <String>[];
    // Of those, the ones the day has as arranged once, no 同工 behind them.
    var once = const <String>[];
    final day = row.date;
    if (duty != null && duty.isBlank && day != null) {
      final written = ref
          .read(importPlanProvider(widget.serviceType))
          ?.proposed[Roster.idFor(widget.serviceType, day)]
          ?.after
          .duties
          .where((d) => d.role == duty.role?.trim())
          .firstOrNull;
      shown = written?.people ?? const [];
      once = [
        for (final name in shown)
          if (!written!.uids.containsKey(name) && !written.groups.containsKey(name)) name,
      ];
    }
    final result = await _edit(
      title: dutyIndex == null ? L10n.of(context).addDuty : L10n.of(context).importEditDuty,
      fields: [
        _ImportField(L10n.of(context).importDutyLabel, duty?.role ?? ''),
      ],
      // Not a blank cell's row (照片上空白的服事項目): without it the day
      // would have the duty after all, as the service's.
      removable:
          dutyIndex != null &&
          !(ref.read(importPlanProvider(widget.serviceType))?.blanks[duty?.role?.trim()]?.contains(row.date) ?? false),
      people: [...shown],
      pickPeople: (role, current) => _pickPeople(role, current, row),
    );
    if (result == null) return;
    if (result.remove) {
      _session.removeDuty(index, dutyIndex!);
    } else if (duty == null ||
        row.issues.isNotEmpty ||
        result.values[0].trim() != duty.role?.trim() ||
        !listEquals(result.people, shown)) {
      // Saved as it was opened, nothing is written: putting nobody there
      // would make it 待定, and take off whoever the day has. A row with a
      // mistake is written all the same, which puts it right.
      final key = _session.draftKey;
      // Still arranged once, not a 同工 of that name. Who a name is holds for
      // the whole draft: not one the sheet has too, or someone chose for.
      for (final name in once) {
        if (result.people.contains(name) && !_draft.names.contains(name) && !_draft.people.containsKey(name)) {
          _session.choose(name, const ImportPersonChoice.guest());
        }
      }
      _session.putDuty(index, dutyIndex, role: result.values[0], people: result.people);
      // What the picker settled about the names, once the duty is saved.
      for (final name in result.guests) {
        _session.choose(name, const ImportPersonChoice.guest());
      }
      if (result.newStaff.isNotEmpty) await _during(() => _addStaff(result.newStaff, key));
    }
  }

  /// Opens the picker of a duty for [current] names on [row]'s day, as it
  /// opens for a duty of the roster: who is on it ticked, the church below.
  /// Nothing is written here; what it settled comes back for the editor.
  Future<_PickedPeople?> _pickPeople(String role, List<String> current, ImportRow row) async {
    final l10n = L10n.of(context);
    final staff = ref.read(staffProvider).value ?? Staff.empty;
    final actions = ref.read(rosterActionsProvider);
    final today = ref.read(todayProvider);
    final day = row.trimmedDate ?? today;
    final chosen = _draft.people;
    final uids = <String, String>{};
    for (final name in current) {
      final uid =
          chosen[name]?.uid ?? staff.all.where((m) => m.name.trim() == name.trim()).map((m) => m.uid).firstOrNull;
      if (uid != null) uids[name] = uid;
    }
    final duty = Duty(role: role.trim(), people: current, uids: uids);
    final roster = Roster(type: widget.serviceType, day: day, duties: [duty]);
    final list = PickList(
      roster: roster,
      duty: duty,
      staff: staff,
      order: actions.orderOf(roster),
      // Only the names: nobody is put on a duty's list or off it from here.
      rights: DutyRights(addsStaff: _addsStaff(ref.read(meProvider).value), reorders: true),
      around: actions.servingAroundOf(roster),
      unavailableDays: ref.read(unavailableDaysProvider).value ?? const {},
      guestSuggestions: actions.guestSuggestions(widget.serviceType, duty.role),
    );
    final result = await showAppSheet<PickerResult>(
      context,
      expand: true,
      builder: (_) => PeoplePicker(list: list, day: dayLabel(l10n, day, today), bare: true),
    );
    if (result == null) return null;
    var names = result.people;
    if (result.ranking case final order?) {
      final at = {for (final (i, n) in order.indexed) n: i};
      final listed = [...names.where(at.containsKey)]..sort((a, b) => at[a]!.compareTo(at[b]!));
      names = [...listed, ...names.where((n) => !at.containsKey(n))];
    }
    return _PickedPeople(
      names,
      guests: {...result.guestNames}..removeAll(current),
      newStaff: [...result.newStaff],
    );
  }

  Future<void> _editEvent(int index, ImportRow row, int? eventIndex) async {
    final event = eventIndex == null ? null : row.events![eventIndex];
    if (event != null && !event.isObject) return _editJson();
    final color = event?.rawColor;
    final result = await _edit(
      colors: true,
      title: eventIndex == null ? L10n.of(context).importAddEventAction : L10n.of(context).importEditEvent,
      fields: [_ImportField(L10n.of(context).eventName, event?.name ?? '')],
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

  Future<void> _applyShown(ImportPlan shown) async {
    final l10n = L10n.of(context);
    if (!_ready || _busy || !(shown.canApply || ImportSession.eventsOnly(shown, _ticked))) return;
    final key = _session.draftKey;
    final scope = ref.read(churchWritesProvider).scope();
    // Taken before the roster is written: the ticks as the person saw them.
    final ticked = _ticked;
    // Said, with its 復原, whether or not the page is still there by then.
    final app = Navigator.of(context, rootNavigator: true).context;
    final route = ModalRoute.of(context);
    // The router's too: images shared meanwhile come up over the whole page,
    // which this one's own navigator does not see.
    final router = GoRouter.of(context);
    final page = router.state.pageKey;
    bool here() => mounted && _sameDraft(key) && router.state.pageKey == page && (route?.isCurrent ?? false);
    // On the page's own, above its button; left, on the app's.
    void refused(String text) {
      if (!scope.holds || !app.mounted) return;
      final own = here() ? _page.currentContext : null;
      showToast(own != null && own.mounted ? own : app, text);
    }

    try {
      final applied = await _session.applyShown(shown, ticked);
      if (!scope.holds || !app.mounted) return;
      final days = applied.days, made = applied.eventsMade;
      final done = switch (applied.outcome) {
        ImportOutcome.nothingDone => null,
        ImportOutcome.eventsOnly => l10n.importAppliedEvents(made),
        ImportOutcome.daysOnly => l10n.importApplied(days),
        ImportOutcome.daysAndEvents => l10n.importAppliedBoth(days, made),
      };
      final text = [
        ?done,
        if (applied.eventsFailed.isNotEmpty) l10n.importEventsFailed(applied.eventsFailed.join(l10n.listSeparator)),
      ].join('\n');
      showChurchToast(scope, app, text, onUndo: applied.undo);
      if (!mounted) return;
      if (!here()) {
        // Left under another page: not to be found there as written.
        setState(() => _aside = _draft.load);
        return;
      }
      // 服事表 comes back on this service, at the first day imported.
      ref.read(selectedServiceProvider.notifier).select(widget.serviceType);
      if (shown.rosters.isNotEmpty) {
        final first = shown.rosters.map((r) => r.day).reduce((a, b) => a.isBefore(b) ? a : b);
        ref.read(rosterScrollRequestProvider.notifier).request(widget.serviceType, first);
      }
      if (widget.shared case final shared?) {
        shared.onDone();
      } else {
        Navigator.of(context).pop();
      }
    } on CloudException catch (error) {
      refused(error.code == CloudErrorCode.conflict ? l10n.importConflict : errorText(l10n, error));
    } catch (_) {
      refused(l10n.saveFailed);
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

  /// What to say about why the last photos, file or pasted text gave no rows.
  String? _errorText(ImportDraft draft, L10n l10n) {
    final file = draft.file;
    final office = file != null && (RosterFileKind.of(file)?.isOffice ?? false);
    final failed = file == null ? l10n.photoFailed : l10n.fileFailed;
    return switch (draft.error) {
      FormatException() => l10n.importJsonSyntaxError,
      RosterFileTooBig() => office ? l10n.fileOfficeTooLarge : l10n.filePdfTooLarge,
      CloudException(:final code, :final reason) => switch ((code, reason)) {
        (CloudErrorCode.quotaExceeded, CloudReason.platform) => l10n.photoPlatformOff,
        (CloudErrorCode.quotaExceeded, CloudReason.church) => l10n.photoChurchLimit(
          ref.read(_quotaProvider).value?.limit ?? 30,
        ),
        // The phone checked the size: an Office file refused so has too much in it.
        (_, CloudReason.tooLarge) when office => l10n.fileTooMuch,
        (_, CloudReason.tooLarge) => file == null ? l10n.photoTooLarge : l10n.filePdfTooLarge,
        (_, CloudReason.tooManyPages) => l10n.fileTooManyPages,
        (_, CloudReason.passwordProtected) => l10n.fileLocked,
        (_, CloudReason.unopenable) => l10n.fileUnreadable,
        (_, CloudReason.unparseable) => l10n.importPhotoFormatError,
        (CloudErrorCode.unavailable, CloudReason.offlineReadOnly) => l10n.errOfflineReadOnly,
        // quotaExceeded with no reason is a 429: busy, nothing used up.
        (CloudErrorCode.unavailable || CloudErrorCode.quotaExceeded, _) =>
          office ? l10n.fileOfficeUnavailable : l10n.photoUnavailable,
        _ => failed,
      },
      null => draft.scopeChanged ? l10n.importScopeChanged : null,
      _ => failed,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final current = ref.watch(importSessionProvider(widget.serviceType));
    final key = _session.draftKey;
    if (_shownDraft != null && !identical(_shownDraft, key)) {
      _lastPlan = null;
      _begun = false;
      _aside = null;
      // The old field is removed in this frame; do not notify it mid-build.
      final old = _json;
      _json = TextEditingController();
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
    _shownDraft = key;
    final opensOriginals = ref.watch(originalFilesAvailableProvider).value ?? false;
    final own = widget.shared == null || _begun;
    final draft = own ? current : const ImportDraft();
    final previews = own && _previews(draft);
    final planned = ref.watch(importPlanProvider(widget.serviceType));
    final plan = previews ? planned : null;
    final applying = previews && draft.write != null;
    _ready =
        ref.watch(rosterEditingProvider(widget.serviceType)) &&
        ref.watch(churchOpenProvider) &&
        ref.watch(arrangesProvider(widget.serviceType)).any;
    if (_ready && plan != null && !applying) _lastPlan = plan;
    if (!previews) _lastPlan = null;
    final shown = _ready && !applying ? plan : _lastPlan;
    if (widget.shared != null) {
      ref.read(sharedImportProvider.notifier).held = _begun && (draft.busy || previews || _choosing);
    }
    final preview = shown == null ? null : _preview(shown, draft, l10n);
    // Its own toasts ([_page]) show above the preview's button, not over it.
    return PopScope(
      onPopInvokedWithResult: (popped, _) {
        // Shared images opened first go home instead of popping.
        if (popped || (widget.shared != null && !context.canPop())) _left();
      },
      child: ScaffoldMessenger(
        child: Scaffold(
          key: _page,
          appBar: AppBar(
            leading: widget.shared == null || context.canPop()
                ? null
                : IconButton(
                    tooltip: l10n.goHome,
                    icon: const Icon(Symbols.home_rounded),
                    onPressed: () {
                      _left();
                      context.go('/home');
                    },
                  ),
            title: Text(shown == null ? l10n.photoImport : l10n.importPreview),
            actions: [
              if (shown != null) ...[
                if (draft.photos.isNotEmpty)
                  TextButton(onPressed: applying ? null : _showPhotos, child: Text(l10n.importPhoto)),
                if (draft.original != null && opensOriginals)
                  TextButton(onPressed: applying ? null : _showOriginal, child: Text(l10n.originalFile)),
                IconButton(
                  tooltip: l10n.importJsonEdit,
                  onPressed: _ready && !_busy ? _editJson : null,
                  icon: const Icon(Symbols.code_rounded),
                ),
              ],
            ],
          ),
          body: preview?.list ?? _start(draft, l10n, c, planned),
          bottomNavigationBar: preview?.button,
        ),
      ),
    );
  }

  /// The waiting import on 照片匯入: the days it is for and what is left
  /// to confirm.
  Widget _resumeRow(ImportDraft draft, ImportPlan? plan, L10n l10n, AppColors c) {
    final days = [for (final row in draft.effective.items) ?row.date]..sort((a, b) => a.compareTo(b));
    final format = DateFormat.MMMd();
    final pending = plan == null ? 0 : _toConfirm(draft, plan);
    final about = [
      if (days.isNotEmpty)
        days.first == days.last
            ? format.format(days.first.midnight)
            : l10n.importDateRange(format.format(days.first.midnight), format.format(days.last.midnight)),
      if (pending > 0) l10n.importConfirmFirst(pending),
    ].join(l10n.dotSeparator);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.l),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.m),
        child: Material(
          color: c.surface,
          child: ListRow(
            title: l10n.importContinueLast,
            subtitle: about.isEmpty ? null : about,
            onTap: () => setState(() => _aside = null),
          ),
        ),
      ),
    );
  }

  /// The duties the service lacks that no one has said what to do with.
  List<String> _dutiesToAsk(ImportDraft draft, ImportPlan plan) => [
    for (final role in plan.report.unknownDuties)
      if (!draft.answers.containsKey(role)) role,
  ];

  int _toConfirm(ImportDraft draft, ImportPlan plan) =>
      _dutiesToAsk(draft, plan).length + plan.report.unresolved.length;

  Widget _start(ImportDraft draft, L10n l10n, AppColors c, ImportPlan? planned) {
    final shared = widget.shared;
    final quota = ref.watch(_quotaProvider).value;
    final blocked =
        !_ready ||
        widget.serviceType.isEmpty ||
        _choosing ||
        (quota != null && (!quota.platformOpen || quota.remaining <= 0));
    return ListView(
      padding: const EdgeInsets.all(Space.m),
      children: [
        if (shared == null && !_busy && draft.hasDraft && draft.write == null) _resumeRow(draft, planned, l10n, c),
        if (shared == null)
          BalancedText(l10n.photoIntro, textAlign: TextAlign.start, style: AppText.body)
        else if (!(_busy && _begun))
          _SharedStart(shared: shared, picked: widget.serviceType, onPick: _choosing ? null : shared.onPick),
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
        if (_busy && (shared == null || _begun))
          _Recognizing(photo: draft.photo, file: draft.file, since: draft.readingSince)
        else ...[
          if (shared != null)
            PrimaryButton(
              label: l10n.sharedImportRead,
              onPressed: blocked || _busy ? null : _readShared,
            )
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
            const SizedBox(height: Space.s),
            SecondaryButton(label: l10n.photoPickFile, expand: true, onPressed: blocked ? null : _file),
          ],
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

  /// Under a duty or event the service's settings lack: for an admin, one
  /// tap adds it to them ([text]); for anyone else, what is lacking
  /// ([said]) in grey.
  Widget _repairLine(String text, String said, Future<void> Function() write) {
    final c = AppColors.of(context);
    if (ref.watch(meProvider).value?.editsServiceSettings != true) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.s),
        child: Text(said, style: AppText.footnote.copyWith(color: c.secondaryLabel)),
      );
    }
    return _actionLine(Symbols.add_circle_rounded, text, _ready && !_busy ? () => _repair(write) : null);
  }

  /// A thing to do about the row above, in the accent color.
  Widget _actionLine(IconData icon, String text, VoidCallback? onTap) {
    final c = AppColors.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: Space.minTap(Theme.of(context).platform)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.s),
          child: Row(
            children: [
              Icon(icon, size: 20, color: c.accent),
              const SizedBox(width: Space.s),
              Expanded(
                child: Text(text, style: AppText.subheadline.copyWith(color: c.accent)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Who is on a duty of the photo: nobody yet, or the names; null: its
  /// people are not a list, a mistake to fix.
  String _peopleText(List<Object?>? people, L10n l10n) => people == null
      ? l10n.importPeopleArrayHint
      : people.every((p) => p is String && isNobodyWord(p))
      ? l10n.nobodyYet
      : people.join(l10n.listSeparator);

  /// The colour an input row's 特別活動 shows: as saved when [kept] and
  /// saved on the day, else what the photo says (`null` a 每週主題, any
  /// other non-colour a mistake to fix).
  Object? _eventColor(ImportRowEvent event, Roster? saved, bool kept) {
    if (!event.isObject) return false;
    final name = event.name;
    if (kept && name != null) {
      final old = saved?.events.where((e) => e.name == name.trim()).firstOrNull;
      if (old != null) return old.color;
    }
    return event.rawColor;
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

  /// A row ticked by a circle of its own: [lead] apart from the rest, which
  /// [onTap] opens.
  Widget _tickRow({
    Widget? lead,
    required String title,
    Widget? tag,
    List<(String, Color)> lines = const [],
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    final c = AppColors.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsetsDirectional.only(end: Space.m),
          child: Row(
            children: [
              lead ?? const SizedBox(width: Space.m),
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
                          Text(title, style: AppText.body.copyWith(color: c.label)),
                          ?tag,
                        ],
                      ),
                      for (final (line, color) in lines)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(line, style: AppText.subheadline.copyWith(color: color)),
                        ),
                    ],
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }

  /// The day's change as the photo says, when it has one.
  List<ImportDiffRow> _diffOf(Day? day, ImportPlan plan) {
    final change = day == null ? null : plan.proposed[Roster.idFor(widget.serviceType, day)];
    return change == null ? const [] : importDiffRows(change.before, change.after);
  }

  /// Duties the photo would take people off, above the days: each the same
  /// tick as in its day.
  Widget _replaced(ImportPlan plan, ImportDraft draft, L10n l10n) {
    final c = AppColors.of(context);
    final days = <Day>{
      for (final (i, row) in draft.effective.items.indexed)
        if (row.date case final day? when plan.report.errors[i + 1] == null) day,
    };
    final replaced = [
      for (final day in days)
        if (plan.offDays[day]?.applied ?? true)
          for (final row in _diffOf(day, plan))
            if (row.replaces) (day, row),
    ];
    if (replaced.isEmpty) return const SizedBox.shrink();
    final enabled = _ready && !_busy;
    return ListSection(
      header: l10n.importReplaces,
      children: [
        for (final (day, row) in replaced)
          () {
            final kept = draft.kept.contains(row.item);
            void toggle() => _session.setKept([row.item], kept: !kept);
            return _tickRow(
              lead: _tick(on: !kept, label: l10n.importKeepToggleLabel(row.item.name), onTap: enabled ? toggle : null),
              title: l10n.importChangeDuty(row.item.name, _names(row.oldDuty, l10n), _names(row.newDuty, l10n)),
              lines: [(dayLabel(l10n, day, ref.read(todayProvider)), c.secondaryLabel)],
              onTap: enabled ? toggle : null,
            );
          }(),
      ],
    );
  }

  String _names(Duty? duty, L10n l10n) =>
      duty == null || duty.people.isEmpty ? l10n.nobodyYet : duty.people.join(l10n.listSeparator);

  /// What was settled by itself or by the person, closed until asked for:
  /// each open to change.
  Widget _matched(ImportPlan plan, ImportDraft draft, L10n l10n) {
    final c = AppColors.of(context);
    final enabled = _ready && !_busy;
    final read = {
      for (final row in draft.rows.items)
        for (final d in row.read) d.role,
    };
    final rows = [
      for (final MapEntry(key: from, value: to) in draft.answers.entries)
        if (read.contains(from) && to != notImported)
          (to, from == to ? l10n.importOnlyTheseNote : l10n.importFromPhoto(from), () => _askDuty(from)),
      for (final MapEntry(key: name, value: member) in <MapEntry<String, Member>>[
        ...plan.report.guessed.entries,
        ...plan.report.chosen.entries,
      ])
        (
          member.name,
          draft.added.contains(name)
              ? l10n.importAddedStaff
              : member.name.trim() == name
              ? null
              : l10n.importFromPhoto(name),
          () => _resolveName(name),
        ),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return ListSection(
      children: [
        Semantics(
          expanded: _matchedOpen,
          child: ListRow(
            title: l10n.importNamesMatched,
            value: l10n.importMatchedCount(rows.length),
            trailing: Icon(
              _matchedOpen ? Symbols.expand_less_rounded : Symbols.expand_more_rounded,
              color: c.tertiaryLabel,
            ),
            chevron: false,
            onTap: () => setState(() => _matchedOpen = !_matchedOpen),
          ),
        ),
        if (_matchedOpen)
          for (final (title, subtitle, change) in rows)
            ListRow(title: title, subtitle: subtitle, onTap: enabled ? change : null),
      ],
    );
  }

  /// 照片上空白的服事項目: one row a duty, with what its blank days come to,
  /// opened to tick those to schedule.
  Widget _blanks(ImportPlan plan, L10n l10n) {
    if (plan.blanks.isEmpty) return const SizedBox.shrink();
    return ListSection(
      header: l10n.importBlankHeader,
      children: [
        for (final MapEntry(key: role, value: days) in plan.blanks.entries)
          () {
            final off = [
              for (final day in days)
                if (plan.notScheduled.contains(ImportItem(day, ImportItemKind.duty, role))) day,
            ];
            final scheduled = days.length - off.length;
            return ListRow(
              title: role,
              subtitle: scheduled == 0
                  ? l10n.importBlankNone(days.length)
                  : off.isEmpty
                  ? l10n.importBlankAll(days.length)
                  : l10n.importBlankSome(scheduled, off.length),
              onTap: _ready && !_busy ? () => _pickBlankDays(role, days, days.toSet().difference(off.toSet())) : null,
            );
          }(),
      ],
    );
  }

  Future<void> _pickBlankDays(String role, List<Day> days, Set<Day> scheduled) async {
    final key = _session.draftKey;
    final today = ref.read(todayProvider);
    final picked = await _during(
      () => showAppSheet<Set<Day>>(
        context,
        expand: days.length > 6,
        builder: (context) => _BlankSheet(
          role: role,
          days: {for (final day in days) day: dayLabel(L10n.of(context), day, today)},
          scheduled: scheduled,
        ),
      ),
    );
    if (picked == null || !(mounted && _sameDraft(key) && _ready)) return;
    _session.schedule(role, picked, of: days);
  }

  /// The sheet's duties answered 不匯入, each open to another answer.
  Widget _notImported(ImportDraft draft, L10n l10n) {
    final read = {
      for (final row in draft.rows.items)
        for (final d in row.read) d.role,
    };
    final roles = [
      for (final MapEntry(key: from, value: to) in draft.answers.entries)
        if (to == notImported && read.contains(from)) from,
    ];
    if (roles.isEmpty) return const SizedBox.shrink();
    return ListSection(
      header: l10n.importDutiesSkipped,
      children: [
        for (final role in roles) ListRow(title: role, onTap: _ready && !_busy ? () => _askDuty(role) : null),
      ],
    );
  }

  /// Every row of the sheet, one line each: its date and what it comes to.
  /// Opened: its date, its duties and 特別活動, each ticked when it changes
  /// something and opened to edit. A day with no meeting, or moved, is left
  /// alone until the person says so.
  Widget _days(ImportPlan plan, ImportDraft draft, L10n l10n) {
    final rows = draft.effective.items;
    if (!rows.any((r) => r.isObject)) return const SizedBox.shrink();
    return ListSection(
      header: l10n.importChangesHeader,
      children: [
        for (final (i, row) in rows.indexed)
          if (row.isObject) ..._day(i, row, plan, draft.kept, l10n),
      ],
    );
  }

  List<Widget> _day(int index, ImportRow row, ImportPlan plan, Set<ImportItem> keep, L10n l10n) {
    final c = AppColors.of(context);
    final today = ref.read(todayProvider);
    final issues = plan.report.errors[index + 1] ?? const <ImportIssue>[];
    final day = row.date;
    final off = day == null || issues.isNotEmpty ? null : plan.offDays[day];
    final skipped = off != null && !off.applied;
    final diff = issues.isEmpty ? _diffOf(day, plan) : const <ImportDiffRow>[];
    // A new day's duties nobody is on and the sheet does not have are not
    // counted: they are not listed.
    final written = {for (final d in row.duties ?? const <ImportRowDuty>[]) d.role?.trim()};
    final listed = [
      for (final r in diff)
        if (r.kind != ImportDiffKind.add || r.item.kind != ImportItemKind.duty || written.contains(r.item.name)) r,
    ];
    final summary = importDaySummary(listed, keep);
    final open = _open[index] ?? issues.isNotEmpty;
    final enabled = _ready && !_busy;
    // By the lines shown: an empty duty of a new day has none to tick.
    final on = !skipped && (listed.isEmpty ? diff : listed).any((r) => !keep.contains(r.item));
    final label = day == null ? l10n.importNoDay : dayLabel(l10n, day, today);
    final warn = EventColors.of(context, 1).fg;
    final grey = c.secondaryLabel;
    final filled = !skipped && summary.filled > 0
        ? l10n.importSummaryReplace(summary.filledRoles.join(l10n.listSeparator))
        : null;
    final List<(String, Color)> lines;
    if (issues.isNotEmpty) {
      lines = [
        (l10n.importFixFirst({for (final issue in issues) _placeOf(issue)}.length), c.destructive),
      ];
    } else if (day != null && day.isBefore(today)) {
      lines = [(l10n.importPastDays, grey)];
    } else if (skipped) {
      lines = [
        (
          off.movedTo != null
              ? l10n.importOffMovedRow(DateFormat.MMMd().format(off.movedTo!.midnight))
              : l10n.noServiceDay,
          grey,
        ),
        (l10n.importOffRead(off.nameCount), grey),
      ];
    } else if (diff.isEmpty) {
      lines = [(l10n.importNoChange, grey)];
    } else if (summary.isEmpty) {
      lines = [(l10n.importKeepOriginal, grey)];
    } else {
      final parts = [
        if (summary.added > 0) l10n.importSummaryAdd(summary.added),
        if (summary.changed > 0) l10n.importSummaryChange(summary.changed),
        if (summary.dropped > 0) l10n.importSummaryDrop(summary.dropped),
        ?filled,
      ];
      lines = [(parts.join(l10n.dotSeparator), filled != null ? warn : grey)];
    }
    void toggleTick() {
      if (skipped) {
        _session.setApplyOff(day!, apply: true);
      } else if (off != null) {
        _session.setApplyOff(day!, apply: false);
      } else {
        on ? _session.setKept([for (final r in diff) r.item], kept: true) : _session.tickDay(day!);
      }
    }

    final header = _tickRow(
      lead: diff.isEmpty && !skipped ? null : _tick(on: on, label: label, onTap: enabled ? toggleTick : null),
      title: label,
      tag: off == null
          ? null
          : off.movedTo != null
          ? Tag.event(context, l10n.movedTo(dayLabel(l10n, off.movedTo!, today)), null)
          : Tag.event(context, l10n.noService, null),
      lines: lines,
      trailing: Icon(open ? Symbols.expand_less_rounded : Symbols.expand_more_rounded, color: c.tertiaryLabel),
      onTap: () => setState(() => _open[index] = !open),
    );
    return [
      KeyedSubtree(
        key: _rowKey(index),
        child: Semantics(expanded: open, child: header),
      ),
      if (open && skipped)
        for (final duty in off.read)
          ListRow(
            title: duty.role,
            value: duty.names.isEmpty ? l10n.nobodyYet : duty.names.join(l10n.listSeparator),
            chevron: false,
          )
      else if (open)
        ..._dayItems(index, row, plan, diff, listed, keep, l10n),
    ];
  }

  List<Widget> _dayItems(
    int index,
    ImportRow row,
    ImportPlan plan,
    List<ImportDiffRow> diff,
    List<ImportDiffRow> listed,
    Set<ImportItem> keep,
    L10n l10n,
  ) {
    final c = AppColors.of(context);
    final issues = plan.report.errors[index + 1] ?? const <ImportIssue>[];
    final enabled = _ready && !_busy;
    final serviceName = ref.watch(servicesProvider).value?.byId(widget.serviceType)?.name ?? '';
    final warn = EventColors.of(context, 1).fg;
    final grey = c.secondaryLabel;
    String? wrong(String place) {
      final texts = [
        for (final issue in issues)
          if (_placeOf(issue) == place) importIssueText(l10n, issue),
      ];
      return texts.isEmpty ? null : texts.join('\n');
    }

    // A 特別活動 with none is a 每週主題.
    String colorName(int? color) => color == null ? l10n.eventTheme : eventColorName(l10n, color);
    ImportDiffRow? of(ImportItemKind kind, String? name) =>
        listed.where((r) => r.item.kind == kind && r.item.name == name?.trim()).firstOrNull;

    // One line of the day: its circle only when the photo changes it.
    Widget item(ImportDiffRow? change, String title, List<(String, Color)> lines, VoidCallback? edit, {Widget? tag}) {
      final kept = change != null && keep.contains(change.item);
      final toggle = change == null || !enabled ? null : () => _session.setKept([change.item], kept: !kept);
      return _tickRow(
        lead: change == null
            ? const SizedBox(width: 48)
            : _tick(on: !kept, label: l10n.importKeepToggleLabel(change.item.name), onTap: toggle),
        title: title,
        tag: tag,
        lines: lines,
        trailing: edit == null ? null : Icon(Symbols.chevron_right_rounded, color: c.tertiaryLabel),
        onTap: enabled ? edit ?? toggle : null,
      );
    }

    List<(String, Color)> dutyLines(ImportDiffRow change) {
      final old = change.oldDuty;
      if (keep.contains(change.item)) {
        return [
          ([_names(old, l10n), l10n.importKeepOriginal].join(l10n.dotSeparator), grey),
        ];
      }
      return change.replaces
          ? [(l10n.importChangedColor(_names(old, l10n), _names(change.newDuty, l10n)), warn)]
          : [(_names(change.newDuty, l10n), grey)];
    }

    List<(String, Color)> eventLines(ImportDiffRow change) {
      final old = change.oldEvent;
      final now = change.newEvent;
      if (keep.contains(change.item)) {
        return [
          ([if (old != null) colorName(old.color), l10n.importKeepOriginal].join(l10n.dotSeparator), grey),
        ];
      }
      if (now == null) return [(l10n.importRemoveEvent(change.item.name), grey)];
      return [
        (
          old == null ? colorName(now.color) : l10n.importChangedColor(colorName(old.color), colorName(now.color)),
          grey,
        ),
      ];
    }

    final duties = [...(row.duties ?? const <ImportRowDuty>[]).indexed];
    // Those whose people would be replaced first.
    bool replaces((int, ImportRowDuty) d) => of(ImportItemKind.duty, d.$2.role)?.replaces ?? false;
    final ordered = [...duties.where(replaces), ...duties.where((d) => !replaces(d))];
    final events = [...(row.events ?? const <ImportRowEvent>[]).indexed];
    final named = {
      for (final (_, d) in duties) (ImportItemKind.duty, d.role?.trim()),
      for (final (_, e) in events) (ImportItemKind.event, e.name?.trim()),
    };
    // What the day changes that the sheet does not name.
    final others = [
      for (final r in listed)
        if (!named.contains((r.item.kind, r.item.name))) r,
    ];
    // A row to fix is not the one planned for its date (a date read twice).
    final change = row.date == null || issues.isNotEmpty
        ? null
        : plan.proposed[Roster.idFor(widget.serviceType, row.date!)];
    final saved = change?.before;
    // As the day is written, whole names; the photo's words where it is not.
    List<Object?>? peopleOf(ImportRowDuty duty) => duty.people == null
        ? null
        : change?.after.duties.where((d) => d.role == duty.role?.trim()).firstOrNull?.people ?? duty.people;
    return [
      if (wrong('row') case final text?) _jsonFixRow(text, l10n),
      ListRow(
        title: l10n.importDateLabel,
        subtitle: switch (issues.where((i) => _placeOf(i) == 'date').firstOrNull?.code) {
          ImportIssueCode.date => l10n.importDateMissing,
          ImportIssueCode.duplicateDate => l10n.importIssueDuplicateDate,
          _ => row.rawDate is String ? row.rawDate! as String : l10n.importDateMissing,
        },
        subtitleAlert: wrong('date') != null,
        onTap: enabled ? () => _editDate(index, row) : null,
      ),
      for (final (i, duty) in ordered)
        // A blank one the day is written without: nothing to tick here.
        if (issues.isEmpty &&
            row.date != null &&
            plan.notScheduled.contains(ImportItem(row.date!, ImportItemKind.duty, duty.role?.trim() ?? '')))
          item(null, duty.role!, [(l10n.importBlankOff, grey)], () => _editDuty(index, row, i))
        else
          item(
            of(ImportItemKind.duty, duty.role),
            duty.role ?? l10n.importFixDuty,
            switch ((wrong('duty/${i + 1}'), of(ImportItemKind.duty, duty.role))) {
              (final String text, _) => [(text, c.destructive)],
              (null, final ImportDiffRow change) => dutyLines(change),
              _ => [(_peopleText(peopleOf(duty), l10n), grey)],
            },
            () => _editDuty(index, row, i),
          ),
      for (final change in others)
        if (change.item.kind == ImportItemKind.duty) item(change, change.item.name, dutyLines(change), null),
      ListRow(
        title: l10n.addDuty,
        leading: const Icon(Symbols.add_rounded),
        onTap: enabled ? () => _editDuty(index, row, null) : null,
      ),
      for (final (i, event) in events) ...[
        item(
          of(ImportItemKind.event, event.name),
          event.name ?? l10n.importFixEvent,
          switch ((wrong('event/${i + 1}'), of(ImportItemKind.event, event.name))) {
            (final String text, _) => [(text, c.destructive)],
            (null, final ImportDiffRow change) => eventLines(change),
            _ => const [],
          },
          () => _editEvent(index, row, i),
          tag: switch (_eventColor(
            event,
            saved,
            keep.any((k) => k.day == row.date && k.kind == ImportItemKind.event && k.name == event.name?.trim()),
          )) {
            final int color when color >= 0 && color < EventColors.count => Tag.event(context, ' ', color),
            // A 每週主題.
            null => Tag.event(context, ' ', null),
            _ => null,
          },
        ),
        if (plan.report.unknownEvents.where((e) => e.name == event.name?.trim()).firstOrNull case final unknown?)
          _repairLine(
            l10n.importAddCommonEvent(unknown.name, serviceName),
            l10n.importNotCommonEvent(unknown.name),
            () => _session.addCommonEvent(unknown),
          ),
      ],
      for (final change in others)
        if (change.item.kind == ImportItemKind.event) item(change, change.item.name, eventLines(change), null),
      ListRow(
        title: l10n.importAddEventAction,
        leading: const Icon(Symbols.add_rounded),
        onTap: enabled ? () => _editEvent(index, row, null) : null,
      ),
    ];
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

  /// The preview's list, and the button under it: apart, so that a toast
  /// shows above the button.
  ({Widget list, Widget button}) _preview(ImportPlan plan, ImportDraft draft, L10n l10n) {
    final c = AppColors.of(context);
    final report = plan.report;
    final editsSettings = ref.watch(meProvider).value?.editsServiceSettings ?? false;
    // Names on the sheet nobody in the church has, nor could be: added at
    // once, the first time a church's rosters come in.
    final staff = ref.watch(staffProvider).value ?? Staff.empty;
    final newStaff = _addsStaff(ref.watch(meProvider).value)
        ? [
            for (final MapEntry(key: name, value: candidates) in report.unresolved.entries)
              if (candidates.isEmpty && !staff.hasName(name)) name,
          ]
        : const <String>[];
    final duties = _dutiesToAsk(draft, plan);
    final arranges = _session.arranges;
    // The one near name of [role], when it is one this person may pick.
    String? onlyNear(String role) {
      final near = report.similar[role];
      return near != null && near.length == 1 && (arranges.all || arranges.has(near.single)) ? near.single : null;
    }

    final toConfirm = _toConfirm(draft, plan);
    final toFix = {
      for (final MapEntry(key: row, value: issues) in report.errors.entries)
        for (final issue in issues) (row, _placeOf(issue)),
    }.length;
    final events = ref.watch(importEventsProvider(widget.serviceType));
    final eventsTicked = events.where((e) => e.checked).length;
    final eventsOnly = ImportSession.eventsOnly(plan, _ticked);
    return (
      // Said while it is applied: the page stays, faded, until it closes.
      list: AnimatedOpacity(
        opacity: draft.write != null ? 0.4 : 1,
        duration: const Duration(milliseconds: 200),
        child: IgnorePointer(
          ignoring: draft.write != null,
          child: AbsorbPointer(
            absorbing: _settling != null,
            child: ListView(
              controller: _scroll,
              // The 活動 are last: built too, so the way to them is one scroll.
              scrollCacheExtent: events.isEmpty ? null : const ScrollCacheExtent.pixels(100000),
              padding: const EdgeInsets.only(bottom: Space.xl),
              children: [
                if (events.isNotEmpty) _eventsHint(events.length, l10n),
                if (draft.rows.isEmpty) EmptyState(message: l10n.importNothing),
                for (final (i, row) in draft.effective.items.indexed)
                  if (!row.isObject)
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
                // What is asked first, once for every day it is on.
                if (duties.isNotEmpty)
                  ListSection(
                    header: l10n.importDutiesNoMatch,
                    children: [
                      for (final role in duties)
                        if (onlyNear(role) case final near?)
                          _suggestionRow(
                            role,
                            near,
                            onPick: () => _pickDuty(role, near),
                            onTap: () => _askDuty(role),
                          )
                        else
                          ListRow(
                            title: role,
                            value: report.similar[role] == null ? l10n.importNoCandidate : null,
                            subtitle: switch (report.similar[role]) {
                              final near? => l10n.importCandidates(near.join(l10n.listSeparator)),
                              null => null,
                            },
                            onTap: _ready && !_busy ? () => _askDuty(role) : null,
                          ),
                    ],
                  ),
                if (report.unresolved.isNotEmpty)
                  ListSection(
                    header: l10n.importNamesNoMatch,
                    children: [
                      for (final MapEntry(key: name, value: candidates) in report.unresolved.entries)
                        if (candidates.length == 1)
                          _suggestionRow(
                            name,
                            candidates.single.name.trim(),
                            onPick: () => _pickName(name, candidates.single),
                            onTap: () => _resolveName(name),
                          )
                        else
                          ListRow(
                            title: name,
                            value: candidates.isEmpty ? l10n.importNoCandidate : null,
                            subtitle: candidates.isEmpty
                                ? null
                                : l10n.importCandidates(candidates.map((m) => m.name).join(l10n.listSeparator)),
                            onTap: _ready && !_busy ? () => _resolveName(name) : null,
                          ),
                    ],
                  ),
                if (newStaff.length > 1)
                  ListSection(
                    children: [
                      ListRow(
                        title: l10n.importAddAllStaff,
                        leading: const Icon(Symbols.group_add_rounded),
                        tinted: true,
                        chevron: false,
                        onTap: _ready && !_busy ? () => _confirmAddAllStaff(newStaff) : null,
                      ),
                    ],
                  ),
                _blanks(plan, l10n),
                _replaced(plan, draft, l10n),
                _matched(plan, draft, l10n),
                _notImported(draft, l10n),
                // Arranged for this once, who are no 同工: just the name,
                // open to change.
                if (report.guests.isNotEmpty)
                  ListSection(
                    header: l10n.importGuestsHeader,
                    children: [
                      for (final name in report.guests)
                        ListRow(title: name, onTap: _ready && !_busy ? () => _resolveName(name) : null),
                    ],
                  ),
                // What the service's settings lack is offered under the event
                // it is for; those who cannot change them are told so.
                if (!editsSettings && report.unknownEvents.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(Space.m, Space.m, Space.m, 0),
                    child: Text(
                      l10n.importNoSettingsChange,
                      style: AppText.footnote.copyWith(color: c.secondaryLabel),
                    ),
                  ),
                _days(plan, draft, l10n),
                if (events.isNotEmpty)
                  KeyedSubtree(
                    key: _eventsKey,
                    child: ListSection(
                      header: l10n.importEventsHeader(eventsTicked),
                      children: [for (final row in events) _eventRow(row, l10n)],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      button: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(Space.m),
          child: PrimaryButton(
            // Waiting on something: says so, not only greyed out.
            label: toFix > 0
                ? l10n.importFixFirst(toFix)
                : toConfirm > 0
                ? l10n.importConfirmFirst(toConfirm)
                : eventsTicked == 0
                ? l10n.importApplyDays(plan.rosters.length)
                : eventsOnly
                ? l10n.importApplyEvents(eventsTicked)
                : l10n.importApplyBoth(plan.rosters.length, eventsTicked),
            busy: _busy || draft.write != null,
            // With things to fix it is the way to them, one after another.
            onPressed: toFix > 0
                ? () => _fixNext([
                    for (final MapEntry(key: row, value: issues) in report.errors.entries)
                      if (row >= 1 && issues.isNotEmpty) row,
                  ])
                // What waits for an answer is at the top.
                : toConfirm > 0
                ? () => _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut)
                : _ready && (plan.canApply || eventsOnly)
                ? () => _apply(plan)
                : null,
          ),
        ),
      ),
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
  const _ImportEdit(
    this.values, {
    this.color,
    this.remove = false,
    this.people = const [],
    this.guests = const {},
    this.newStaff = const [],
  });
  final List<String> values;
  final int? color;
  final bool remove;

  /// A duty's names, as picked.
  final List<String> people;

  /// Of [people], those newly arranged for this once; and those typed as
  /// 新增同工, to add.
  final Set<String> guests;
  final List<String> newStaff;
}

/// What the duty picker settled for a duty's names.
class _PickedPeople {
  const _PickedPeople(this.names, {this.guests = const {}, this.newStaff = const []});
  final List<String> names;
  final Set<String> guests;
  final List<String> newStaff;
}

class _ImportEditor extends StatefulWidget {
  const _ImportEditor({
    required this.title,
    required this.fields,
    this.colors = false,
    this.color,
    this.removable = false,
    this.people,
    this.pickPeople,
  });
  final String title;
  final List<_ImportField> fields;

  /// A duty's names, under its name as one row opening the picker: null,
  /// no such row.
  final List<String>? people;
  final Future<_PickedPeople?> Function(String role, List<String> current)? pickPeople;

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
  late List<String> _people = [...?widget.people];
  final _guests = <String>{};
  final _newStaff = <String>[];

  Future<void> _pick() async {
    final picked = await widget.pickPeople!(_controllers.first.text, _people);
    if (picked == null || !mounted) return;
    setState(() {
      _people = picked.names;
      _guests.addAll(picked.guests);
      _newStaff.addAll(picked.newStaff.where((n) => !_newStaff.contains(n)));
    });
  }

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
          !listEquals(_people, widget.people ?? const []) ||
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
                            _ImportEdit(
                              [for (final controller in _controllers) controller.text],
                              color: _color,
                              people: _people,
                              guests: {..._guests.where(_people.contains)},
                              newStaff: [..._newStaff.where(_people.contains)],
                            ),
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
                      if (widget.people != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: Space.m),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(Radii.m),
                            onTap: widget.pickPeople == null ? null : _pick,
                            child: InputDecorator(
                              isEmpty: _people.isEmpty,
                              decoration: InputDecoration(
                                labelText: l10n.importPeopleLines,
                                suffixIcon: const Icon(Symbols.chevron_right_rounded),
                              ),
                              child: Text(_people.join(l10n.listSeparator)),
                            ),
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
    int byName(Member a, Member b) => compareNames(a.name, b.name);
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
    // A typed name someone has is them, listed above: not for the whole
    // sheet's 「X」 to lose its link to them.
    final once = typed.isEmpty || nameIsFree
        ? ListRow(
            title: l10n.pickerOnce(name),
            subtitle: l10n.importOnceDetail,
            leading: const Icon(Symbols.add_rounded),
            chevron: false,
            onTap: () => Navigator.pop(context, _Once(name)),
          )
        : null;
    final adding = [
      ?once,
      if (widget.addsStaff && nameIsFree)
        ListRow(
          title: l10n.pickerAddStaff(name),
          subtitle: l10n.pickerAddStaffDetail,
          leading: const Icon(Symbols.person_add_rounded),
          // Done at once: nothing further to open.
          chevron: false,
          onTap: () => Navigator.pop(context, _Staff(name)),
        ),
    ];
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
              if (typed.isNotEmpty) ...[
                for (final m in found) member(m),
                const SizedBox(height: Space.l),
                ...adding,
              ] else ...[
                if (widget.suggested.isNotEmpty) ...[
                  SectionHeader(l10n.pickerServes),
                  for (final m in widget.suggested) member(m, email: true),
                ],
                // Not a 同工 at all: before the whole church.
                ...adding,
                if (others.isNotEmpty) ...[
                  SectionHeader(widget.suggested.isEmpty ? l10n.pickerEveryone : l10n.pickerOthers),
                  for (final m in others) member(m),
                ],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// The names to be added as 同工, each to be left out before they are.
class _AddStaffSheet extends StatefulWidget {
  const _AddStaffSheet({required this.names});
  final List<String> names;

  @override
  State<_AddStaffSheet> createState() => _AddStaffSheetState();
}

class _AddStaffSheetState extends State<_AddStaffSheet> {
  final _out = <String>{};

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final picked = [
      for (final name in widget.names)
        if (!_out.contains(name)) name,
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetBar(
          title: l10n.importAddStaffTitle(picked.length),
          actions: [
            SecondaryButton(label: l10n.add, onPressed: picked.isEmpty ? null : () => Navigator.pop(context, picked)),
          ],
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: Space.l),
            children: [
              for (final name in widget.names)
                Semantics(
                  checked: !_out.contains(name),
                  child: ListRow(
                    title: name,
                    leading: Icon(
                      _out.contains(name) ? Symbols.radio_button_unchecked_rounded : Symbols.check_circle_rounded,
                      fill: _out.contains(name) ? 0 : 1,
                      color: _out.contains(name) ? c.tertiaryLabel : c.accent,
                    ),
                    chevron: false,
                    onTap: () => setState(() => _out.contains(name) ? _out.remove(name) : _out.add(name)),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The days the sheet leaves [role] blank, those to schedule ticked. 完成
/// gives them back.
class _BlankSheet extends StatefulWidget {
  const _BlankSheet({required this.role, required this.days, required this.scheduled});

  final String role;

  /// Each day with how it is written.
  final Map<Day, String> days;
  final Set<Day> scheduled;

  @override
  State<_BlankSheet> createState() => _BlankSheetState();
}

class _BlankSheetState extends State<_BlankSheet> {
  late final _on = {...widget.scheduled};

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    return UnsavedChanges(
      changed: () => !setEquals(_on, widget.scheduled),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetBar(
            title: l10n.importBlankDays(widget.role),
            actions: [SecondaryButton(label: l10n.done, onPressed: () => Navigator.pop(context, _on))],
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.only(bottom: Space.l),
              children: [
                ListSection(
                  header: l10n.importBlankHint(widget.role),
                  children: [
                    for (final MapEntry(key: day, value: label) in widget.days.entries)
                      Semantics(
                        checked: _on.contains(day),
                        child: ListRow(
                          title: label,
                          subtitle: _on.contains(day) ? l10n.nobodyYet : l10n.importBlankOff,
                          leading: Icon(
                            _on.contains(day) ? Symbols.check_circle_rounded : Symbols.radio_button_unchecked_rounded,
                            fill: _on.contains(day) ? 1 : 0,
                            color: _on.contains(day) ? c.accent : c.tertiaryLabel,
                          ),
                          chevron: false,
                          onTap: () => setState(() => _on.contains(day) ? _on.remove(day) : _on.add(day)),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// How a duty the service lacks was answered: [to] one of its duties, or
/// its own name, only on these days; null, added to the service.
class _DutyAnswer {
  const _DutyAnswer(this.to);
  final String? to;
}

class _DutySheet extends StatelessWidget {
  const _DutySheet({
    required this.role,
    required this.service,
    required this.suggested,
    required this.others,
    required this.adds,
  });
  final String role;
  final String service;
  final List<String> suggested;
  final List<String> others;

  /// May add it to the service's duties.
  final bool adds;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    Widget duty(String name) => ListRow(
      title: name,
      chevron: false,
      onTap: () => Navigator.pop(context, _DutyAnswer(name)),
    );
    return Column(
      children: [
        SheetBar(title: l10n.importWhichDuty(role), actions: const []),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: Space.xl),
            children: [
              if (suggested.isNotEmpty) ...[
                SectionHeader(l10n.pickerServes),
                for (final d in suggested) duty(d),
              ],
              if (others.isNotEmpty) ...[
                SectionHeader(suggested.isEmpty ? l10n.importDutyLabel : l10n.importOtherDuties),
                for (final d in others) duty(d),
              ],
              const SizedBox(height: Space.m),
              if (adds)
                ListRow(
                  title: l10n.importAddConfiguredDuty(role, service),
                  leading: const Icon(Symbols.add_circle_rounded),
                  chevron: false,
                  onTap: () => Navigator.pop(context, const _DutyAnswer(null)),
                ),
              ListRow(
                title: l10n.importOnlyTheseDays(role),
                leading: const Icon(Symbols.add_rounded),
                chevron: false,
                onTap: () => Navigator.pop(context, _DutyAnswer(role)),
              ),
              ListRow(
                title: l10n.importSkipDuty(role),
                leading: const Icon(Symbols.block_rounded),
                chevron: false,
                onTap: () => Navigator.pop(context, const _DutyAnswer(notImported)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The photos read, each whole, to be zoomed into. Gone with the draft.
class _PhotoViewer extends ConsumerWidget {
  const _PhotoViewer({required this.serviceType});
  final String serviceType;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photos = ref.watch(importSessionProvider(serviceType).select((d) => d.photos));
    if (photos.isEmpty) {
      // Another account or church: not theirs to see.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted && ModalRoute.of(context)?.isCurrent == true) Navigator.of(context).pop();
      });
    }
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(L10n.of(context).importPhoto),
      ),
      body: PhotoZoom(
        child: Column(
          children: [
            for (final photo in photos)
              Expanded(
                child: Image.memory(
                  photo,
                  width: double.infinity,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A roster's file: its icon over its whole name.
class _FileName extends StatelessWidget {
  const _FileName(this.name);

  final String name;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(
        RosterFileKind.of(name) == RosterFileKind.pdf ? Symbols.picture_as_pdf_rounded : Symbols.description_rounded,
        size: 48,
        color: AppColors.of(context).secondaryLabel,
      ),
      const SizedBox(height: Space.s),
      Text(name, textAlign: TextAlign.center, style: AppText.body),
    ],
  );
}

/// The shared images or file, what was left out, and which service's roster
/// they are.
class _SharedStart extends StatelessWidget {
  const _SharedStart({required this.shared, required this.picked, required this.onPick});

  final SharedIntake shared;
  final String picked;
  final ValueChanged<String>? onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final batch = shared.batch;
    final onPick = this.onPick;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (batch.file case final file?)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.xl),
            decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(Radii.m)),
            child: _FileName(file.name),
          )
        else ...[
          Text(l10n.sharedImages(batch.images.length), style: AppText.headline),
          const SizedBox(height: Space.s),
          LayoutBuilder(
            builder: (context, box) {
              // One as wide as it is; more side by side, each whole.
              final one = batch.images.length == 1;
              final width = one ? box.maxWidth : (box.maxWidth - Space.s * (sharedImagesMost - 1)) / sharedImagesMost;
              return Row(
                spacing: Space.s,
                children: [
                  for (final image in batch.images)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(Radii.s),
                      child: Container(
                        width: width,
                        height: one ? null : width * 4 / 3,
                        constraints: one ? const BoxConstraints(maxHeight: 420) : null,
                        color: c.surface,
                        child: Image.memory(
                          // The same bytes each build: copied, the picture
                          // would be read again and blink.
                          switch (image.bytes) {
                            final Uint8List bytes => bytes,
                            final bytes => Uint8List.fromList(bytes),
                          },
                          width: width,
                          fit: BoxFit.contain,
                          cacheWidth: (width * MediaQuery.devicePixelRatioOf(context)).round(),
                          excludeFromSemantics: true,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
        for (final note in [
          if (batch.extra > 0) batch.file == null ? l10n.sharedImagesExtra(sharedImagesMost) : l10n.sharedFileExtra,
          if (batch.unreadable > 0) l10n.sharedImagesUnreadable(batch.unreadable),
        ])
          Padding(
            padding: const EdgeInsets.only(top: Space.s),
            child: BalancedText(
              note,
              textAlign: TextAlign.start,
              style: AppText.subheadline.copyWith(color: c.secondaryLabel),
            ),
          ),
        const SizedBox(height: Space.l),
        Text(l10n.sharedImportFor, style: AppText.headline),
        const SizedBox(height: Space.s),
        // As wide as the rest of the page, where a ListSection is set in.
        ClipRRect(
          borderRadius: BorderRadius.circular(Radii.m),
          child: Material(
            color: c.surface,
            child: Column(
              children: [
                for (final (i, service) in shared.services.indexed) ...[
                  if (i > 0) Divider(height: 0.5, thickness: 0.5, indent: Space.m, color: c.separator),
                  ListRow(
                    title: service.name,
                    selected: service.id == picked,
                    onTap: onPick == null ? null : () => onPick(service.id),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: Space.s),
      ],
    );
  }
}

/// While photos are read: the first of them with a line sweeping over it,
/// the time gone, and how long it usually takes. Once a minute has gone by
/// it says it is still going. Seconds are counted here, from what the
/// session says has gone already, so coming back to the page carries on.
class _Recognizing extends StatefulWidget {
  const _Recognizing({this.photo, this.file, this.since});

  final Uint8List? photo;

  /// The name of the file being read, shown in place of a photo.
  final String? file;
  final DateTime? since;

  @override
  State<_Recognizing> createState() => _RecognizingState();
}

class _RecognizingState extends State<_Recognizing> with SingleTickerProviderStateMixin {
  late final Timer _tick;
  late final AnimationController _sweep;
  late int _seconds;

  @override
  void initState() {
    super.initState();
    final since = widget.since;
    _seconds = since == null ? 0 : math.max(0, DateTime.now().difference(since).inSeconds);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => _seconds++));
    _sweep = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _sweep.stop();
    } else if (!_sweep.isAnimating) {
      _sweep.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _tick.cancel();
    _sweep.dispose();
    super.dispose();
  }

  /// m:ss, as 0:25 and 1:20.
  String get _elapsed => '${_seconds ~/ 60}:${(_seconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final long = _seconds >= 60;
    final still = MediaQuery.disableAnimationsOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.m),
      child: Column(
        children: [
          // The whole photo, as wide as it comes.
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 120, maxHeight: 420),
            decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(Radii.m)),
            padding: const EdgeInsets.all(Space.xs),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(Radii.s),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (widget.file case final name?)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.xl * 2),
                      child: _FileName(name),
                    )
                  else if (widget.photo case final bytes?)
                    Image.memory(
                      bytes,
                      width: double.infinity,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    )
                  else
                    const Center(child: CircularProgressIndicator.adaptive()),
                  if (!still)
                    Positioned.fill(
                      child: AnimatedBuilder(
                        animation: _sweep,
                        builder: (_, _) => Align(
                          alignment: Alignment(0, _sweep.value * 2 - 1),
                          child: Container(key: const ValueKey('scan-line'), height: 3, color: c.accent),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Space.m),
          Text(
            long ? l10n.photoStillRecognizing(_elapsed) : l10n.photoRecognizing(_elapsed),
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: c.secondaryLabel),
          ),
          Text(
            long ? l10n.photoStillRecognizingHint : l10n.photoRecognizingHint,
            textAlign: TextAlign.center,
            style: AppText.subheadline.copyWith(color: c.tertiaryLabel),
          ),
        ],
      ),
    );
  }
}
