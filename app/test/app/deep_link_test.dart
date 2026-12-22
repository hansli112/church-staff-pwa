import 'package:flutter_test/flutter_test.dart';
import 'package:martha/deep_link.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/state/providers.dart';

const loading = AppStage.loading;
const signedOut = AppStage.signedOut;
const unverified = AppStage.unverified;
const noChurch = AppStage.noChurch;
const closed = AppStage.churchClosed;
const ready = AppStage.ready;

/// Signed in, I am in grace and hope; `other` is someone else's church.
final mine = [
  for (final id in ['grace', 'hope'])
    Membership(
      churchId: id,
      member: const Member(uid: 'me', name: '王小明'),
    ),
];

LinkTarget go(AppStage stage, String location) => resolveLink(
  stage,
  stage == signedOut || stage == unverified || stage == noChurch ? const [] : mine,
  Uri.parse(location),
);

const LinkTarget stay = (location: null, church: null, notification: null);

LinkTarget to(String location, {String? church, String? notification}) =>
    (location: location, church: church, notification: notification);

String e(String location) => Uri.encodeComponent(location);

/// Each row: at this stage, this link goes there.
void table(String name, List<(AppStage, String, LinkTarget)> rows) {
  test(name, () {
    for (final (stage, link, want) in rows) {
      expect(go(stage, link), want, reason: '${stage.name} $link');
    }
  });
}

/// Follows [link] through [stages] as the router does: a new stage runs the
/// redirect again where it is, and a redirect is redirected again until one
/// stays. Where it ends, and the church switched to last.
({String at, String? church}) journey(List<AppStage> stages, String link) {
  var at = link;
  String? church;
  for (final stage in stages) {
    for (var hops = 0; ; hops++) {
      expect(hops, lessThan(5), reason: 'redirect loop at $at');
      final next = go(stage, at);
      church = next.church ?? church;
      if (next.location == null) break;
      at = next.location!;
    }
  }
  return (at: at, church: church);
}

/// An invite to someone else's church.
const invite = '/c/other/join/ABC';

