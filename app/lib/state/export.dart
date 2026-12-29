import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../core/where_it_opens.dart';
import '../data/backend.dart';
import '../domain/export.dart';
import 'attendance.dart';
import 'providers.dart';

/// Hands a file to the person: the share sheet on phones, the app or a
/// browser (save to Files, send to a chat…), a download on a computer's
/// browser. Overridden in tests.
abstract interface class FileSaver {
  /// False when the person closed the share sheet without using it. A
  /// download is true: the browser does not say what became of it.
  Future<bool> save(String name, Uint8List bytes, String mimeType);

  /// Hands [files], each a name and its bytes, over at once, in order: one
  /// share sheet for all, called [title] in the app's, or a download each.
  /// Answers as [save] does.
  Future<bool> saveAll(List<(String, Uint8List)> files, String mimeType, {required String title});
}

/// How [FileSaver] hands a file of [mimeType] over, as GA4's `share` says it:
/// in a browser only pictures go to the share sheet, and only a phone's.
String sentBy(String mimeType, {bool web = kIsWeb, TargetPlatform? platform}) =>
    web && !(isPhoneBrowser(platform ?? defaultTargetPlatform, web: web) && mimeType.startsWith('image/'))
    ? 'download'
    : 'share';

/// Whether the picture to share is drawn before 分享 is tapped, to be handed
/// over in the tap itself. Overridden in tests.
final drawsBeforeTapProvider = Provider<bool>((ref) => isPhoneBrowser(defaultTargetPlatform, web: kIsWeb));

class PlatformFileSaver implements FileSaver {
  const PlatformFileSaver({this.web = kIsWeb, this.platform, this.share, this.download = _download});

  final bool web;

  /// Null for [defaultTargetPlatform]: in a browser, the phone's or computer's.
  final TargetPlatform? platform;

  /// Null for [SharePlus.instance].
  final Future<ShareResult> Function(ShareParams params)? share;

  final Future<void> Function(XFile file, String name) download;

  static Future<void> _download(XFile file, String name) => file.saveTo(name);

  /// Between two downloads: a browser may drop one asked for in the same
  /// moment as another.
  static const _between = Duration(milliseconds: 400);

  @override
  Future<bool> save(String name, Uint8List bytes, String mimeType) => saveAll([(name, bytes)], mimeType, title: name);

  @override
  Future<bool> saveAll(List<(String, Uint8List)> files, String mimeType, {required String title}) async {
    final all = [for (final (name, bytes) in files) XFile.fromData(bytes, name: name, mimeType: mimeType)];
    final names = [for (final (name, _) in files) name];
    Future<bool> downloadAll() async {
      for (final (i, file) in all.indexed) {
        if (i > 0) await Future<void>.delayed(_between);
        await download(file, names[i]);
      }
      return true;
    }

    if (sentBy(mimeType, web: web, platform: platform) == 'download') return downloadAll();
    try {
      final result = await (share ?? SharePlus.instance.share)(
        ShareParams(
          files: all,
          fileNameOverrides: names,
          // The app's share sheet shows it above the files; a browser's would
          // share it too, as a text beside the picture.
          title: web ? null : title,
          // Ours below, which also covers a browser with no canShare.
          downloadFallbackEnabled: !web,
        ),
      );
      return result.status != ShareResultStatus.dismissed;
    } catch (_) {
      if (!web) rethrow;
      // The browser cannot share files, or too long after the tap.
      return downloadAll();
    }
  }
}

final fileSaverProvider = Provider<FileSaver>((ref) => const PlatformFileSaver());

/// How long 匯出資料 waits for the church to be read before it says the
/// connection failed.
const exportWait = Duration(seconds: 30);

/// Reads everything an admin can see of the current church, once; the
/// 人數 of its meetings too, with 人數統計 on. Not all read in
/// [exportWait], it throws a [CloudException] unavailable.
Future<ChurchSnapshot> loadChurchSnapshot(WidgetRef ref) => _loadChurchSnapshot(
  ref,
).timeout(exportWait, onTimeout: () => throw const CloudException(CloudErrorCode.unavailable));

Future<ChurchSnapshot> _loadChurchSnapshot(WidgetRef ref) async {
  final data = ref.churchData;
  final ((church, services, members, pending, staffOrders, rosters, calendar, link, webhook), attendance) = await (
    (
      data.church().first,
      data.services().first,
      data.readOnce.members(),
      data.readOnce.pendingMembers(),
      data.readOnce.staffOrders(),
      data.readOnce.rosters(),
      data.calendar.settings().first,
      data.churchLink.watch().first,
      data.webhook.watch().first,
    ).wait,
    loadAttendanceLines(ref),
  ).wait;
  return ChurchSnapshot(
    church: church!,
    services: services,
    members: members,
    pendingMembers: pending,
    staffOrders: staffOrders,
    rosters: rosters,
    calendar: calendar,
    link: link,
    webhook: webhook,
    attendance: attendance,
  );
}
