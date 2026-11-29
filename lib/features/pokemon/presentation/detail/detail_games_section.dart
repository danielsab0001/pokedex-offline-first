import 'package:flutter/material.dart';
import 'package:pokedex/core/widgets/titled_section.dart';
import 'package:pokedex/features/pokemon/domain/moves.dart';
import 'package:pokedex/l10n/app_localizations.dart';

/// Juegos en que aparece la especie, agrupados por generación (RF-DET-10).
/// Sin juegos descargados no dibuja nada; aparecen al llegar.
class DetailGamesSection extends StatelessWidget {
  const DetailGamesSection({super.key, required this.games});

  final List<VersionGroup> games;

  @override
  Widget build(BuildContext context) {
    if (games.isEmpty) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context);

    final byGeneration = <int, List<VersionGroup>>{};
    for (final game in games) {
      (byGeneration[game.generationId] ??= []).add(game);
    }
    final generations = byGeneration.keys.toList()..sort();

    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: TitledSection(
        title: l10n.detailGamesTitle,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final generation in generations)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.gamesGeneration(generation),
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final game in byGeneration[generation]!)
                          Chip(label: Text(game.nameFor(languageCode))),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