void main() {
  table('while loading, waits and remembers where it was going', [
    (loading, invite, to('/loading?from=%2Fc%2Fother%2Fjoin%2FABC')),
    (loading, '/loading?from=%2Fc%2Fother%2Fjoin%2FABC', stay),
    (loading, '/rosters', to('/loading?from=%2Frosters')),
    (loading, '/c/other', to('/loading?from=%2Fc%2Fother')),
  ]);

  table('signed out goes to login, keeping the page asked for', [
    (signedOut, '/loading?from=%2Fc%2Fother%2Fjoin%2FABC', to('/login?from=%2Fc%2Fother%2Fjoin%2FABC')),
    (signedOut, invite, to('/login?from=%2Fc%2Fother%2Fjoin%2FABC')),
    (signedOut, '/home', to('/login?from=%2Fhome')),
    (signedOut, '/c/hope?to=%2Fme', to('/login?from=${e('/c/hope?to=%2Fme')}')),
    (signedOut, '/login', stay),
    (signedOut, '/loading', to('/login')),
  ]);

  table('an email not verified yet verifies first, keeping the page asked for', [
    (unverified, '/login?from=${e(invite)}', to('/verify?from=${e(invite)}')),
    (unverified, invite, to('/verify?from=${e(invite)}')),
    (unverified, '/home', to('/verify?from=%2Fhome')),
    (unverified, '/welcome', to('/verify?from=%2Fwelcome')),
    (unverified, '/c/other', to('/verify?from=%2Fc%2Fother')),
    (unverified, '/loading', to('/verify')),
    (unverified, '/verify', stay),
    (unverified, '/verify?from=${e(invite)}', stay),
    // Deleting the account instead.
    (unverified, '/account', stay),
    // Verified: on to the page asked for, where the stage allows it.
    (noChurch, '/verify?from=${e(invite)}', to(invite)),
    (noChurch, '/verify', to('/welcome')),
    (ready, '/verify', to('/home')),
    (closed, '/verify', to('/closed')),
  ]);

  test('an invite opened before signing up lands on it once the email is verified', () {
    expect(journey([loading, signedOut, loading, unverified, loading, noChurch], invite), (at: invite, church: null));
  });

  table('an invite link opened from LINE keeps its flag through sign-in', [
    (signedOut, '$invite?openExternalBrowser=1', to('/login?from=${e('$invite?openExternalBrowser=1')}')),
    (ready, '/login?from=${e('$invite?openExternalBrowser=1')}', to('$invite?openExternalBrowser=1')),
    (ready, '$invite?openExternalBrowser=1', stay),
  ]);

  table('an invite to a church I am already in opens that church: nothing to join', [
    (ready, '/c/hope/join/ABC', to('/home', church: 'hope')),
    (ready, '/c/hope/join/ABC?openExternalBrowser=1', to('/home', church: 'hope')),
    (ready, '/login?from=${e('/c/hope/join/ABC?openExternalBrowser=1')}', to('/home', church: 'hope')),
    (closed, '/c/hope/join/ABC', to('/home', church: 'hope')),
    (signedOut, '/c/hope/join/ABC', to('/login?from=${e('/c/hope/join/ABC')}')),
  ]);

  table('after sign-in, the page asked for resumes', [
    (noChurch, '/login?from=%2Fc%2Fother%2Fjoin%2FABC', to(invite)),
    (ready, '/login?from=%2Fc%2Fother%2Fjoin%2FABC', to(invite)),
    (closed, '/loading?from=%2Fc%2Fother%2Fjoin%2FABC', to(invite)),
    (ready, '/loading?from=%2Fdev%2Fcomponents', to('/dev/components')),
    (ready, '/login?from=%2Frosters', to('/rosters')),
    // Where the stage allows it: without a church, not the church's pages.
    (noChurch, '/login?from=%2Fhome', to('/welcome')),
    (closed, '/login?from=%2Frosters', to('/closed')),
    // A notification tapped while signed out: its church, at its page.
    (ready, '/login?from=${e('/c/hope?to=%2Fme')}', to('/me', church: 'hope')),
  ]);

  table('no church: welcome, unless joining or deleting the account', [
    (noChurch, '/home', to('/welcome')),
    (noChurch, '/login', to('/welcome')),
    (noChurch, '/welcome/create', stay),
    (noChurch, '/account', stay),
    (noChurch, invite, stay),
    // Right after joining, before the new church has come in.
    (noChurch, '/add-to-home', stay),
    // Images shared from another app: the page says to join one first.
    (noChurch, '/import', stay),
    (signedOut, '/import', to('/login?from=%2Fimport')),
    (closed, '/import', to('/closed')),
    (ready, '/add-to-home', stay),
    (noChurch, '/turn-on-notifications', stay),
    (ready, '/turn-on-notifications', stay),
  ]);

  table('a closed church shows the closed page', [
    (closed, '/rosters', to('/closed')),
    (closed, '/closed', stay),
    (closed, '/account', stay),
    (closed, '/welcome/create', stay),
    (closed, invite, stay),
  ]);

  table('平台後台 opens in no church or a closed one: it is not any church\'s', [
    (noChurch, '/admin', stay),
    (noChurch, '/admin/funding/records', stay),
    (closed, '/admin', stay),
    (closed, '/admin/stats', stay),
    (noChurch, '/login?from=%2Fadmin', to('/admin')),
    (closed, '/login?from=%2Fadmin', to('/admin')),
  ]);

  table('ready: leaves waiting pages for home', [
    (ready, '/loading', to('/home')),
    (ready, '/login', to('/home')),
    (ready, '/welcome', to('/home')),
    (ready, '/closed', to('/home')),
    (ready, '/rosters', stay),
    (ready, invite, stay),
  ]);

  table('ready: joining or starting another church stays', [
    (ready, '/welcome/join/ABC', stay),
    (ready, '/welcome/create', stay),
    (ready, '/welcome/move', stay),
    (ready, '/login?from=%2Fwelcome%2Fcreate', to('/welcome/create')),
  ]);

  table('a church URL of my church switches to it, at its notification page', [
    (ready, '/c/hope', to('/home', church: 'hope')),
    (ready, '/c/hope?to=%2Fme', to('/me', church: 'hope')),
    (ready, '/c/hope?to=%2Frosters%2Fworship%2F2026-10-04', to('/rosters/worship/2026-10-04', church: 'hope')),
    (ready, '/c/grace', to('/home', church: 'grace')),
    (closed, '/c/hope', to('/home', church: 'hope')),
    // Memberships known, the church itself still loading.
    (loading, '/c/hope?to=%2Fme', to('/me', church: 'hope')),
  ]);

  table('a tapped notification names itself, to be counted read; only in a church of mine', [
    (ready, '/c/hope?to=%2Fme&notification=n1', to('/me', church: 'hope', notification: 'n1')),
    (signedOut, '/c/hope?to=%2Fme&notification=n1', to('/login?from=${e('/c/hope?to=%2Fme&notification=n1')}')),
    (ready, '/login?from=${e('/c/hope?to=%2Fme&notification=n1')}', to('/me', church: 'hope', notification: 'n1')),
    (ready, '/c/other?to=%2Fme&notification=n1', stay),
  ]);

  table('a church URL of another church shows it, at every stage with an account', [
    (signedOut, '/c/other', to('/login?from=%2Fc%2Fother')),
    (noChurch, '/c/other', stay),
    (closed, '/c/other', stay),
    (ready, '/c/other', stay),
    (ready, '/c/other?to=%2Fme', stay),
    (noChurch, '/login?from=%2Fc%2Fother', to('/c/other')),
  ]);

  table('an unknown page: the stage decides, ready shows not found', [
    (loading, '/nope', to('/loading?from=%2Fnope')),
    (signedOut, '/nope', to('/login?from=%2Fnope')),
    (noChurch, '/nope', to('/welcome')),
    (closed, '/nope', to('/closed')),
    (ready, '/nope', stay),
    (ready, '/c', stay),
  ]);

  group('from and to never lead to another site', () {
    const bad = ['//evil.com', 'https://evil.com', r'/\evil.com', '/\t/evil.com', 'evil.com', 'javascript:alert(1)'];

    table('from', [
      for (final b in bad) ...[
        (signedOut, '/loading?from=${e(b)}', to('/login')),
        (loading, '/login?from=${e(b)}', to('/loading')),
        (unverified, '/login?from=${e(b)}', to('/verify')),
        (noChurch, '/verify?from=${e(b)}', to('/welcome')),
        (noChurch, '/login?from=${e(b)}', to('/welcome')),
        (closed, '/login?from=${e(b)}', to('/closed')),
        (ready, '/login?from=${e(b)}', to('/home')),
      ],
    ]);

    table('to', [
      for (final b in bad) (ready, '/c/hope?to=${e(b)}', to('/home', church: 'hope')),
    ]);

    test('through sign-in, at every stage it can end in', () {
      for (final b in bad) {
        for (final link in ['/login?from=${e(b)}', '/c/hope?to=${e(b)}', '/login?from=${e('/c/hope?to=${e(b)}')}']) {
          for (final end in [noChurch, closed, ready]) {
            final landed = journey([loading, signedOut, loading, end], link);
            // A `to` left on another church's page is never read.
            expect(Uri.parse(landed.at).path, isNot(contains('evil')), reason: '$link → ${end.name}');
            expect(appLocation(landed.at), landed.at);
          }
        }
      }
    });
  });

  test('a link Android opens the app with is the whole URL: once loaded, still the invite', () {
    const url = 'https://marthasit.com/c/other/join/ABC?openExternalBrowser=1';
    expect(go(loading, url), to('/loading?from=${e('/c/other/join/ABC?openExternalBrowser=1')}'));
    expect(journey([loading, closed], url).at, '/c/other/join/ABC?openExternalBrowser=1');
    expect(journey([loading, signedOut, loading, noChurch], url).at, '/c/other/join/ABC?openExternalBrowser=1');
    expect(journey([loading, ready], 'https://marthasit.com/c/hope'), (at: '/home', church: 'hope'));
  });

  test('a notification tapped while signed out lands on its page in its church', () {
    expect(journey([signedOut, loading, ready], '/c/hope?to=%2Fme'), (at: '/me', church: 'hope'));
    expect(journey([loading, signedOut, loading, ready], invite), (at: invite, church: null));
    expect(journey([loading, signedOut, loading, ready], '/c/hope/join/ABC'), (at: '/home', church: 'hope'));
  });

  test('appLocation keeps only pages of this app', () {
    for (final ok in ['/home', '/c/hope?to=%2Fme', '/me/members/u1']) {
      expect(appLocation(ok), ok);
    }
    for (final no in [null, '', 'home', '//evil.com', 'https://evil.com', r'/\evil.com', '/\n/evil.com']) {
      expect(appLocation(no), isNull, reason: '$no');
    }
  });

  test('churchUrlId reads only /c/ID', () {
    expect(churchUrlId(Uri.parse('/c/grace')), 'grace');
    expect(churchUrlId(Uri.parse('/c/grace?x=1')), 'grace');
    expect(churchUrlId(Uri.parse('/c/grace/join/ABC')), isNull);
    expect(churchUrlId(Uri.parse('/c')), isNull);
    expect(churchUrlId(Uri.parse('/home')), isNull);
  });

  test('inviteChurchId reads only /c/ID/join/CODE', () {
    expect(inviteChurchId(Uri.parse('/c/grace/join/ABC')), 'grace');
    expect(inviteChurchId(Uri.parse('/c/grace/join/ABC?openExternalBrowser=1')), 'grace');
    expect(inviteChurchId(Uri.parse('/c/grace')), isNull);
    expect(inviteChurchId(Uri.parse('/c/grace/join')), isNull);
    expect(inviteChurchId(Uri.parse('/welcome/join/ABC')), isNull);
  });

  group('getAppFirst: a church link before signing in, in a phone’s browser', () {
    String? first(String at, String? location, {bool offerApp = true}) =>
        getAppFirst(Uri.parse(at), location, offerApp: offerApp);
    final login = '/login?from=${e('$invite?openExternalBrowser=1')}';
    final getApp = '/get-app?from=${e('$invite?openExternalBrowser=1')}';

    test('signing in to open an invite or a church URL is /get-app, which stays', () {
      expect(first(invite, login), getApp);
      expect(first('/c/other', '/login?from=${e('/c/other')}'), '/get-app?from=${e('/c/other')}');
      expect(first(getApp, null), isNull);
    });

    test('a page that is no church’s link signs in, at /login', () {
      expect(first('/home', '/login?from=${e('/home')}'), '/login?from=${e('/home')}');
      expect(first('/login', null), isNull);
    });

    test('not offering the app (a computer, 用網頁版 chosen), /get-app is /login', () {
      expect(first(invite, login, offerApp: false), login);
      expect(first(getApp, null, offerApp: false), login);
    });

    test('the email form asked for stays at /login', () {
      final email = '/login?from=${e(invite)}&email=1';
      expect(first(email, null), isNull);
    });

    test('other pages and stages are left alone', () {
      expect(first(invite, '/loading?from=${e(invite)}'), '/loading?from=${e(invite)}');
      expect(first('/home', null), isNull);
    });

    test('signed out, /get-app is a page to wait on; signed in, it goes on to the link', () {
      expect(go(signedOut, getApp), stay);
      expect(journey([signedOut, noChurch], getApp).at, '$invite?openExternalBrowser=1');
    });
  });
}
