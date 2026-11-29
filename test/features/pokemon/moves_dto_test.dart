import 'package:flutter_test/flutter_test.dart';
import 'package:pokedex/core/error/failure.dart';
import 'package:pokedex/features/pokemon/data/moves_dto.dart';

import '../../support/fake_moves_api.dart';

void main() {
  MovesDto parse(List<Map<String, dynamic>> rows) =>
      MovesDto.fromJson({'pokemonmove': rows}, pokemonId: 25);

  test('un movimiento repetido en varias versiones se guarda una vez', () {
    final dto = parse(pikachuMoveRows());

    expect(dto.moves, hasLength(4));
    expect(dto.learned, hasLength(7));
  });

  test('lee los nombres en los dos idiomas y el tipo', () {
    final growl = parse(pikachuMoveRows()).moves.firstWhere((m) => m.id == 45);

    expect(growl.slug, 'growl');
    expect(growl.nameEn, 'Growl');
    expect(growl.nameEs, 'Gruñido');
    expect(growl.typeId, 11);
  });

  test('sin nombre en español queda nulo y sin inglés usa el slug', () {
    final row = moveRow(1, 'pound', 'x', null, 1);
    (row['move'] as Map)['movenames'] = <Object>[];

    final move = parse([row]).moves.single;

    expect(move.nameEn, 'pound');
    expect(move.nameEs, isNull);
  });

  test('un nivel ausente cuenta como 0 y el orden puede faltar', () {
    final learned = parse([moveRow(1, 'pound', 'Pound', null, 1, level: null)])
        .learned
        .single;

    expect(learned.level, 0);
    expect(learned.sortOrder, isNull);
  });

  test('una respuesta vacía es válida', () {
    final dto = parse(const []);

    expect(dto.learned, isEmpty);
    expect(dto.moves, isEmpty);
  });

  test('un campo ausente es una respuesta inválida', () {
    final row = moveRow(1, 'pound', 'Pound', null, 1)..remove('move_id');

    expect(() => parse([row]), throwsA(isA<InvalidResponseFailure>()));
  });
}
