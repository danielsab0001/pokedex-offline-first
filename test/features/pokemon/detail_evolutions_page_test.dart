import 'package:flutter_test/flutter_test.dart';
import 'package:pokedex/features/pokemon/domain/evolution_tree.dart';
import 'package:pokedex/features/pokemon/domain/pokemon_detail.dart';

import '../../support/detail_page_app.dart';
import '../../support/pokemon_detail_fixtures.dart';

PokemonDetail _with(EvolutionTree? tree) {
  final base = sampleDetail();
  return PokemonDetail(
    pokemon: base.pokemon,
    stats: base.stats,
    abilities: base.abilities,
    eggGroups: base.eggGroups,
    height: base.height,
    weight: base.weight,
    detailSyncedAt: base.detailSyncedAt,
    evolutions: tree,
  );
}

const _pikachu = EvolutionSpecies(id: 25, nameEn: 'Pikachu');

void main() {
  testWidgets('con cadena evolutiva aparece la sección', (tester) async {
    final tree = buildEvolutionTree(
      const [_pikachu, EvolutionSpecies(id: 26, nameEn: 'Raichu')],
      const [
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
    );
    await tester.pumpWidget(detailPageApp(_with(tree)));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Evolución'), 300);

    expect(find.text('Evolución'), findsOneWidget);
    expect(find.text('Usar Piedra Trueno'), findsOneWidget);
  });

  testWidgets('una especie que no evoluciona lo dice', (tester) async {
    final tree = buildEvolutionTree(const [_pikachu], const []);
    await tester.pumpWidget(detailPageApp(_with(tree)));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('No evoluciona'), 300);

    expect(find.text('No evoluciona'), findsOneWidget);
  });

  testWidgets('sin cadena descargada no hay sección', (tester) async {
    await tester.pumpWidget(detailPageApp(_with(null)));
    await tester.pumpAndSettle();

    expect(find.text('Evolución'), findsNothing);
  });
}
