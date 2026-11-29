import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pokedex/core/database/app_database.dart';
import 'package:pokedex/core/sync/sync_metadata_local_data_source.dart';
import 'package:pokedex/features/pokemon/data/pokemon_detail_record.dart';
import 'package:pokedex/features/pokemon/data/pokemon_local_data_source.dart';
import 'package:pokedex/features/pokemon/data/pokemon_record.dart';

void main() {
  late AppDatabase db;
  late PokemonLocalDataSource local;

  const electric = PokemonTypeRecord(typeId: 13, slug: 'electric', slot: 1);
  const psychic = PokemonTypeRecord(typeId: 14, slug: 'psychic', slot: 2);

  PokemonDetailRecord detail(List<PokemonVariantRecord> variants) {
    return PokemonDetailRecord(
      species: const PokemonRecord(
        id: 26,
        nameEn: 'raichu',
        generationId: 1,
        types: [electric],
        stats: [],
      ),
      variants: variants,
    );
  }

  const alola = PokemonVariantRecord(
    id: 10100,
    slug: 'raichu-alola',
    types: [electric, psychic],
    stats: [
      PokemonStatRecord(statId: 1, baseStat: 60),
      PokemonStatRecord(statId: 2, baseStat: 85),
    ],
  );
  const megaX = PokemonVariantRecord(
    id: 10304,
    slug: 'raichu-mega-x',
    types: [electric],
    stats: [PokemonStatRecord(statId: 1, baseStat: 60)],
  );

  Future<int> count(String table) async {
    final row = await db
        .customSelect('SELECT COUNT(*) AS n FROM $table')
        .getSingle();
    return row.read<int>('n');
  }

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    local = PokemonLocalDataSource(db, SyncMetadataLocalDataSource(db));
  });

  tearDown(() => db.close());

  test('las formas guardadas se leen con sus tipos y estadísticas', () async {
    await local.saveDetail(detail([alola, megaX]));

    final read = await local.watchDetail(26).first;

    expect(
      [for (final v in read!.variants) v.slug],
      ['raichu-alola', 'raichu-mega-x'],
    );
    final alolan = read.variants.first;
    expect([for (final t in alolan.types) t.slug], ['electric', 'psychic']);
    expect([for (final s in alolan.stats) s.baseStat], [60, 85]);
  });

  test('guardarlas varias veces no duplica nada (PA-13)', () async {
    for (var i = 0; i < 3; i++) {
      await local.saveDetail(detail([alola, megaX]));
    }

    expect(await count('pokemon_variant'), 2);
    expect(await count('pokemon_variant_type'), 3);
    expect(await count('pokemon_variant_stat'), 3);
  });

  test(
    'una forma que ya no llega se borra con sus tipos y estadísticas',
    () async {
      await local.saveDetail(detail([alola, megaX]));

      await local.saveDetail(detail([megaX]));

      expect(await count('pokemon_variant'), 1);
      expect(await count('pokemon_variant_type'), 1);
      expect(await count('pokemon_variant_stat'), 1);
    },
  );

  test('restaura un tipo de forma alterado a mano (PA-16)', () async {
    await local.saveDetail(detail([alola]));
    await db.customStatement(
      'UPDATE pokemon_variant_type SET type_id = 13 '
      'WHERE variant_id = 10100 AND slot = 2',
    );

    await local.saveDetail(detail([alola]));

    final read = await local.watchDetail(26).first;
    expect(read!.variants.single.types.last.slug, 'psychic');
  });

  test('no toca los favoritos (PS-11)', () async {
    await db.customStatement(
      'INSERT INTO pokemon (id, name_en, generation_id, synced_at) '
      "VALUES (26, 'raichu', 1, 1700000000)",
    );
    await db.customStatement(
      'INSERT INTO favorite (pokemon_id, created_at) VALUES (26, 1700000000)',
    );

    await local.saveDetail(detail([alola]));

    expect(await db.select(db.favorites).get(), hasLength(1));
  });
}
