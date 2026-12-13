part of 'memory_backend.dart';

/// [OfferingData] of a [MemoryChurchData].
class _MemoryOffering implements OfferingData {
  _MemoryOffering(this._c);

  final MemoryChurchData _c;

  static const _denied = CloudException(CloudErrorCode.permissionDenied);

  OfferingAccess get _access => _c._b.offeringSettings[_c.churchId]?.access ?? const OfferingAccess();

  Map<String, List<String>> get _fillers => _c._b.offeringFillers.putIfAbsent(_c.churchId, () => {});

  Map<Day, (OfferingDay, String)> _days(String key) =>
      (_c._b.offeringDays.putIfAbsent(_c.churchId, () => {})).putIfAbsent(key, () => {});

  void _requireService(String key) {
    if (!RegExp(r'^service:[A-Za-z0-9_-]{1,64}$').hasMatch(key)) throw _denied;
  }

  /// Who fills in [key]'s, or sees the amounts (firestore.rules knowsOfferingFilled).
  void _requireKnows(String key) {
    final me = _c._b.requireMember(_c.churchId);
    if (!me.seesOffering(_access) && !(_fillers[key] ?? const []).contains(me.uid)) throw _denied;
  }

  @override
  Stream<OfferingSettings?> settings() => _c._b.watch(() {
    _c._b.requireMember(_c.churchId);
    return _c._b.offeringSettings[_c.churchId];
  });

  @override
  Future<void> saveSettings(OfferingSettings settings) async {
    _c._requireAdmin();
    final ids = settings.categories.map((c) => c.id).toSet();
    if (ids.length != settings.categories.length ||
        settings.categories.length > Limits.offeringCategories ||
        settings.categories.any(
          (c) => c.name.trim().isEmpty || characterCount(c.name.trim()) > TextLimits.offeringCategoryName,
        ) ||
        settings.access.finance.length > 20) {
      throw const CloudException(CloudErrorCode.unknown);
    }
    await _c._b.write(() => _c._b.offeringSettings[_c.churchId] = settings);
  }

  @override
  Stream<List<String>> fillers(String key) => _c._b.watch(() {
    _requireService(key);
    _requireKnows(key);
    return List<String>.of(_fillers[key] ?? const []);
  }, equals: listEquals);

  @override
  Future<void> saveFillers(String key, List<String> fillers) async {
    _requireService(key);
    if (!_c._b.requireMember(_c.churchId).seesOffering(_access) || fillers.length > 20) throw _denied;
    await _c._b.write(() => _fillers[key] = List.of(fillers));
  }

  @override
  Stream<Map<Day, OfferingFilled>> filled(String key, {Day? from}) => _c._b.watch(() {
    _requireService(key);
    _requireKnows(key);
    return {
      for (final MapEntry(key: day, value: (d, by)) in _days(key).entries)
        if (from == null || !day.isBefore(from)) day: OfferingFilled(day: day, none: d.none, by: by),
    };
  }, equals: mapEquals);

  @override
  Stream<Map<Day, OfferingDay>> days(String key, {Day? from}) => _c._b.watch(() {
    _requireService(key);
    if (!_c._b.requireMember(_c.churchId).seesOffering(_access)) throw _denied;
    return {
      for (final MapEntry(key: day, value: (d, _)) in _days(key).entries)
        if (from == null || !day.isBefore(from)) day: d,
    };
  }, equals: mapEquals);

  @override
  Future<Map<Day, OfferingDay>> week(String key) async {
    _requireService(key);
    final me = _c._b.requireMember(_c.churchId);
    if (!me.writesOffering(_access, _fillers[key] ?? const [])) throw _denied;
    final today = _c._b.churches[_c.churchId]!.timeZone.today(_c._b.clock());
    return {
      for (final MapEntry(key: day, value: (d, _)) in _days(key).entries)
        if (day.daysUntil(today) >= 0 && day.daysUntil(today) < 7) day: d,
    };
  }

  @override
  Future<void> save(String key, Day day, OfferingDay? value) async {
    _requireService(key);
    final me = _c._b.requireMember(_c.churchId);
    final church = _c._b.churches[_c.churchId]!;
    if (church.offeringSince == null) throw const CloudException(CloudErrorCode.unknown);
    if (!me.writesOffering(_access, _fillers[key] ?? const [])) throw _denied;
    if (!me.seesOffering(_access)) {
      // A filler fills this week's: not a day to come, not one over a week ago.
      final age = day.daysUntil(church.timeZone.today(_c._b.clock()));
      if (age < 0 || age >= 7) throw _denied;
    }
    final ids = (_c._b.offeringSettings[_c.churchId]?.active ?? const <OfferingCategory>[]).map((c) => c.id);
    final had = _days(key)[day]?.$1.amounts.keys ?? const <String>[];
    if (value != null && !validOfferingDay(value, {...ids, ...had})) {
      throw const CloudException(CloudErrorCode.unknown);
    }
    await _c._b.write(() {
      if (value == null) {
        _days(key).remove(day);
      } else {
        _days(key)[day] = (value, me.uid);
      }
    });
  }
}
