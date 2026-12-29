import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_sync/core/database/app_database.dart';
import 'package:learn_sync/core/network/connectivity_service.dart';
import 'package:learn_sync/core/storage/profile_storage.dart';
import 'package:learn_sync/core/sync/sync_service.dart';
import 'package:learn_sync/features/courses/data/repositories/courses_repository_impl.dart';
import 'package:learn_sync/features/courses/data/sample/sample_data.dart';
import 'package:learn_sync/features/courses/domain/entities/course.dart';
import 'package:learn_sync/features/downloads/data/repositories/downloads_repository_impl.dart';
import 'package:learn_sync/features/player/data/datasources/playback_remote_datasource.dart';
import 'package:learn_sync/features/player/presentation/widgets/lesson_player.dart';

import 'fake_courses_remote_datasource.dart';
import 'fake_downloads_repository.dart';
import 'fake_player.dart';
import 'fake_profile_storage.dart';
import 'fake_sync_service.dart';

AppDatabase createTestDatabase() => AppDatabase(
  DatabaseConnection(
    NativeDatabase.memory(),
    // Otherwise closing a query leaves a timer that fails widget tests.
    closeStreamsSynchronously: true,
  ),
);

/// Replaces the device's database, network status and courses API in app
/// tests. The database starts with [storedCourses].
List<Override> testDeviceOverrides({
  AppDatabase? database,
  bool isConnected = true,
  FakeCoursesRemoteDataSource? coursesRemote,
  FakeProfileStorage? profileStorage,
  FakePlayer? player,
  FakeDownloadsRepository? downloads,
  FakeSyncService? sync,
  List<Course> storedCourses = sampleCourses,
}) {
  final db = database ?? createTestDatabase();
  if (database == null) addTearDown(db.close);
  final videoPlayer = player ?? FakePlayer();
  return [
    appDatabaseProvider.overrideWithValue(db),
    profileStorageProvider.overrideWithValue(
      profileStorage ?? FakeProfileStorage(),
    ),
    coursesRepositoryProvider.overrideWithValue(
      CoursesRepositoryImpl(
        db,
        coursesRemote ?? FakeCoursesRemoteDataSource(),
        initialCourses: storedCourses,
      ),
    ),
    syncServiceProvider.overrideWithValue(sync ?? FakeSyncService()),
    downloadsRepositoryProvider.overrideWithValue(
      downloads ?? FakeDownloadsRepository(db),
    ),
    playbackRemoteDataSourceProvider.overrideWithValue(videoPlayer),
    videoControllerFactoryProvider.overrideWithValue(videoPlayer.create),
    isConnectedProvider.overrideWith((ref) => Stream.value(isConnected)),
  ];
}
