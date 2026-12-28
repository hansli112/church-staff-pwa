import 'domain/models.dart';
import 'state/providers.dart';

/// Where a link takes someone: the [location] to go to (null stays where
/// the link points), the [church] to switch to first, and the
/// [notification] of its 通知列表 that was tapped to get there.
typedef LinkTarget = ({String? location, String? church, String? notification});

const LinkTarget _stay = (location: null, church: null, notification: null);

LinkTarget _go(String location) => (location: location, church: null, notification: null);

/// Where someone opening [uri] goes, given the app [stage] and the churches
/// they are in. Every way into a page comes through here: a typed or shared
/// URL, an invite link, a church URL (`/c/ID`, also a home-screen shortcut
/// and a notification's link with `?to=`), and the page someone was going
/// to before signing in (`from`).
///
/// Pure: the router applies it, and switches church when asked.
LinkTarget resolveLink(AppStage stage, List<Membership> memberships, Uri link) {
  // Android opens the app with the whole URL (https://marthasit.com/c/…):
  // its page is the path and query, kept in `from` while the app loads.
  final uri = link.hasAuthority ? Uri(path: link.path, query: link.hasQuery ? link.query : null) : link;
  // A church URL of one of my churches opens that church, at `?to=` if
  // given (a notification's page, with the notification). Someone else sees
  // the church's page. So does an invite to a church I am already in:
  // nothing to join.
  final cid = churchUrlId(uri) ?? inviteChurchId(uri);
  if (cid != null && memberships.any((m) => m.churchId == cid)) {
    return (
      location: appLocation(uri.queryParameters['to']) ?? '/home',
      church: cid,
      notification: uri.queryParameters['notification'],
    );
  }

  final path = uri.path;
  bool at(String prefix) => path == prefix || path.startsWith('$prefix/');
  final from = appLocation(uri.queryParameters['from']);

  bool waiting() => isWaitingPage(uri);

  /// Away from the page asked for (an invite link, a deep link), which goes
  /// along in `from` so they land there once signed in.
  LinkTarget away(String target) {
    final keep = from ?? (waiting() ? null : appLocation(uri.toString()));
    return _go(keep == null ? target : '$target?from=${Uri.encodeComponent(keep)}');
  }

  /// Leaves a waiting page for [from], wherever this stage sends that.
  LinkTarget resume(String fallback) {
    if (from == null) return _go(fallback);
    final again = resolveLink(stage, memberships, Uri.parse(from));
    return again.location == null ? _go(from) : again;
  }

  switch (stage) {
    case AppStage.loading:
      return at('/loading') ? _stay : away('/loading');
    case AppStage.signedOut:
      return at('/login') || at('/get-app') ? _stay : away('/login');
    case AppStage.unverified:
      if (at('/verify') || at('/account')) return _stay;
      return away('/verify');
    case AppStage.noChurch:
      // 加入主畫面, 開啟通知 and 從哪裡知道 come right after joining or
      // creating, maybe before the church has come in.
      // 平台後台 is no church's: it opens in none.
      // Images shared to the app: their page says to join one first.
      if (at('/welcome') ||
          at('/c') ||
          at('/account') ||
          at('/admin') ||
          at('/dev') ||
          at('/add-to-home') ||
          at('/turn-on-notifications') ||
          at('/heard-from') ||
          at('/import')) {
        return _stay;
      }
      if (waiting()) return resume('/welcome');
      return _go('/welcome');
    case AppStage.churchClosed:
      if (at('/closed') || at('/c') || at('/account') || at('/admin') || at('/welcome') || at('/dev')) {
        return _stay;
      }
      if (waiting()) return resume('/closed');
      return _go('/closed');
    case AppStage.ready:
      // Joining or starting another church, from 切換教會: only the
      // welcome page itself is for someone in no church.
      if (at('/welcome') && path != '/welcome') return _stay;
      if (waiting() || at('/welcome') || at('/closed')) {
        return resume('/home');
      }
      return _stay;
  }
}

/// Whether [uri] is a page that only waits for the next stage (loading,
/// signing in, verifying the email), never somewhere to come back to.
bool isWaitingPage(Uri uri) =>
    const ['/loading', '/login', '/get-app', '/verify'].any((p) => uri.path == p || uri.path.startsWith('$p/'));

/// Whether [uri] is a page the app itself puts up in place of the one
/// open, which may come back: a waiting page, or the closed page, also there
/// for a church that has not come in.
bool isStandInPage(Uri uri) => isWaitingPage(uri) || uri.path == '/closed';

/// Signing in to open a church's link (an invite link, a church URL) on a
/// phone's browser offers the app first ([offerApp]), on a page of its own,
/// `/get-app`, which GA4 counts apart from signing in; `/login` otherwise.
/// [location] is where [resolveLink] goes from [at], null staying there;
/// this is where to go instead, null still staying.
String? getAppFirst(Uri at, String? location, {required bool offerApp}) {
  final to = location == null ? at : Uri.parse(location);
  if (to.path != '/login' && to.path != '/get-app') return location;
  final from = appLocation(to.queryParameters['from']);
  final link = from == null ? null : Uri.parse(from);
  final church = link != null && (churchUrlId(link) != null || inviteChurchId(link) != null);
  // Asked for the email form: signing in here was chosen.
  final page = offerApp && church && !to.queryParameters.containsKey('email') ? '/get-app' : '/login';
  if (to.path == page) return location;
  return to.replace(path: page).toString();
}

/// The scheme of the URL the iPhone's share extension opens the app with,
/// once it has kept the images (Info.plist, ShareViewController.swift). Only
/// that: not a link to a page.
const shareExtensionScheme = 'app.marthasit.share';

/// The church ID of a church URL (`/c/ID`), or null.
String? churchUrlId(Uri uri) {
  final parts = uri.pathSegments;
  return parts.length == 2 && parts[0] == 'c' && parts[1].isNotEmpty ? parts[1] : null;
}

/// The church ID of an invite link (`/c/ID/join/CODE`), or null.
String? inviteChurchId(Uri uri) {
  final parts = uri.pathSegments;
  return parts.length == 4 && parts[0] == 'c' && parts[1].isNotEmpty && parts[2] == 'join' ? parts[1] : null;
}

/// [link] if it is a page of this app: a path from the root, no scheme, no
/// host. Null for anything else, so `from`, `to` and a notification's link
/// never lead to another site.
String? appLocation(String? link) {
  if (link == null || !link.startsWith('/') || link.startsWith('//')) return null;
  // Browsers read `\` as `/` and drop tabs and newlines: `/\host` and
  // `/\t/host` are `//host` to them.
  if (link.contains(r'\') || link.codeUnits.any((c) => c < 0x20 || c == 0x7f)) return null;
  return link;
}
