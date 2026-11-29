import 'package:pokedex/features/pokemon/domain/evolution_tree.dart';
import 'package:pokedex/l10n/app_localizations.dart';

/// "Amistad · De día": suma lo que pide la evolución; si no reconoce nada,
/// dice que es una condición especial.
String evolutionRequirementLabel(
  AppLocalizations l10n,
  String languageCode,
  EvolutionRequirement requirement,
) {
  final item = requirement.itemNameFor(languageCode);
  final parts = <String>[
    if (requirement.trigger == EvolutionTrigger.trade) l10n.evolutionTrade,
    if (item != null) l10n.evolutionUseItem(item),
    if (requirement.minLevel case final level?) l10n.evolutionLevel(level),
    if (requirement.minHappiness != null) l10n.evolutionFriendship,
    if (requirement.time case final time?)
      switch (time) {
        EvolutionTime.day => l10n.evolutionDay,
        EvolutionTime.night => l10n.evolutionNight,
        EvolutionTime.dusk => l10n.evolutionDusk,
      },
  ];
  return parts.isEmpty ? l10n.evolutionSpecial : parts.join(' · ');
}
