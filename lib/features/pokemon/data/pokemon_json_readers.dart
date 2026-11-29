import 'package:pokedex/core/network/json_readers.dart';
import 'package:pokedex/features/pokemon/data/pokemon_record.dart';

/// Tipos de un Pokémon de la respuesta, con su posición.
List<PokemonTypeRecord> readTypes(Map<String, dynamic> pokemon) {
  return [
    for (final item in jsonList(pokemon, 'pokemontypes'))
      _type(asJsonMap(item, 'pokemontypes')),
  ];
}

/// Estadísticas base; las que no reconoce se ignoran.
List<PokemonStatRecord> readStats(Map<String, dynamic> pokemon) {
  final statsById = <int, int>{};
  for (final item in jsonOptionalList(pokemon, 'pokemonstats')) {
    final link = asJsonMap(item, 'pokemonstats');
    final statId =
        pokemonStatIdsByName[jsonString(jsonMap(link, 'stat'), 'name')];
    if (statId != null) statsById[statId] = jsonInt(link, 'base_stat');
  }
  return [
    for (final entry in statsById.entries)
      PokemonStatRecord(statId: entry.key, baseStat: entry.value),
  ];
}

PokemonTypeRecord _type(Map<String, dynamic> link) {
  final type = jsonMap(link, 'type');
  return PokemonTypeRecord(
    typeId: jsonInt(type, 'id'),
    slug: jsonString(type, 'name'),
    slot: jsonInt(link, 'slot'),
  );
}
