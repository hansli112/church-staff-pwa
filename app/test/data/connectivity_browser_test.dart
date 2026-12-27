@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/connectivity.dart';
import 'package:web/web.dart' as web;

// While Safari asks whether to download a file it fails every request, with
// no offline or online event: what a request found then has to be let go.

void main() {
  test('back in front of a browser that is online, a failed request no longer counts', () async {
    final connectivity = TransportConnectivity(browserHints: true);
    addTearDown(connectivity.close);
    connectivity.observe(false);
    web.window.dispatchEvent(web.Event('focus'));
    await Future<void>.delayed(Duration.zero);
    expect(connectivity.online, isTrue);
  });
}
