import 'package:flutter_test/flutter_test.dart';
import 'package:pokedex/features/pokemon/domain/moves.dart';
import 'package:pokedex/features/pokemon/domain/pokemon_detail.dart';

import '../../support/detail_page_app.dart';
import '../../support/pokemon_detail_fixtures.dart';

PokemonDetail _with(List<VersionGroup> games) {
  final base = sampleDetail();
  return PokemonDetail(
    pokemon: base.pokemon,
    stats: base.stats,
    abilities: base.abilities,
    eggGroups: base.eggGroups,
    height: base.height,
    weight: base.weight,
    detailSyncedAt: base.detailSyncedAt,
    games: games,
  );
}

void main() {
  testWidgets('con juegos aparece la sección', (tester) async {
    final detail = _with(const [
      VersionGroup(
        id: 1,
        nameEn: 'Red / Blue',
        nameEs: 'Rojo / Azul',
        generationId: 1,
        sortOrder: 3,
      ),
    ]);
    await tester.pumpWidget(detailPageApp(detail));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Aparece en'), 300);

    expect(find.text('Rojo / Azul'), findsOneWidget);
  });

  testWidgets('sin juegos no hay sección', (tester) async {
    await tester.pumpWidget(detailPageApp(_with(const [])));
    await tester.pumpAndSettle();

    expect(find.text('Aparece en'), findsNothing);
  });
}
