import 'package:pokedex/core/network/json_readers.dart';
import 'package:pokedex/features/pokemon/data/pokemon_detail_record.dart';
import 'package:pokedex/features/pokemon/data/pokemon_queries.dart';

/// PokeAPI describe una evolución con varias condiciones (Leafeon trae ocho).
/// Se queda con la que mejor se puede explicar (RF-DET-04).
EvolutionLinkRecord readEvolutionLink(
  Map<String, dynamic> species, {
  required int fromId,
  required int toId,
}) {
  _Row? best;
  for (final item in jsonOptionalList(species, 'pokemonevolutions')) {
    final row = _row(asJsonMap(item, 'pokemonevolutions'));
    if (best == null || row.priority > best.priority) best = row;
  }

  return EvolutionLinkRecord(
    toSpeciesId: toId,
    fromSpeciesId: fromId,
    // Sin ninguna fila no sabemos cómo: queda como condición especial.
    triggerKind: best?.trigger ?? 'unclassified',
    minLevel: best?.minLevel,
    minHappiness: best?.minHappiness,
    timeOfDay: best?.timeOfDay,
    itemSlug: best?.itemSlug,
    itemNameEn: best?.itemNameEn,
    itemNameEs: best?.itemNameEs,
  );
}

class _Row {
  const _Row({
    required this.trigger,
    this.minLevel,
    this.minHappiness,
    this.timeOfDay,
    this.itemSlug,
    this.itemNameEn,
    this.itemNameEs,
  });

  final String trigger;
  final int? minLevel;
  final int? minHappiness;
  final String? timeOfDay;
  final String? itemSlug;
  final String? itemNameEn;
  final String? itemNameEs;

  /// Objeto, intercambio, nivel, amistad y hora, en ese orden.
  int get priority {
    if (itemSlug != null) return 5;
    if (trigger == 'trade') return 4;
    if (minLevel != null) return 3;
    if (minHappiness != null) return 2;
    if (timeOfDay != null) return 1;
    return 0;
  }
}

_Row _row(Map<String, dynamic> json) {
  String? itemSlug;
  String? itemNameEn;
  String? itemNameEs;

  final item = json['item'];
  if (item != null) {
    final map = asJsonMap(item, 'item');
    itemSlug = jsonString(map, 'name');
    final names = <int, String>{};
    for (final n in jsonOptionalList(map, 'itemnames')) {
      final name = asJsonMap(n, 'itemnames');
      names[jsonInt(name, 'language_id')] = jsonString(name, 'name');
    }
    // Sin nombre en inglés se usa el slug del objeto.
    itemNameEn = names[englishLanguageId] ?? itemSlug;
    itemNameEs = names[spanishLanguageId];
  }

  final time = json['time_of_day'];
  return _Row(
    trigger: jsonString(jsonMap(json, 'evolutiontrigger'), 'name'),
    minLevel: jsonOptionalInt(json, 'min_level'),
    minHappiness: jsonOptionalInt(json, 'min_happiness'),
    // PokeAPI manda una cadena vacía cuando la hora no importa.
    timeOfDay: time is String && time.isNotEmpty ? time : null,
    itemSlug: itemSlug,
    itemNameEn: itemNameEn,
    itemNameEs: itemNameEs,
  );
}
