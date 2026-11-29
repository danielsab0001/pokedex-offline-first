import 'package:flutter_test/flutter_test.dart';
import 'package:pokedex/features/pokemon/data/pokemon_detail_mapper.dart';
import 'package:pokedex/features/pokemon/data/pokemon_detail_record.dart';
import 'package:pokedex/features/pokemon/data/pokemon_record.dart';
import 'package:pokedex/features/pokemon/data/pokemon_species_dto.dart';
import 'package:pokedex/features/pokemon/data/reference_record.dart';

import '../../support/fake_detail_api.dart';

Map<String, dynamic> _dex(List<int> groups) => {
  'pokedex': {
    'pokedexversiongroups': [
      for (final id in groups) {'version_group_id': id},
    ],
  },
};

void main() {
  List<int> idsFor(List<Map<String, dynamic>> dex) =>
      PokemonDetailDto.fromJson({...detailJson(25), 'pokemondexnumbers': dex})
          .gameVersionGroupIds;

  test('une los grupos de todos los dex sin repetir y ordenados', () {
    final ids = idsFor([
      _dex(const []),
      _dex([25, 1]),
      _dex([17, 1]),
    ]);

    expect(ids, [1, 17, 25]);
  });

  test('el dex nacional no trae ningún juego', () {
    expect(idsFor([_dex(const [])]), isEmpty);
  });

  test('sin dex en la respuesta no hay juegos', () {
    final dto = PokemonDetailDto.fromJson(detailJson(25));

    expect(dto.gameVersionGroupIds, isEmpty);
    expect(dto.toRecord().gameVersionGroupIds, isEmpty);
  });

  test('los juegos leídos llegan al dominio con su generación', () {
    const record = PokemonDetailRecord(
      species: PokemonRecord(
        id: 25,
        nameEn: 'Pikachu',
        generationId: 1,
        types: [],
        stats: [],
      ),
      games: [
        VersionGroupRecord(
          id: 1,
          slug: 'red-blue',
          generationId: 1,
          sortOrder: 3,
          nameEn: 'Red / Blue',
          nameEs: 'Rojo / Azul',
        ),
      ],
    );

    final game = pokemonDetailFromRecord(record).games.single;

    expect(game.generationId, 1);
    expect(game.nameFor('es'), 'Rojo / Azul');
  });
}
