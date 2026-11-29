import 'package:pokedex/core/localization/localized_name.dart';

enum EvolutionTrigger { levelUp, useItem, trade, other }

EvolutionTrigger evolutionTriggerFromSlug(String slug) => switch (slug) {
  'level-up' => EvolutionTrigger.levelUp,
  'use-item' => EvolutionTrigger.useItem,
  'trade' => EvolutionTrigger.trade,
  _ => EvolutionTrigger.other,
};

enum EvolutionTime { day, night, dusk }

EvolutionTime? evolutionTimeFromSlug(String? slug) => switch (slug) {
  'day' => EvolutionTime.day,
  'night' => EvolutionTime.night,
  'dusk' => EvolutionTime.dusk,
  _ => null,
};

/// Lo que hace falta para evolucionar (RF-DET-04). Puede sumar varias cosas:
/// amistad y de día, por ejemplo.
class EvolutionRequirement {
  const EvolutionRequirement({
    required this.trigger,
    this.minLevel,
    this.minHappiness,
    this.time,
    this.itemNameEn,
    this.itemNameEs,
  });

  final EvolutionTrigger trigger;
  final int? minLevel;
  final int? minHappiness;
  final EvolutionTime? time;
  final String? itemNameEn;
  final String? itemNameEs;

  /// Null si la evolución no pide ningún objeto.
  String? itemNameFor(String languageCode) {
    final english = itemNameEn;
    if (english == null) return null;
    return localizedName(
      languageCode: languageCode,
      english: english,
      spanish: itemNameEs,
    );
  }
}

class EvolutionSpecies {
  const EvolutionSpecies({required this.id, required this.nameEn, this.nameEs});

  /// Número de la Pokédex nacional.
  final int id;
  final String nameEn;
  final String? nameEs;

  String nameFor(String languageCode) => localizedName(
    languageCode: languageCode,
    english: nameEn,
    spanish: nameEs,
  );
}

class EvolutionLink {
  const EvolutionLink({
    required this.fromId,
    required this.toId,
    required this.requirement,
  });

  final int fromId;
  final int toId;
  final EvolutionRequirement requirement;
}

class EvolutionNode {
  const EvolutionNode({
    required this.species,
    this.requirement,
    this.children = const [],
  });

  final EvolutionSpecies species;

  /// Cómo se llega a esta especie desde la anterior; null en la primera.
  final EvolutionRequirement? requirement;
  final List<EvolutionNode> children;
}

class EvolutionTree {
  const EvolutionTree({required this.root});

  final EvolutionNode root;

  /// Falso cuando la especie no evoluciona ni viene de otra (RF-DET-04).
  bool get hasEvolutions => root.children.isNotEmpty;
}

/// Arma el árbol a partir de los enlaces "de quién a quién". Las ramas salen
/// ordenadas por número de Pokédex; un enlace a una especie desconocida se
/// ignora y nunca se visita la misma especie dos veces.
EvolutionTree? buildEvolutionTree(
  List<EvolutionSpecies> species,
  List<EvolutionLink> links,
) {
  final byId = {for (final s in species) s.id: s};
  final childrenOf = <int, List<EvolutionLink>>{};
  final evolved = <int>{};
  for (final link in links) {
    if (!byId.containsKey(link.fromId) || !byId.containsKey(link.toId)) {
      continue;
    }
    (childrenOf[link.fromId] ??= []).add(link);
    evolved.add(link.toId);
  }

  final roots = [
    for (final s in species)
      if (!evolved.contains(s.id)) s,
  ]..sort((a, b) => a.id.compareTo(b.id));
  if (roots.isEmpty) return null;

  final visited = <int>{};
  EvolutionNode build(EvolutionSpecies current, EvolutionRequirement? how) {
    visited.add(current.id);
    final branches = [...?childrenOf[current.id]]
      ..sort((a, b) => a.toId.compareTo(b.toId));
    return EvolutionNode(
      species: current,
      requirement: how,
      children: [
        for (final link in branches)
          if (!visited.contains(link.toId))
            build(byId[link.toId]!, link.requirement),
      ],
    );
  }

  return EvolutionTree(root: build(roots.first, null));
}
