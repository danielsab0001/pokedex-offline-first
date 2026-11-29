import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pokedex/core/widgets/titled_section.dart';
import 'package:pokedex/features/pokemon/domain/evolution_tree.dart';
import 'package:pokedex/features/pokemon/presentation/detail/evolution_labels.dart';
import 'package:pokedex/features/pokemon/presentation/widgets/pokemon_card.dart';
import 'package:pokedex/features/pokemon/presentation/widgets/pokemon_thumbnail.dart';
import 'package:pokedex/l10n/app_localizations.dart';

/// Línea evolutiva como árbol indentado (RF-DET-04). Sin la cadena descargada
/// no dibuja nada; aparece al llegar.
class DetailEvolutionsSection extends ConsumerWidget {
  const DetailEvolutionsSection({
    super.key,
    required this.tree,
    required this.currentId,
    required this.onOpen,
  });

  final EvolutionTree? tree;

  /// La especie que se está viendo: sale marcada y no se abre.
  final int currentId;
  final ValueChanged<int> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tree = this.tree;
    if (tree == null) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;
    final buildThumbnail = ref.watch(pokemonThumbnailBuilderProvider);

    List<Widget> tiles(EvolutionNode node, int depth) {
      final requirement = node.requirement;
      return [
        Padding(
          padding: EdgeInsetsDirectional.only(start: depth * 20.0),
          child: ListTile(
            selected: node.species.id == currentId,
            leading: buildThumbnail(node.species.id, 56),
            title: Text(node.species.nameFor(languageCode)),
            subtitle: requirement == null
                ? null
                : Text(
                    evolutionRequirementLabel(l10n, languageCode, requirement),
                  ),
            trailing: Text(
              formatPokedexNumber(node.species.id),
              style: Theme.of(context).textTheme.labelMedium,
            ),
            onTap: node.species.id == currentId
                ? null
                : () => onOpen(node.species.id),
          ),
        ),
        for (final child in node.children) ...tiles(child, depth + 1),
      ];
    }

    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: TitledSection(
        title: l10n.detailEvolutionsTitle,
        child: tree.hasEvolutions
            ? Column(children: tiles(tree.root, 0))
            : Text(l10n.evolutionNone),
      ),
    );
  }
}
