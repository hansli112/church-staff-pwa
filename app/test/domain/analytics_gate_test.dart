import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/analytics_gate.dart';

/// Google Analytics as the gate drives it: every call, in order.
class _Calls implements Analytics {
  final calls = <String>[];

  @override
  void setUserId(String? id) => calls.add('uid $id');
  @override
  void setUserProperty(String name, String? value) => calls.add('$name $value');
  @override
  void logEvent(String name, [Map<String, Object>? parameters]) =>
      calls.add(parameters == null ? 'event $name' : 'event $name $parameters');
  @override
  void logScreenView(String name) => calls.add('screen $name');
  @override
  Future<void> logTransaction(String id) async => calls.add('transaction $id');
  @override
  void setCollectionEnabled(bool enabled) => calls.add('enabled $enabled');
  @override
  void forget() => calls.add('forget');
}

void main() {
  late _Calls sdk;
  late int opened;
  late int allowedTimes;
  late GatedAnalytics gate;

  setUp(() {
    sdk = _Calls();
    opened = 0;
    allowedTimes = 0;
    gate = GatedAnalytics(() {
      opened++;
      return sdk;
    }, onAllowed: () => allowedTimes++);
  });

  void use() {
    gate.setUserId('u1');
    gate.setUserProperty('church_id', 'grace');
    gate.setUserProperty('role', 'admin');
    gate.logScreenView('/home');
    gate.logEvent('login', {'method': 'google'});
  }

  test('nothing touches Analytics before it is allowed', () {
    use();
    expect(opened, 0);
    expect(allowedTimes, 0);
  });

  test('allowed: who, which church, the role, then what was counted while deciding', () {
    use();
    gate.allow(europe: false);
    expect(opened, 1);
    expect(allowedTimes, 1);
    expect(sdk.calls, ['uid u1', 'church_id grace', 'role admin', 'screen /home', 'event login {method: google}']);
    gate.logEvent('share');
    expect(sdk.calls.last, 'event share');
  });

  test('at most 20 wait for the decision', () {
    for (var i = 0; i < 25; i++) {
      gate.logEvent('e$i');
    }
    gate.allow(europe: false);
    expect(sdk.calls.where((c) => c.startsWith('event')), hasLength(20));
    expect(sdk.calls.last, 'event e19');
  });

  test('同意 pressed: what happened before the press is not sent after it', () {
    use();
    gate.allow(europe: true, pressed: true);
    expect(sdk.calls.where((c) => c.startsWith('event')), isEmpty);
    // The page open when it was pressed is counted.
    expect(sdk.calls, ['uid u1', 'church_id null', 'role admin', 'screen /home']);
    gate.logEvent('share');
    expect(sdk.calls.last, 'event share');
  });

  test('refused (asked, or said no): what waited is dropped, and Analytics is never opened', () {
    use();
    gate.block();
    gate.logEvent('while_asking');
    expect(opened, 0);
    gate.allow(europe: false);
    expect(sdk.calls.where((c) => c.startsWith('event')), isEmpty);
    // The page open when it was allowed is counted.
    expect(sdk.calls, ['uid u1', 'church_id grace', 'role admin', 'screen /home']);
  });

  test('taken back: collection off and nothing more; allowed again: on, with who and where', () {
    gate.allow(europe: false);
    use();
    sdk.calls.clear();
    gate.block();
    gate.logEvent('after');
    gate.setUserProperty('church_id', 'hope');
    expect(sdk.calls, ['enabled false']);
    sdk.calls.clear();
    gate.allow(europe: false);
    expect(sdk.calls, ['enabled true', 'uid u1', 'church_id hope', 'role admin', 'screen /home']);
    expect(opened, 1);
  });

  test('in Europe no church ID: not as a property, which is cleared, nor in an event', () {
    gate.setUserProperty('church_id', 'grace');
    gate.allow(europe: true);
    expect(sdk.calls, ['uid null', 'church_id null', 'role null']);
    sdk.calls.clear();
    gate.setUserProperty('church_id', 'hope');
    gate.logEvent('join_group', {'method': 'invite', 'church_id': 'hope'});
    expect(sdk.calls, ['church_id null', 'event join_group {method: invite}']);
  });

  test('learning late that it is not Europe gives the church back', () {
    gate.setUserProperty('church_id', 'grace');
    gate.allow(europe: true);
    sdk.calls.clear();
    gate.allow(europe: false);
    expect(sdk.calls, ['church_id grace']);
    expect(allowedTimes, 1);
  });

  // The store apps (#311): the native SDK runs, and counts by itself, before
  // anyone decides.
  group('an SDK already running', () {
    setUp(() => gate = GatedAnalytics(() => sdk, running: true));

    test('is stopped while it is being decided, and nothing reaches it', () {
      gate.hold();
      use();
      expect(sdk.calls, ['enabled false']);
    });

    test('allowed once decided: on again, with who and what waited', () {
      gate.hold();
      use();
      sdk.calls.clear();
      gate.allow(europe: false);
      expect(sdk.calls, [
        'enabled true',
        'uid u1',
        'church_id grace',
        'role admin',
        'screen /home',
        'event login {method: google}',
      ]);
    });

    test('refused: off, and what waited never comes, nor after agreeing later', () {
      gate.hold();
      use();
      gate.block();
      gate.allow(europe: true, pressed: true);
      expect(sdk.calls, [
        'enabled false',
        'enabled true',
        'uid u1',
        'church_id null',
        'role admin',
        'screen /home',
      ]);
    });

    test('taken back: off at once, then what the phone kept is forgotten', () {
      gate.allow(europe: true);
      sdk.calls.clear();
      gate.block(forget: true);
      use();
      expect(sdk.calls, ['enabled false', 'forget']);
    });

    test('a choice run out: stopped until decided anew', () {
      gate.allow(europe: true);
      sdk.calls.clear();
      gate.hold();
      gate.logEvent('while_deciding');
      expect(sdk.calls, ['enabled false']);
    });

    test('a payment while deciding waits, and is counted once allowed', () async {
      gate.hold();
      final counted = gate.logTransaction('t1');
      expect(sdk.calls, ['enabled false']);
      gate.allow(europe: false);
      await counted;
      expect(sdk.calls, contains('transaction t1'));
    });

    test('a payment while deciding is dropped when refused, and nobody waits on it', () async {
      gate.hold();
      final counted = gate.logTransaction('t1');
      gate.block();
      await counted;
      expect(sdk.calls, isNot(contains('transaction t1')));
    });
  });
}
