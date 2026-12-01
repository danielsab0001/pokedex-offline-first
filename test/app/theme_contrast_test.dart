import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pokedex/app/theme/app_theme.dart';
import 'package:pokedex/features/pokemon/presentation/widgets/type_style.dart'
    show contrastRatio;

typedef _Pair = (
  String,
  Color Function(ColorScheme),
  Color Function(ColorScheme),
  double,
);

/// Los pares que usa la interfaz: 4.5:1 para texto y 3:1 para bordes de
/// componentes (WCAG 2.1 AA, RNF-ACC-02).
final _pairs = <_Pair>[
  ('texto sobre la superficie', (s) => s.onSurface, (s) => s.surface, 4.5),
  (
    'texto secundario sobre la superficie',
    (s) => s.onSurfaceVariant,
    (s) => s.surface,
    4.5,
  ),
  (
    'texto sobre una tarjeta',
    (s) => s.onSurface,
    (s) => s.surfaceContainerLow,
    4.5,
  ),
  (
    'texto sobre el aviso de descarga',
    (s) => s.onSurfaceVariant,
    (s) => s.surfaceContainerHighest,
    4.5,
  ),
  ('fila seleccionada', (s) => s.primary, (s) => s.surface, 4.5),
  ('botón relleno', (s) => s.onPrimary, (s) => s.primary, 4.5),
  (
    'contenedor primario',
    (s) => s.onPrimaryContainer,
    (s) => s.primaryContainer,
    4.5,
  ),
  (
    'chip seleccionado',
    (s) => s.onSecondaryContainer,
    (s) => s.secondaryContainer,
    4.5,
  ),
  (
    'aviso de error de descarga',
    (s) => s.onTertiaryContainer,
    (s) => s.tertiaryContainer,
    4.5,
  ),
  (
    'contenedor de error',
    (s) => s.onErrorContainer,
    (s) => s.errorContainer,
    4.5,
  ),
  ('texto de error', (s) => s.error, (s) => s.surface, 4.5),
  (
    'mensaje de la barra inferior',
    (s) => s.onInverseSurface,
    (s) => s.inverseSurface,
    4.5,
  ),
  ('borde de los componentes', (s) => s.outline, (s) => s.surface, 3),
];

void main() {
  for (final (name, theme) in [
    ('claro', AppTheme.light()),
    ('oscuro', AppTheme.dark()),
  ]) {
    group('tema $name', () {
      for (final (label, foreground, background, minimum) in _pairs) {
        test(label, () {
          final scheme = theme.colorScheme;
          final ratio = contrastRatio(foreground(scheme), background(scheme));

          expect(
            ratio,
            greaterThanOrEqualTo(minimum),
            reason: '${ratio.toStringAsFixed(2)}:1',
          );
        });
      }
    });
  }
}
