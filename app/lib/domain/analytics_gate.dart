/// The few calls made to Google Analytics.
abstract interface class Analytics {
  void setUserId(String? id);
  void setUserProperty(String name, String? value);
  void logEvent(String name, [Map<String, Object>? parameters]);
  void logScreenView(String name);
  Future<void> logTransaction(String id);
  void setCollectionEnabled(bool enabled);
}

/// The church's ID, as a user property and an event parameter. In Europe it
/// is never sent: with it, what is counted could say what someone believes
/// (GDPR article 9).
const churchIdKey = 'church_id';

/// Analytics behind the cookie consent (web, #306): until [allow], nothing
/// reaches it, and it is not even opened (the SDK writes its cookie at the
/// first call). While it is being decided, up to [waiting] events are kept;
/// [block] drops them.
class GatedAnalytics implements Analytics {
  GatedAnalytics(this._open, {this.onAllowed});

  static const waiting = 20;

  final Analytics Function() _open;

  /// The first time it is allowed, once the SDK has who is here.
  final void Function()? onAllowed;

  Analytics? _sdk;
  bool _allowed = false;
  bool _decided = false;
  bool _europe = true;
  final _kept = <void Function()>[];

  String? _userId;
  final _properties = <String, String?>{churchIdKey: null, 'role': null};
  String? _screen;

  /// [pressed]: 同意 was just pressed, so what waited is dropped: only what
  /// happens from then on is counted. Without it, counting was allowed all
  /// along and only not yet known to be (the region, a choice kept here).
  void allow({required bool europe, bool pressed = false}) {
    _decided = true;
    if (pressed) _kept.clear();
    if (_allowed) {
      if (europe != _europe) {
        _europe = europe;
        _sdk!.setUserProperty(churchIdKey, _sent(churchIdKey));
      }
      return;
    }
    _europe = europe;
    _allowed = true;
    final again = _sdk != null;
    final sdk = _sdk ??= _open();
    if (again) sdk.setCollectionEnabled(true);
    sdk.setUserId(_userId);
    for (final name in _properties.keys) {
      sdk.setUserProperty(name, _sent(name));
    }
    // What waited says which pages were up; else the one up now.
    if (_kept.isEmpty && _screen != null) sdk.logScreenView(_screen!);
    for (final call in _kept) {
      call();
    }
    _kept.clear();
    if (!again) onAllowed?.call();
  }

  void block() {
    _decided = true;
    _kept.clear();
    if (!_allowed) return;
    _allowed = false;
    _sdk!.setCollectionEnabled(false);
  }

  String? _sent(String name) => name == churchIdKey && _europe ? null : _properties[name];

  void _count(void Function() call) {
    if (_allowed) {
      call();
    } else if (!_decided && _kept.length < waiting) {
      _kept.add(call);
    }
  }

  @override
  void setUserId(String? id) {
    _userId = id;
    if (_allowed) _sdk!.setUserId(id);
  }

  @override
  void setUserProperty(String name, String? value) {
    _properties[name] = value;
    if (_allowed) _sdk!.setUserProperty(name, _sent(name));
  }

  @override
  void logEvent(String name, [Map<String, Object>? parameters]) => _count(() {
    final sent = _europe && parameters != null ? ({...parameters}..remove(churchIdKey)) : parameters;
    _sdk!.logEvent(name, sent);
  });

  @override
  void logScreenView(String name) {
    _screen = name;
    _count(() => _sdk!.logScreenView(name));
  }

  @override
  Future<void> logTransaction(String id) async {
    if (_allowed) await _sdk!.logTransaction(id);
  }

  @override
  void setCollectionEnabled(bool enabled) {
    if (_allowed) _sdk!.setCollectionEnabled(enabled);
  }
}
