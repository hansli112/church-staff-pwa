import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'region_types.dart';

/// What [site] answers ({"ask":true|false}), read to its end [within] a
/// time. Never throws.
Future<Region> readRegion(Uri site, {Duration within = const Duration(seconds: 10)}) async {
  final client = HttpClient();
  try {
    return await _read(client, site).timeout(within);
  } on IOException {
    return Region.offline;
  } catch (_) {
    return Region.unknown;
  } finally {
    client.close(force: true);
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
