import 'package:drift/drift.dart';
import 'package:pokedex/core/database/app_database.dart';
import 'package:pokedex/core/sync/sync_metadata_local_data_source.dart';
import 'package:pokedex/features/pokemon/data/moves_record.dart';
import 'package:pokedex/features/pokemon/data/reference_record.dart';
import 'package:pokedex/features/pokemon/domain/moves.dart';

class MovesLocalDataSource {
  MovesLocalDataSource(this._db, this._syncMetadata);

  final AppDatabase _db;
  final SyncMetadataLocalDataSource _syncMetadata;

  static String resourceKey(int pokemonId) => 'moves:$pokemonId';

  /// Reescribe los movimientos del Pokémon en una transacción (RNF-RES-04).
  /// Una respuesta sin ninguno no borra lo guardado (OF-04).
  Future<void> saveMoves(MovesRecord record) {
    return _db.transaction(() async {
      if (record.learned.isNotEmpty) {
        await (_db.delete(
          _db.pokemonMoves,
        )..where((m) => m.pokemonId.equals(record.pokemonId))).go();
        await _db.batch((batch) {
          batch.insertAllOnConflictUpdate(_db.moves, [
            for (final m in record.moves)
              MovesCompanion.insert(
                id: Value(m.id),
                slug: m.slug,
                nameEn: m.nameEn,
                nameEs: Value(m.nameEs),
                typeId: m.typeId,
              ),
          ]);
          batch.insertAllOnConflictUpdate(_db.pokemonMoves, [
            for (final l in record.learned)
              PokemonMovesCompanion.insert(
                pokemonId: record.pokemonId,
                versionGroupId: l.versionGroupId,
                methodId: l.methodId,
                level: l.level,
                moveId: l.moveId,
                sortOrder: Value(l.sortOrder),
              ),
          ]);
        });
      }
      await _syncMetadata.recordPageSaved(
        resourceKey(record.pokemonId),
        cursor: 0,
      );
    });
  }

  Future<bool> hasMoves(int pokemonId) async {
    final rows =
        await (_db.select(_db.pokemonMoves)
              ..where((m) => m.pokemonId.equals(pokemonId))
              ..limit(1))
            .get();
    return rows.isNotEmpty;
  }

  /// Versiones con movimientos, la más reciente primero.
  Stream<MoveVersionsRecord> watchVersions(int pokemonId, int speciesId) {
    return _db
        .customSelect(
          'SELECT 1',
          readsFrom: {_db.pokemonMoves, _db.versionGroups},
        )
        .watch()
        .asyncMap((_) => _readVersions(pokemonId, speciesId));
  }

  Stream<List<MoveItemRecord>> watchMoves(MovesQuery query) {
    return _db
        .customSelect(
          'SELECT 1',
          readsFrom: {_db.pokemonMoves, _db.moves, _db.types},
        )
        .watch()
        .asyncMap((_) => _readMoves(query));
  }

  /// Una forma sin movimientos propios (Gigamax) usa los de la base.
  Future<({int id, bool usesBase})> _owner(int pokemonId, int speciesId) async {
    if (pokemonId == speciesId || await hasMoves(pokemonId)) {
      return (id: pokemonId, usesBase: false);
    }
    return (id: speciesId, usesBase: true);
  }

  Future<MoveVersionsRecord> _readVersions(int pokemonId, int speciesId) async {
    final owner = await _owner(pokemonId, speciesId);
    final versionIds = _db.selectOnly(_db.pokemonMoves, distinct: true)
      ..addColumns([_db.pokemonMoves.versionGroupId])
      ..where(_db.pokemonMoves.pokemonId.equals(owner.id));

    // Los grupos que la referencia no conoce (solo Japón) no salen.
    final groups =
        await (_db.select(_db.versionGroups)
              ..where((g) => g.id.isInQuery(versionIds))
              ..orderBy([(g) => OrderingTerm.desc(g.sortOrder)]))
            .get();

    return MoveVersionsRecord(
      groups: [
        for (final g in groups)
          VersionGroupRecord(
            id: g.id,
            slug: g.slug,
            generationId: g.generationId,
            sortOrder: g.sortOrder,
            nameEn: g.nameEn,
            nameEs: g.nameEs,
          ),
      ],
      usesBaseForm: owner.usesBase,
    );
  }

  Future<List<MoveItemRecord>> _readMoves(MovesQuery query) async {
    final owner = await _owner(query.pokemonId, query.speciesId);
    final pm = _db.pokemonMoves;
    final m = _db.moves;
    final t = _db.types;

    final name = query.languageCode == 'es'
        ? coalesce([m.nameEs, m.nameEn])
        : m.nameEn;
    final byName = OrderingTerm.asc(name.collate(Collate.noCase));

    final select =
        _db.select(pm).join([
            innerJoin(m, m.id.equalsExp(pm.moveId)),
            leftOuterJoin(t, t.id.equalsExp(m.typeId)),
          ])
          ..where(
            pm.pokemonId.equals(owner.id) &
                pm.versionGroupId.equals(query.versionGroupId) &
                pm.methodId.equals(query.method.methodId),
          )
          ..orderBy([
            if (query.sort == MoveSort.level) ...[
              OrderingTerm.asc(pm.level),
              OrderingTerm(expression: pm.sortOrder, nulls: NullsOrder.last),
            ],
            byName,
          ]);

    final rows = await select.get();
    return [
      for (final row in rows)
        MoveItemRecord(
          id: row.readTable(m).id,
          nameEn: row.readTable(m).nameEn,
          nameEs: row.readTable(m).nameEs,
          typeSlug: row.readTableOrNull(t)?.slug,
          level: row.readTable(pm).level,
        ),
    ];
  }
}
