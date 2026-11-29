import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pokedex/core/database/app_database.dart';
import 'package:pokedex/core/error/failure.dart';
import 'package:pokedex/core/network/graphql_client.dart';
import 'package:pokedex/core/sync/api_gate.dart';
import 'package:pokedex/core/sync/sync_metadata_local_data_source.dart';
import 'package:pokedex/features/pokemon/data/moves_local_data_source.dart';
import 'package:pokedex/features/pokemon/data/moves_sync.dart';
import 'package:pokedex/features/pokemon/data/pokemon_remote_data_source.dart';

import '../../support/fake_moves_api.dart';
import 'catalog_sync_test.dart' show jsonResponse;

void main() {
  late AppDatabase db;
  late SyncMetadataLocalDataSource meta;
  late MovesLocalDataSource local;
  late FakeMovesApi api;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    meta = SyncMetadataLocalDataSource(db);
    local = MovesLocalDataSource(db, meta);
    api = FakeMovesApi()..rowsById[25] = pikachuMoveRows();
  });

  tearDown(() => db.close());

  /// Cada instancia es una sesión nueva: recuerda lo que ya comprobó.
  MovesSync buildSync() {
    final client = createPokeApiClient(httpClient: MockClient(api.handle));
    return MovesSync(
      PokemonRemoteDataSource(client),
      local,
      ApiGate(meta, maxAttempts: 1),
    );
  }

  Future<int> savedRows() async {
    final row = await db
        .customSelect('SELECT COUNT(*) AS n FROM pokemon_move')
        .getSingle();
    return row.read<int>('n');
  }

  test('guarda los movimientos y deja la marca', () async {
    final failure = await buildSync().refresh(25, speciesId: 25);

    expect(failure, isNull);
    expect(await savedRows(), 7);
    final mark = await meta.read(MovesLocalDataSource.resourceKey(25));
    expect(mark!.lastSuccessAt, isNotNull);
  });

  test('una vez por sesión: la segunda llamada no sale a la red', () async {
    final sync = buildSync();

    await sync.refresh(25, speciesId: 25);
    await sync.refresh(25, speciesId: 25);

    expect(api.calls, [25]);
  });

  test('una sesión nueva vuelve a comprobar', () async {
    await buildSync().refresh(25, speciesId: 25);
    await buildSync().refresh(25, speciesId: 25);

    expect(api.calls, [25, 25]);
  });

  test('un fallo se devuelve y reintentar sí llama', () async {
    final sync = buildSync();
    api.intercept = (_) => http.Response('', 500);

    final failure = await sync.refresh(25, speciesId: 25);
    expect(failure?.code, FailureCode.http);

    api.intercept = null;
    expect(await sync.refresh(25, speciesId: 25), isNull);
    expect(api.calls, [25, 25]);
    expect(await savedRows(), 7);
  });

  test('un fallo conserva lo guardado', () async {
    await buildSync().refresh(25, speciesId: 25);

    api.intercept = (_) => http.Response('', 500);
    final failure = await buildSync().refresh(25, speciesId: 25);

    expect(failure, isNotNull);
    expect(await savedRows(), 7);
  });

  test('una respuesta incompleta es un fallo y no borra nada', () async {
    await buildSync().refresh(25, speciesId: 25);

    api.intercept = (_) => jsonResponse({
      'data': {
        'pokemonmove': [
          {'version_group_id': 1},
        ],
      },
    });
    final failure = await buildSync().refresh(25, speciesId: 25);

    expect(failure?.code, FailureCode.invalidResponse);
    expect(await savedRows(), 7);
  });

  test(
    'una forma sin movimientos propios trae también los de la base',
    () async {
      final failure = await buildSync().refresh(10199, speciesId: 25);

      expect(failure, isNull);
      expect(api.calls, [10199, 25]);
      final versions = await local.watchVersions(10199, 25).first;
      expect(versions.usesBaseForm, isTrue);
      expect(
        versions.groups,
        isEmpty,
      ); // sin referencia no hay nombres de versión
    },
  );

  test('una forma con movimientos propios no pide los de la base', () async {
    api.rowsById[10100] = [
      moveRow(45, 'growl', 'Growl', 'Gruñido', 11, level: 1),
    ];

    await buildSync().refresh(10100, speciesId: 26);

    expect(api.calls, [10100]);
  });
}
