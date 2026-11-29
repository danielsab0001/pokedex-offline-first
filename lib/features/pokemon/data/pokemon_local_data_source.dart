import 'package:drift/drift.dart';
import 'package:pokedex/core/database/app_database.dart';
import 'package:pokedex/core/sync/sync_metadata_local_data_source.dart';
import 'package:pokedex/features/pokemon/data/pokemon_catalog_query.dart';
import 'package:pokedex/features/pokemon/data/pokemon_mapper.dart';
import 'package:pokedex/features/pokemon/data/pokemon_record.dart';
import 'package:pokedex/features/pokemon/domain/catalog_filters.dart';
import 'package:pokedex/features/pokemon/data/pokemon_detail_record.dart';
import 'package:pokedex/features/pokemon/data/reference_record.dart';

class PokemonLocalDataSource {
  PokemonLocalDataSource(this._db, this._syncMetadata);

  final AppDatabase _db;
  final SyncMetadataLocalDataSource _syncMetadata;

  Stream<List<PokemonRecord>> watchCatalog({
    required int limit,
    CatalogFilters filters = CatalogFilters.defaults,
    String languageCode = 'es',
  }) {
    final p = _db.pokemons;
    final pt = _db.pokemonTypes;
    final t = _db.types;
    final ordering = catalogOrdering(_db, filters, languageCode);

    // El límite va en una subconsulta porque sobre el join contaría filas
    // (Pokémon x tipos) y no Pokémon.
    final firstIds = _db.selectOnly(p)
      ..addColumns([p.id])
      ..where(catalogWhere(_db, filters))
      ..orderBy(ordering)
      ..limit(limit);

    final query =
        _db.select(p).join([
            leftOuterJoin(pt, pt.pokemonId.equalsExp(p.id)),
            leftOuterJoin(t, t.id.equalsExp(pt.typeId)),
          ])
          ..where(p.id.isInQuery(firstIds))
          ..orderBy([...ordering, OrderingTerm.asc(pt.slot)]);

    return query.watch().map((rows) => groupPokemonRows(_db, rows));
  }

  Stream<int> watchMatchCount({
    CatalogFilters filters = CatalogFilters.defaults,
  }) {
    final count = _db.pokemons.id.count();
    final query = _db.selectOnly(_db.pokemons)
      ..addColumns([count])
      ..where(catalogWhere(_db, filters));
    return query.watchSingle().map((row) => row.read(count)!);
  }

  Stream<int> watchCount() => watchMatchCount();

  /// Página y cursor en una sola transacción (RNF-RES-04).
  Future<void> savePage(
    List<PokemonRecord> page, {
    required String resourceKey,
    required int nextCursor,
    int? catalogTotalCount,
  }) {
    return _db.transaction(() async {
      await _upsert(page);
      await _syncMetadata.recordPageSaved(
        resourceKey,
        cursor: nextCursor,
        catalogTotalCount: catalogTotalCount,
      );
    });
  }

  /// Emite de nuevo cuando cambia cualquiera de las tablas del detalle. La
  /// consulta solo avisa de los cambios; los datos se leen en [_readDetail].
  Stream<PokemonDetailRecord?> watchDetail(int id) {
    return _db
        .customSelect(
          'SELECT 1',
          readsFrom: {
            _db.pokemons,
            _db.pokemonTypes,
            _db.types,
            _db.pokemonStats,
            _db.pokemonAbilities,
            _db.abilities,
            _db.pokemonEggGroups,
            _db.eggGroups,
            _db.pokemonVariants,
            _db.pokemonVariantTypes,
            _db.pokemonVariantStats,
            _db.evolutions,
            _db.pokemonGames,
            _db.versionGroups,
          },
        )
        .watch()
        .asyncMap((_) => _readDetail(id));
  }

