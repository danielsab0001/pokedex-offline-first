import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _read(String name) =>
    jsonDecode(File('lib/l10n/$name.arb').readAsStringSync())
        as Map<String, dynamic>;

/// Las claves de texto; las que empiezan por @ son metadatos.
Set<String> _messageKeys(Map<String, dynamic> arb) => {
  for (final key in arb.keys)
    if (!key.startsWith('@')) key,
};

void main() {
  // El español es la plantilla (l10n.yaml): ahí se declaran los placeholders.
  final es = _read('app_es');
  final en = _read('app_en');

  test('los dos idiomas tienen las mismas claves', () {
    final onlyEs = _messageKeys(es).difference(_messageKeys(en));
    final onlyEn = _messageKeys(en).difference(_messageKeys(es));

    expect(onlyEs, isEmpty, reason: 'faltan en inglés');
    expect(onlyEn, isEmpty, reason: 'faltan en español');
  });

  test('cada archivo declara su idioma', () {
    expect(es['@@locale'], 'es');
    expect(en['@@locale'], 'en');
  });

  test('ningún texto está vacío', () {
    for (final arb in [es, en]) {
      for (final key in _messageKeys(arb)) {
        if (key == '@@locale') continue;
        expect((arb[key] as String).trim(), isNotEmpty, reason: key);
      }
    }
  });

  test('los dos idiomas usan los placeholders que declara la plantilla', () {
    for (final key in _messageKeys(es)) {
      final declared =
          ((es['@$key'] as Map<String, dynamic>?)?['placeholders']
                  as Map<String, dynamic>?)
              ?.keys ??
          const <String>[];
      for (final name in declared) {
        expect(es[key] as String, contains('{$name'), reason: 'es.$key');
        expect(en[key] as String, contains('{$name'), reason: 'en.$key');
      }
    }
  });

  test('los textos con plural lo tienen en los dos idiomas', () {
    for (final key in _messageKeys(es)) {
      if ((es[key] as String).contains('plural,')) {
        expect(en[key] as String, contains('plural,'), reason: key);
      }
    }
  });
}
