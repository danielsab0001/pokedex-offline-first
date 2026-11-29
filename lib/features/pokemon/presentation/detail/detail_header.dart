import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pokedex/features/pokemon/domain/pokemon.dart';
import 'package:pokedex/features/pokemon/presentation/widgets/pokemon_artwork.dart';
import 'package:pokedex/features/pokemon/presentation/widgets/pokemon_card.dart';
import 'package:pokedex/features/pokemon/presentation/widgets/pokemon_hero.dart';
import 'package:pokedex/features/pokemon/presentation/widgets/type_chip.dart';
import 'package:pokedex/l10n/app_localizations.dart';
import 'package:pokedex/features/pokemon/domain/pokemon_detail.dart';

const detailArtworkSize = 260.0;

/// Identidad del Pokémon: ilustración, número, nombre y tipos (RF-DET-01).
class DetailHeader extends ConsumerWidget {
  const DetailHeader({
    super.key,
    required this.pokemon,
    required this.shiny,
    required this.onShinyChanged,
    this.heroOrigin,
    this.variant,
  });

  final Pokemon pokemon;
  final bool shiny;
  final ValueChanged<bool> onShinyChanged;

  /// Desde dónde se abrió el detalle; null desactiva el Hero.
  final String? heroOrigin;

  /// Forma elegida; null es la forma base. Cambia la imagen y los tipos.
  final PokemonVariant? variant;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final name = pokemon.nameFor(Localizations.localeOf(context).languageCode);
    final buildArtwork = ref.watch(pokemonArtworkBuilderProvider);
    final artworkId = variant?.id ?? pokemon.id;
    final types = variant?.types ?? pokemon.types;
    final switchDuration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 300);

    return Column(
      children: [
        Semantics(
          container: true,
          image: true,
          label: shiny
              ? l10n.detailArtworkShinyLabel(name)
              : l10n.detailArtworkLabel(name),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: const BorderRadius.all(Radius.circular(24)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: PokemonHero(
                origin: heroOrigin,
                pokemonId: pokemon.id,
                child: AnimatedSwitcher(
                  duration: switchDuration,
                  child: KeyedSubtree(
                    key: ValueKey((artworkId, shiny)),
                    child: buildArtwork(
                      artworkId,
                      shiny: shiny,
                      size: detailArtworkSize,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        FilterChip(
          avatar: const Icon(Icons.auto_awesome),
          label: Text(l10n.detailShiny),
          selected: shiny,
          onSelected: onShinyChanged,
        ),
        const SizedBox(height: 16),
        Text(
          formatPokedexNumber(pokemon.id),
          style: theme.textTheme.titleMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Semantics(
          header: true,
          child: Text(
            name,
            style: theme.textTheme.headlineMedium,
            textAlign: TextAlign.center,
          ),
        ),
        if (types.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [for (final type in types) TypeChip(slug: type.slug)],
          ),
        ],
      ],
    );
  }
}
