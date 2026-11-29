import 'package:flutter_test/flutter_test.dart';
import 'package:pokedex/features/pokemon/data/pokemon_species_dto.dart';

import '../../support/fake_detail_api.dart';

void main() {
  final base = (detailJson(25)['pokemons'] as List).first as Map;

  Map<String, dynamic> form(
    int id,
    String slug, {
    List<Object?>? types,
    List<Object?>? stats,
  }) => {
    'id': id,
    'name': slug,
    'pokemontypes': types ?? base['pokemontypes'],
    'pokemonstats': stats ?? base['pokemonstats'],
  };

  List<Object?> statsPlusOne() {
    final stats = [
      for (final s in base['pokemonstats'] as List)
        Map<String, dynamic>.from(s as Map),
    ];
    stats.first['base_stat'] = (stats.first['base_stat'] as int) + 1;
    return stats;
  }

  final psychic = [
    {
      'slot': 1,
      'type': {'id': 14, 'name': 'psychic'},
    },
  ];

  List<String> slugsOf(List<Map<String, dynamic>> forms) {
    final dto = PokemonDetailDto.fromJson({...detailJson(25), 'forms': forms});
    return [for (final v in dto.variants) v.slug];
  }

  test('deja las regionales, Mega y Gigamax aunque no cambien nada', () {
    final kept = slugsOf([
      form(10100, 'pikachu-alola'),
      form(10200, 'pikachu-mega'),
      form(10199, 'pikachu-gmax'),
    ]);

    expect(kept, ['pikachu-alola', 'pikachu-mega', 'pikachu-gmax']);
  });

  test('deja las formas que cambian los tipos', () {
    expect(slugsOf([form(1, 'pikachu-rock-star', types: psychic)]), [
      'pikachu-rock-star',
    ]);
  });

  test('deja las formas que cambian las estadísticas', () {
    expect(slugsOf([form(1, 'pikachu-starter', stats: statsPlusOne())]), [
      'pikachu-starter',
    ]);
  });

  test('descarta las que solo cambian el aspecto', () {
    expect(
      slugsOf([form(1, 'pikachu-belle'), form(2, 'pikachu-hoenn-cap')]),
      isEmpty,
    );
  });

  test('descarta las Tótem aunque cambien las estadísticas', () {
    expect(slugsOf([form(1, 'pikachu-totem', stats: statsPlusOne())]), isEmpty);
  });

  test('el registro conserva el id, los tipos y las estadísticas', () {
    final dto = PokemonDetailDto.fromJson({
      ...detailJson(25),
      'forms': [form(10100, 'pikachu-alola', types: psychic)],
    });

    final variant = dto.toRecord().variants.single;

    expect(variant.id, 10100);
    expect(variant.types.single.slug, 'psychic');
    expect(variant.types.single.slot, 1);
    expect(variant.stats, hasLength((base['pokemonstats'] as List).length));
  });
}