  Future<PokemonDetailRecord?> _readDetail(int id) {
    return _db.transaction(() async {
      final pokemon = await (_db.select(
        _db.pokemons,
      )..where((p) => p.id.equals(id))).getSingleOrNull();
      if (pokemon == null) return null;

      final typeRows =
          await (_db.select(_db.pokemonTypes).join([
                  innerJoin(
                    _db.types,
                    _db.types.id.equalsExp(_db.pokemonTypes.typeId),
                  ),
                ])
                ..where(_db.pokemonTypes.pokemonId.equals(id))
                ..orderBy([OrderingTerm.asc(_db.pokemonTypes.slot)]))
              .get();

      final statRows =
          await (_db.select(_db.pokemonStats)
                ..where((s) => s.pokemonId.equals(id))
                ..orderBy([(s) => OrderingTerm.asc(s.statId)]))
              .get();

      final abilityRows =
          await (_db.select(_db.pokemonAbilities).join([
                  innerJoin(
                    _db.abilities,
                    _db.abilities.id.equalsExp(_db.pokemonAbilities.abilityId),
                  ),
                ])
                ..where(_db.pokemonAbilities.pokemonId.equals(id))
                ..orderBy([OrderingTerm.asc(_db.pokemonAbilities.slot)]))
              .get();

      final eggRows =
          await (_db.select(_db.pokemonEggGroups).join([
                  innerJoin(
                    _db.eggGroups,
                    _db.eggGroups.id.equalsExp(_db.pokemonEggGroups.eggGroupId),
                  ),
                ])
                ..where(_db.pokemonEggGroups.pokemonId.equals(id))
                ..orderBy([OrderingTerm.asc(_db.eggGroups.id)]))
              .get();

      return PokemonDetailRecord(
        species: PokemonRecord(
          id: pokemon.id,
          nameEn: pokemon.nameEn,
          nameEs: pokemon.nameEs,
          generationId: pokemon.generationId,
          types: [
            for (final row in typeRows)
              PokemonTypeRecord(
                typeId: row.readTable(_db.types).id,
                slug: row.readTable(_db.types).slug,
                slot: row.readTable(_db.pokemonTypes).slot,
              ),
          ],
          stats: [
            for (final stat in statRows)
              PokemonStatRecord(statId: stat.statId, baseStat: stat.baseStat),
          ],
        ),
        height: pokemon.height,
        weight: pokemon.weight,
        detailSyncedAt: pokemon.detailSyncedAt,
        abilities: [
          for (final row in abilityRows)
            PokemonAbilityRecord(
              abilityId: row.readTable(_db.abilities).id,
              slug: row.readTable(_db.abilities).slug,
              slot: row.readTable(_db.pokemonAbilities).slot,
              isHidden: row.readTable(_db.pokemonAbilities).isHidden,
              nameEn: row.readTable(_db.abilities).nameEn,
              nameEs: row.readTable(_db.abilities).nameEs,
              effectEn: row.readTable(_db.abilities).effectEn,
              effectEs: row.readTable(_db.abilities).effectEs,
            ),
        ],
        eggGroups: [
          for (final row in eggRows)
            EggGroupRecord(
              id: row.readTable(_db.eggGroups).id,
              slug: row.readTable(_db.eggGroups).slug,
            ),
        ],
        variants: await _readVariants(id),
        evolutionChain: await _readEvolutionChain(pokemon.evolutionChainId),
        games: await _readGames(id),
      );
    });
  }

  Future<List<PokemonVariantRecord>> _readVariants(int speciesId) async {
    final variants =
        await (_db.select(_db.pokemonVariants)
              ..where((v) => v.speciesId.equals(speciesId))
              ..orderBy([(v) => OrderingTerm.asc(v.id)]))
            .get();
    if (variants.isEmpty) return const [];
    final ids = [for (final v in variants) v.id];

    final typeRows =
        await (_db.select(_db.pokemonVariantTypes).join([
                innerJoin(
                  _db.types,
                  _db.types.id.equalsExp(_db.pokemonVariantTypes.typeId),
                ),
              ])
              ..where(_db.pokemonVariantTypes.variantId.isIn(ids))
              ..orderBy([OrderingTerm.asc(_db.pokemonVariantTypes.slot)]))
            .get();
    final statRows =
        await (_db.select(_db.pokemonVariantStats)
              ..where((s) => s.variantId.isIn(ids))
              ..orderBy([(s) => OrderingTerm.asc(s.statId)]))
            .get();

    return [
      for (final variant in variants)
        PokemonVariantRecord(
          id: variant.id,
          slug: variant.slug,
          types: [
            for (final row in typeRows)
              if (row.readTable(_db.pokemonVariantTypes).variantId ==
                  variant.id)
                PokemonTypeRecord(
                  typeId: row.readTable(_db.types).id,
                  slug: row.readTable(_db.types).slug,
                  slot: row.readTable(_db.pokemonVariantTypes).slot,
                ),
          ],
          stats: [
            for (final stat in statRows)
              if (stat.variantId == variant.id)
                PokemonStatRecord(statId: stat.statId, baseStat: stat.baseStat),
          ],
        ),
    ];
  }

