import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pokedex/core/widgets/titled_section.dart';
import 'package:pokedex/features/pokemon/domain/moves.dart';
import 'package:pokedex/features/pokemon/presentation/detail/detail_games_section.dart';
import 'package:pokedex/l10n/app_localizations.dart';

VersionGroup _game(int id, int generation, String en, {String? es}) =>
    VersionGroup(
      id: id,
      nameEn: en,
      nameEs: es,
      generationId: generation,
      sortOrder: id,
    );

Future<void> _pump(
  WidgetTester tester,
  List<VersionGroup> games, {
  String language = 'es',
}) {
  return tester.pumpWidget(
    MaterialApp(
      locale: Locale(language),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(child: DetailGamesSection(games: games)),
      ),
    ),
  );
}

void main() {
  final games = [
    _game(1, 1, 'Red / Blue', es: 'Rojo / Azul'),
    _game(2, 1, 'Yellow', es: 'Amarillo'),
    _game(25, 9, 'Scarlet / Violet', es: 'Escarlata / Púrpura'),
  ];

  testWidgets('agrupa los juegos por generación', (tester) async {
    await _pump(tester, games);

    expect(find.text('Aparece en'), findsOneWidget);
    expect(find.text('Generación 1'), findsOneWidget);
    expect(find.text('Generación 9'), findsOneWidget);
    expect(find.text('Rojo / Azul'), findsOneWidget);
    expect(find.text('Amarillo'), findsOneWidget);
    expect(find.text('Escarlata / Púrpura'), findsOneWidget);
  });

  testWidgets('en inglés usa los nombres y el título en inglés', (
    tester,
  ) async {
    await _pump(tester, games, language: 'en');

    expect(find.text('Appears in'), findsOneWidget);
    expect(find.text('Generation 1'), findsOneWidget);
    expect(find.text('Red / Blue'), findsOneWidget);
  });

  testWidgets('las generaciones salen de la más antigua a la más reciente', (
    tester,
  ) async {
    await _pump(tester, games.reversed.toList());

    final first = tester.getTopLeft(find.text('Generación 1'));
    final last = tester.getTopLeft(find.text('Generación 9'));
    expect(first.dy, lessThan(last.dy));
  });

  testWidgets('sin juegos no dibuja nada', (tester) async {
    await _pump(tester, const []);

    expect(find.byType(TitledSection), findsNothing);
  });
}
