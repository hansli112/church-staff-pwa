import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../domain/export.dart';
import '../../domain/limits.dart';
import '../../domain/logo.dart';
import '../../domain/models.dart';
import '../../l10n/app_localizations.dart';
import '../../state/calendar.dart' show shownCalendarSettingsProvider;
import '../../state/export.dart';
import '../../state/providers.dart';
import '../../state/session.dart';
import '../church/add_to_home.dart';
import '../church/church_switcher.dart';
import '../common/errors.dart';
import '../common/holidays.dart';
import '../common/time_zones.dart';
import '../common/saving_indicator.dart';
import 'attendance.dart' show attendanceCsvWords;
import 'unread_page.dart';

/// 教會資訊: the church's name and logo, its time zone, the admin tools,
/// and at the very bottom, in red, leaving the church. How people join
/// (the church URL, 開放申請加入) is in 邀請; the app icon in 我的.
///
/// Self-host had no way to leave; an admin had to delete the account.
class ChurchInfoScreen extends ConsumerStatefulWidget {
  const ChurchInfoScreen({super.key});

  @override
  ConsumerState<ChurchInfoScreen> createState() => _ChurchInfoScreenState();
}

class _ChurchInfoScreenState extends ConsumerState<ChurchInfoScreen> {
  bool _uploading = false;
  bool _exporting = false;
  bool _deleting = false;

