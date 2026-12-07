import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/invite_link.dart';

void main() {
  test('the code of an invite link, upper-cased', () {
    expect(inviteCodeInText('https://marthasit.com/c/abcd/join/ab12cd34ef'), 'AB12CD34EF');
    expect(inviteCodeInText('  https://marthasit.com/c/abcd/join/AB12?openExternalBrowser=1 '), 'AB12');
    expect(inviteCodeInText('https://marthasit.com/welcome/join/AB12'), 'AB12');
  });

  test('a link inside a longer message is found', () {
    expect(inviteCodeInText('加入我們：https://marthasit.com/c/abcd/join/AB12 謝謝'), 'AB12');
  });

  test('a link without its https:// is found when it is this app\'s own site', () {
    expect(inviteCodeInText('marthasit.com/c/abcd/join/ab12'), 'AB12');
    expect(inviteCodeInText('marthasit-dev.web.app/c/abcd/join/AB12?openExternalBrowser=1'), 'AB12');
    expect(inviteCodeInText('example.com/c/abcd/join/AB12'), isNull);
  });

  test('full-width punctuation right after a link is not part of it', () {
    expect(inviteCodeInText('連結：https://marthasit.com/c/abcd/join/AB12。'), 'AB12');
    expect(inviteCodeInText('「https://marthasit.com/c/abcd/join/AB12」'), 'AB12');
    expect(inviteCodeInText('https://marthasit.com/c/abcd/join/AB12，謝謝'), 'AB12');
  });

  test('anything else is no invite link', () {
    expect(inviteCodeInText(''), isNull);
    expect(inviteCodeInText('恩典堂'), isNull);
    expect(inviteCodeInText('AB12CD34EF'), isNull);
    expect(inviteCodeInText('https://marthasit.com/c/abcd'), isNull);
    expect(inviteCodeInText('https://example.com/join/AB12'), isNull);
    expect(inviteCodeInText('https://marthasit.com/c/abcd/join/'), isNull);
  });
}
