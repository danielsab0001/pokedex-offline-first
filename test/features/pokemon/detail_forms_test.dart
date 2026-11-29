import 'package:flutter_test/flutter_test.dart';
import 'package:pokedex/features/pokemon/domain/pokemon.dart';
import 'package:pokedex/features/pokemon/domain/pokemon_detail.dart';
import 'package:pokedex/features/pokemon/domain/moves.dart';

import '../../support/detail_page_app.dart';
import '../../support/pokemon_detail_fixtures.dart';
import '../../support/type_chart_fixtures.dart';
import '../../support/fake_pokemon_detail_repository.dart';

const _formStats = [
  PokemonStat(kind: StatKind.hp, baseStat: 123),
  PokemonStat(kind: StatKind.attack, baseStat: 55),
  PokemonStat(kind: StatKind.defense, baseStat: 40),
  PokemonStat(kind: StatKind.specialAttack, baseStat: 50),
  PokemonStat(kind: StatKind.specialDefense, baseStat: 50),
  PokemonStat(kind: StatKind.speed, baseStat: 90),
];

// Hierba y Volador: con la tabla de pruebas tiene un ×4 (hielo).
const _alola = PokemonVariant(
  id: 10100,
  slug: 'pikachu-alola',
  types: [
    PokemonType(id: 12, slug: 'grass', slot: 1),
    PokemonType(id: 3, slug: 'flying', slot: 2),
  ],
  stats: _formStats,
);

PokemonDetail _withForm() {
  final base = sampleDetail();
  return PokemonDetail(
    pokemon: base.pokemon,
    stats: base.stats,
    abilities: base.abilities,
    eggGroups: base.eggGroups,
    height: base.height,
    weight: base.weight,
    detailSyncedAt: base.detailSyncedAt,
    variants: const [_alola],
  );
}

/// Sin el pump, el tap calcula la posición de antes de desplazar.
Future<void> _tapVisible(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pump();
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

Future<void> _pickAlola(WidgetTester tester) =>
    _tapVisible(tester, 'Forma de Alola');

void main() {
  // Un toque que no acierta debe fallar el test, no pasar sin hacer nada.
  setUpAll(() => WidgetController.hitTestWarningShouldBeFatal = true);

  testWidgets('sin formas no aparece el selector', (tester) async {
    await tester.pumpWidget(detailPageApp(sampleDetail()));
    await tester.pumpAndSettle();

    expect(find.text('Formas'), findsNothing);
  });

  testWidgets('elegir una forma cambia las estadísticas y los matchups', (
    tester,
  ) async {
    await tester.pumpWidget(
      detailPageApp(_withForm(), typeChart: sampleTypeChart()),
    );
    await tester.pumpAndSettle();
    expect(find.text('123'), findsNothing);

    await _pickAlola(tester);

    expect(find.text('123'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Muy débil (×4)'), 300);
    expect(find.text('Muy débil (×4)'), findsOneWidget);
  });

  testWidgets('volver a la forma base restaura las estadísticas', (
    tester,
  ) async {
    await tester.pumpWidget(
      detailPageApp(_withForm(), typeChart: sampleTypeChart()),
    );
    await tester.pumpAndSettle();
    await _pickAlola(tester);
    expect(find.text('123'), findsOneWidget);

    await _tapVisible(tester, 'Forma base');

    expect(find.text('123'), findsNothing);
  });

  testWidgets('elegir una forma pide los movimientos de esa forma', (
    tester,
  ) async {
    final repository =
        FakePokemonDetailRepository(_withForm(), sampleTypeChart())
          ..moveVersions = const MoveVersions(
            groups: [
              VersionGroup(
                id: 1,
                nameEn: 'Red / Blue',
                generationId: 1,
                sortOrder: 3,
              ),
            ],
          );
    await tester.pumpWidget(detailPageApp(_withForm(), repository: repository));
    await tester.pumpAndSettle();
    expect(repository.moveQueries.last.pokemonId, 25);

    await _pickAlola(tester);

    final query = repository.moveQueries.last;
    expect(query.pokemonId, 10100);
    expect(query.speciesId, 25);
  });
}
