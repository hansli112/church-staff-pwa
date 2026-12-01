import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the app draws only rounded Material Symbols: the web build leaves out the other styles', () {
    // scripts/fingerprint-fonts.mjs drops MaterialSymbolsOutlined and
    // MaterialSymbolsSharp from the web build (19 MB the page downloaded
    // before its first frame); an icon in either would draw as a blank.
    final symbol = RegExp(r'\bSymbols\.([a-z][a-z0-9_]*)');
    final others = [
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('.dart'))
          for (final m in symbol.allMatches(f.readAsStringSync()))
            if (!m.group(1)!.endsWith('_rounded')) '${f.path}: ${m.group(0)}',
    ];
    expect(others, isEmpty, reason: 'use the _rounded icon, or keep its style in scripts/fingerprint-fonts.mjs');
    final styles = RegExp(r'MaterialSymbols(?:Outlined|Sharp)|SymbolStyle\.(?:outlined|sharp)');
    final named = [
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('.dart') && styles.hasMatch(f.readAsStringSync())) f.path,
    ];
    expect(named, isEmpty, reason: 'scripts/fingerprint-fonts.mjs drops these styles from the web build');
  });
}
