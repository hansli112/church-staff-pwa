/// How the app orders people by name: 注音 (Bopomofo) order, as a Taiwan
/// phone book or contact list does. The one place names are compared; every
/// list of people by name goes through [compareNames], and so do the names of
/// 小組 and 其他聚會 where nobody has put them in order.
library;

import 'zhuyin_data.dart';

const _keyBase = 0x3400;

/// Character (code unit) -> its 注音 key; built on first use.
final Map<int, int> _keys = () {
  final map = <int, int>{};
  for (var i = 0; i < zhuyinChars.length; i++) {
    map[zhuyinChars.codeUnitAt(i)] = zhuyinKeys.codeUnitAt(i) - _keyBase;
  }
  return map;
}();

// A character's place: its 注音 first, then // point, then a Latin letter (case folded), so Chinese names come before
// English ones.
const _known = 0, _other = 1, _latin = 2;

(int, int) _place(int unit) {
  final key = _keys[unit];
  if (key != null) return (_known, key);
  final isLatin = (unit >= 0x41 && unit <= 0x5A) || (unit >= 0x61 && unit <= 0x7A);
  if (isLatin) return (_latin, unit | 0x20);
  return (_other, unit);
}

/// Orders [a] and [b] by 注音: by the 注音 of each character in turn (the
/// symbols ㄅㄆㄇㄈ... ㄦ, ㄧㄨㄩ, then the tone), a name that is the start of
/// the other first. A character the table does not have comes after the ones
/// it has, by code unit; English names come after Chinese ones and compare
/// without regard to case. Names equal but for case still compare unequal
/// (by code unit), so the order is total. Spaces around a name do not count.
int compareNames(String a, String b) {
  final byName = _compare(a.trim(), b.trim());
  return byName != 0 ? byName : a.compareTo(b);
}

int _compare(String a, String b) {
  final n = a.length < b.length ? a.length : b.length;
  for (var i = 0; i < n; i++) {
    final x = a.codeUnitAt(i), y = b.codeUnitAt(i);
    if (x == y) continue;
    final (cx, vx) = _place(x);
    final (cy, vy) = _place(y);
    if (cx != cy) return cx.compareTo(cy);
    if (vx != vy) return vx.compareTo(vy);
    // Two different characters read alike (江 姜): by code unit, so one
    // surname's names are not split by another's.
    if (cx == _known) return x.compareTo(y);
  }
  return a.length.compareTo(b.length);
}
