import 'package:flutter_test/flutter_test.dart';
import 'package:pokedex/features/pokemon/data/pokemon_detail_mapper.dart';
import 'package:pokedex/features/pokemon/data/pokemon_detail_record.dart';
import 'package:pokedex/features/pokemon/data/pokemon_record.dart';
import 'package:pokedex/features/pokemon/domain/pokemon_detail.dart';

void main() {
  test('el sufijo del slug dice qué clase de forma es', () {
    const expected = {
      'raichu-alola': FormKind.alolan,
      'meowth-galar': FormKind.galarian,
      'typhlosion-hisui': FormKind.hisuian,
      'tauros-paldea': FormKind.paldean,
      'venusaur-mega': FormKind.mega,
      'charizard-mega-x': FormKind.megaX,
      'charizard-mega-y': FormKind.megaY,
      'absol-mega-z': FormKind.megaZ,
      'pikachu-gmax': FormKind.gigantamax,
      'deoxys-attack': FormKind.other,
      'tauros-paldea-combat-breed': FormKind.other,
    };

    for (final entry in expected.entries) {
      expect(formKindFromSlug(entry.key), entry.value, reason: entry.key);
    }
  });

  test('el total de una forma suma las seis estadísticas', () {
    final complete = PokemonVariant(
      id: 1,
      slug: 'x-mega',
      types: const [],
      stats: [
        for (final kind in StatKind.values)
          PokemonStat(kind: kind, baseStat: 10),
      ],
    );
    const incomplete = PokemonVariant(
      id: 2,
      slug: 'x-alola',
      types: [],
      stats: [PokemonStat(kind: StatKind.hp, baseStat: 10)],
    );

    expect(complete.baseStatTotal, 60);
    expect(incomplete.baseStatTotal, isNull);
  });

  test('el registro de detalle llega al dominio con sus formas', () {
    const record = PokemonDetailRecord(
      species: PokemonRecord(
        id: 26,
        nameEn: 'raichu',
        generationId: 1,
        types: [PokemonTypeRecord(typeId: 13, slug: 'electric', slot: 1)],
        stats: [],
      ),
      variants: [
        PokemonVariantRecord(
          id: 10100,
          slug: 'raichu-alola',
          types: [
            PokemonTypeRecord(typeId: 13, slug: 'electric', slot: 1),
            PokemonTypeRecord(typeId: 14, slug: 'psychic', slot: 2),
          ],
          stats: [PokemonStatRecord(statId: 1, baseStat: 60)],
        ),
      ],
    );

    final detail = pokemonDetailFromRecord(record);

    final variant = detail.variants.single;
    expect(variant.kind, FormKind.alolan);
    expect([for (final t in variant.types) t.id], [13, 14]);
    expect(variant.stats.single.baseStat, 60);
  });
}
