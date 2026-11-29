import 'package:flutter_test/flutter_test.dart';
import 'package:pokedex/features/pokemon/data/evolution_link_reader.dart';
import 'package:pokedex/features/pokemon/data/pokemon_detail_record.dart';

Map<String, dynamic> _row(
  String trigger, {
  int? level,
  int? happiness,
  String time = '',
  Map<String, dynamic>? item,
}) => {
  'evolutiontrigger': {'name': trigger},
  'min_level': level,
  'min_happiness': happiness,
  'time_of_day': time,
  'item': item,
};

Map<String, dynamic> _item(String slug, {String? en, String? es}) => {
  'name': slug,
  'itemnames': [
    if (es != null) {'language_id': 7, 'name': es},
    if (en != null) {'language_id': 9, 'name': en},
  ],
};

EvolutionLinkRecord _link(List<Map<String, dynamic>> rows) =>
    readEvolutionLink({'pokemonevolutions': rows}, fromId: 133, toId: 470);

void main() {
  test('entre varias condiciones elige el objeto (Leafeon)', () {
    final leafStone = _row(
      'use-item',
      item: _item('leaf-stone', en: 'Leaf Stone', es: 'Piedra Hoja'),
    );
    final link = _link([
      for (var i = 0; i < 3; i++) _row('level-up'),
      leafStone,
      _row('level-up'),
      leafStone,
    ]);

    expect(link.fromSpeciesId, 133);
    expect(link.toSpeciesId, 470);
    expect(link.triggerKind, 'use-item');
    expect(link.itemSlug, 'leaf-stone');
    expect(link.itemNameEn, 'Leaf Stone');
    expect(link.itemNameEs, 'Piedra Hoja');
  });

  test('la amistad y la hora van juntas (Espeon)', () {
    final link = _link([_row('level-up', happiness: 160, time: 'day')]);

    expect(link.triggerKind, 'level-up');
    expect(link.minHappiness, 160);
    expect(link.timeOfDay, 'day');
  });

  test('el nivel gana a la amistad', () {
    final link = _link([
      _row('level-up', happiness: 220),
      _row('level-up', level: 16),
    ]);

    expect(link.minLevel, 16);
    expect(link.minHappiness, isNull);
  });

  test('el intercambio conserva su disparador', () {
    final link = _link([_row('trade')]);

    expect(link.triggerKind, 'trade');
  });

  test('la hora vacía cuenta como ninguna', () {
    final link = _link([_row('level-up', level: 5)]);

    expect(link.timeOfDay, isNull);
  });

  test('sin nombre de objeto usa el slug en inglés', () {
    final link = _link([_row('use-item', item: _item('water-stone'))]);

    expect(link.itemNameEn, 'water-stone');
    expect(link.itemNameEs, isNull);
  });

  test('sin ninguna condición queda como especial', () {
    final link = _link([]);

    expect(link.triggerKind, 'unclassified');
    expect(link.minLevel, isNull);
    expect(link.itemSlug, isNull);
  });
}
