import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/state/home_widget.dart';
import 'package:martha/state/providers.dart';

const _channel = MethodChannel('martha/home_widget');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void phone(Future<Object?>? Function(MethodCall call)? handler) {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_channel, handler);
    addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));
  }

  test('reads what the widget has, and gives it what is new', () async {
    var kept = 'before';
    phone((call) async {
      if (call.method == 'shown') return kept;
      if (call.method == 'show') kept = call.arguments as String;
      return null;
    });
    const widget = PhoneHomeWidget();
    expect(await widget.shown(), 'before');
    await widget.show('after');
    expect(kept, 'after');
  });

  test('a patch on a store version from before there was one', () async {
    phone(null);
    expect(await const PhoneHomeWidget().shown(), isNull);
  });

  test('one that cannot be read is not one there is none of', () async {
    phone((_) => throw PlatformException(code: 'home_widget'));
    await expectLater(const PhoneHomeWidget().shown(), throwsA(isA<PlatformException>()));
    expect(await HomeWidgetWriter(const PhoneHomeWidget()).atStart, '');
  });

  test('the web build has none', () {
    final web = ProviderContainer(overrides: [isWebProvider.overrideWithValue(true)]);
    addTearDown(web.dispose);
    expect(web.read(homeWidgetProvider), isA<NoHomeWidget>());
  });
}
