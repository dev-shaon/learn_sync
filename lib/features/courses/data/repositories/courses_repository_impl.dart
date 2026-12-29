import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/error/api_error_mapper.dart';
import '../../../../core/error/failure.dart';
import '../../domain/entities/course.dart';
import '../../domain/entities/lesson.dart';
import '../../domain/repositories/courses_repository.dart';
import '../datasources/courses_remote_datasource.dart';

class CoursesRepositoryImpl implements CoursesRepository {
  const CoursesRepositoryImpl(
    this._db,
    this._remote, {
    this.initialCourses = const [],
  });

  final AppDatabase _db;
  final CoursesRemoteDataSource _remote;

  /// Stored once, when the database has no courses yet. Used by tests.
  final List<Course> initialCourses;

  @override
  Stream<List<Course>> watchCourses() async* {
    await _storeInitialCourses();

    final query =
        _db.select(_db.courses).join([
          leftOuterJoin(
            _db.lessons,
            _db.lessons.courseId.equalsExp(_db.courses.id),
          ),
          leftOuterJoin(
            _db.lessonProgress,
            _db.lessonProgress.lessonId.equalsExp(_db.lessons.id),
          ),
          leftOuterJoin(
            _db.downloads,
            _db.downloads.lessonId.equalsExp(_db.lessons.id),
          ),
        ])..orderBy([
          OrderingTerm.asc(_db.courses.sortOrder),
          OrderingTerm.asc(_db.courses.id),
          OrderingTerm.asc(_db.lessons.sortOrder),
        ]);
    yield* query.watch().map(_toCourses);
  }

  @override
  Future<bool> hasStoredCourses() async {
    await _storeInitialCourses();
    return await _db.courses.count().getSingle() > 0;
  }

  @override
  Future<void> refreshCourses() async {
    try {
      final (:courses, :isComplete) = await _remote.getCourses();
      final enrolled = courses.where((c) => c.isEnrolled).toList();
      await _db.transaction(() async {
        // Updating in place keeps the lessons and progress of each course.
        await _db.batch((batch) {
          batch.insertAllOnConflictUpdate(_db.courses, [
            for (final (index, course) in enrolled.indexed)
              CoursesCompanion.insert(
                id: course.id,
                title: course.title,
                description: course.description,
                sortOrder: index,
              ),
          ]);
        });
        if (!isComplete) return;
        await (_db.delete(
          _db.courses,
        )..where((c) => c.id.isNotIn(enrolled.map((e) => e.id)))).go();
      });
    } catch (error) {
      throw mapApiError(error);
    }
  }

  @override
  Future<void> refreshLessons(String courseId) async {
    try {
      final lessons = await _remote.getLessons(courseId);
      await _db.transaction(() async {
        // Updating in place keeps the progress and download of each lesson.
        await _db.batch((batch) {
          batch.insertAllOnConflictUpdate(_db.lessons, [
            for (final lesson in lessons)
              LessonsCompanion.insert(
                id: lesson.id,
                courseId: courseId,
                title: lesson.title,
                durationSeconds: lesson.durationSeconds ?? 0,
                // The API does not send a size.
                sizeMb: 0,
                sortOrder: lesson.position,
              ),
          ]);
        });
        await (_db.delete(_db.lessons)..where(
              (l) =>
                  l.courseId.equals(courseId) &
                  l.id.isNotIn(lessons.map((e) => e.id)),
            ))
            .go();
      });
    } catch (error) {
      throw mapApiError(error);
    }
  }

  @override
  Future<void> refreshAllLessons() async {
    final courses = await (_db.select(
      _db.courses,
    )..orderBy([(c) => OrderingTerm.asc(c.sortOrder)])).get();
    Failure? firstFailure;
    for (final course in courses) {
      try {
        await refreshLessons(course.id);
      } on Failure catch (failure) {
        // These would fail for every other course too.
        if (const {
          FailureType.offline,
          FailureType.timeout,
          FailureType.unauthorized,
          FailureType.rateLimited,
        }.contains(failure.type)) {
          rethrow;
        }
        firstFailure ??= failure;
      }
    }
    if (firstFailure != null) throw firstFailure;
  }

  @override
  Stream<int> watchPendingChanges() =>
      _db.outboxMutations.count().watchSingle();

  @override
  Future<void> savePosition(String lessonId, Duration position) =>
      _saveProgress(
        LessonProgressCompanion.insert(
          lessonId: lessonId,
          positionSeconds: Value(position.inSeconds),
          updatedAt: DateTime.now(),
        ),
      );

