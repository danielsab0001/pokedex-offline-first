import 'package:pokedex/features/pokemon/domain/evolution_tree.dart';
import 'package:pokedex/features/pokemon/domain/moves.dart';
import 'package:pokedex/features/pokemon/domain/pokemon.dart';
import 'package:pokedex/features/pokemon/domain/pokemon_detail.dart';
import 'package:pokedex/features/pokemon/domain/type_matchups.dart';

import 'fake_pokemon_detail_repository.dart';
import 'pokemon_detail_fixtures.dart';
import 'type_chart_fixtures.dart';

const _grass = PokemonType(id: 12, slug: 'grass', slot: 1);
const _flying = PokemonType(id: 3, slug: 'flying', slot: 2);

const _formStats = [
  PokemonStat(kind: StatKind.hp, baseStat: 123),
  PokemonStat(kind: StatKind.attack, baseStat: 55),
  PokemonStat(kind: StatKind.defense, baseStat: 40),
  PokemonStat(kind: StatKind.specialAttack, baseStat: 50),
  PokemonStat(kind: StatKind.specialDefense, baseStat: 50),
  PokemonStat(kind: StatKind.speed, baseStat: 90),
];

/// El detalle con todas las secciones: formas, evolución y juegos.
PokemonDetail fullDetail() {
  final base = sampleDetail();
  return PokemonDetail(
    pokemon: base.pokemon,
    stats: base.stats,
    abilities: base.abilities,
    eggGroups: base.eggGroups,
    height: base.height,
    weight: base.weight,
    detailSyncedAt: base.detailSyncedAt,
    variants: const [
      PokemonVariant(
        id: 10100,
        slug: 'pikachu-alola',
        types: [_grass, _flying],
        stats: _formStats,
      ),
      PokemonVariant(
        id: 10080,
        slug: 'pikachu-rock-star',
        types: [_grass],
        stats: _formStats,
      ),
      PokemonVariant(
        id: 10199,
        slug: 'pikachu-gmax',
        types: [_grass],
        stats: _formStats,
      ),
    ],
    evolutions: buildEvolutionTree(
      const [
        EvolutionSpecies(id: 172, nameEn: 'Pichu'),
        EvolutionSpecies(id: 25, nameEn: 'Pikachu'),
        EvolutionSpecies(id: 26, nameEn: 'Raichu'),
      ],
      const [
        EvolutionLink(
          fromId: 172,
          toId: 25,
          requirement: EvolutionRequirement(
            trigger: EvolutionTrigger.levelUp,
            minHappiness: 220,
            time: EvolutionTime.day,
          ),
        ),
        EvolutionLink(
          fromId: 25,
          toId: 26,
          requirement: EvolutionRequirement(
            trigger: EvolutionTrigger.useItem,
            itemNameEn: 'Thunder Stone',
            itemNameEs: 'Piedra Trueno',
          ),
        ),
      ],
    ),
    games: const [
      VersionGroup(
        id: 1,
        nameEn: 'Red / Blue',
        nameEs: 'Rojo / Azul',
        generationId: 1,
        sortOrder: 3,
      ),
      VersionGroup(
        id: 20,
        nameEn: 'Sword: The Isle of Armor',
        nameEs: 'Espada: La isla de la armadura',
        generationId: 8,
        sortOrder: 23,
      ),
      VersionGroup(
        id: 25,
        nameEn: 'Scarlet / Violet',
        nameEs: 'Escarlata / Púrpura',
        generationId: 9,
        sortOrder: 27,
      ),
    ],
  );
}

/// La tabla de pruebas más tres eficacias contra Eléctrico, para que el
/// Pokémon base también tenga debilidades y resistencias.
TypeChart fullTypeChart() {
  final base = sampleTypeChart();
  return TypeChart(
    slugsById: base.slugsById,
    factors: {...base.factors, (5, 13): 200, (3, 13): 50, (13, 13): 50},
  );
}

FakePokemonDetailRepository fullDetailRepository() {
  return FakePokemonDetailRepository(fullDetail(), fullTypeChart())
    ..moveVersions = const MoveVersions(
      groups: [
        VersionGroup(
          id: 32,
          nameEn: 'Champions',
          generationId: 9,
          sortOrder: 32,
        ),
        VersionGroup(
          id: 1,
          nameEn: 'Red / Blue',
          nameEs: 'Rojo / Azul',
          generationId: 1,
          sortOrder: 3,
        ),
      ],
    )
    ..moves = [
      for (var i = 0; i < 30; i++)
        MoveEntry(id: i, nameEn: 'Move $i', level: i + 1, typeSlug: 'fire'),
    ];
}
