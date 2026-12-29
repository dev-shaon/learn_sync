import 'dart:io';

import 'package:learn_sync/core/database/app_database.dart';
import 'package:learn_sync/features/downloads/domain/repositories/downloads_repository.dart';

/// Finishes every download at once, without a file or network.
class FakeDownloadsRepository implements DownloadsRepository {
  FakeDownloadsRepository([this._db]);

  final AppDatabase? _db;
  Object? error;
  File? video;
  int resumes = 0;
  int pauses = 0;

  @override
  Future<void> download(String lessonId) async {
    if (error case final error?) throw error;
    await _db!
        .into(_db.downloads)
        .insertOnConflictUpdate(
          DownloadsCompanion.insert(lessonId: lessonId, isComplete: true),
        );
  }

  @override
  Future<void> remove(String lessonId) => (_db!.delete(
    _db.downloads,
  )..where((d) => d.lessonId.equals(lessonId))).go();

  @override
  Future<void> resume() async => resumes++;

  @override
  Future<void> pause() async => pauses++;

  @override
  Future<void> removeAll() async => _db?.delete(_db.downloads).go();

  @override
  Future<File?> downloadedVideo(String lessonId) async => video;
}