  @override
  Future<void> setCompleted(String lessonId, {required bool completed}) =>
      _saveProgress(
        LessonProgressCompanion.insert(
          lessonId: lessonId,
          isCompleted: Value(completed),
          updatedAt: DateTime.now(),
        ),
      );

  @override
  Future<void> markDownloaded(String lessonId) => _db
      .into(_db.downloads)
      .insertOnConflictUpdate(
        DownloadsCompanion.insert(lessonId: lessonId, isComplete: true),
      );

  @override
  Future<void> removeDownload(String lessonId) => (_db.delete(
    _db.downloads,
  )..where((d) => d.lessonId.equals(lessonId))).go();

  /// Saves progress and queues it for syncing together, so one can never be
  /// stored without the other.
  Future<void> _saveProgress(LessonProgressCompanion change) {
    return _db.transaction(() async {
      // Columns missing from [change] keep their stored values.
      final saved = await _db
          .into(_db.lessonProgress)
          .insertReturning(change, onConflict: DoUpdate((_) => change));

      await (_db.delete(
        _db.outboxMutations,
      )..where((m) => m.lessonId.equals(saved.lessonId))).go();
      await _db
          .into(_db.outboxMutations)
          .insert(
            OutboxMutationsCompanion.insert(
              mutationId: const Uuid().v4(),
              lessonId: saved.lessonId,
              positionSeconds: saved.positionSeconds,
              isCompleted: saved.isCompleted,
              changedAt: saved.updatedAt,
            ),
          );
    });
  }

  Future<void> _storeInitialCourses() {
    return _db.transaction(() async {
      if (await _db.courses.count().getSingle() > 0) return;

      final now = DateTime.now();
      await _db.batch((batch) {
        for (final (courseIndex, course) in initialCourses.indexed) {
          batch.insert(
            _db.courses,
            CoursesCompanion.insert(
              id: course.id,
              title: course.title,
              description: course.description,
              sortOrder: courseIndex,
            ),
          );
          for (final (lessonIndex, lesson) in course.lessons.indexed) {
            batch.insert(
              _db.lessons,
              LessonsCompanion.insert(
                id: lesson.id,
                courseId: course.id,
                title: lesson.title,
                durationSeconds: lesson.duration.inSeconds,
                sizeMb: lesson.sizeMb,
                sortOrder: lessonIndex,
              ),
            );
            batch.insert(
              _db.lessonProgress,
              LessonProgressCompanion.insert(
                lessonId: lesson.id,
                positionSeconds: Value(lesson.lastPosition.inSeconds),
                isCompleted: Value(lesson.isCompleted),
                updatedAt: now,
              ),
            );
            if (lesson.downloadStatus != DownloadStatus.none) {
              batch.insert(
                _db.downloads,
                DownloadsCompanion.insert(
                  lessonId: lesson.id,
                  isComplete: lesson.isDownloaded,
                  progress: Value(lesson.downloadProgress),
                ),
              );
            }
          }
        }
      });
    });
  }

  List<Course> _toCourses(List<TypedResult> rows) {
    final courses = <String, CourseRow>{};
    final lessons = <String, List<Lesson>>{};
    for (final row in rows) {
      final course = row.readTable(_db.courses);
      courses[course.id] = course;
      final courseLessons = lessons.putIfAbsent(course.id, () => []);

      final lesson = row.readTableOrNull(_db.lessons);
      if (lesson == null) continue;
      final progress = row.readTableOrNull(_db.lessonProgress);
      final download = row.readTableOrNull(_db.downloads);
      courseLessons.add(
        Lesson(
          id: lesson.id,
          title: lesson.title,
          duration: Duration(seconds: lesson.durationSeconds),
          sizeMb: lesson.sizeMb,
          lastPosition: Duration(seconds: progress?.positionSeconds ?? 0),
          isCompleted: progress?.isCompleted ?? false,
          downloadStatus: switch (download?.isComplete) {
            null => DownloadStatus.none,
            true => DownloadStatus.downloaded,
            false => DownloadStatus.downloading,
          },
          downloadProgress: download?.progress ?? 0,
        ),
      );
    }
    return [
      for (final course in courses.values)
        Course(
          id: course.id,
          title: course.title,
          description: course.description,
          lessons: lessons[course.id]!,
        ),
    ];
  }
}

final coursesRepositoryProvider = Provider<CoursesRepository>(
  (ref) => CoursesRepositoryImpl(
    ref.watch(appDatabaseProvider),
    ref.watch(coursesRemoteDataSourceProvider),
  ),
);
