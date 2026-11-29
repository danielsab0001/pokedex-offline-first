import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pokedex/core/sync/sync_error_kind.dart';
import 'package:pokedex/core/widgets/titled_section.dart';
import 'package:pokedex/features/connectivity/presentation/indicator_presentation.dart';
import 'package:pokedex/features/pokemon/domain/moves.dart';
import 'package:pokedex/features/pokemon/presentation/detail/detail_providers.dart';
import 'package:pokedex/features/pokemon/presentation/widgets/type_chip.dart';
import 'package:pokedex/l10n/app_localizations.dart';

/// Movimientos del Pokémon o forma (RF-DET-05): por defecto la versión más
/// reciente y el método Nivel; la lista se construye solo donde se ve.
class DetailMovesSliver extends ConsumerStatefulWidget {
  const DetailMovesSliver({
    super.key,
    required this.pokemonId,
    required this.speciesId,
  });

  /// La especie o la forma elegida.
  final int pokemonId;
  final int speciesId;

  @override
  ConsumerState<DetailMovesSliver> createState() => _DetailMovesSliverState();
}

class _DetailMovesSliverState extends ConsumerState<DetailMovesSliver> {
  int? _versionGroupId;
  LearnMethod _method = LearnMethod.levelUp;
  MoveSort _sort = MoveSort.level;

  @override
  Widget build(BuildContext context) {
    final key = (pokemonId: widget.pokemonId, speciesId: widget.speciesId);
    final versions = ref.watch(moveVersionsProvider(key)).value;

    if (versions == null || versions.groups.isEmpty) {
      return SliverList.list(children: [_MovesWithoutData(movesKey: key)]);
    }

    final l10n = AppLocalizations.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;
    // Si la versión elegida no existe para esta forma, sale la más reciente.
    final group = versions.groups.firstWhere(
      (g) => g.id == _versionGroupId,
      orElse: () => versions.groups.first,
    );
    final moves = ref.watch(
      movesProvider((
        pokemonId: widget.pokemonId,
        speciesId: widget.speciesId,
        versionGroupId: group.id,
        method: _method,
        sort: _sort,
        languageCode: languageCode,
      )),
    );

    return SliverMainAxisGroup(
      slivers: [
        SliverList.list(
          children: [
            _MovesControls(
              movesKey: key,
              versions: versions,
              group: group,
              method: _method,
              sort: _sort,
              onVersion: (id) => setState(() => _versionGroupId = id),
              onMethod: (method) => setState(() => _method = method),
              onSort: (sort) => setState(() => _sort = sort),
            ),
          ],
        ),
        switch (moves) {
          AsyncData(:final value) when value.isNotEmpty => SliverList.builder(
            itemCount: value.length,
            itemBuilder: (context, index) => _MoveTile(
              entry: value[index],
              showLevel: _method == LearnMethod.levelUp,
              languageCode: languageCode,
            ),
          ),
          AsyncData() => SliverList.list(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(l10n.movesEmptyForFilter),
              ),
            ],
          ),
          AsyncError() => SliverList.list(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(syncErrorText(l10n, SyncErrorKind.storage)),
              ),
            ],
          ),
          _ => const SliverToBoxAdapter(),
        },
      ],
    );
  }
}

class _MovesControls extends ConsumerWidget {
  const _MovesControls({
    required this.movesKey,
    required this.versions,
    required this.group,
    required this.method,
    required this.sort,
    required this.onVersion,
    required this.onMethod,
    required this.onSort,
  });

  final MovesKey movesKey;
  final MoveVersions versions;
  final VersionGroup group;
  final LearnMethod method;
  final MoveSort sort;
  final ValueChanged<int> onVersion;
  final ValueChanged<LearnMethod> onMethod;
  final ValueChanged<MoveSort> onSort;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Esta fila se construye al acercarse a la sección: ahí empieza la descarga.
    ref.watch(movesRefreshProvider(movesKey));

    final l10n = AppLocalizations.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context);

    return TitledSection(
      title: l10n.detailMovesTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (versions.usesBaseForm)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                l10n.movesUsesBase,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          InputDecorator(
            decoration: InputDecoration(
              labelText: l10n.movesVersionLabel,
              border: const OutlineInputBorder(),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                isExpanded: true,
                value: group.id,
                items: [
                  for (final g in versions.groups)
                    DropdownMenuItem(
                      value: g.id,
                      child: Text(g.nameFor(languageCode)),
                    ),
                ],
                onChanged: (id) {
                  if (id != null) onVersion(id);
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in LearnMethod.values)
                ChoiceChip(
                  label: Text(_methodLabel(l10n, m)),
                  selected: m == method,
                  onSelected: (_) => onMethod(m),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in MoveSort.values)
                ChoiceChip(
                  label: Text(_sortLabel(l10n, s)),
                  selected: s == sort,
                  onSelected: (_) => onSort(s),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

String _methodLabel(AppLocalizations l10n, LearnMethod method) {
  return switch (method) {
    LearnMethod.levelUp => l10n.methodLevelUp,
    LearnMethod.machine => l10n.methodMachine,
    LearnMethod.tutor => l10n.methodTutor,
    LearnMethod.egg => l10n.methodEgg,
  };
}

String _sortLabel(AppLocalizations l10n, MoveSort sort) {
  return switch (sort) {
    MoveSort.level => l10n.sortByLevel,
    MoveSort.name => l10n.sortByName,
  };
}

class _MoveTile extends StatelessWidget {
  const _MoveTile({
    required this.entry,
    required this.showLevel,
    required this.languageCode,
  });

  final MoveEntry entry;
  final bool showLevel;
  final String languageCode;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final slug = entry.typeSlug;

    return ListTile(
      leading: showLevel
          ? SizedBox(
              width: 56,
              child: Text(
                l10n.movesLevelShort(entry.level),
                textAlign: TextAlign.center,
              ),
            )
          : null,
      title: Text(entry.nameFor(languageCode)),
      trailing: slug == null ? null : TypeChip(slug: slug),
    );
  }
}

/// Sin movimientos guardados: descargando, error con «Reintentar» o nada si
/// la descarga salió bien y no había ninguno.
class _MovesWithoutData extends ConsumerWidget {
  const _MovesWithoutData({required this.movesKey});

  final MovesKey movesKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final refresh = ref.watch(movesRefreshProvider(movesKey));
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;

    if (refresh.isLoading) {
      return Card(
        color: scheme.surfaceContainerHighest,
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.downloading, color: scheme.onSurfaceVariant),
              const SizedBox(width: 12),
              Expanded(child: Text(l10n.movesDownloading)),
            ],
          ),
        ),
      );
    }

    final error = refresh.hasError ? SyncErrorKind.unknown : refresh.value;
    if (error == null) return const SizedBox.shrink();

    return Card(
      color: scheme.tertiaryContainer,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: scheme.onTertiaryContainer,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.movesDownloadFailed(syncErrorText(l10n, error)),
                    style: TextStyle(color: scheme.onTertiaryContainer),
                  ),
                ),
              ],
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: () => ref.invalidate(movesRefreshProvider(movesKey)),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  foregroundColor: scheme.onTertiaryContainer,
                ),
                child: Text(l10n.retry),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
