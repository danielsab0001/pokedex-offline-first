import 'package:flutter/material.dart';
import 'package:pokedex/core/widgets/titled_section.dart';
import 'package:pokedex/features/pokemon/domain/pokemon_detail.dart';
import 'package:pokedex/features/pokemon/presentation/detail/form_labels.dart';
import 'package:pokedex/l10n/app_localizations.dart';

/// Elige entre la forma base y las demás formas de la especie (RF-DET-08).
class DetailFormsSelector extends StatelessWidget {
  const DetailFormsSelector({
    super.key,
    required this.variants,
    required this.selectedId,
    required this.onSelected,
  });

  final List<PokemonVariant> variants;

  /// Id de la forma elegida; null es la forma base.
  final int? selectedId;
  final ValueChanged<int?> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return TitledSection(
      title: l10n.detailFormsTitle,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          ChoiceChip(
            label: Text(l10n.formBase),
            selected: selectedId == null,
            onSelected: (_) => onSelected(null),
          ),
          for (final variant in variants)
            ChoiceChip(
              label: Text(formLabel(l10n, variant)),
              selected: selectedId == variant.id,
              onSelected: (_) => onSelected(variant.id),
            ),
        ],
      ),
    );
  }
}
