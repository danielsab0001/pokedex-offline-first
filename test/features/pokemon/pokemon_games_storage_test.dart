import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pokedex/core/database/app_database.dart';
import 'package:pokedex/core/sync/sync_metadata_local_data_source.dart';
import 'package:pokedex/features/pokemon/data/pokemon_detail_record.dart';
import 'package:pokedex/features/pokemon/data/pokemon_local_data_source.dart';
import 'package:pokedex/features/pokemon/data/pokemon_record.dart';
import 'package:pokedex/features/pokemon/data/reference_dto.dart';
import 'package:pokedex/features/pokemon/data/reference_local_data_source.dart';

import '../../support/fake_reference_api.dart';

void main() {
  late AppDatabase db;
  late SyncMetadataLocalDataSource meta;
  late PokemonLocalDataSource local;

  PokemonDetailRecord detail(List<int> games) => PokemonDetailRecord(
    species: const PokemonRecord(
      id: 25,
      nameEn: 'Pikachu',
      generationId: 1,
      types: [],
      stats: [],
    ),
    gameVersionGroupIds: games,
  );

  Future<List<int>> gameIds() async {
    final read = await local.watchDetail(25).first;
    return [for (final g in read!.games) g.id];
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
    local = PokemonLocalDataSource(db, meta);
    await ReferenceLocalDataSource(
      db,
      meta,
    ).saveReference(ReferenceDto.fromJson(referenceJson()).toRecord());
  });

  tearDown(() => db.close());

  test(
    'los juegos se leen con su nombre, del más antiguo al más reciente',
    () async {
      await local.saveDetail(detail([32, 1]));

      final read = await local.watchDetail(25).first;

      expect([for (final g in read!.games) g.id], [1, 32]);
      expect(read.games.first.nameEs, 'Rojo / Azul');
      expect(read.games.first.generationId, 1);
    },
  );

  test('un grupo que la referencia no conoce no sale', () async {
    await local.saveDetail(detail([1, 28]));

    expect(await gameIds(), [1]);
    expect(await count('pokemon_game'), 2);
  });

  test('guardarlos varias veces no duplica nada (PA-13)', () async {
    for (var i = 0; i < 3; i++) {
      await local.saveDetail(detail([1, 32]));
    }

    expect(await count('pokemon_game'), 2);
  });

  test('un juego que ya no llega se borra', () async {
    await local.saveDetail(detail([1, 32]));

    await local.saveDetail(detail([1]));

    expect(await gameIds(), [1]);
    expect(await count('pokemon_game'), 1);
  });

  test('restaura un juego alterado a mano (PA-16)', () async {
    await local.saveDetail(detail([1, 32]));
    await db.customStatement(
      'DELETE FROM pokemon_game WHERE version_group_id = 32',
    );

    await local.saveDetail(detail([1, 32]));

    expect(await gameIds(), [1, 32]);
  });

  test('no toca los favoritos (PS-11)', () async {
    await db.customStatement(
      'INSERT INTO pokemon (id, name_en, generation_id, synced_at) '
      "VALUES (25, 'Pikachu', 1, 1700000000)",
    );
    await db.customStatement(
      'INSERT INTO favorite (pokemon_id, created_at) VALUES (25, 1700000000)',
    );

    await local.saveDetail(detail([1]));

    expect(await db.select(db.favorites).get(), hasLength(1));
  });
}
