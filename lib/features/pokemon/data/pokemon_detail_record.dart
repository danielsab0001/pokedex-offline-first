import 'package:pokedex/features/pokemon/data/pokemon_record.dart';
import 'package:pokedex/features/pokemon/data/reference_record.dart';

class PokemonAbilityRecord {
  const PokemonAbilityRecord({
    required this.abilityId,
    required this.slug,
    required this.slot,
    required this.isHidden,
    required this.nameEn,
    this.nameEs,
    this.effectEn,
    this.effectEs,
  });

  final int abilityId;
  final String slug;
  final int slot;
  final bool isHidden;
  final String nameEn;
  final String? nameEs;
  final String? effectEn;
  final String? effectEs;
}

class EggGroupRecord {
  const EggGroupRecord({required this.id, required this.slug});

  final int id;
  final String slug;
}

class PokemonVariantRecord {
  const PokemonVariantRecord({
    required this.id,
    required this.slug,
    required this.types,
    required this.stats,
  });

  final int id;
  final String slug;
  final List<PokemonTypeRecord> types;
  final List<PokemonStatRecord> stats;
}

class EvolutionLinkRecord {
  const EvolutionLinkRecord({
    required this.toSpeciesId,
    required this.fromSpeciesId,
    required this.triggerKind,
    this.minLevel,
    this.minHappiness,
    this.timeOfDay,
    this.itemSlug,
    this.itemNameEn,
    this.itemNameEs,
  });

  final int toSpeciesId;
  final int fromSpeciesId;

  /// Slug del disparador en PokeAPI (level-up, use-item, trade...).
  final String triggerKind;
  final int? minLevel;
  final int? minHappiness;
  final String? timeOfDay;
  final String? itemSlug;
  final String? itemNameEn;
  final String? itemNameEs;
}

/// Al guardar trae las especies completas; al leer, solo su identidad.
class EvolutionChainRecord {
  const EvolutionChainRecord({
    required this.id,
    required this.members,
    required this.links,
  });

  final int id;
  final List<PokemonRecord> members;
  final List<EvolutionLinkRecord> links;
}

class PokemonDetailRecord {
  const PokemonDetailRecord({
    required this.species,
    this.height,
    this.weight,
    this.abilities = const [],
    this.eggGroups = const [],
    this.variants = const [],
    this.evolutionChain,
    this.gameVersionGroupIds = const [],
    this.games = const [],
    this.detailSyncedAt,
  });

  final PokemonRecord species;
  final int? height;
  final int? weight;
  final List<PokemonAbilityRecord> abilities;
  final List<EggGroupRecord> eggGroups;
  final List<PokemonVariantRecord> variants;
  final EvolutionChainRecord? evolutionChain;
  final List<int> gameVersionGroupIds;
  final List<VersionGroupRecord> games;

  /// Solo al leer: al guardar, la fecha la pone la base.
  final DateTime? detailSyncedAt;
}
