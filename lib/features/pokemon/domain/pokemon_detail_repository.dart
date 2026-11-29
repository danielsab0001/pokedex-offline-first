import 'package:pokedex/core/sync/sync_error_kind.dart';
import 'package:pokedex/features/pokemon/domain/moves.dart';
import 'package:pokedex/features/pokemon/domain/pokemon_detail.dart';
import 'package:pokedex/features/pokemon/domain/type_matchups.dart';

abstract interface class PokemonDetailRepository {
  /// Emite null mientras la especie no esté en la base local.
  Stream<PokemonDetail?> watchDetail(int id);

  /// Comprueba la especie contra PokeAPI y guarda el resultado. Devuelve por
  /// qué falló, o null si salió bien. Nunca lanza.
  Future<SyncErrorKind?> refresh(int id);

  /// Tabla de eficacias entre tipos; vacía mientras no se haya descargado.
  Stream<TypeChart> watchTypeChart();

  /// Versiones con movimientos de [pokemonId] (la especie o una forma). Si la
  /// forma no tiene movimientos propios, salen los de [speciesId].
  Stream<MoveVersions> watchMoveVersions(int pokemonId, int speciesId);

  Stream<List<MoveEntry>> watchMoves(MovesQuery query);

  /// Descarga los movimientos la primera vez y una vez por sesión. Devuelve
  /// por qué falló, o null si salió bien. Nunca lanza.
  Future<SyncErrorKind?> refreshMoves(int pokemonId, int speciesId);
}
