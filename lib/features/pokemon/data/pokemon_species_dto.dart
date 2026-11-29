import 'package:pokedex/core/network/json_readers.dart';
import 'package:pokedex/features/pokemon/data/pokemon_detail_record.dart';
import 'package:pokedex/features/pokemon/data/pokemon_json_readers.dart';
import 'package:pokedex/features/pokemon/data/pokemon_queries.dart';
import 'package:pokedex/features/pokemon/data/pokemon_record.dart';
import 'package:pokedex/features/pokemon/data/pokemon_variant_dto.dart';
import 'package:pokedex/features/pokemon/data/evolution_link_reader.dart';

/// Una página ya validada de la respuesta de PokeAPI.
class RemoteCatalogPage {
  const RemoteCatalogPage({required this.items, this.catalogTotalCount});

  factory RemoteCatalogPage.fromJson(Map<String, dynamic> json) {
    final aggregate = json['pokemonspecies_aggregate'];
    return RemoteCatalogPage(
      catalogTotalCount: aggregate == null
          ? null
          : jsonInt(
              jsonMap(
                asJsonMap(aggregate, 'pokemonspecies_aggregate'),
                'aggregate',
              ),
              'count',
            ),
      items: [
        for (final item in jsonList(json, 'pokemonspecies'))
          PokemonSpeciesDto.fromJson(asJsonMap(item, 'pokemonspecies')),
      ],
    );
  }

  final List<PokemonSpeciesDto> items;

  /// Total de especies en PokeAPI; null si la petición no lo pidió.
  final int? catalogTotalCount;

  /// Cursor para pedir la página siguiente; null si la página vino vacía.
  int? get lastId => items.isEmpty ? null : items.last.id;

  List<PokemonRecord> toRecords() => [for (final i in items) i.toRecord()];
}

class PokemonSpeciesDto {
  const PokemonSpeciesDto({
    required this.id,
    required this.slug,
    required this.generationId,
    required this.names,
    required this.types,
    this.stats = const [],
  });

  factory PokemonSpeciesDto.fromJson(Map<String, dynamic> json) {
    final names = <int, String>{};
    for (final n in jsonList(json, 'pokemonspeciesnames')) {
      final map = asJsonMap(n, 'pokemonspeciesnames');
      names[jsonInt(map, 'language_id')] = jsonString(map, 'name');
    }

    // La consulta filtra is_default, así que llega un solo Pokémon por especie.
    final pokemons = jsonList(json, 'pokemons');
    final pokemon = pokemons.isEmpty
        ? null
        : asJsonMap(pokemons.first, 'pokemons');

    return PokemonSpeciesDto(
      id: jsonInt(json, 'id'),
      slug: jsonString(json, 'name'),
      generationId: jsonInt(json, 'generation_id'),
      names: names,
      types: pokemon == null ? const [] : readTypes(pokemon),
      stats: pokemon == null ? const [] : readStats(pokemon),
    );
  }

  final int id;
  final String slug;
  final int generationId;
  final Map<int, String> names;
  final List<PokemonTypeRecord> types;
  final List<PokemonStatRecord> stats;

  PokemonRecord toRecord() {
    final english = names[englishLanguageId]?.trim();
    final spanish = names[spanishLanguageId]?.trim();
    return PokemonRecord(
      id: id,
      // Si falta el nombre en inglés se usa el slug de la especie.
      nameEn: (english == null || english.isEmpty) ? slug : english,
      nameEs: (spanish == null || spanish.isEmpty) ? null : spanish,
      generationId: generationId,
      types: types,
      stats: stats,
    );
  }
}

class PokemonDetailDto {
  const PokemonDetailDto({
    required this.species,
    this.height,
    this.weight,
    this.abilities = const [],
    this.eggGroups = const [],
    this.variants = const [],
    this.evolutionChain,
    this.gameVersionGroupIds = const [],
  });

  factory PokemonDetailDto.fromJson(Map<String, dynamic> json) {
    final species = PokemonSpeciesDto.fromJson(json);
    int? height;
    int? weight;
    final abilities = <PokemonAbilityRecord>[];

    final pokemons = jsonList(json, 'pokemons');
    if (pokemons.isNotEmpty) {
      final pokemon = asJsonMap(pokemons.first, 'pokemons');
      height = jsonOptionalInt(pokemon, 'height');
      weight = jsonOptionalInt(pokemon, 'weight');
      for (final item in jsonOptionalList(pokemon, 'pokemonabilities')) {
        abilities.add(_ability(asJsonMap(item, 'pokemonabilities')));
      }
    }

    final eggGroups = <EggGroupRecord>[];
    for (final item in jsonOptionalList(json, 'pokemonegggroups')) {
      final group = jsonMap(asJsonMap(item, 'pokemonegggroups'), 'egggroup');
      eggGroups.add(
        EggGroupRecord(
          id: jsonInt(group, 'id'),
          slug: jsonString(group, 'name'),
        ),
      );
    }

    final forms = [
      for (final item in jsonOptionalList(json, 'forms'))
        PokemonVariantDto.fromJson(asJsonMap(item, 'forms')),
    ];

    return PokemonDetailDto(
      species: species,
      height: height,
      weight: weight,
      abilities: abilities,
      eggGroups: eggGroups,
      variants: selectableForms(
        forms,
        baseTypes: species.types,
        baseStats: species.stats,
      ),
      evolutionChain: _readEvolutionChain(json),
      gameVersionGroupIds: _readGameIds(json),
    );
  }

