import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pokedex/core/database/app_database.dart';
import 'package:pokedex/core/sync/sync_metadata_local_data_source.dart';
import 'package:pokedex/features/pokemon/data/moves_dto.dart';
import 'package:pokedex/features/pokemon/data/moves_local_data_source.dart';
import 'package:pokedex/features/pokemon/data/moves_record.dart';
import 'package:pokedex/features/pokemon/data/reference_dto.dart';
import 'package:pokedex/features/pokemon/data/reference_local_data_source.dart';
import 'package:pokedex/features/pokemon/domain/moves.dart';

import '../../support/fake_moves_api.dart';
import '../../support/fake_reference_api.dart';

void main() {
  late AppDatabase db;
  late SyncMetadataLocalDataSource meta;
  late MovesLocalDataSource local;

  MovesRecord pikachu({int id = 25}) => MovesDto.fromJson({
    'pokemonmove': pikachuMoveRows(),
  }, pokemonId: id).toRecord();

  MovesQuery query({
    int pokemonId = 25,
    int speciesId = 25,
    int version = 1,
    LearnMethod method = LearnMethod.levelUp,
    MoveSort sort = MoveSort.level,
    String language = 'en',
  }) => (
    pokemonId: pokemonId,
    speciesId: speciesId,
    versionGroupId: version,
    method: method,
    sort: sort,
    languageCode: language,
  );

  Future<List<String>> names(MovesQuery q) async {
    final rows = await local.watchMoves(q).first;
    return [
      for (final row in rows) q.languageCode == 'es' ? row.nameEs! : row.nameEn,
    ];
  }

  Future<int> count(String table) async {
    final row = await db
        .customSelect('SELECT COUNT(*) AS n FROM $table')
        .getSingle();
    return row.read<int>('n');
  }

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    meta = SyncMetadataLocalDataSource(db);
    local = MovesLocalDataSource(db, meta);
    await ReferenceLocalDataSource(
      db,
      meta,
    ).saveReference(ReferenceDto.fromJson(referenceJson()).toRecord());
  });

  tearDown(() => db.close());

  test('las versiones salen con la más reciente primero', () async {
    await local.saveMoves(pikachu());

    final versions = await local.watchVersions(25, 25).first;

    expect([for (final g in versions.groups) g.id], [32, 1]);
    expect(versions.usesBaseForm, isFalse);
  });

  test('por nivel: primero el nivel y luego el orden de PokeAPI', () async {
    await local.saveMoves(pikachu());

    expect(await names(query()), [
      'Thunder Shock',
      'Growl',
      'Thunder Wave',
      'Quick Attack',
    ]);
    final rows = await local.watchMoves(query()).first;
    expect([for (final r in rows) r.level], [1, 1, 9, 16]);
  });

  test('por nombre en español ordena por el nombre en español', () async {
    await local.saveMoves(pikachu());

    expect(await names(query(sort: MoveSort.name, language: 'es')), [
      'Ataque Rápido',
      'Gruñido',
      'Impactrueno',
      'Onda Trueno',
    ]);
  });

  test('por nombre en inglés ordena por el nombre en inglés', () async {
    await local.saveMoves(pikachu());

    expect(await names(query(sort: MoveSort.name)), [
      'Growl',
      'Quick Attack',
      'Thunder Shock',
      'Thunder Wave',
    ]);
  });

  test('filtra por versión y por método', () async {
    await local.saveMoves(pikachu());

    expect(await names(query(method: LearnMethod.machine)), ['Thunder Wave']);
    expect(await names(query(method: LearnMethod.egg)), ['Growl']);
    expect(await names(query(method: LearnMethod.tutor)), isEmpty);
    expect(await names(query(version: 32)), ['Quick Attack']);
  });

  test('el tipo del movimiento llega como slug', () async {
    await local.saveMoves(pikachu());

    final rows = await local.watchMoves(query()).first;

    final shock = rows.firstWhere((r) => r.nameEn == 'Thunder Shock');
    expect(shock.typeSlug, 'fire');
  });

  test('guardarlos varias veces no duplica nada (PA-13)', () async {
    for (var i = 0; i < 3; i++) {
      await local.saveMoves(pikachu());
    }

    expect(await count('pokemon_move'), 7);
    expect(await count('move'), 4);
  });

  test('una respuesta sin movimientos no borra lo guardado (OF-04)', () async {
    await local.saveMoves(pikachu());

    await local.saveMoves(
      const MovesRecord(pokemonId: 25, moves: [], learned: []),
    );

    expect(await count('pokemon_move'), 7);
    final mark = await meta.read(MovesLocalDataSource.resourceKey(25));
    expect(mark!.lastSuccessAt, isNotNull);
  });

  test('restaura un movimiento alterado a mano (PA-16)', () async {
    await local.saveMoves(pikachu());
    await db.customStatement(
      "UPDATE move SET name_en = 'Hacked' WHERE id = 45",
    );

    await local.saveMoves(pikachu());

    expect(await names(query()), contains('Growl'));
    expect(await names(query()), isNot(contains('Hacked')));
  });

  test('una forma sin movimientos propios usa los de la base', () async {
    await local.saveMoves(pikachu());

    final versions = await local.watchVersions(10199, 25).first;
    final moves = await names(query(pokemonId: 10199));

    expect(versions.usesBaseForm, isTrue);
    expect([for (final g in versions.groups) g.id], [32, 1]);
    expect(moves, hasLength(4));
  });

  test('una forma con movimientos propios usa los suyos', () async {
    await local.saveMoves(pikachu());
    await local.saveMoves(
      const MovesRecord(
        pokemonId: 10100,
        moves: [
          MoveRecord(
            id: 45,
            slug: 'growl',
            nameEn: 'Growl',
            nameEs: 'Gruñido',
            typeId: 11,
          ),
        ],
        learned: [
          LearnedMoveRecord(
            moveId: 45,
            versionGroupId: 1,
            methodId: 1,
            level: 1,
          ),
        ],
      ),
    );

    final versions = await local.watchVersions(10100, 25).first;

    expect(versions.usesBaseForm, isFalse);
    expect([for (final g in versions.groups) g.id], [1]);
    expect(await names(query(pokemonId: 10100)), ['Growl']);
  });

  test('guardar deja la marca de éxito del Pokémon', () async {
    await local.saveMoves(pikachu());

    final mark = await meta.read(MovesLocalDataSource.resourceKey(25));

    expect(mark!.lastSuccessAt, isNotNull);
  });

  test('no toca los favoritos (PS-11)', () async {
    await db.customStatement(
      'INSERT INTO pokemon (id, name_en, generation_id, synced_at) '
      "VALUES (25, 'pikachu', 1, 1700000000)",
    );
    await db.customStatement(
      'INSERT INTO favorite (pokemon_id, created_at) VALUES (25, 1700000000)',
    );

    await local.saveMoves(pikachu());

    expect(await db.select(db.favorites).get(), hasLength(1));
  });
}
