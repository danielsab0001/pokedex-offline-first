import 'package:pokedex/core/network/json_readers.dart';
import 'package:pokedex/features/pokemon/data/pokemon_detail_record.dart';
import 'package:pokedex/features/pokemon/data/pokemon_json_readers.dart';
import 'package:pokedex/features/pokemon/data/pokemon_record.dart';
import 'package:pokedex/features/pokemon/domain/pokemon_detail.dart';

class PokemonVariantDto {
  const PokemonVariantDto({
    required this.id,
    required this.slug,
    required this.types,
    required this.stats,
  });

  factory PokemonVariantDto.fromJson(Map<String, dynamic> json) {
    return PokemonVariantDto(
      id: jsonInt(json, 'id'),
      slug: jsonString(json, 'name'),
      types: readTypes(json),
      stats: readStats(json),
    );
  }

  /// Id del Pokémon en PokeAPI (por ejemplo 10100), no el de la especie.
  final int id;
  final String slug;
  final List<PokemonTypeRecord> types;
  final List<PokemonStatRecord> stats;

  PokemonVariantRecord toRecord() {
    return PokemonVariantRecord(id: id, slug: slug, types: types, stats: stats);
  }
}

/// Las formas que vale la pena elegir (RF-DET-08): regionales, Mega y Gigamax,
/// y las que cambian tipos o estadísticas. Quedan fuera las solo estéticas
/// (gorras, cosplays) y las Tótem.
List<PokemonVariantDto> selectableForms(
  List<PokemonVariantDto> forms, {
  required List<PokemonTypeRecord> baseTypes,
  required List<PokemonStatRecord> baseStats,
}) {
  final base = _signature(baseTypes, baseStats);
  return [
    for (final form in forms)
      if (!form.slug.contains('-totem') &&
          (formKindFromSlug(form.slug) != FormKind.other ||
              _signature(form.types, form.stats) != base))
        form,
  ];
}

/// Tipos por posición y estadísticas por id: dos formas con la misma firma no
/// se distinguen en nada de lo que se muestra.
String _signature(
  List<PokemonTypeRecord> types,
  List<PokemonStatRecord> stats,
) {
  final typeIds = [
    for (final t in [...types]..sort((a, b) => a.slot.compareTo(b.slot)))
      t.typeId,
  ];
  final statValues = [
    for (final s in [...stats]..sort((a, b) => a.statId.compareTo(b.statId)))
      '${s.statId}:${s.baseStat}',
  ];
  return '${typeIds.join(',')}|${statValues.join(',')}';
}
