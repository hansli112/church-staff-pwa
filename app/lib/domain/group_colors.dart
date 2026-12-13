import 'models.dart';

/// The colors of the church's groups (2026-12-11): a service's and a 事工's
/// own, one of the ten of `EventColors`, and what an event of a group
/// shows. A 小組's is its service's; the whole church's is none (grey).
class GroupColors {
  /// The colors of [services], [ministries] and [smallGroups], worked out
  /// once here rather than at every question.
  factory GroupColors({
    ServiceSettings services = const ServiceSettings(services: []),
    MinistrySettings ministries = const MinistrySettings(),
    List<SmallGroupDetails> smallGroups = const [],
  }) {
    final resolved = _resolve(services, ministries);
    return GroupColors._(resolved.services, resolved.ministries, smallGroups);
  }

  /// A church with no group yet.
  const GroupColors.none() : this._(const {}, const {}, const []);

  const GroupColors._(this._services, this._ministries, this.smallGroups);

  final Map<String, int> _services;
  final Map<String, int> _ministries;
  final List<SmallGroupDetails> smallGroups;

  /// The color an event of [group] ([ChurchGroup.key]) shows in: its
  /// service's or 事工's, a 小組's its service's. Null grey: the whole
  /// church's, or a group that is gone.
  int? colorOfGroup(String? group) {
    if (group == null) return null;
    return switch (ChurchGroup.parse(group)) {
      ServiceGroup(:final id) => colorOfService(id),
      MinistryGroup(:final id) => colorOfMinistry(id),
      SmallGroup(:final id) => switch (smallGroups.where((g) => g.id == id).firstOrNull) {
        final g? => colorOfService(g.service),
        null => null,
      },
      GatheringGroup() || null => null,
    };
  }

  /// The color an event of [groups] shows in: the first group's (#87).
  int? colorOfGroups(List<String> groups) => groups.isEmpty ? null : colorOfGroup(groups.first);

  /// Every group's color of an event of [groups], in order, at most
  /// [maxEventColors]; null a group with none (grey). Empty when all are
  /// grey: nothing to tell apart.
  List<int?> colorsOfGroups(List<String> groups) {
    final colors = [for (final g in groups.take(maxEventColors)) colorOfGroup(g)];
    return colors.every((c) => c == null) ? const [] : colors;
  }

  /// How many colors of one event are shown (#87).
  static const maxEventColors = 4;

  /// The color of service [id]; null for one gone.
  int? colorOfService(String id) => _services[id];

  /// The color of 事工 [id]; null for one gone.
  int? colorOfMinistry(String id) => _ministries[id];

  /// The order a color is looked for in, the least used winning and the
  /// first of them on a tie: the first six as they were before the palette
  /// grew to ten (2026-12-13), so one without a stored color keeps its
  /// color while a church has six teams or fewer; the new four after them.
  static final _orderFromStart = [for (var i = 0; i < Ministry.colorCount; i++) i];
  static final _orderFromEnd = [
    for (var i = Ministry.legacyColorCount - 1; i >= 0; i--) i,
    for (var i = Ministry.legacyColorCount; i < Ministry.colorCount; i++) i,
  ];

  /// Every color, the stored ones as they are. One without its own takes
  /// the least used color so far, the stored ones counted first and then
  /// those without in the order of their IDs (services, then 事工): a
  /// service from the sixth color back, a 事工 from the first on, so ties
  /// do not meet. Past ten colors it repeats the least used one.
  static ({Map<String, int> services, Map<String, int> ministries}) _resolve(
    ServiceSettings services,
    MinistrySettings ministries,
  ) {
    final used = List.filled(Ministry.colorCount, 0);
    bool valid(int? c) => c != null && c >= 0 && c < Ministry.colorCount;
    final sColors = <String, int>{};
    final mColors = <String, int>{};
    for (final s in services.services) {
      if (valid(s.color)) {
        sColors[s.id] = s.color!;
        used[s.color!]++;
      }
    }
    for (final m in ministries.ministries) {
      if (valid(m.color)) {
        mColors[m.id] = m.color!;
        used[m.color!]++;
      }
    }
    int take({required bool fromEnd}) {
      final order = fromEnd ? _orderFromEnd : _orderFromStart;
      var best = order.first;
      for (final i in order) {
        if (used[i] < used[best]) best = i;
      }
      used[best]++;
      return best;
    }

    int rank(List<String> ids, String id) {
      final i = ids.indexOf(id);
      return i < 0 ? ids.length : i;
    }

    final sOrder = [...services.services]..sort((a, b) => rank(services.ids, a.id).compareTo(rank(services.ids, b.id)));
    for (final s in sOrder) {
      if (!sColors.containsKey(s.id)) sColors[s.id] = take(fromEnd: true);
    }
    final mOrder = [...ministries.ministries]
      ..sort((a, b) => rank(ministries.ids, a.id).compareTo(rank(ministries.ids, b.id)));
    for (final m in mOrder) {
      if (!mColors.containsKey(m.id)) mColors[m.id] = take(fromEnd: false);
    }
    return (services: sColors, ministries: mColors);
  }

  /// The color for a new service or 事工: the first none has, else the
  /// least used; services and 事工 counted together.
  int nextColor() {
    final used = List.filled(Ministry.colorCount, 0);
    for (final c in [..._services.values, ..._ministries.values]) {
      used[c]++;
    }
    var best = 0;
    for (var i = 1; i < used.length; i++) {
      if (used[i] < used[best]) best = i;
    }
    return best;
  }
}
