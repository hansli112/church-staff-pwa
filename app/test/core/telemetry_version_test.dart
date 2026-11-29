import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/telemetry.dart';
import 'package:martha/data/backend.dart';

/// Keeps what a web error report sends.
class _Cloud implements CloudApi {
  final sent = <Map<Symbol, Object?>>[];

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName != #logError) return super.noSuchMethod(invocation);
    sent.add(invocation.namedArguments);
    return Future<void>.value();
  }
}

void main() {
  test('a web error says which build it came from', () {
    final cloud = _Cloud();
    FirebaseTelemetry(
      cloud: cloud,
      analytics: false,
      version: '3e4cdab-0123456789abcdef0123',
      web: true,
    ).recordError(StateError('boom'), StackTrace.empty);
    expect(cloud.sent.single[#version], '3e4cdab-0123456789abcdef0123');
  });

  test('the build: the commit, then the release 關於 shows; the release alone when the build has no commit', () {
    expect(webErrorVersion('0123456789abcdef0123', commit: '3e4cdab'), '3e4cdab-0123456789abcdef0123');
    expect(webErrorVersion('0123456789abcdef0123', commit: ''), '0123456789abcdef0123');
    expect(webErrorVersion('development', commit: ''), 'development');
  });
}
