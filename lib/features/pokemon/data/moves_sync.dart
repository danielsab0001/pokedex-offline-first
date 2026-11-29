import 'package:pokedex/core/error/failure.dart';
import 'package:pokedex/core/sync/api_gate.dart';
import 'package:pokedex/core/sync/single_flight.dart';
import 'package:pokedex/features/pokemon/data/moves_local_data_source.dart';
import 'package:pokedex/features/pokemon/data/pokemon_remote_data_source.dart';

/// Descarga los movimientos de un Pokémon o forma la primera vez que se
/// piden y una vez más por sesión, para restaurar lo alterado (OF-19).
class MovesSync {
  MovesSync(this._remote, this._local, this._gate);

  final PokemonRemoteDataSource _remote;
  final MovesLocalDataSource _local;
  final ApiGate _gate;
  final _singleFlight = SingleFlight();

  /// Ids ya comprobados en esta sesión; un fallo no entra, así se reintenta.
  final _checked = <int>{};

  /// Devuelve el fallo, o null si todo salió bien. Nunca lanza.
  Future<Failure?> refresh(int pokemonId, {required int speciesId}) {
    return _singleFlight.run<Failure?>('moves:$pokemonId', () async {
      try {
        await _sync(pokemonId);
        // Una forma sin movimientos propios usa los de la base.
        if (pokemonId != speciesId && !await _local.hasMoves(pokemonId)) {
          await _sync(speciesId);
        }
        return null;
      } on Failure catch (failure) {
        return failure;
      } catch (error) {
        return StorageFailure('$error');
      }
    });
  }

  Future<void> _sync(int id) async {
    if (_checked.contains(id)) return;
    final dto = await _gate.run(() => _remote.fetchMoves(id));
    await _local.saveMoves(dto.toRecord());
    _checked.add(id);
  }
}
