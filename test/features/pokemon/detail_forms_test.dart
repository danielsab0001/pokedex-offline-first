import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pokedex/app/di/providers.dart';
import 'package:pokedex/features/connectivity/domain/connectivity_models.dart';
import 'package:pokedex/features/connectivity/presentation/connectivity_providers.dart';
import 'package:pokedex/features/pokemon/domain/pokemon.dart';
import 'package:pokedex/features/pokemon/domain/pokemon_detail.dart';
import 'package:pokedex/features/pokemon/presentation/detail/detail_page.dart';
import 'package:pokedex/features/pokemon/presentation/widgets/pokemon_artwork.dart';
import 'package:pokedex/l10n/app_localizations.dart';

import '../../support/fake_favorites_repository.dart';
import '../../support/fake_pokemon_detail_repository.dart';
import '../../support/pokemon_detail_fixtures.dart';
import '../../support/type_chart_fixtures.dart';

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

Widget _app(PokemonDetail detail) {
  return ProviderScope(
    overrides: [
      pokemonDetailRepositoryProvider.overrideWithValue(
        FakePokemonDetailRepository(detail, sampleTypeChart()),
      ),
      favoritesRepositoryProvider.overrideWithValue(FakeFavoritesRepository()),
      pokemonArtworkBuilderProvider.overrideWithValue(
        (id, {required shiny, required size}) =>
            SizedBox.square(dimension: size),
      ),
      connectivityIndicatorProvider.overrideWithValue(
        const ConnectivityIndicator(
          kind: IndicatorKind.online,
          availability: ServiceAvailability.online,
          activity: SyncActivity.idle,
        ),
      ),
    ],
    child: const MaterialApp(
      locale: Locale('es'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: PokemonDetailPage(pokemonId: 25),
    ),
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
    await tester.pumpWidget(_app(sampleDetail()));
    await tester.pumpAndSettle();

    expect(find.text('Formas'), findsNothing);
  });

  testWidgets('elegir una forma cambia las estadísticas y los matchups', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_withForm()));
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
    await tester.pumpWidget(_app(_withForm()));
    await tester.pumpAndSettle();
    await _pickAlola(tester);
    expect(find.text('123'), findsOneWidget);

    await _tapVisible(tester, 'Forma base');

    expect(find.text('123'), findsNothing);
  });
}
