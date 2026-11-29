import 'package:pokedex/features/pokemon/data/moves_record.dart';
import 'package:pokedex/features/pokemon/domain/moves.dart';

MoveVersions moveVersionsFromRecord(MoveVersionsRecord record) {
  return MoveVersions(
    groups: [
      for (final g in record.groups)
        VersionGroup(
          id: g.id,
          nameEn: g.nameEn,
          nameEs: g.nameEs,
          generationId: g.generationId,
          sortOrder: g.sortOrder,
        ),
    ],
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
