import 'package:pokedex/features/pokemon/data/moves_record.dart';
import 'package:pokedex/features/pokemon/data/reference_record.dart';
import 'package:pokedex/features/pokemon/domain/moves.dart';

VersionGroup versionGroupFromRecord(VersionGroupRecord record) {
  return VersionGroup(
    id: record.id,
    nameEn: record.nameEn,
    nameEs: record.nameEs,
    generationId: record.generationId,
    sortOrder: record.sortOrder,
  );
}

MoveVersions moveVersionsFromRecord(MoveVersionsRecord record) {
  return MoveVersions(
    groups: [for (final g in record.groups) versionGroupFromRecord(g)],
    usesBaseForm: record.usesBaseForm,
  );
}

MoveEntry moveEntryFromRecord(MoveItemRecord record) {
  return MoveEntry(
    id: record.id,
    nameEn: record.nameEn,
    nameEs: record.nameEs,
    typeSlug: record.typeSlug,
    level: record.level,
  );
}
