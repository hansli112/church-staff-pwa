// What is sent to Crashlytics when something is refused with permissionDenied
// (#175): where it came from and the sign-in state, never who they are.
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/firebase/permission_denied_report.dart';

void main() {
  test('an app uid check says it was the check, the sign-in, the provider and the platform', () {
    final report = PermissionDeniedReport.uidCheck(
      signedIn: true,
      uidChanged: true,
      providers: ['apple.com'],
      platform: 'ios',
    );
    expect(report.toString(), contains('source=uid-check'));
    expect(report.toString(), contains('signedIn=true'));
    expect(report.toString(), contains('uidChanged=true'));
    expect(report.toString(), contains('provider=apple.com'));
    expect(report.toString(), contains('platform=ios'));
  });

  test('no user at all: signedIn false, provider none', () {
    final report = PermissionDeniedReport.uidCheck(signedIn: false, uidChanged: false, providers: [], platform: 'web');
    expect(report.toString(), contains('signedIn=false'));
    expect(report.toString(), contains('provider=none'));
  });

  test('an SDK refusal carries its raw code, and providers are joined', () {
    final report = PermissionDeniedReport.sdk(
      code: 'permission-denied',
      signedIn: true,
      providers: ['google.com', 'password'],
      platform: 'android',
    );
    expect(report.toString(), contains('source=sdk:permission-denied'));
    expect(report.toString(), contains('provider=google.com,password'));
    expect(report.toString(), contains('uidChanged=n/a'));
  });

  PermissionDeniedReport sdk() =>
      PermissionDeniedReport.sdk(code: 'permission-denied', signedIn: true, providers: [], platform: 'ios');

  test('reporting goes through the hook once, even when the reporter is refused itself', () {
    final seen = <Object>[];
    PermissionDeniedReporter.hook = (e, s) {
      seen.add(e);
      PermissionDeniedReporter.report(sdk());
    };
    PermissionDeniedReporter.report(sdk());
    expect(seen, hasLength(1));
    PermissionDeniedReporter.hook = null;
  });

  test('a failing or missing hook never throws', () {
    PermissionDeniedReporter.hook = (e, s) => throw StateError('boom');
    PermissionDeniedReporter.report(sdk());
    PermissionDeniedReporter.hook = null;
    PermissionDeniedReporter.report(sdk());
  });

  test('a refusal while signed out (sign-out, expired session) is not sent', () {
    final seen = <Object>[];
    PermissionDeniedReporter.hook = (e, s) => seen.add(e);
    PermissionDeniedReporter.report(
      PermissionDeniedReport.sdk(code: 'permission-denied', signedIn: false, providers: [], platform: 'ios'),
    );
    PermissionDeniedReporter.report(
      PermissionDeniedReport.uidCheck(signedIn: false, uidChanged: false, providers: [], platform: 'ios'),
    );
    expect(seen, isEmpty);
    PermissionDeniedReporter.report(sdk());
    expect(seen, hasLength(1));
    PermissionDeniedReporter.hook = null;
  });
}