  Future<EvolutionChainRecord?> _readEvolutionChain(int? chainId) async {
    if (chainId == null) return null;

    final members =
        await (_db.select(_db.pokemons)
              ..where((p) => p.evolutionChainId.equals(chainId))
              ..orderBy([(p) => OrderingTerm.asc(p.id)]))
            .get();
    final links = await (_db.select(
      _db.evolutions,
    )..where((e) => e.toSpeciesId.isIn([for (final m in members) m.id]))).get();

    return EvolutionChainRecord(
      id: chainId,
      members: [
        for (final m in members)
          PokemonRecord(
            id: m.id,
            nameEn: m.nameEn,
            nameEs: m.nameEs,
            generationId: m.generationId,
            types: const [],
            stats: const [],
          ),
      ],
      links: [
        for (final l in links)
          EvolutionLinkRecord(
            toSpeciesId: l.toSpeciesId,
            fromSpeciesId: l.fromSpeciesId,
            triggerKind: l.triggerKind,
            minLevel: l.minLevel,
            minHappiness: l.minHappiness,
            timeOfDay: l.timeOfDay,
            itemSlug: l.itemSlug,
            itemNameEn: l.itemNameEn,
            itemNameEs: l.itemNameEs,
          ),
      ],
    );
  }

  Future<List<VersionGroupRecord>> _readGames(int speciesId) async {
    final groups = _db.versionGroups;
    final rows =
        await (_db.select(_db.pokemonGames).join([
                innerJoin(
                  groups,
                  groups.id.equalsExp(_db.pokemonGames.versionGroupId),
                ),
              ])
              ..where(_db.pokemonGames.speciesId.equals(speciesId))
              ..orderBy([OrderingTerm.asc(groups.sortOrder)]))
            .get();

    return [
      for (final row in rows)
        VersionGroupRecord(
          id: row.readTable(groups).id,
          slug: row.readTable(groups).slug,
          generationId: row.readTable(groups).generationId,
          sortOrder: row.readTable(groups).sortOrder,
          nameEn: row.readTable(groups).nameEn,
          nameEs: row.readTable(groups).nameEs,
        ),
    ];
  }

  /// Núcleo, habilidades, egg groups, formas, evolución y juegos en una sola
  /// transacción (RNF-RES-04).
  Future<void> saveDetail(PokemonDetailRecord detail) {
    final id = detail.species.id;

    return _db.transaction(() async {
      await _upsert([detail.species]);
      await (_db.update(_db.pokemons)..where((p) => p.id.equals(id))).write(
        PokemonsCompanion(
          height: Value(detail.height),
          weight: Value(detail.weight),
          detailSyncedAt: Value(DateTime.now()),
        ),
      );

      for (final ability in detail.abilities) {
        await _db
            .into(_db.abilities)
            .insertOnConflictUpdate(
              AbilitiesCompanion.insert(
                id: Value(ability.abilityId),
                slug: ability.slug,
                nameEn: ability.nameEn,
                nameEs: Value(ability.nameEs),
                effectEn: Value(ability.effectEn),
                effectEs: Value(ability.effectEs),
              ),
            );
      }
      await (_db.delete(
        _db.pokemonAbilities,
      )..where((a) => a.pokemonId.equals(id))).go();
      for (final ability in detail.abilities) {
        await _db
            .into(_db.pokemonAbilities)
            .insert(
              PokemonAbilitiesCompanion.insert(
                pokemonId: id,
                slot: ability.slot,
                abilityId: ability.abilityId,
                isHidden: ability.isHidden,
              ),
            );
      }

      for (final group in detail.eggGroups) {
        await _db
            .into(_db.eggGroups)
            .insertOnConflictUpdate(
              EggGroupsCompanion.insert(id: Value(group.id), slug: group.slug),
            );
      }
      await (_db.delete(
        _db.pokemonEggGroups,
      )..where((g) => g.pokemonId.equals(id))).go();
      for (final group in detail.eggGroups) {
        await _db
            .into(_db.pokemonEggGroups)
            .insert(
              PokemonEggGroupsCompanion.insert(
                pokemonId: id,
                eggGroupId: group.id,
              ),
            );
      }

      await _saveVariants(id, detail.variants);
      await _saveEvolutions(detail.evolutionChain);
      await _saveGames(id, detail.gameVersionGroupIds);
    });
  }

  /// Los juegos en que aparece la especie, como grupos de versión.
  Future<void> _saveGames(int speciesId, List<int> versionGroupIds) async {
    await (_db.delete(
      _db.pokemonGames,
    )..where((g) => g.speciesId.equals(speciesId))).go();
    for (final versionGroupId in versionGroupIds) {
      await _db
          .into(_db.pokemonGames)
          .insert(
            PokemonGamesCompanion.insert(
              speciesId: speciesId,
              versionGroupId: versionGroupId,
            ),
          );
    }
  }

