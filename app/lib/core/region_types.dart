/// Where this phone is, as the region site tells by its IP address
/// (scripts/regions.mjs): in Europe the store apps ask before counting.
enum Region {
  europe,
  elsewhere,

  /// It answered with something else, or not in time.
  unknown,

  /// There was no reaching it, though the phone has a network.
  unreachable,

  /// The phone has no network.
  offline,
}
