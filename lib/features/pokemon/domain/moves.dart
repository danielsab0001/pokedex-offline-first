import 'package:pokedex/core/localization/localized_name.dart';

/// Cómo aprende un Pokémon un movimiento; el id es el de PokeAPI.
enum LearnMethod {
  levelUp(1),
  egg(2),
  tutor(3),
  machine(4);

  const LearnMethod(this.methodId);

  final int methodId;
}

enum MoveSort { level, name }

/// Un juego o pareja de juegos (Rojo/Azul, Espada/Escudo...).
class VersionGroup {
  const VersionGroup({
    required this.id,
    required this.nameEn,
    required this.generationId,
    required this.sortOrder,
    this.nameEs,
  });

  final int id;
  final String nameEn;
  final String? nameEs;
  final int generationId;

  /// Cuanto mayor, más reciente.
  final int sortOrder;

  String nameFor(String languageCode) => localizedName(
    languageCode: languageCode,
    english: nameEn,
    spanish: nameEs,
  );
}

class MoveVersions {
  const MoveVersions({required this.groups, this.usesBaseForm = false});

  /// Versiones con movimientos, la más reciente primero.
  final List<VersionGroup> groups;

  /// Verdadero cuando la forma no tiene movimientos propios y se muestran
  /// los de la forma base.
  final bool usesBaseForm;
}

class MoveEntry {
  const MoveEntry({
    required this.id,
    required this.nameEn,
    required this.level,
    this.nameEs,
    this.typeSlug,
  });

  final int id;
  final String nameEn;
  final String? nameEs;

  /// Null si el tipo aún no está en la base local.
  final String? typeSlug;

  /// Nivel al que se aprende; 0 en los métodos que no tienen nivel.
  final int level;

  String nameFor(String languageCode) => localizedName(
    languageCode: languageCode,
    english: nameEn,
    spanish: nameEs,
  );
}

/// Qué lista de movimientos se quiere leer. Es un record para que sirva
/// como clave de provider.
typedef MovesQuery = ({
  int pokemonId,
  int speciesId,
  int versionGroupId,
  LearnMethod method,
  MoveSort sort,
  String languageCode,
});
