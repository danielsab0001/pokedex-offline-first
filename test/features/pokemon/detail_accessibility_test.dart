import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pokedex/app/theme/app_theme.dart';

import '../../support/detail_page_app.dart';
import '../../support/full_detail_fixture.dart';

Future<void> _pump(
  WidgetTester tester, {
  double textScale = 1,
  ThemeData? theme,
}) async {
  // Un teléfono de 360 dp: es donde aparecen los desbordes reales.
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 780);
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    detailPageApp(
      fullDetail(),
      repository: fullDetailRepository(),
      textScale: textScale,
      theme: theme,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('el detalle completo se lee al 200 % de texto sin desbordes', (
    tester,
  ) async {
    await _pump(tester, textScale: 2);

    for (var i = 0; i < 60; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
      await tester.pump();
    }

    expect(tester.takeException(), isNull);
    // Si llegó al final de la lista, vio todas las secciones.
    expect(find.text('Move 29'), findsOneWidget);
  });

  testWidgets('el detalle cumple las guías de etiquetas y objetivos táctiles', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);

    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

    // Y otra vez con la sección de movimientos a la vista.
    await tester.scrollUntilVisible(find.text('Move 3'), 500);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    handle.dispose();
  });

  for (final (name, theme) in [
    ('claro', AppTheme.light()),
    ('oscuro', AppTheme.dark()),
  ]) {
    testWidgets('el detalle cumple la guía de contraste en el tema $name', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, theme: theme);

      await expectLater(tester, meetsGuideline(textContrastGuideline));

      await tester.scrollUntilVisible(find.text('Move 3'), 500);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });
  }
}