  /// Las especies de la cadena, quién evoluciona de quién y la marca de que
  /// el detalle ya trajo la evolución.
  Future<void> _saveEvolutions(EvolutionChainRecord? chain) async {
    if (chain == null) return;

    // Los miembros pueden no estar todavía en el catálogo local.
    await _upsert(chain.members);

    final ids = [for (final m in chain.members) m.id];
    await (_db.update(_db.pokemons)..where((p) => p.id.isIn(ids))).write(
      PokemonsCompanion(evolutionChainId: Value(chain.id)),
    );
    await (_db.delete(
      _db.evolutions,
    )..where((e) => e.toSpeciesId.isIn(ids))).go();
    for (final link in chain.links) {
      await _db
          .into(_db.evolutions)
          .insert(
            EvolutionsCompanion(
              toSpeciesId: Value(link.toSpeciesId),
              fromSpeciesId: Value(link.fromSpeciesId),
              triggerKind: Value(link.triggerKind),
              minLevel: Value(link.minLevel),
              minHappiness: Value(link.minHappiness),
              timeOfDay: Value(link.timeOfDay),
              itemSlug: Value(link.itemSlug),
              itemNameEn: Value(link.itemNameEn),
              itemNameEs: Value(link.itemNameEs),
            ),
          );
    }
  }

  /// Las formas se reescriben enteras; sus tipos y estadísticas caen en cascada.
  Future<void> _saveVariants(
    int speciesId,
    List<PokemonVariantRecord> variants,
  ) async {
    await (_db.delete(
      _db.pokemonVariants,
    )..where((v) => v.speciesId.equals(speciesId))).go();

    final slugsById = {
      for (final v in variants)
        for (final t in v.types) t.typeId: t.slug,
    };
    for (final entry in slugsById.entries) {
      await _db
          .into(_db.types)
          .insertOnConflictUpdate(
            TypesCompanion.insert(id: Value(entry.key), slug: entry.value),
          );
    }

    for (final variant in variants) {
      await _db
          .into(_db.pokemonVariants)
          .insert(
            PokemonVariantsCompanion.insert(
              id: Value(variant.id),
              speciesId: speciesId,
              slug: variant.slug,
            ),
          );
      for (final type in variant.types) {
        await _db
            .into(_db.pokemonVariantTypes)
            .insert(
              PokemonVariantTypesCompanion.insert(
                variantId: variant.id,
                slot: type.slot,
                typeId: type.typeId,
              ),
            );
      }
      for (final stat in variant.stats) {
        await _db
            .into(_db.pokemonVariantStats)
            .insert(
              PokemonVariantStatsCompanion.insert(
                variantId: variant.id,
                statId: stat.statId,
                baseStat: stat.baseStat,
              ),
            );
      }
    }
  }

  Future<void> _upsert(List<PokemonRecord> page) async {
    final syncedAt = DateTime.now();

    final slugsById = {
      for (final item in page)
        for (final type in item.types) type.typeId: type.slug,
    };
    for (final entry in slugsById.entries) {
      await _db
          .into(_db.types)
          .insertOnConflictUpdate(
            TypesCompanion.insert(id: Value(entry.key), slug: entry.value),
          );
    }

    for (final item in page) {
      await _db
          .into(_db.pokemons)
          .insertOnConflictUpdate(
            PokemonsCompanion.insert(
              id: Value(item.id),
              nameEn: item.nameEn,
              nameEs: Value(item.nameEs),
              generationId: item.generationId,
              baseStatTotal: Value(item.baseStatTotal),
              syncedAt: syncedAt,
            ),
          );

      await (_db.delete(
        _db.pokemonTypes,
      )..where((t) => t.pokemonId.equals(item.id))).go();
      for (final type in item.types) {
        await _db
            .into(_db.pokemonTypes)
            .insert(
              PokemonTypesCompanion.insert(
                pokemonId: item.id,
                typeId: type.typeId,
                slot: type.slot,
              ),
            );
      }

      await (_db.delete(
        _db.pokemonStats,
      )..where((s) => s.pokemonId.equals(item.id))).go();
      for (final stat in item.stats) {
        await _db
            .into(_db.pokemonStats)
            .insert(
              PokemonStatsCompanion.insert(
                pokemonId: item.id,
                statId: stat.statId,
                baseStat: stat.baseStat,
              ),
            );
      }
    }
  }
}