  Future<void> _export(Church church) async {
    final l10n = L10n.of(context);
    final saver = ref.read(fileSaverProvider);
    final telemetry = ref.read(telemetryProvider);
    setState(() => _exporting = true);
    try {
      final now = ref.read(clockProvider)();
      final csv = CsvWords(
        fileName: l10n.exportCsvFile,
        date: l10n.exportCsvDate,
        service: l10n.exportCsvService,
        role: l10n.exportCsvRole,
        people: l10n.exportCsvPeople,
        separator: l10n.listSeparator,
      );
      final zip = exportZip(await loadChurchSnapshot(ref), now, csv, attendance: attendanceCsvWords(l10n));
      final saved = await saver.save(exportFileName(church, now), zip, 'application/zip');
      if (!saved) return;
      // That it happened, never what was in it.
      telemetry.logEvent('church_export');
      if (mounted) showToast(context, l10n.exported);
    } catch (e) {
      if (mounted) showToast(context, errorText(l10n, e));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  /// 改名, by an admin: as everyone in the church sees it.
  Future<void> _rename(Church church) async {
    final l10n = L10n.of(context);
    final name = await promptText(
      context,
      title: l10n.rename,
      hint: l10n.churchName,
      initial: church.name,
      maxLength: TextLimits.churchName,
    );
    if (name == null || name.trim().isEmpty || name.trim() == church.name || !mounted) return;
    try {
      await ref.churchData.renameChurch(name);
    } catch (e) {
      if (mounted) showToast(context, saveErrorText(l10n, e));
    }
  }

  /// The photo picker is open: a second one would cancel it, and the
  /// first then fails (multiple_request).
  bool _picking = false;

  Future<void> _pickLogo() async {
    if (_picking || _uploading) return;
    final l10n = L10n.of(context);
    // The church it is picked in, whichever is open once it is read.
    final church = ref.churchData;
    final XFile? file;
    setState(() => _picking = true);
    try {
      file = await ImagePicker().pickImage(source: ImageSource.gallery);
    } catch (e) {
      if (mounted) showToast(context, errorText(l10n, e));
      return;
    } finally {
      if (mounted) setState(() => _picking = false);
    }
    if (file == null || !mounted) return;
    setState(() => _uploading = true);
    try {
      final bytes = prepareLogo(await file.readAsBytes());
      await church.uploadLogo(bytes);
      if (mounted) showToast(context, l10n.logoUploaded);
    } on LogoException catch (e) {
      if (mounted) {
        showToast(
          context,
          e.error == LogoError.tooLarge ? l10n.logoTooLarge : l10n.logoNotImage,
        );
      }
    } catch (e) {
      // Refused is not offline: say which it was.
      if (mounted) showToast(context, errorText(l10n, e));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _leave(Church church, Member me) async {
    final l10n = L10n.of(context);
    final ok = await confirmDestructive(
      context,
      title: l10n.leaveChurchTitle(church.name),
      message: [
        if (ref.read(shownCalendarSettingsProvider).value?.syncsBy(me.uid) ?? false) l10n.leaveChurchCalendar,
        l10n.leaveChurchBody,
      ].join('\n'),
      action: l10n.leave,
    );
    if (!ok || !mounted) return;
    // To 首頁 at once: this page has nothing to show once I am out of the
    // church, and the backend takes a while to say so. What came of it is
    // told there.
    final toasts = Navigator.of(context, rootNavigator: true).context;
    final leaving = ref.churchData.removeMember(me.uid);
    context.go('/home');
    try {
      await leaving;
      if (toasts.mounted) showToast(toasts, l10n.leftChurch(church.name));
    } catch (e) {
      if (toasts.mounted) showToast(toasts, errorText(l10n, e));
    }
  }

  Future<void> _deleteChurch(Church church) async {
    final l10n = L10n.of(context);
    final ok = await confirmDestructive(
      context,
      title: l10n.deleteChurchTitle(church.name),
      message: l10n.deleteChurchBody,
      action: l10n.deleteChurch,
    );
    if (!ok || !mounted) return;
    setState(() => _deleting = true);
    try {
      await ref.churchData.deleteChurch();
    } catch (e) {
      if (mounted) showToast(context, errorText(l10n, e));
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final church = ref.watch(churchProvider).value;
    final me = ref.watch(meProvider).value;
    if (church == null || me == null) return unreadPage(context, ref, [churchProvider, meProvider]);
    // Read by the time 退出教會 is tapped.
    ref.watch(shownCalendarSettingsProvider);
    final admin = me.isAdmin;
    final logo = church.logoUrl;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.churchInfo), actions: const [SavingIndicator()]),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Space.l,
              Space.m,
              Space.l,
              Space.s,
            ),
            child: Column(
              children: [
                if (logo != null && logo.startsWith('http'))
                  ClipRRect(
                    borderRadius: BorderRadius.circular(Radii.l),
                    child: Image.network(
                      logo,
                      width: 96,
                      height: 96,
                      fit: BoxFit.cover,
                      semanticLabel: l10n.churchLogo,
                    ),
                  ),
                const SizedBox(height: Space.s),
                if (admin)
                  DefaultTextStyle.merge(
                    style: AppText.title2,
                    child: NameTitle(name: church.name, centred: true, onTap: () => _rename(church)),
                  )
                else
                  BalancedText(
                    church.name,
                    style: AppText.title2,
                  ),
              ],
            ),
          ),
          ListSection(
            // For whoever changes the church's name or logo, on an iPhone
            // or iPad (native or web): Android updates its icons itself.
            footer: admin && Theme.of(context).platform == TargetPlatform.iOS ? l10n.addToHomeIosNote : null,
            children: [
              // Everyone's times are the church's: everyone may see whose.
              ListRow(
                title: l10n.timeZone,
                value: timeZoneCity(l10n, church.timeZone),
                onTap: admin ? () => context.push('/me/timezone') : null,
              ),
              // Whose 國定假日 the calendar shows.
              ListRow(
                title: l10n.countryOrRegion,
                value: countryName(l10n, church.holidayCountry),
                onTap: admin ? () => context.push('/me/country') : null,
              ),
              // Only on a phone's browser: anywhere else it is on the home
              // screen already, or cannot be.
              if (ref.watch(addToHomeProvider) != null)
                ListRow(title: l10n.addToHome, onTap: () => openAddToHome(context, ref, church.id)),
            ],
          ),
          if (admin)
            ListSection(
              children: [
                ListRow(title: l10n.calendarSetting, onTap: () => context.push('/me/calendar')),
                ListRow(
                  title: l10n.churchLink,
                  value: ref.watch(churchLinkProvider).value?.title ?? l10n.churchLinkNone,
                  onTap: () => context.push('/me/link'),
                ),
                ListRow(
                  title: logo == null ? l10n.uploadLogo : l10n.changeLogo,
                  trailing: _uploading
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : null,
                  onTap: _uploading || _picking ? null : _pickLogo,
                ),
              ],
            ),
          // For whoever in the church writes code: last of the tools.
          if (admin)
            ListSection(
              children: [
                ListRow(
                  title: l10n.webhook,
                  subtitle: l10n.webhookRowSub,
                  onTap: () => context.push('/me/webhook'),
                ),
                ListRow(
                  title: l10n.exportData,
                  chevron: false,
                  trailing: _exporting
                      ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : null,
                  onTap: _exporting ? null : () => _export(church),
                ),
              ],
            ),
          // Also with one church: joining or starting another starts here.
          ListSection(
            children: [
              ListRow(title: l10n.switchChurch, onTap: () => showChurchSwitcher(context, ref)),
            ],
          ),
          if (admin)
            ListSection(
              footer: l10n.adminCannotLeave,
              children: [
                ListRow(
                  title: l10n.deleteChurch,
                  destructive: true,
                  trailing: _deleting
                      ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : null,
                  onTap: _deleting ? null : () => _deleteChurch(church),
                ),
              ],
            )
          else
            ListSection(
              children: [
                ListRow(
                  title: l10n.leaveChurch,
                  destructive: true,
                  onTap: () => _leave(church, me),
                ),
              ],
            ),
          SizedBox(height: Space.xl + MediaQuery.paddingOf(context).bottom),
        ],
      ),
    );
  }
}
