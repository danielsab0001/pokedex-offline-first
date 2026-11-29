import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pokedex/core/widgets/titled_section.dart';
import 'package:pokedex/features/pokemon/domain/evolution_tree.dart';
import 'package:pokedex/features/pokemon/presentation/detail/detail_evolutions_section.dart';
import 'package:pokedex/features/pokemon/presentation/widgets/pokemon_thumbnail.dart';
import 'package:pokedex/l10n/app_localizations.dart';

EvolutionSpecies _s(int id, String name) =>
    EvolutionSpecies(id: id, nameEn: name);

EvolutionLink _l(int from, int to, EvolutionRequirement requirement) =>
    EvolutionLink(fromId: from, toId: to, requirement: requirement);

EvolutionRequirement _req(
  EvolutionTrigger trigger, {
  int? level,
  int? happiness,
  EvolutionTime? time,
  String? item,
  String? itemEs,
}) => EvolutionRequirement(
  trigger: trigger,
  minLevel: level,
  minHappiness: happiness,
  time: time,
  itemNameEn: item,
  itemNameEs: itemEs,
);

final _pikachuLine = buildEvolutionTree(
  [_s(172, 'Pichu'), _s(25, 'Pikachu'), _s(26, 'Raichu')],
  [
    _l(172, 25, _req(EvolutionTrigger.levelUp, happiness: 220)),
    _l(
      25,
      26,
      _req(
        EvolutionTrigger.useItem,
        item: 'Thunder Stone',
        itemEs: 'Piedra Trueno',
      ),
    ),
  ],
);

Future<void> _pump(
  WidgetTester tester,
  EvolutionTree? tree, {
  int currentId = 25,
  String language = 'es',
  ValueChanged<int>? onOpen,
}) {
  return tester.pumpWidget(
    ProviderScope(
      overrides: [
        pokemonThumbnailBuilderProvider.overrideWithValue(
          (id, size) =>
              SizedBox.square(key: ValueKey('sprite-$id'), dimension: size),
        ),
      ],
      child: MaterialApp(
        locale: Locale(language),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: DetailEvolutionsSection(
              tree: tree,
              currentId: currentId,
              onOpen: onOpen ?? (_) {},
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('muestra cada especie con su número y su condición', (
    tester,
  ) async {
    await _pump(tester, _pikachuLine);

    expect(find.text('Evolución'), findsOneWidget);
    for (final name in ['Pichu', 'Pikachu', 'Raichu']) {
      expect(find.text(name), findsOneWidget);
    }
    expect(find.text('#0172'), findsOneWidget);
    expect(find.text('#0025'), findsOneWidget);
    expect(find.text('#0026'), findsOneWidget);
    expect(find.text('Amistad'), findsOneWidget);
    expect(find.text('Usar Piedra Trueno'), findsOneWidget);
  });

  testWidgets('las ramas se listan una tras otra', (tester) async {
    final eevee = buildEvolutionTree(
      [_s(133, 'Eevee'), _s(134, 'Vaporeon'), _s(135, 'Jolteon')],
      [
        _l(133, 134, _req(EvolutionTrigger.useItem, item: 'Water Stone')),
        _l(133, 135, _req(EvolutionTrigger.useItem, item: 'Thunder Stone')),
      ],
    );

    await _pump(tester, eevee, currentId: 133);

    expect(find.byType(ListTile), findsNWidgets(3));
    expect(find.text('Usar Water Stone'), findsOneWidget);
    expect(find.text('Usar Thunder Stone'), findsOneWidget);
  });

  testWidgets('la amistad y la hora se combinan', (tester) async {
    final espeon = buildEvolutionTree(
      [_s(133, 'Eevee'), _s(196, 'Espeon')],
      [
        _l(
          133,
          196,
          _req(
            EvolutionTrigger.levelUp,
            happiness: 160,
            time: EvolutionTime.day,
          ),
        ),
      ],
    );

    await _pump(tester, espeon, currentId: 133);

    expect(find.text('Amistad · De día'), findsOneWidget);
  });

  testWidgets('el nivel y el intercambio se dicen con su palabra', (
    tester,
  ) async {
    final tree = buildEvolutionTree(
      [_s(63, 'Abra'), _s(64, 'Kadabra'), _s(65, 'Alakazam')],
      [
        _l(63, 64, _req(EvolutionTrigger.levelUp, level: 16)),
        _l(64, 65, _req(EvolutionTrigger.trade)),
      ],
    );

    await _pump(tester, tree, currentId: 64);

    expect(find.text('Nivel 16'), findsOneWidget);
    expect(find.text('Intercambio'), findsOneWidget);
  });

  testWidgets('sin nada que reconocer dice condición especial', (tester) async {
    final tree = buildEvolutionTree(
      [_s(1, 'Uno'), _s(2, 'Dos')],
      [_l(1, 2, _req(EvolutionTrigger.other))],
    );

    await _pump(tester, tree, currentId: 1);

    expect(find.text('Condición especial'), findsOneWidget);
  });

  testWidgets('en inglés usa los textos y el objeto en inglés', (tester) async {
    await _pump(tester, _pikachuLine, language: 'en');

    expect(find.text('Evolution'), findsOneWidget);
    expect(find.text('Friendship'), findsOneWidget);
    expect(find.text('Use Thunder Stone'), findsOneWidget);
  });

  testWidgets('una especie sin evolución dice que no evoluciona', (
    tester,
  ) async {
    await _pump(tester, buildEvolutionTree([_s(132, 'Ditto')], const []));

    expect(find.text('No evoluciona'), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
  });

  testWidgets('mientras la cadena no llega no dibuja nada', (tester) async {
    await _pump(tester, null);

    expect(find.byType(TitledSection), findsNothing);
  });

  testWidgets('la especie actual está marcada y las demás se abren', (
    tester,
  ) async {
    final opened = <int>[];
    await _pump(tester, _pikachuLine, currentId: 25, onOpen: opened.add);

    expect(
      tester
          .widget<ListTile>(find.widgetWithText(ListTile, 'Pikachu'))
          .selected,
      isTrue,
    );
    expect(
      tester.widget<ListTile>(find.widgetWithText(ListTile, 'Raichu')).selected,
      isFalse,
    );

    await tester.tap(find.text('Pikachu'));
    await tester.tap(find.text('Raichu'));

    expect(opened, [26]);
  });
}
