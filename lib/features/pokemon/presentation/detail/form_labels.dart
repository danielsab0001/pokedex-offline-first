import 'package:pokedex/features/pokemon/domain/pokemon_detail.dart';
import 'package:pokedex/l10n/app_localizations.dart';

/// Texto de una forma: traducido si es de las conocidas, si no su slug legible.
String formLabel(AppLocalizations l10n, PokemonVariant variant) {
  return switch (variant.kind) {
    FormKind.alolan => l10n.formAlolan,
    FormKind.galarian => l10n.formGalarian,
    FormKind.hisuian => l10n.formHisuian,
    FormKind.paldean => l10n.formPaldean,
    FormKind.mega => l10n.formMega,
    FormKind.megaX => l10n.formMegaX,
    FormKind.megaY => l10n.formMegaY,
    FormKind.megaZ => l10n.formMegaZ,
    FormKind.gigantamax => l10n.formGigantamax,
    FormKind.other => _humanize(variant.slug),
  };
}

String _humanize(String slug) => [
  for (final word in slug.split('-'))
    if (word.isNotEmpty) '${word[0].toUpperCase()}${word.substring(1)}',
].join(' ');
