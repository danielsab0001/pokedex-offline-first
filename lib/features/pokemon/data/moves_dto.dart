import 'package:pokedex/core/network/json_readers.dart';
import 'package:pokedex/features/pokemon/data/moves_record.dart';
import 'package:pokedex/features/pokemon/data/pokemon_queries.dart';

/// Respuesta de movimientos de un Pokémon, ya validada. Una lista vacía es
/// válida: las formas Gigamax no tienen movimientos propios.
class MovesDto {
  const MovesDto({
    required this.pokemonId,
    required this.moves,
    required this.learned,
  });

  factory MovesDto.fromJson(
    Map<String, dynamic> json, {
    required int pokemonId,
  }) {
    final moves = <int, MoveRecord>{};
    final learned = <LearnedMoveRecord>[];

    for (final item in jsonList(json, 'pokemonmove')) {
      final row = asJsonMap(item, 'pokemonmove');
      final moveId = jsonInt(row, 'move_id');
      // El mismo movimiento llega una vez por versión: se guarda una sola.
      moves.putIfAbsent(moveId, () => _move(moveId, jsonMap(row, 'move')));
      learned.add(
        LearnedMoveRecord(
          moveId: moveId,
          versionGroupId: jsonInt(row, 'version_group_id'),
          methodId: jsonInt(row, 'move_learn_method_id'),
          level: jsonOptionalInt(row, 'level') ?? 0,
          sortOrder: jsonOptionalInt(row, 'order'),
        ),
      );
    }

    return MovesDto(
      pokemonId: pokemonId,
      moves: moves.values.toList(),
      learned: learned,
    );
  }

  final int pokemonId;
  final List<MoveRecord> moves;
  final List<LearnedMoveRecord> learned;

  MovesRecord toRecord() {
    return MovesRecord(pokemonId: pokemonId, moves: moves, learned: learned);
  }
}

MoveRecord _move(int id, Map<String, dynamic> move) {
  final slug = jsonString(move, 'name');

  final names = <int, String>{};
  for (final item in jsonOptionalList(move, 'movenames')) {
    final map = asJsonMap(item, 'movenames');
    names[jsonInt(map, 'language_id')] = jsonString(map, 'name');
  }
  final english = names[englishLanguageId]?.trim();
  final spanish = names[spanishLanguageId]?.trim();

  return MoveRecord(
    id: id,
    slug: slug,
    nameEn: (english == null || english.isEmpty) ? slug : english,
    nameEs: (spanish == null || spanish.isEmpty) ? null : spanish,
    typeId: jsonInt(move, 'type_id'),
  );
}
