/// 分享服事表's formats, and the one last used on this phone.
library;

import 'package:shared_preferences/shared_preferences.dart';

enum ShareFormat { image, text, table }

/// What 複製 takes to the clipboard, and from which format.
typedef CopiedRoster = ({ShareFormat format, String text});

const _key = 'rosterShare.format';

/// 圖片 until one was shared, copied or saved.
ShareFormat lastShareFormat(SharedPreferences prefs) =>
    ShareFormat.values.asNameMap()[prefs.getString(_key)] ?? ShareFormat.image;

Future<void> keepShareFormat(SharedPreferences prefs, ShareFormat format) => prefs.setString(_key, format.name);
