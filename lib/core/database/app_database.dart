import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [Courses, Lessons, LessonProgress, Downloads, OutboxMutations],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (migrator, from, to) async {
      if (from < 2) {
        await _addMissingColumn(migrator, courses, courses.thumbnailUrl);
        await _addMissingColumn(migrator, lessons, lessons.type);
        await _addMissingColumn(migrator, lessons, lessons.content);
      }
    },
    beforeOpen: (_) => customStatement('PRAGMA foreign_keys = ON'),
  );

  /// Development builds already had some of these columns in version 1.
  Future<void> _addMissingColumn(
    Migrator migrator,
    TableInfo table,
    GeneratedColumn column,
  ) async {
    final existing = await customSelect(
      'PRAGMA table_info(${table.actualTableName})',
    ).get();
    if (existing.any((c) => c.read<String>('name') == column.name)) return;
    await migrator.addColumn(table, column);
  }
}

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase(driftDatabase(name: 'learn_sync'));
  ref.onDispose(database.close);
  return database;
});
