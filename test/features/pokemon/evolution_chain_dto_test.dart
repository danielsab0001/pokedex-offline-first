import 'package:flutter_test/flutter_test.dart';
import 'package:pokedex/features/pokemon/data/pokemon_species_dto.dart';

import '../../support/fake_detail_api.dart';
import 'catalog_sync_test.dart' show species;

Map<String, dynamic> _member(
  int id, {
  int? from,
  List<Map<String, dynamic>> rows = const [],
}) => {
  ...species(id),
  'evolves_from_species_id': from,
  'pokemonevolutions': rows,
};

Map<String, dynamic> _json({bool withChain = true}) => {
  ...detailJson(25),
  if (withChain)
    'evolutionchain': {
      'id': 10,
      'pokemonspecies': [
        _member(172),
        _member(
          25,
          from: 172,
          rows: [
            {
              'evolutiontrigger': {'name': 'level-up'},
              'min_level': null,
              'min_happiness': 220,
              'time_of_day': '',
              'item': null,
            },
          ],
        ),
        _member(
          26,
          from: 25,
          rows: [
            {
              'evolutiontrigger': {'name': 'use-item'},
              'min_level': null,
              'min_happiness': null,
              'time_of_day': '',
              'item': {
                'name': 'thunder-stone',
                'itemnames': [
                  {'language_id': 7, 'name': 'Piedra Trueno'},
                  {'language_id': 9, 'name': 'Thunder Stone'},
                ],
              },
            },
          ],
        ),
      ],
    },
};

void main() {
  test('lee los miembros y una condición por especie evolucionada', () {
    final chain = PokemonDetailDto.fromJson(_json()).evolutionChain!;

    expect([for (final m in chain.members) m.id], [172, 25, 26]);
    expect(chain.links, hasLength(2));

    final pikachu = chain.links.firstWhere((l) => l.toSpeciesId == 25);
    expect(pikachu.fromSpeciesId, 172);
    expect(pikachu.minHappiness, 220);

    final raichu = chain.links.firstWhere((l) => l.toSpeciesId == 26);
    expect(raichu.fromSpeciesId, 25);
    expect(raichu.itemNameEs, 'Piedra Trueno');
  });

  test('el registro conserva el id de la cadena y las especies', () {
    final record = PokemonDetailDto.fromJson(_json()).toRecord();

    expect(record.evolutionChain!.id, 10);
    expect(record.evolutionChain!.members, hasLength(3));
  });

  test('sin cadena en la respuesta no hay evolución', () {
    final dto = PokemonDetailDto.fromJson(_json(withChain: false));

    expect(dto.evolutionChain, isNull);
    expect(dto.toRecord().evolutionChain, isNull);
  });
}
