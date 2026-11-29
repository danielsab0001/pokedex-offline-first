import 'package:pokedex/features/pokemon/data/reference_record.dart';

class MoveRecord {
  const MoveRecord({
    required this.id,
    required this.slug,
    required this.nameEn,
    required this.typeId,
    this.nameEs,
  });

  final int id;
  final String slug;
  final String nameEn;
  final String? nameEs;
  final int typeId;
}

/// Una fila "este Pokémon aprende este movimiento así y en esta versión".
class LearnedMoveRecord {
  const LearnedMoveRecord({
    required this.moveId,
    required this.versionGroupId,
    required this.methodId,
    required this.level,
    this.sortOrder,
  });

  final int moveId;
  final int versionGroupId;
  final int methodId;
  final int level;

  /// Orden de PokeAPI dentro de un mismo nivel; puede faltar.
  final int? sortOrder;
}

class MovesRecord {
  const MovesRecord({
    required this.pokemonId,
    required this.moves,
    required this.learned,
  });

  /// Id de una especie o de una forma.
  final int pokemonId;
  final List<MoveRecord> moves;
  final List<LearnedMoveRecord> learned;
}

/// Un movimiento ya unido a su nombre y su tipo, listo para mostrar.
class MoveItemRecord {
  const MoveItemRecord({
    required this.id,
    required this.nameEn,
    required this.level,
    this.nameEs,
    this.typeSlug,
  });

  final int id;
  final String nameEn;
  final String? nameEs;
  final String? typeSlug;
  final int level;
}

class MoveVersionsRecord {
  const MoveVersionsRecord({required this.groups, required this.usesBaseForm});

  final List<VersionGroupRecord> groups;
  final bool usesBaseForm;
}
