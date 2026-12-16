import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../data/backend.dart';
import '../../domain/models.dart';
import '../../l10n/app_localizations.dart';
import '../../state/providers.dart';
import '../church/links.dart';
import '../common/errors.dart';
import '../common/site_pages.dart';
import '../common/time_zones.dart';
import '../common/saving_indicator.dart';
import '../common/labels.dart';
import 'notifications_screen.dart' show HourSheet, hourLabel;

final webhookProvider = StreamProvider.autoDispose<WebhookSettings?>((ref) => openChurch(ref).webhook.watch());

/// 外部通知: admins point the church's webhook at an https URL (e.g. n8n),
/// pick which changes it reports, send a test and see how the last notice
/// went. The backend makes the secret; admins show or copy it whenever
/// they need it, or replace it.
class WebhookScreen extends ConsumerWidget {
  const WebhookScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final hook = ref.watch(webhookProvider);
    return Scaffold(
      appBar: AppBar(title: const _Title(), actions: const [SavingIndicator()]),
      body: switch (hook) {
        AsyncData(value: null) => const _Setup(),
        AsyncData(:final value?) => _Configured(hook: value),
        AsyncError() => ErrorRetry(message: l10n.loadFailed, onRetry: () => ref.invalidate(webhookProvider)),
        _ => const SizedBox.shrink(),
      },
    );
  }
}

/// 串接其他系統, and under it the word those who know it look for.
class _Title extends StatelessWidget {
  const _Title();

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(L10n.of(context).webhook),
      Text('Webhook', style: AppText.caption.copyWith(color: AppColors.of(context).secondaryLabel)),
    ],
  );
}

/// 設定教學: the website's guide to receiving it.
({String label, VoidCallback onPressed}) _guide(BuildContext context, WidgetRef ref) =>
    (label: L10n.of(context).webhookGuide, onPressed: () => openGuide(context, ref, Guide.webhook));

/// First time: the URL and which events; the secret is made on saving.
class _Setup extends ConsumerStatefulWidget {
  const _Setup();

  @override
  ConsumerState<_Setup> createState() => _SetupState();
}

class _SetupState extends ConsumerState<_Setup> {
  final _url = TextEditingController(text: 'https://');
  bool _calendar = true;
  bool _roster = true;
  bool _tried = false;
  bool _busy = false;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  String? get _urlError => ChurchLink.validUrl(_url.text) ? null : L10n.of(context).webhookNeedsHttps;

