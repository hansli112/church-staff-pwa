/// 分享服事表's formats, and the one last used on this phone, with the 範圍
/// of each.
library;

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/share_pages.dart';

enum ShareFormat { image, text, table }

/// What 複製 takes to the clipboard, from which format and, of 文字, which
/// 範圍.
typedef CopiedRoster = ({ShareFormat format, RosterRange? range, String text});

const _key = 'rosterShare.format';

/// 圖片 until one was shared, copied or saved.
ShareFormat lastShareFormat(SharedPreferences prefs) =>
    ShareFormat.values.asNameMap()[prefs.getString(_key)] ?? ShareFormat.image;

/// The 範圍 last shared as [format], 圖片 or 文字; null before the first.
RosterRange? lastShareRange(SharedPreferences prefs, ShareFormat format) =>
    RosterRange.values.asNameMap()[prefs.getString(_rangeKey(format))];

String _rangeKey(ShareFormat format) => 'rosterShare.${format.name}Range';

Future<void> keepShareFormat(SharedPreferences prefs, ShareFormat format, {RosterRange? range}) async {
  await prefs.setString(_key, format.name);
  if (range != null) await prefs.setString(_rangeKey(format), range.name);
}
