import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'region_types.dart';

/// What [site] answers ({"ask":true|false}), read to its end [within] a
/// time. Never throws.
Future<Region> readRegion(
  Uri site, {
  Duration within = const Duration(seconds: 10),
  Future<bool> Function() online = _online,
}) async {
  final client = HttpClient();
  try {
    return await _read(client, site).timeout(within);
  } on IOException {
    return await online() ? Region.unreachable : Region.offline;
  } catch (_) {
    return Region.unknown;
  } finally {
    client.close(force: true);
  }
}

/// Whether names are looked up at all, as they are where a site is blocked.
/// The name is of a server the app talks to anyway; nothing is sent to it.
Future<bool> _online() async {
  try {
    final found = await InternetAddress.lookup('firestore.googleapis.com').timeout(const Duration(seconds: 5));
    return found.isNotEmpty;
  } catch (_) {
    return false;
  }
}

Future<Region> _read(HttpClient client, Uri site) async {
  final response = await (await client.getUrl(site)).close();
  if (response.statusCode != HttpStatus.ok) return Region.unknown;
  return switch (jsonDecode(await utf8.decodeStream(response))) {
    {'ask': true} => Region.europe,
    {'ask': false} => Region.elsewhere,
    _ => Region.unknown,
  };
}