  Future<void> _save() async {
    final l10n = L10n.of(context);
    setState(() => _tried = true);
    if (_urlError != null) return;
    setState(() => _busy = true);
    try {
      await ref.churchData.save(
        WebhookSetting(WebhookSettings(url: _url.text.trim(), calendar: _calendar, roster: _roster)),
      );
    } catch (e) {
      if (mounted) showToast(context, errorText(l10n, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: Space.m),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // What it is, before anything is asked: most churches have
              // no use for it.
              BalancedText(
                l10n.webhookFooter,
                textAlign: TextAlign.start,
                style: AppText.subheadline.copyWith(color: c.secondaryLabel),
              ),
              FootnoteLinks([_guide(context, ref)]),
              const SizedBox(height: Space.s),
              TextField(
                controller: _url,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: InputDecoration(labelText: l10n.webhookUrl, errorText: _tried ? _urlError : null),
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
        ),
        ListSection(
          children: [
            SwitchRow(
              title: l10n.webhookCalendar,
              subtitle: l10n.webhookCalendarHint,
              value: _calendar,
              onChanged: (v) => setState(() => _calendar = v),
            ),
            SwitchRow(
              title: l10n.webhookRoster,
              subtitle: l10n.webhookRosterHint,
              value: _roster,
              onChanged: (v) => setState(() => _roster = v),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.all(Space.m),
          child: PrimaryButton(label: l10n.save, busy: _busy, onPressed: _save),
        ),
      ],
    );
  }
}

/// Set up: the URL, the two switches, the secret, a test, turning it off.
class _Configured extends ConsumerStatefulWidget {
  const _Configured({required this.hook});

  final WebhookSettings hook;

  @override
  ConsumerState<_Configured> createState() => _ConfiguredState();
}

class _ConfiguredState extends ConsumerState<_Configured> {
  bool _testing = false;
  bool _rotating = false;

  /// The secret once read from the backend, and whether it is shown.
  String? _secret;
  bool _shown = false;
  bool _reading = false;

  ChurchData get _church => ref.churchData;

  Future<void> _save({String? url, bool? calendar, bool? roster}) async {
    final l10n = L10n.of(context);
    try {
      await _church.save(WebhookSetting(widget.hook.copyWith(url: url, calendar: calendar, roster: roster)));
    } catch (e) {
      if (mounted) showToast(context, errorText(l10n, e));
    }
  }

  Future<void> _pickWhen() async {
    final hook = widget.hook;
    final l10n = L10n.of(context);
    final picked = await showAppSheet<_When>(
      context,
      builder: (context) => _WhenSheet(title: l10n.webhookWhen, hour: hook.digestHour),
    );
    if (picked == null || picked.hour == hook.digestHour || !mounted) return;
    try {
      await _church.save(WebhookSetting(hook.sentAt(picked.hour)));
    } catch (e) {
      if (mounted) showToast(context, errorText(l10n, e));
    }
  }

  Future<void> _editUrl() async {
    final l10n = L10n.of(context);
    final url = await promptText(context, title: l10n.webhookUrl, hint: 'https://', initial: widget.hook.url);
    if (url == null || url == widget.hook.url || !mounted) return;
    if (!ChurchLink.validUrl(url)) {
      showToast(context, l10n.webhookNeedsHttps);
      return;
    }
    await _save(url: url);
  }

  Future<void> _test() async {
    final l10n = L10n.of(context);
    setState(() => _testing = true);
    try {
      final r = await _church.webhook.test();
      if (mounted) showToast(context, deliveryText(l10n, r));
    } catch (e) {
      if (mounted) showToast(context, errorText(l10n, e));
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  /// The secret, read from the backend the first time it is asked for;
  /// null when it could not be, said in a toast.
  Future<String?> _read() async {
    if (_secret case final secret?) return secret;
    final l10n = L10n.of(context);
    setState(() => _reading = true);
    try {
      final secret = await _church.webhook.secret();
      if (mounted) setState(() => _secret = secret);
      return secret;
    } catch (e) {
      if (mounted) showToast(context, errorText(l10n, e));
      return null;
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  Future<void> _toggleShown() async {
    if (_shown) {
      setState(() => _shown = false);
      return;
    }
    if (await _read() != null && mounted) setState(() => _shown = true);
  }

  Future<void> _copy() async {
    final l10n = L10n.of(context);
    final secret = await _read();
    if (secret != null && mounted) await copyText(context, secret, copied: l10n.webhookSecretCopied);
  }

  Future<void> _rotate() async {
    final l10n = L10n.of(context);
    final ok = await confirmDestructive(
      context,
      title: l10n.webhookRotateTitle,
      message: l10n.webhookRotateMessage,
      action: l10n.webhookRotateAction,
    );
    if (!ok || !mounted) return;
    setState(() => _rotating = true);
    try {
      final secret = await _church.webhook.rotateSecret();
      if (!mounted) return;
      setState(() => _secret = secret);
      showToast(context, l10n.webhookSecretChanged);
    } catch (e) {
      if (mounted) showToast(context, errorText(l10n, e));
    } finally {
      if (mounted) setState(() => _rotating = false);
    }
  }

  Future<void> _turnOff() async {
    final l10n = L10n.of(context);
    final ok = await confirmDestructive(
      context,
      title: l10n.webhookOffTitle,
      message: l10n.webhookOffMessage,
      action: l10n.webhookOffAction,
    );
    if (!ok || !mounted) return;
    // Back at once, off while the backend has it; said on the page under
    // this one should it not be.
    final feedback = Navigator.of(context).context;
    final church = _church;
    context.pop();
    try {
      await church.save(const WebhookSetting(null));
    } catch (e) {
      if (feedback.mounted) showToast(feedback, errorText(l10n, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final hook = widget.hook;
    final last = hook.lastDelivery;
    final busy = _reading || _rotating;
    final secretAction = TextButton.styleFrom(
      foregroundColor: c.accent,
      padding: const EdgeInsets.symmetric(horizontal: Space.s),
      minimumSize: Size(0, Space.minTap(Theme.of(context).platform)),
    );
    return ListView(
      children: [
        ListSection(
          footer: l10n.webhookFooter,
          footerLinks: [_guide(context, ref)],
          children: [ListRow(title: l10n.webhookUrl, subtitle: displayUrl(hook.url), onTap: _editUrl)],
        ),
        ListSection(
          children: [
            SwitchRow(
              title: l10n.webhookCalendar,
              subtitle: l10n.webhookCalendarHint,
              value: hook.calendar,
              onChanged: (v) => _save(calendar: v),
            ),
            if (hook.calendar)
              ListRow(
                title: l10n.webhookWhichEvents,
                value: _eventsValue(
                  l10n,
                  hook,
                  ref.watch(servicesProvider).value?.services ?? const [],
                  ref.watch(ministriesProvider).value?.ministries ?? const [],
                ),
                onTap: () => context.push('/me/webhook/events'),
              ),
            SwitchRow(
              title: l10n.webhookRoster,
              value: hook.roster,
              onChanged: (v) => _save(roster: v),
            ),
            ListRow(
              title: l10n.webhookWeekly,
              subtitle: hook.weekly.on ? weeklyWhen(l10n, hook.weekly) : l10n.webhookWeeklyOff,
              onTap: () => context.push('/me/webhook/weekly'),
            ),
          ],
        ),
        ListSection(
          footer: hook.digestHour == null ? l10n.webhookWhenNowFooter : l10n.webhookWhenDailyFooter,
          children: [ListRow(title: l10n.webhookWhen, value: digestWhen(l10n, hook.digestHour), onTap: _pickWhen)],
        ),
        ListSection(
          footer: l10n.webhookSecretFooter,
          children: [
            ListRow(
              title: l10n.webhookSecretTitle,
              subtitle: _shown ? _secret : _masked,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    style: secretAction,
                    onPressed: busy ? null : _toggleShown,
                    child: Text(_shown ? l10n.webhookSecretHide : l10n.webhookSecretShow),
                  ),
                  TextButton(style: secretAction, onPressed: busy ? null : _copy, child: Text(l10n.webhookCopySecret)),
                ],
              ),
            ),
            ListRow(
              title: l10n.webhookRotate,
              tinted: true,
              trailing: _rotating
                  ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : null,
              onTap: busy ? null : _rotate,
            ),
          ],
        ),
        ListSection(
          footer: last?.at == null
              ? null
              : l10n.webhookLast(ChurchClock.of(context, ref).moment(last!.at!), deliveryText(l10n, last)),
          children: [
            ListRow(
              title: l10n.webhookTest,
              chevron: false,
              trailing: _testing
                  ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : null,
              onTap: _testing ? null : _test,
            ),
          ],
        ),
        ListSection(
          children: [ListRow(title: l10n.webhookOff, destructive: true, onTap: _turnOff)],
        ),
      ],
    );
  }
}

/// The secret while hidden.
const _masked = '••••••••••••';

/// 成功, 對方回應 500, 逾時 or 連不上.
String deliveryText(L10n l10n, WebhookDelivery d) {
  if (d.ok) return l10n.webhookOk;
  return switch (d.error) {
    WebhookDeliveryError.timeout => l10n.webhookTimeout,
    WebhookDeliveryError.network => l10n.webhookNetwork,
    _ => l10n.webhookHttp('${d.status ?? ''}'),
  };
}

/// 週一 晚上 7 點: when 每週服事表 goes.
String weeklyWhen(L10n l10n, WeeklyRoster w) =>
    l10n.webhookWeeklyWhen(weeklyDay(l10n, w.weekday), hourLabel(l10n, w.hour));

/// 立即 or 每天 晚上 9 點: when notices go, as the 什麼時候送通知 row says it.
String digestWhen(L10n l10n, int? hour) =>
    hour == null ? l10n.webhookWhenNow : l10n.webhookWhenDaily(hourLabel(l10n, hour));

/// What the 什麼時候送通知 sheet closes with: [hour] null is 立即.
class _When {
  const _When(this.hour);

  final int? hour;
}

/// 立即, then 每天 and each of the 24 hours ([DigestHours]), the current one
/// ticked; the one tapped closes it. Opens scrolled to the ticked row, at the
/// top when it is 立即.
class _WhenSheet extends StatefulWidget {
  const _WhenSheet({required this.title, required this.hour});

  final String title;
  final int? hour;

  @override
  State<_WhenSheet> createState() => _WhenSheetState();
}

class _WhenSheetState extends State<_WhenSheet> {
  final _ticked = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (widget.hour == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _ticked.currentContext;
      if (row != null) Scrollable.ensureVisible(row, alignment: 0.5);
    });
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.title;
    final hour = widget.hour;
    final l10n = L10n.of(context);
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetBar(title: title, actions: const []),
          Flexible(
            child: SingleChildScrollView(
              child: ListSection(
                children: [
                  for (final h in <int?>[null, for (var h = DigestHours.first; h <= DigestHours.last; h++) h])
                    ListRow(
                      key: h == hour ? _ticked : null,
                      title: digestWhen(l10n, h),
                      selected: h == hour,
                      onTap: () => Navigator.pop(context, _When(h)),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Every key a checklist of events can hold now.
List<String> _eventKeys(List<Service> services, List<Ministry> ministries) => [
  'church',
  for (final s in services) 'service:${s.id}',
  for (final m in ministries) 'ministry:${m.id}',
];

/// 哪些活動 as the settings row says it: 全部, or how many are checked.
String _eventsValue(L10n l10n, WebhookSettings hook, List<Service> services, List<Ministry> ministries) {
  final groups = hook.calendarGroups;
  if (groups == null) return l10n.webhookWhichEventsAll;
  final now = _eventKeys(services, ministries).toSet();
  return l10n.webhookWhichEventsCount(groups.where(now.contains).length);
}

/// A weekday as 每週服事表's day is said.
String weeklyDay(L10n l10n, int weekday) => l10n.webhookWeeklyWeekday(weekdayLabel(l10n, weekday));

/// 每週服事表: on or off, which day, what time, which services. Saved as
/// each is changed, the webhook's other settings as they are.
class WeeklyRosterScreen extends ConsumerWidget {
  const WeeklyRosterScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final hook = ref.watch(webhookProvider).value;
    final services = ref.watch(servicesProvider).value?.services ?? const <Service>[];
    if (hook == null) {
      return Scaffold(appBar: AppBar(title: Text(l10n.webhookWeekly)));
    }
    final weekly = hook.weekly;

    Future<void> save(WeeklyRoster next) async {
      try {
        await ref.churchData.save(WebhookSetting(hook.copyWith(weekly: next)));
      } catch (e) {
        if (context.mounted) showToast(context, errorText(l10n, e));
      }
    }

    Future<void> pickDay() async {
      final day = await showAppSheet<int>(context, builder: (context) => _DaySheet(weekday: weekly.weekday));
      if (day != null && day != weekly.weekday) await save(weekly.copyWith(weekday: day));
    }

    Future<void> pickHour() async {
      final hour = await showAppSheet<int>(
        context,
        builder: (context) => HourSheet(title: l10n.webhookWeeklyHour, hour: weekly.hour),
      );
      if (hour != null && hour != weekly.hour) await save(weekly.copyWith(hour: hour));
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.webhookWeekly), actions: const [SavingIndicator()]),
      body: ListView(
        children: [
          ListSection(
            footer: l10n.webhookWeeklyFooter,
            children: [
              SwitchRow(
                title: l10n.webhookWeekly,
                value: weekly.on,
                onChanged: (v) => save(weekly.copyWith(on: v)),
              ),
            ],
          ),
          if (weekly.on) ...[
            ListSection(
              children: [
                ListRow(title: l10n.webhookWeeklyDay, value: weeklyDay(l10n, weekly.weekday), onTap: pickDay),
                ListRow(title: l10n.webhookWeeklyHour, value: hourLabel(l10n, weekly.hour), onTap: pickHour),
              ],
            ),
            if (services.isNotEmpty)
              ListSection(
                header: l10n.webhookWeeklyServices,
                children: [
                  for (final s in services)
                    ListRow(
                      title: s.name,
                      selected: !weekly.skip.contains(s.id),
                      onTap: () => save(
                        weekly.copyWith(
                          skip: weekly.skip.contains(s.id)
                              ? [
                                  for (final id in weekly.skip)
                                    if (id != s.id) id,
                                ]
                              : [...weekly.skip, s.id],
                        ),
                      ),
                    ),
                ],
              ),
            const _SendNow(),
          ],
        ],
      ),
    );
  }
}

/// 立即發送: 每週服事表 once now; not again until it is back. The result as
/// 傳送測試 says it.
class _SendNow extends ConsumerStatefulWidget {
  const _SendNow();

  @override
  ConsumerState<_SendNow> createState() => _SendNowState();
}

class _SendNowState extends ConsumerState<_SendNow> {
  bool _sending = false;

  Future<void> _send() async {
    final l10n = L10n.of(context);
    setState(() => _sending = true);
    try {
      final r = await ref.churchData.webhook.sendWeekly();
      if (mounted) showToast(context, deliveryText(l10n, r));
    } on CloudException catch (e) {
      if (mounted) {
        showToast(context, e.code == CloudErrorCode.conflict ? l10n.webhookWeeklySendBusy : errorText(l10n, e));
      }
    } catch (e) {
      if (mounted) showToast(context, errorText(l10n, e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return ListSection(
      footer: l10n.webhookWeeklySendNowFooter,
      children: [
        ListRow(
          title: l10n.webhookWeeklySendNow,
          tinted: true,
          chevron: false,
          trailing: _sending
              ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : null,
          onTap: _sending ? null : _send,
        ),
      ],
    );
  }
}

/// Monday to Sunday, [weekday] ticked; the one tapped closes it.
class _DaySheet extends StatelessWidget {
  const _DaySheet({required this.weekday});

  final int weekday;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetBar(title: l10n.webhookWeeklyDay, actions: const []),
          Flexible(
            child: SingleChildScrollView(
              child: ListSection(
                children: [
                  for (var d = DateTime.monday; d <= DateTime.sunday; d++)
                    ListRow(title: weeklyDay(l10n, d), selected: d == weekday, onTap: () => Navigator.pop(context, d)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 哪些活動: which of the church's events are told to the webhook. Null is
/// all; once one is unchecked every other current one is stored, so what is
/// added later is not checked.
class WebhookEventsScreen extends ConsumerWidget {
  const WebhookEventsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final hook = ref.watch(webhookProvider).value;
    final loadedServices = ref.watch(servicesProvider).value;
    final loadedMinistries = ref.watch(ministriesProvider).value;
    // Until all three are in, nothing can be toggled: an empty list would make
    // the first tap uncheck everything.
    if (hook == null || loadedServices == null || loadedMinistries == null) {
      return Scaffold(appBar: AppBar(title: Text(l10n.webhookWhichEvents)));
    }
    final services = loadedServices.services;
    final ministries = loadedMinistries.ministries;
    final groups = hook.calendarGroups;

    Future<void> save(List<String>? next) async {
      try {
        await ref.churchData.save(WebhookSetting(hook.withCalendarGroups(next)));
      } catch (e) {
        if (context.mounted) showToast(context, errorText(l10n, e));
      }
    }

    bool on(String key) => groups == null || groups.contains(key);

    Future<void> toggle(String key) {
      final current = groups ?? _eventKeys(services, ministries);
      return save(
        on(key)
            ? [
                for (final k in current)
                  if (k != key) k,
              ]
            : [...current, key],
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.webhookWhichEvents), actions: const [SavingIndicator()]),
      body: ListView(
        children: [
          ListSection(
            children: [
              ListRow(title: l10n.webhookEventsAll, selected: groups == null, onTap: () => save(null)),
            ],
          ),
          ListSection(
            children: [ListRow(title: l10n.wholeChurch, selected: on('church'), onTap: () => toggle('church'))],
          ),
          if (services.isNotEmpty)
            ListSection(
              header: l10n.servicesTitle,
              children: [
                for (final s in services)
                  ListRow(title: s.name, selected: on('service:${s.id}'), onTap: () => toggle('service:${s.id}')),
              ],
            ),
          if (ministries.isNotEmpty)
            ListSection(
              header: l10n.ministries,
              children: [
                for (final m in ministries)
                  ListRow(title: m.name, selected: on('ministry:${m.id}'), onTap: () => toggle('ministry:${m.id}')),
              ],
            ),
        ],
      ),
    );
  }
}
