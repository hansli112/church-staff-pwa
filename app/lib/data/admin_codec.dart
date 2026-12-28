/// The back office's callable replies <-> domain model. Each toJson gives
/// the reply's own shape, so a copy kept on this device ([SavedReads]) reads
/// back through the same fromJson as the reply did.
library;

import '../core/languages.dart';
import '../domain/day.dart';
import '../domain/models.dart';
import 'backend.dart';

typedef ReplyJson = Map<Object?, Object?>;

List<ChurchSummary> churchSummariesFromJson(ReplyJson d) => [
  for (final raw in d['churches'] as List<dynamic>? ?? const [])
    if (raw is Map)
      ChurchSummary(
        id: raw['id'] as String,
        name: raw['name'] as String,
        status: ChurchStatus.values.firstWhere((s) => s.name == raw['status'], orElse: () => ChurchStatus.suspended),
        memberCount: (raw['memberCount'] as num?)?.toInt() ?? 0,
        heardFrom: HeardFrom.fromCode(raw['heardFrom']),
        admins: [
          for (final a in raw['admins'] as List<dynamic>? ?? const [])
            if (a is Map) _member(a, role: Role.admin),
        ],
      ),
];

ChurchPage churchPageFromJson(ReplyJson d) => ChurchPage(
  churches: churchSummariesFromJson(d),
  total: (d['total'] as num?)?.toInt() ?? 0,
  next: d['next'] as String?,
);

Map<String, Object?> churchPageToJson(ChurchPage page) => {
  ...churchSummariesToJson(page.churches),
  'total': page.total,
  'next': page.next,
};

Map<String, Object?> churchSummariesToJson(List<ChurchSummary> churches) => {
  'churches': [
    for (final c in churches)
      {
        'id': c.id,
        'name': c.name,
        'status': c.status.name,
        'memberCount': c.memberCount,
        'heardFrom': ?c.heardFrom?.code,
        'admins': [for (final a in c.admins) _memberToJson(a)],
      },
  ],
};

List<Member> churchMembersFromJson(ReplyJson d) => [
  for (final raw in d['members'] as List<dynamic>? ?? const [])
    if (raw is Map) _member(raw, role: Role.values.firstWhere((r) => r.name == raw['role'], orElse: () => Role.staff)),
];

Map<String, Object?> churchMembersToJson(List<Member> members) => {
  'members': [for (final m in members) _memberToJson(m)],
};

Member _member(Map<Object?, Object?> raw, {required Role role}) => Member(
  uid: raw['uid'] as String,
  name: raw['name'] as String? ?? '',
  email: raw['email'] as String? ?? '',
  role: role,
);

Map<String, Object?> _memberToJson(Member m) => {'uid': m.uid, 'name': m.name, 'email': m.email, 'role': m.role.name};

List<DailyStats> dailyStatsFromJson(ReplyJson d) => [
  for (final raw in d['days'] as List<dynamic>? ?? const [])
    if (raw case {'date': final String date} when Day.tryParse(date) != null)
      DailyStats(
        day: Day.parse(date),
        values: {
          for (final e in raw.entries)
            if (e.key is String && e.value is num) e.key as String: e.value as num,
        },
      ),
];

Map<String, Object?> dailyStatsToJson(List<DailyStats> days) => {
  'days': [
    for (final d in days) {'date': d.day.key, ...d.values},
  ],
};

