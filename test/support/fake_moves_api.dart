import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../features/pokemon/catalog_sync_test.dart' show jsonResponse;

Map<String, dynamic> moveRow(
  int moveId,
  String slug,
  String en,
  String? es,
  int typeId, {
  int version = 1,
  int method = 1,
  int? level = 0,
  int? order,
}) => {
  'move_id': moveId,
  'version_group_id': version,
  'move_learn_method_id': method,
  'level': level,
  'order': order,
  'move': {
    'name': slug,
    'type_id': typeId,
    'movenames': [
      if (es != null) {'language_id': 7, 'name': es},
      {'language_id': 9, 'name': en},
    ],
  },
};

/// Siete filas con cuatro movimientos: cuatro por nivel y una por cada otro
/// método en la versión 1, y una más por nivel en la versión 32.
List<Map<String, dynamic>> pikachuMoveRows() => [
  moveRow(45, 'growl', 'Growl', 'Gruñido', 11, level: 1, order: 2),
  moveRow(
    84,
    'thunder-shock',
    'Thunder Shock',
    'Impactrueno',
    10,
    level: 1,
    order: 1,
  ),
  moveRow(86, 'thunder-wave', 'Thunder Wave', 'Onda Trueno', 10, level: 9),
  moveRow(98, 'quick-attack', 'Quick Attack', 'Ataque Rápido', 12, level: 16),
  moveRow(86, 'thunder-wave', 'Thunder Wave', 'Onda Trueno', 10, method: 4),
  moveRow(45, 'growl', 'Growl', 'Gruñido', 11, method: 2),
  moveRow(
    98,
    'quick-attack',
    'Quick Attack',
    'Ataque Rápido',
    12,
    version: 32,
    level: 1,
  ),
];

class FakeMovesApi {
  /// Filas por id de Pokémon; lo que falta devuelve una lista vacía.
  final rowsById = <int, List<Map<String, dynamic>>>{};

  /// Ids pedidos, en orden.
  final calls = <int>[];

  /// Si devuelve una respuesta, se usa en lugar de la normal.
  FutureOr<http.Response?> Function(int call)? intercept;

  Future<http.Response> handle(http.Request request) async {
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    final id = (body['variables'] as Map)['id'] as int;
    calls.add(id);

    final custom = await intercept?.call(calls.length);
    if (custom != null) return custom;
    return jsonResponse({
      'data': {'pokemonmove': rowsById[id] ?? const []},
    });
  }
}