  /// Null si la respuesta no trae ninguna especie.
  static PokemonDetailDto? fromResponse(Map<String, dynamic> json) {
    final items = jsonList(json, 'pokemonspecies');
    if (items.isEmpty) return null;
    return PokemonDetailDto.fromJson(asJsonMap(items.first, 'pokemonspecies'));
  }

  final PokemonSpeciesDto species;
  final int? height;
  final int? weight;
  final List<PokemonAbilityRecord> abilities;
  final List<EggGroupRecord> eggGroups;
  final List<PokemonVariantDto> variants;
  final EvolutionChainDto? evolutionChain;
  final List<int> gameVersionGroupIds;

  PokemonDetailRecord toRecord() {
    return PokemonDetailRecord(
      species: species.toRecord(),
      height: height,
      weight: weight,
      abilities: abilities,
      eggGroups: eggGroups,
      variants: [for (final v in variants) v.toRecord()],
      evolutionChain: evolutionChain?.toRecord(),
      gameVersionGroupIds: gameVersionGroupIds,
    );
  }
}

PokemonAbilityRecord _ability(Map<String, dynamic> link) {
  final ability = jsonMap(link, 'ability');
  final slug = jsonString(ability, 'name');

  final names = <int, String>{};
  for (final item in jsonOptionalList(ability, 'abilitynames')) {
    final map = asJsonMap(item, 'abilitynames');
    names[jsonInt(map, 'language_id')] = jsonString(map, 'name');
  }
  final english = names[englishLanguageId]?.trim();
  final spanish = names[spanishLanguageId]?.trim();

  return PokemonAbilityRecord(
    abilityId: jsonInt(ability, 'id'),
    slug: slug,
    slot: jsonInt(link, 'slot'),
    isHidden: jsonBool(link, 'is_hidden'),
    nameEn: (english == null || english.isEmpty) ? slug : english,
    nameEs: (spanish == null || spanish.isEmpty) ? null : spanish,
    effectEn: _firstText(ability, 'abilityeffecttexts', 'short_effect'),
    effectEs: _firstText(ability, 'abilityflavortexts', 'flavor_text'),
  );
}

String? _firstText(Map<String, dynamic> json, String listKey, String field) {
  for (final item in jsonOptionalList(json, listKey)) {
    final text = asJsonMap(item, listKey)[field];
    if (text is String && text.trim().isNotEmpty) return text.trim();
  }
  return null;
}

/// La cadena evolutiva de la especie: sus miembros y cómo se llega a cada uno.
class EvolutionChainDto {
  const EvolutionChainDto({
    required this.id,
    required this.members,
    required this.links,
  });

  final int id;
  final List<PokemonSpeciesDto> members;
  final List<EvolutionLinkRecord> links;

  EvolutionChainRecord toRecord() {
    return EvolutionChainRecord(
      id: id,
      members: [for (final member in members) member.toRecord()],
      links: links,
    );
  }
}

EvolutionChainDto? _readEvolutionChain(Map<String, dynamic> species) {
  final chain = species['evolutionchain'];
  if (chain == null) return null;
  final chainJson = asJsonMap(chain, 'evolutionchain');

  final members = <PokemonSpeciesDto>[];
  final links = <EvolutionLinkRecord>[];
  for (final item in jsonList(chainJson, 'pokemonspecies')) {
    final json = asJsonMap(item, 'pokemonspecies');
    final member = PokemonSpeciesDto.fromJson(json);
    members.add(member);

    final fromId = jsonOptionalInt(json, 'evolves_from_species_id');
    if (fromId != null) {
      links.add(readEvolutionLink(json, fromId: fromId, toId: member.id));
    }
  }

  return EvolutionChainDto(
    id: jsonInt(chainJson, 'id'),
    members: members,
    links: links,
  );
}

/// Grupos de versión de todos los dex en que aparece la especie, sin repetir
/// y ordenados. El dex nacional no trae ninguno.
List<int> _readGameIds(Map<String, dynamic> species) {
  final ids = <int>{};
  for (final item in jsonOptionalList(species, 'pokemondexnumbers')) {
    final pokedex = jsonMap(asJsonMap(item, 'pokemondexnumbers'), 'pokedex');
    for (final group in jsonOptionalList(pokedex, 'pokedexversiongroups')) {
      ids.add(
        jsonInt(asJsonMap(group, 'pokedexversiongroups'), 'version_group_id'),
      );
    }
  }
  return ids.toList()..sort();
}
