import 'models.dart';

/// The colors of the church's groups (2026-12-11): a service's and a 事工's
/// own, one of the six of `EventColors`, and what an event of a group
/// shows. A 小組's is its service's; the whole church's is none (grey).
class GroupColors {
  const GroupColors({
    this.services = const ServiceSettings(services: []),
    this.ministries = const MinistrySettings(),
    this.smallGroups = const [],
  });

  final ServiceSettings services;
  final MinistrySettings ministries;
  final List<SmallGroupDetails> smallGroups;

  /// The color an event of [group] ([ChurchGroup.key]) shows in: its
  /// service's or 事工's, a 小組's its service's. Null grey: the whole
  /// church's, or a group that is gone.
  int? colorOfGroup(String? group) {
    if (group == null) return null;
    return switch (ChurchGroup.parse(group)) {
      ServiceGroup(:final id) => services.colorOf(id),
      MinistryGroup(:final id) => ministries.colorOf(id),
      SmallGroup(:final id) => switch (smallGroups.where((g) => g.id == id).firstOrNull) {
        final g? => services.colorOf(g.service),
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

  /// The color for a new service or 事工: the first none has, else the
  /// least used; services and 事工 counted together.
  int nextColor() {
    final used = List.filled(Ministry.colorCount, 0);
    for (final s in services.services) {
      used[services.colorOf(s.id)!]++;
    }
    for (final m in ministries.ministries) {
      used[ministries.colorOf(m.id)!]++;
    }
    var best = 0;
    for (var i = 1; i < used.length; i++) {
      if (used[i] < used[best]) best = i;
    }
    return best;
  }
}
