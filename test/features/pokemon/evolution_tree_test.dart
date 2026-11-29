import 'package:flutter_test/flutter_test.dart';
import 'package:pokedex/features/pokemon/data/pokemon_detail_mapper.dart';
import 'package:pokedex/features/pokemon/data/pokemon_detail_record.dart';
import 'package:pokedex/features/pokemon/data/pokemon_record.dart';
import 'package:pokedex/features/pokemon/domain/evolution_tree.dart';

EvolutionSpecies _species(int id) => EvolutionSpecies(id: id, nameEn: 'S$id');

EvolutionLink _link(int from, int to, {int? level}) => EvolutionLink(
  fromId: from,
  toId: to,
  requirement: EvolutionRequirement(
    trigger: EvolutionTrigger.levelUp,
    minLevel: level,
  ),
);

List<int> _ids(EvolutionNode node) => [
  for (final child in node.children) child.species.id,
];

PokemonRecord _record(int id, String name) => PokemonRecord(
  id: id,
  nameEn: name,
  generationId: 1,
  types: const [],
  stats: const [],
);

void main() {
  test('una cadena lineal queda en cascada', () {
    final tree = buildEvolutionTree(
      [_species(26), _species(25), _species(172)],
      [_link(172, 25, level: 10), _link(25, 26)],
    )!;

    expect(tree.root.species.id, 172);
    expect(tree.root.requirement, isNull);
    final pikachu = tree.root.children.single;
    expect(pikachu.species.id, 25);
    expect(pikachu.requirement!.minLevel, 10);
    expect(pikachu.children.single.species.id, 26);
    expect(tree.hasEvolutions, isTrue);
  });

  test('las ramas salen ordenadas por número de Pokédex', () {
    final tree = buildEvolutionTree(
      [_species(133), _species(136), _species(134), _species(135)],
      [_link(133, 136), _link(133, 134), _link(133, 135)],
    )!;

    expect(_ids(tree.root), [134, 135, 136]);
  });

  test('una especie sin enlaces no evoluciona', () {
    final tree = buildEvolutionTree([_species(132)], const [])!;

    expect(tree.root.species.id, 132);
    expect(tree.hasEvolutions, isFalse);
  });

  test('un enlace a una especie desconocida se ignora', () {
    final tree = buildEvolutionTree([_species(1)], [_link(1, 99)])!;

    expect(tree.hasEvolutions, isFalse);
  });

  test('un ciclo no deja árbol', () {
    final tree = buildEvolutionTree(
      [_species(1), _species(2)],
      [_link(1, 2), _link(2, 1)],
    );

    expect(tree, isNull);
  });

  test('con varias raíces gana la de menor número', () {
    final tree = buildEvolutionTree([_species(5), _species(3)], const [])!;

    expect(tree.root.species.id, 3);
  });

  test('el nombre del objeto sigue el idioma y puede no existir', () {
    const stone = EvolutionRequirement(
      trigger: EvolutionTrigger.useItem,
      itemNameEn: 'Thunder Stone',
      itemNameEs: 'Piedra Trueno',
    );
    const none = EvolutionRequirement(trigger: EvolutionTrigger.levelUp);

    expect(stone.itemNameFor('es'), 'Piedra Trueno');
    expect(stone.itemNameFor('en'), 'Thunder Stone');
    expect(none.itemNameFor('es'), isNull);
  });

  test('el registro de la cadena llega al dominio como árbol', () {
    final record = PokemonDetailRecord(
      species: _record(25, 'Pikachu'),
      evolutionChain: EvolutionChainRecord(
        id: 10,
        members: [
          _record(172, 'Pichu'),
          _record(25, 'Pikachu'),
          _record(26, 'Raichu'),
        ],
        links: const [
          EvolutionLinkRecord(
            toSpeciesId: 25,
            fromSpeciesId: 172,
            triggerKind: 'level-up',
            minHappiness: 220,
          ),
          EvolutionLinkRecord(
            toSpeciesId: 26,
            fromSpeciesId: 25,
            triggerKind: 'use-item',
            itemSlug: 'thunder-stone',
            itemNameEn: 'Thunder Stone',
            itemNameEs: 'Piedra Trueno',
          ),
        ],
      ),
    );

    final tree = pokemonDetailFromRecord(record).evolutions!;

    expect(tree.root.species.id, 172);
    final pikachu = tree.root.children.single;
    expect(pikachu.requirement!.minHappiness, 220);
    final raichu = pikachu.children.single;
    expect(raichu.requirement!.trigger, EvolutionTrigger.useItem);
    expect(raichu.requirement!.itemNameFor('es'), 'Piedra Trueno');
  });

  test('sin cadena guardada el dominio no tiene árbol', () {
    final record = PokemonDetailRecord(species: _record(25, 'Pikachu'));

    expect(pokemonDetailFromRecord(record).evolutions, isNull);
  });
}
