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

  PokemonRecord species(int id, String name) => PokemonRecord(
    id: id,
    nameEn: name,
    generationId: 1,
    types: const [],
    stats: const [],
  );

  final pichu = species(172, 'Pichu');
  final pikachu = species(25, 'Pikachu');
  final raichu = species(26, 'Raichu');

  EvolutionLinkRecord thunderStone({String trigger = 'use-item'}) =>
      EvolutionLinkRecord(
        toSpeciesId: 26,
        fromSpeciesId: 25,
        triggerKind: trigger,
        itemSlug: 'thunder-stone',
        itemNameEn: 'Thunder Stone',
        itemNameEs: 'Piedra Trueno',
      );

  const friendship = EvolutionLinkRecord(
    toSpeciesId: 25,
    fromSpeciesId: 172,
    triggerKind: 'level-up',
    minHappiness: 220,
  );

  PokemonDetailRecord detail({EvolutionChainRecord? chain}) =>
      PokemonDetailRecord(species: pikachu, evolutionChain: chain);

  EvolutionChainRecord chain({List<EvolutionLinkRecord>? links}) =>
      EvolutionChainRecord(
        id: 10,
        members: [pichu, pikachu, raichu],
        links: links ?? [friendship, thunderStone()],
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

  test('la cadena guardada se lee con sus miembros y sus enlaces', () async {
    await local.saveDetail(detail(chain: chain()));

    final read = (await local.watchDetail(25).first)!.evolutionChain!;

    expect(read.id, 10);
    expect([for (final m in read.members) m.id], [25, 26, 172]);
    final raichuLink = read.links.firstWhere((l) => l.toSpeciesId == 26);
    expect(raichuLink.fromSpeciesId, 25);
    expect(raichuLink.itemNameEs, 'Piedra Trueno');
  });

  test('las especies de la cadena entran aunque no estuvieran', () async {
    await local.saveDetail(detail(chain: chain()));

    expect(await count('pokemon'), 3);
  });

  test('guardarla varias veces no duplica nada (PA-13)', () async {
    for (var i = 0; i < 3; i++) {
      await local.saveDetail(detail(chain: chain()));
    }

    expect(await count('pokemon'), 3);
    expect(await count('evolution'), 2);
  });

  test('un enlace que cambia se reemplaza', () async {
    await local.saveDetail(detail(chain: chain()));

    await local.saveDetail(
      detail(
        chain: chain(
          links: [
            friendship,
            thunderStone(trigger: 'trade'),
          ],
        ),
      ),
    );

    final read = (await local.watchDetail(25).first)!.evolutionChain!;
    final link = read.links.firstWhere((l) => l.toSpeciesId == 26);
    expect(link.triggerKind, 'trade');
    expect(await count('evolution'), 2);
  });

  test('restaura un enlace alterado a mano (PA-16)', () async {
    await local.saveDetail(detail(chain: chain()));
    await db.customStatement(
      "UPDATE evolution SET trigger_kind = 'trade' WHERE to_species_id = 26",
    );

    await local.saveDetail(detail(chain: chain()));

    final read = (await local.watchDetail(25).first)!.evolutionChain!;
    final link = read.links.firstWhere((l) => l.toSpeciesId == 26);
    expect(link.triggerKind, 'use-item');
  });

  test('sin cadena guardada no hay evolución que leer', () async {
    await local.saveDetail(detail());

    final read = await local.watchDetail(25).first;

    expect(read!.evolutionChain, isNull);
  });

  test('no toca los favoritos (PS-11)', () async {
    await db.customStatement(
      'INSERT INTO pokemon (id, name_en, generation_id, synced_at) '
      "VALUES (25, 'Pikachu', 1, 1700000000)",
    );
    await db.customStatement(
      'INSERT INTO favorite (pokemon_id, created_at) VALUES (25, 1700000000)',
    );

    await local.saveDetail(detail(chain: chain()));

    expect(await db.select(db.favorites).get(), hasLength(1));
  });
}
