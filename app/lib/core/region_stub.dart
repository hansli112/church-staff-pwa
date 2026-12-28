import 'region_types.dart';

/// The web asks in its page's script (landing/consent.js).
Future<Region> readRegion(Uri site, {Duration within = Duration.zero, Future<bool> Function()? online}) async =>
    Region.unknown;