FundingOverview fundingOverviewFromJson(ReplyJson d) {
  final summary = d['funding'];
  return FundingOverview(
    costs: [
      for (final raw in d['costs'] as List<dynamic>? ?? const [])
        if (raw case {
          'name': final String name,
          'amount': final num amount,
          'currency': final String code,
          'per': final String per,
        } when Currency.fromCode(code) != null)
          CostItem(
            name: name,
            amount: amount,
            currency: Currency.fromCode(code)!,
            per: CostPeriod.values.where((p) => p.name == per).firstOrNull ?? CostPeriod.month,
            paidMonth: raw['paidMonth'] as String?,
          ),
    ],
    months: [
      for (final raw in d['months'] as List<dynamic>? ?? const [])
        if (raw case {'month': final String month, 'received': final num received, 'target': final num target})
          FundingMonth(month: month, received: received.round(), target: target.round()),
    ],
    funding: summary is Map ? fundingFromJson(Map<String, Object?>.from(summary)) : null,
    payments: [
      for (final raw in d['payments'] as List<dynamic>? ?? const [])
        if (raw case {
          'store': final String store,
          'amount': final num amount,
          'currency': final String currency,
          'amountTwd': final num amountTwd,
          'month': final String month,
          'at': final num at,
        } when PaymentStore.values.any((s) => s.name == store))
          SupportPayment(
            store: PaymentStore.values.byName(store),
            productId: raw['productId'] as String? ?? '',
            amount: amount,
            currency: currency,
            amountTwd: amountTwd.round(),
            refundedTwd: (raw['refundedTwd'] as num?)?.round() ?? 0,
            month: month,
            at: DateTime.fromMillisecondsSinceEpoch(at.toInt()),
          ),
    ],
  );
}

Map<String, Object?> fundingOverviewToJson(FundingOverview o) => {
  'costs': [for (final c in o.costs) costItemToJson(c)],
  'months': [
    for (final m in o.months) {'month': m.month, 'received': m.received, 'target': m.target},
  ],
  'funding': ?switch (o.funding) {
    final f? => fundingToJson(f),
    null => null,
  },
  'payments': [
    for (final p in o.payments)
      {
        'store': p.store.name,
        'productId': p.productId,
        'amount': p.amount,
        'currency': p.currency,
        'amountTwd': p.amountTwd,
        'refundedTwd': p.refundedTwd,
        'month': p.month,
        'at': p.at.millisecondsSinceEpoch,
      },
  ],
};

Map<String, Object?> costItemToJson(CostItem i) => {
  'name': i.name,
  'amount': i.amount,
  'currency': i.currency.code,
  'per': i.per.name,
  'paidMonth': ?i.paidMonth,
};

/// Also `platform/funding`, which the support page reads.
Funding fundingFromJson(Map<String, Object?> d) {
  int n(String key) => (d[key] as num?)?.round() ?? 0;
  return Funding(
    month: d['month'] as String? ?? '',
    target: n('target'),
    received: n('received'),
    carried: n('carried'),
    monthsLeft: n('monthsLeft'),
    balance: (d['balance'] as num?)?.round(),
    balanceMonths: (d['balanceMonths'] as num?)?.round(),
    spentSince: (d['spentSince'] as num?)?.round(),
    receivedSince: (d['receivedSince'] as num?)?.round(),
    costs: [
      for (final c in (d['costs'] as List?) ?? const [])
        if (c is Map)
          FundingCost(
            name: c['name'] as String? ?? '',
            names: costNamesFromJson(c['names']),
            perMonth: (c['perMonth'] as num?)?.round() ?? 0,
            yearly: c['per'] == 'year',
            once: c['per'] == 'once',
            cloud: c['cloud'] == true,
          ),
    ],
  );
}

Map<String, Object?> fundingToJson(Funding f) => {
  'month': f.month,
  'target': f.target,
  'received': f.received,
  'carried': f.carried,
  'monthsLeft': f.monthsLeft,
  'balance': ?f.balance,
  'balanceMonths': ?f.balanceMonths,
  'spentSince': ?f.spentSince,
  'receivedSince': ?f.receivedSince,
  'costs': [
    for (final c in f.costs)
      {
        'name': c.name,
        if (c.names.isNotEmpty) 'names': costNamesToJson(c.names),
        'perMonth': c.perMonth,
        'per': c.once
            ? 'once'
            : c.yearly
            ? 'year'
            : 'month',
        if (c.cloud) 'cloud': true,
      },
  ],
};

/// A cost's `names`: its name by AppLanguage tag, Traditional Chinese
/// being its `name`.
Map<AppLanguage, String> costNamesFromJson(Object? raw) => {
  if (raw is Map)
    for (final l in AppLanguage.values)
      if (raw[l.tag] case final String name when l != AppLanguage.zhHant && name.isNotEmpty) l: name,
};

Map<String, String> costNamesToJson(Map<AppLanguage, String> names) => {
  for (final e in names.entries) e.key.tag: e.value,
};
