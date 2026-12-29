import 'package:drift/drift.dart';

import '../database/app_database.dart';
import 'models/progress_record.dart';

/// The progress that waits to be sent, and the progress that comes back.
class SyncQueueDao {
  const SyncQueueDao(this._db);

  final AppDatabase _db;

  /// Oldest change first.
  Future<List<OutboxRow>> pending() => (_db.select(
    _db.outboxMutations,
  )..orderBy([(m) => OrderingTerm.asc(m.changedAt)])).get();

  /// A change made after sending has a new id, so it stays in the queue.
  Future<void> removeSent(Set<String> mutationIds) => (_db.delete(
    _db.outboxMutations,
  )..where((m) => m.mutationId.isIn(mutationIds))).go();

  /// Stores [records] that are newer than the progress on this device.
  Future<void> storeNewer(List<ProgressRecord> records) {
    return _db.transaction(() async {
      final lessons = {
        for (final lesson in await _db.select(_db.lessons).get()) lesson.id,
      };
      final stored = {
        for (final row in await _db.select(_db.lessonProgress).get())
          row.lessonId: row.updatedAt,
      };
      for (final record in records) {
        if (!lessons.contains(record.lessonId)) continue;
        final storedAt = stored[record.lessonId];
        // The database keeps whole seconds.
        if (storedAt != null &&
            record.updatedAt.difference(storedAt) <
                const Duration(seconds: 1)) {
          continue;
        }
        await _db
            .into(_db.lessonProgress)
            .insertOnConflictUpdate(
              LessonProgressCompanion.insert(
                lessonId: record.lessonId,
                positionSeconds: Value(record.positionSeconds),
                isCompleted: Value(record.isCompleted),
                updatedAt: record.updatedAt,
              ),
            );
        stored[record.lessonId] = record.updatedAt;
      }
    });
  }
}
