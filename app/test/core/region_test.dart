import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/region.dart';
import 'package:martha/env.dart';

void main() {
  late HttpServer server;
  late Uri url;

  /// The region site on this machine, answering as [reply] does.
  Future<void> serve(FutureOr<void> Function(HttpResponse response) reply) async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    url = Uri.parse('http://127.0.0.1:${server.port}/region.json');
    server.listen((request) => reply(request.response));
  }

  Future<void> say(HttpResponse response, String body, [int status = 200]) {
    response.statusCode = status;
    response.write(body);
    return response.close();
  }

  for (final (body, status, region) in [
    ('{"ask":false}', 200, Region.elsewhere),
    ('{"ask":true}', 200, Region.europe),
    ('{"ask":"no"}', 200, Region.unknown),
    ('{}', 200, Region.unknown),
    ('<html>Sign in to this Wi-Fi</html>', 200, Region.unknown),
    // A site not there yet says so with a page of its own.
    ('{"ask":false}', 404, Region.unknown),
  ]) {
    test('$status $body is ${region.name}', () async {
      await serve((response) => say(response, body, status));
      expect(await readRegion(url), region);
    });
  }

  test('no answer in time cannot be told', () async {
    await serve((_) {});
    expect(await readRegion(url, within: const Duration(milliseconds: 200)), Region.unknown);
  });

  test('an answer that stops halfway cannot be told', () async {
    await serve((response) async {
      response.write('{"ask":');
      await response.flush();
    });
    expect(await readRegion(url, within: const Duration(milliseconds: 200)), Region.unknown);
  });

  for (final (online, region) in [(false, Region.offline), (true, Region.unreachable)]) {
    test('no connection, the phone ${online ? 'on' : 'off'} a network, is ${region.name}', () async {
      await serve((_) {});
      await server.close(force: true);
      expect(await readRegion(url, online: () async => online), region);
    });
  }

  // Turned on for prod only with its region site there: without the site
  // everyone everywhere is asked (docs/firebase-setup.md).
  test('each project asks its own region site, prod not yet', () {
    expect(Env.dev.regionSite, Uri.parse('https://marthasit-region-dev.web.app/region.json'));
    expect(File('../scripts/regions.mjs').readAsStringSync(), contains("'marthasit-region-dev'"));
    expect(Env.prod.regionSite, isNull);
    expect(Env.emulator.regionSite, isNull);
    expect(Env.demo.regionSite, isNull);
  });
}
