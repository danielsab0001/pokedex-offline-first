import 'package:pokedex/features/pokemon/data/pokemon_detail_record.dart';
import 'package:pokedex/features/pokemon/data/pokemon_mapper.dart';
import 'package:pokedex/features/pokemon/data/pokemon_record.dart';
import 'package:pokedex/features/pokemon/domain/pokemon.dart';
import 'package:pokedex/features/pokemon/domain/pokemon_detail.dart';

PokemonDetail pokemonDetailFromRecord(PokemonDetailRecord record) {
  return PokemonDetail(
    pokemon: pokemonFromRecord(record.species),
    stats: _stats(record.species.stats),
    height: record.height,
    weight: record.weight,
    detailSyncedAt: record.detailSyncedAt,
    abilities: [
      for (final ability in record.abilities)
        PokemonAbility(
          id: ability.abilityId,
          slug: ability.slug,
          slot: ability.slot,
          isHidden: ability.isHidden,
          nameEn: ability.nameEn,
          nameEs: ability.nameEs,
          effectEn: ability.effectEn,
          effectEs: ability.effectEs,
        ),
    ],
    eggGroups: [
      for (final group in record.eggGroups)
        EggGroup(id: group.id, slug: group.slug),
    ],
    variants: [
      for (final variant in record.variants)
        PokemonVariant(
          id: variant.id,
          slug: variant.slug,
          types: [
            for (final type in variant.types)
              PokemonType(id: type.typeId, slug: type.slug, slot: type.slot),
          ],
          stats: _stats(variant.stats),
        ),
    ],
  );
}

List<PokemonStat> _stats(List<PokemonStatRecord> records) => [
  for (final stat in records)
    if (StatKind.fromId(stat.statId) case final kind?)
      PokemonStat(kind: kind, baseStat: stat.baseStat),
];
