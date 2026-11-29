import 'package:pokedex/core/sync/sync_error_kind.dart';
import 'package:pokedex/features/pokemon/data/moves_local_data_source.dart';
import 'package:pokedex/features/pokemon/data/moves_mapper.dart';
import 'package:pokedex/features/pokemon/data/moves_sync.dart';
import 'package:pokedex/features/pokemon/data/pokemon_detail_mapper.dart';
import 'package:pokedex/features/pokemon/data/pokemon_detail_sync.dart';
import 'package:pokedex/features/pokemon/data/pokemon_local_data_source.dart';
import 'package:pokedex/features/pokemon/data/reference_local_data_source.dart';
import 'package:pokedex/features/pokemon/data/reference_mapper.dart';
import 'package:pokedex/features/pokemon/domain/moves.dart';
import 'package:pokedex/features/pokemon/domain/pokemon_detail.dart';
import 'package:pokedex/features/pokemon/domain/pokemon_detail_repository.dart';
import 'package:pokedex/features/pokemon/domain/type_matchups.dart';

class PokemonDetailRepositoryImpl implements PokemonDetailRepository {
  PokemonDetailRepositoryImpl(
    this._local,
    this._sync,
    this._reference,
    this._moves,
    this._movesSync,
  );

  final PokemonLocalDataSource _local;
  final PokemonDetailSync _sync;
  final ReferenceLocalDataSource _reference;
  final MovesLocalDataSource _moves;
  final MovesSync _movesSync;

  @override
  Stream<PokemonDetail?> watchDetail(int id) {
    return _local
        .watchDetail(id)
        .map(
          (record) => record == null ? null : pokemonDetailFromRecord(record),
        );
  }

  @override
  Future<SyncErrorKind?> refresh(int id) async {
    final failure = await _sync.refresh(id);
    return SyncErrorKind.fromCode(failure?.code);
  }

  @override
  Stream<TypeChart> watchTypeChart() =>
      _reference.watchReference().map(typeChartFromRecord);

  @override
  Stream<MoveVersions> watchMoveVersions(int pokemonId, int speciesId) {
    return _moves
        .watchVersions(pokemonId, speciesId)
        .map(moveVersionsFromRecord);
  }

  @override
  Stream<List<MoveEntry>> watchMoves(MovesQuery query) {
    return _moves
        .watchMoves(query)
        .map((rows) => [for (final row in rows) moveEntryFromRecord(row)]);
  }

  @override
  Future<SyncErrorKind?> refreshMoves(int pokemonId, int speciesId) async {
    final failure = await _movesSync.refresh(pokemonId, speciesId: speciesId);
    return SyncErrorKind.fromCode(failure?.code);
  }
}
