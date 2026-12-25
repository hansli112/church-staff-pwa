import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/state/original_file.dart';

const _channel = MethodChannel('martha/original_file');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory cache;
  late List<MethodCall> opened;

  setUp(() {
    cache = Directory.systemTemp.createTempSync();
    addTearDown(() => cache.deleteSync(recursive: true));
    opened = [];
  });

  /// The phone, opening a file with [answer].
  void phone({Object? Function()? answer}) {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_channel, (call) async {
      if (call.method == 'folder') return '${cache.path}/original_file';
      opened.add(call);
      return answer == null ? true : answer();
    });
    addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));
  }

  List<String> kept() => [for (final f in cache.listSync(recursive: true).whereType<File>()) f.path];

  final bytes = Uint8List.fromList([1, 2, 3]);

  test('opens it by its own name, said to be what it is, under the title given', () async {
    phone();
    expect(await PhoneOriginalFiles().open('主日 服事表.xlsx', bytes, title: '原檔'), isTrue);
    final call = opened.single;
    expect(call.method, 'open');
    final asked = call.arguments as Map<Object?, Object?>;
    expect(asked['title'], '原檔');
    expect(asked['type'], 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
    expect(asked['path'], endsWith('/主日 服事表.xlsx'));
    expect(File(asked['path']! as String).readAsBytesSync(), bytes);
  });

  test('no app to open it with', () async {
    phone(answer: () => false);
    expect(await PhoneOriginalFiles().open('a.pdf', bytes, title: '原檔'), isFalse);
  });

  test('one file at a time, and none once cleared', () async {
    phone();
    final files = PhoneOriginalFiles();
    await files.open('a.pdf', bytes, title: '原檔');
    await files.open('b.pdf', bytes, title: '原檔');
    expect(kept(), [endsWith('/b.pdf')]);
    await files.clear();
    expect(kept(), isEmpty);
    await files.clear();
  });

  for (final (name, ending) in [
    ('../../outside.pdf', '/.._.._outside.pdf'),
    // 255 bytes is the most a name may take, 3 for each of these.
    ('${'服' * 200}.xlsx', '.xlsx'),
  ]) {
    test('a name that cannot be a file\'s own (${name.length} letters) stays in its folder', () async {
      phone();
      expect(await PhoneOriginalFiles().open(name, bytes, title: '原檔'), isTrue);
      expect(kept(), [allOf(startsWith('${cache.path}/original_file/'), endsWith(ending))]);
    });
  }

  test('a store version that cannot open files says so', () async {
    expect(await PhoneOriginalFiles().available(), isFalse);
    await PhoneOriginalFiles().clear();
    phone();
    expect(await PhoneOriginalFiles().available(), isTrue);
  });
}
