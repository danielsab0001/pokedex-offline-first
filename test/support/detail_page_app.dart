import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pokedex/app/di/providers.dart';
import 'package:pokedex/features/connectivity/domain/connectivity_models.dart';
import 'package:pokedex/features/connectivity/presentation/connectivity_providers.dart';
import 'package:pokedex/features/pokemon/domain/pokemon_detail.dart';
import 'package:pokedex/features/pokemon/domain/type_matchups.dart';
import 'package:pokedex/features/pokemon/presentation/detail/detail_page.dart';
import 'package:pokedex/features/pokemon/presentation/widgets/pokemon_artwork.dart';
import 'package:pokedex/l10n/app_localizations.dart';

import 'fake_favorites_repository.dart';
import 'fake_pokemon_detail_repository.dart';

/// La pantalla de detalle del 25 con un repositorio falso, en español.
Widget detailPageApp(
  PokemonDetail detail, {
  TypeChart typeChart = const TypeChart(),
  FakePokemonDetailRepository? repository,
}) {
  return ProviderScope(
    overrides: [
      pokemonDetailRepositoryProvider.overrideWithValue(
        repository ?? FakePokemonDetailRepository(detail, typeChart),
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
