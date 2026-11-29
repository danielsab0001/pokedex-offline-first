import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pokedex/app/di/providers.dart';
import 'package:pokedex/core/sync/sync_error_kind.dart';
import 'package:pokedex/features/pokemon/domain/moves.dart';
import 'package:pokedex/features/pokemon/presentation/detail/detail_moves_section.dart';
import 'package:pokedex/l10n/app_localizations.dart';

import '../../support/fake_pokemon_detail_repository.dart';

const _redBlue = VersionGroup(
  id: 1,
  nameEn: 'Red / Blue',
  nameEs: 'Rojo / Azul',
  generationId: 1,
  sortOrder: 3,
);
const _champions = VersionGroup(
  id: 32,
  nameEn: 'Champions',
  generationId: 9,
  sortOrder: 32,
);
const _versions = MoveVersions(groups: [_champions, _redBlue]);

List<MoveEntry> _entries(int count) => [
  for (var i = 0; i < count; i++)
    MoveEntry(id: i, nameEn: 'Move $i', level: i + 1, typeSlug: 'fire'),
];

Future<FakePokemonDetailRepository> _pump(
  WidgetTester tester, {
  MoveVersions? versions,
  List<MoveEntry>? moves,
  Future<SyncErrorKind?> Function(int, int)? onRefresh,
}) async {
  final repository = FakePokemonDetailRepository();
  if (versions != null) repository.moveVersions = versions;
  if (moves != null) repository.moves = moves;
  if (onRefresh != null) repository.onRefreshMoves = onRefresh;

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        pokemonDetailRepositoryProvider.overrideWithValue(repository),
      ],
      child: MaterialApp(
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: EdgeInsets.all(16),
                sliver: DetailMovesSliver(pokemonId: 25, speciesId: 25),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repository;
}

void main() {
  // Un toque que no acierta debe fallar el test, no pasar sin hacer nada.
  setUpAll(() => WidgetController.hitTestWarningShouldBeFatal = true);

  testWidgets('muestra los controles y la versión más reciente por defecto', (
    tester,
  ) async {
    final repository = await _pump(
      tester,
      versions: _versions,
      moves: _entries(3),
    );

    expect(find.text('Movimientos'), findsOneWidget);
    expect(find.text('Versión del juego'), findsOneWidget);
    expect(find.text('Champions'), findsOneWidget);
    for (final label in [
      'Nivel',
      'MT/MO',
      'Tutor',
      'Huevo',
      'Por nivel',
      'Por nombre',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.text('Move 0'), findsOneWidget);
    expect(find.text('Nv. 1'), findsOneWidget);

    final query = repository.moveQueries.last;
    expect(query.versionGroupId, 32);
    expect(query.method, LearnMethod.levelUp);
    expect(query.sort, MoveSort.level);
    expect(query.languageCode, 'es');
  });

  testWidgets('con cien movimientos solo construye los que se ven', (
    tester,
  ) async {
    await _pump(tester, versions: _versions, moves: _entries(100));

    final built = tester.widgetList(find.byType(ListTile)).length;
    expect(built, greaterThan(0));
    expect(built, lessThan(30));
    expect(find.text('Move 99'), findsNothing);

    await tester.scrollUntilVisible(find.text('Move 99'), 500);

    expect(find.text('Move 99'), findsOneWidget);
  });

  testWidgets('cambiar de método pide otra consulta', (tester) async {
    final repository = await _pump(tester, versions: _versions);

    await tester.tap(find.text('Tutor'));
    await tester.pumpAndSettle();

    expect(repository.moveQueries.last.method, LearnMethod.tutor);
  });

  testWidgets('cambiar el orden pide otra consulta', (tester) async {
    final repository = await _pump(tester, versions: _versions);

    await tester.tap(find.text('Por nombre'));
    await tester.pumpAndSettle();

    expect(repository.moveQueries.last.sort, MoveSort.name);
  });

  testWidgets('elegir otra versión cambia la consulta', (tester) async {
    final repository = await _pump(tester, versions: _versions);

    await tester.tap(find.byType(DropdownButton<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rojo / Azul').last);
    await tester.pumpAndSettle();

    expect(repository.moveQueries.last.versionGroupId, 1);
  });

  testWidgets('sin movimientos de ese filtro lo dice', (tester) async {
    await _pump(tester, versions: _versions, moves: const []);

    expect(
      find.text('Sin movimientos de este tipo en esta versión.'),
      findsOneWidget,
    );
  });

  testWidgets('una forma sin movimientos propios avisa', (tester) async {
    await _pump(
      tester,
      versions: const MoveVersions(groups: [_redBlue], usesBaseForm: true),
    );

    expect(
      find.text('Esta forma usa los movimientos de la forma base.'),
      findsOneWidget,
    );
  });

  testWidgets('sin versiones y con fallo muestra el error y reintentar', (
    tester,
  ) async {
    final repository = await _pump(
      tester,
      onRefresh: (_, _) async => SyncErrorKind.network,
    );

    expect(
      find.textContaining('No se pudieron descargar los movimientos'),
      findsOneWidget,
    );
    expect(repository.refreshMovesCalls, hasLength(1));

    await tester.tap(find.byType(TextButton));
    await tester.pumpAndSettle();

    expect(repository.refreshMovesCalls, hasLength(2));
  });

  testWidgets('sin versiones y con la descarga en curso lo dice', (
    tester,
  ) async {
    final pending = Completer<SyncErrorKind?>();
    await _pump(tester, onRefresh: (_, _) => pending.future);

    expect(find.text('Descargando movimientos…'), findsOneWidget);

    pending.complete(null);
    await tester.pumpAndSettle();
  });

  testWidgets('sin versiones y con la descarga bien no dibuja nada', (
    tester,
  ) async {
    await _pump(tester);

    expect(find.text('Movimientos'), findsNothing);
    expect(find.byType(Card), findsNothing);
  });
}
