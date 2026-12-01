import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pokedex/app/di/providers.dart';
import 'package:pokedex/app/theme/app_theme.dart';
import 'package:pokedex/features/connectivity/domain/connectivity_models.dart';
import 'package:pokedex/features/connectivity/presentation/connectivity_providers.dart';
import 'package:pokedex/features/favorites/presentation/favorites_page.dart';
import 'package:pokedex/features/pokemon/domain/pokemon.dart';
import 'package:pokedex/features/pokemon/presentation/widgets/pokemon_thumbnail.dart';
import 'package:pokedex/features/trivia/domain/ranked_game.dart';
import 'package:pokedex/features/trivia/presentation/trivia_home_page.dart';
import 'package:pokedex/features/trivia/presentation/trivia_play_page.dart';
import 'package:pokedex/l10n/app_localizations.dart';

import '../support/fake_favorites_repository.dart';
import '../support/fake_trivia_repository.dart';
import 'pokemon/catalog_page_test.dart' show FakePokemonRepository, appFor;
import 'trivia/trivia_play_page_test.dart' show ready;

const _online = ConnectivityIndicator(
  kind: IndicatorKind.online,
  availability: ServiceAvailability.online,
  activity: SyncActivity.idle,
);

final _pokemons = [
  for (var i = 1; i <= 40; i++)
    Pokemon(
      id: i,
      nameEn: 'Mon $i',
      nameEs: 'Mono $i',
      generationId: 1,
      types: i.isEven
          ? const [
              PokemonType(id: 12, slug: 'grass', slot: 1),
              PokemonType(id: 4, slug: 'poison', slot: 2),
            ]
          : const [PokemonType(id: 10, slug: 'fire', slot: 1)],
    ),
];

final _routers = <GoRouter>[];

GoRouter _router(Widget page) {
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => page),
      GoRoute(path: '/trivia/play', builder: (_, _) => const Text('partida')),
    ],
  );
  _routers.add(router);
  return router;
}

Widget _scaled(BuildContext context, Widget? child, double scale) {
  return MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  );
}

Widget _material(double scale, ThemeData? theme, Widget home) {
  return MaterialApp(
    theme: theme,
    locale: const Locale('es'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => _scaled(context, child, scale),
    home: home,
  );
}

Widget _materialRouter(double scale, ThemeData? theme, Widget page) {
  return MaterialApp.router(
    theme: theme,
    routerConfig: _router(page),
    locale: const Locale('es'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => _scaled(context, child, scale),
  );
}

Widget _catalog(double scale, ThemeData? theme) => appFor(
  repository: FakePokemonRepository(pokemons: _pokemons),
  textScale: scale,
  theme: theme,
);

Widget _favorites(double scale, ThemeData? theme) {
  return ProviderScope(
    overrides: [
      favoritesRepositoryProvider.overrideWithValue(
        FakeFavoritesRepository([
          for (final p in _pokemons.take(8)) p.id,
        ], _pokemons),
      ),
      pokemonThumbnailBuilderProvider.overrideWithValue(
        (id, size) => SizedBox.square(dimension: size),
      ),
      connectivityIndicatorProvider.overrideWithValue(_online),
    ],
    child: _material(scale, theme, const FavoritesPage()),
  );
}

Widget _triviaHome(double scale, ThemeData? theme) {
  final repository = FakeTriviaRepository(
    ranking: [
      for (var i = 1; i <= 3; i++)
        RankedGame(
          id: i,
          score: 1200 - i * 100,
          correctAnswers: 10 - i,
          totalQuestions: 10,
          playedAt: DateTime(2026, 11, 26),
        ),
    ],
  );
  return ProviderScope(
    overrides: [
      triviaRepositoryProvider.overrideWithValue(repository),
      connectivityIndicatorProvider.overrideWithValue(_online),
    ],
    child: _materialRouter(scale, theme, const TriviaHomePage()),
  );
}

Widget _triviaPlay(double scale, ThemeData? theme) {
  return ProviderScope(
    overrides: [
      triviaRepositoryProvider.overrideWithValue(ready()),
      pokemonThumbnailBuilderProvider.overrideWithValue(
        (id, size) => SizedBox.square(dimension: size),
      ),
      connectivityIndicatorProvider.overrideWithValue(_online),
    ],
    child: _materialRouter(scale, theme, const TriviaPlayPage()),
  );
}

typedef _Screen = ({
  String name,
  Widget Function(double scale, ThemeData? theme) build,
  // La partida tiene un temporizador: no se puede esperar a que se calme.
  bool animated,
});

final _screens = <_Screen>[
  (name: 'catálogo', build: _catalog, animated: false),
  (name: 'favoritos', build: _favorites, animated: false),
  (name: 'trivia', build: _triviaHome, animated: false),
  (name: 'partida de trivia', build: _triviaPlay, animated: true),
];

/// Muestra la pantalla en un teléfono de 360 dp, corre [check] y la desmonta
/// (cancela el temporizador de la partida).
Future<void> _inScreen(
  WidgetTester tester,
  _Screen screen, {
  double scale = 1,
  ThemeData? theme,
  required Future<void> Function() check,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 780);
  addTearDown(tester.view.reset);

  await tester.pumpWidget(screen.build(scale, theme));
  if (screen.animated) {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  } else {
    await tester.pumpAndSettle();
  }

  try {
    await check();
  } finally {
    await tester.pumpWidget(const SizedBox());
  }
}

void main() {
  tearDown(() {
    for (final router in _routers) {
      router.dispose();
    }
    _routers.clear();
  });

  for (final screen in _screens) {
    group(screen.name, () {
      testWidgets('al 200 % de texto se recorre sin desbordes', (tester) async {
        await _inScreen(
          tester,
          screen,
          scale: 2,
          check: () async {
            final vertical = find.byWidgetPredicate(
              (w) => w is Scrollable && w.axis == Axis.vertical,
            );
            if (vertical.evaluate().isNotEmpty) {
              for (var i = 0; i < 40; i++) {
                await tester.drag(vertical.first, const Offset(0, -500));
                await tester.pump();
              }
            }
            expect(tester.takeException(), isNull);
          },
        );
      });

      testWidgets('cumple las guías de etiquetas y objetivos táctiles', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await _inScreen(
          tester,
          screen,
          check: () async {
            await expectLater(
              tester,
              meetsGuideline(labeledTapTargetGuideline),
            );
            await expectLater(
              tester,
              meetsGuideline(androidTapTargetGuideline),
            );
          },
        );
        handle.dispose();
      });

      for (final (name, theme) in [
        ('claro', AppTheme.light()),
        ('oscuro', AppTheme.dark()),
      ]) {
        testWidgets('cumple la guía de contraste en el tema $name', (
          tester,
        ) async {
          final handle = tester.ensureSemantics();
          await _inScreen(
            tester,
            screen,
            theme: theme,
            check: () =>
                expectLater(tester, meetsGuideline(textContrastGuideline)),
          );
          handle.dispose();
        });
      }
    });
  }
}
