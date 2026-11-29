import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pokedex/features/pokemon/domain/pokemon_detail.dart';
import 'package:pokedex/features/pokemon/presentation/detail/detail_forms_selector.dart';
import 'package:pokedex/l10n/app_localizations.dart';

const _variants = [
  PokemonVariant(id: 10100, slug: 'raichu-alola', types: [], stats: []),
  PokemonVariant(id: 10304, slug: 'raichu-mega-x', types: [], stats: []),
  PokemonVariant(id: 10001, slug: 'deoxys-attack', types: [], stats: []),
];

Future<void> _pump(
  WidgetTester tester, {
  int? selectedId,
  ValueChanged<int?>? onSelected,
}) {
  return tester.pumpWidget(
    MaterialApp(
      locale: const Locale('es'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: DetailFormsSelector(
          variants: _variants,
          selectedId: selectedId,
          onSelected: onSelected ?? (_) {},
        ),
      ),
    ),
  );
}

bool _isSelected(WidgetTester tester, String label) =>
    tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label)).selected;

void main() {
  testWidgets('muestra la forma base y cada forma con su nombre', (
    tester,
  ) async {
    await _pump(tester);

    expect(find.text('Formas'), findsOneWidget);
    expect(find.text('Forma base'), findsOneWidget);
    expect(find.text('Forma de Alola'), findsOneWidget);
    expect(find.text('Mega X'), findsOneWidget);
    expect(find.text('Deoxys Attack'), findsOneWidget);
  });

  testWidgets('sin forma elegida está marcada la base', (tester) async {
    await _pump(tester);

    expect(_isSelected(tester, 'Forma base'), isTrue);
    expect(_isSelected(tester, 'Mega X'), isFalse);
  });

  testWidgets('con una forma elegida solo esa está marcada', (tester) async {
    await _pump(tester, selectedId: 10304);

    expect(_isSelected(tester, 'Mega X'), isTrue);
    expect(_isSelected(tester, 'Forma base'), isFalse);
    expect(_isSelected(tester, 'Forma de Alola'), isFalse);
  });

  testWidgets('tocar una forma da su id y tocar la base da null', (
    tester,
  ) async {
    int? picked = -1;
    await _pump(tester, selectedId: 10304, onSelected: (id) => picked = id);

    await tester.tap(find.text('Forma de Alola'));
    expect(picked, 10100);

    await tester.tap(find.text('Forma base'));
    expect(picked, isNull);
  });
}
