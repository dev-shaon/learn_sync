import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/network/connectivity_service.dart';
import '../../../../core/sync/sync_service.dart';
import '../../../downloads/data/repositories/downloads_repository_impl.dart';
import '../../data/repositories/courses_repository_impl.dart';
import '../../domain/entities/course.dart';
import '../../domain/entities/lesson.dart';
import '../../domain/repositories/courses_repository.dart';

typedef CourseLesson = ({Course course, Lesson lesson});

class CoursesViewModel extends StreamNotifier<List<Course>> {
  CoursesRepository get _repository => ref.read(coursesRepositoryProvider);

  @override
  Stream<List<Course>> build() {
    ref.listen(isConnectedProvider, (_, next) {
      if (next.value ?? false) {
        unawaited(_quietly(ref.read(downloadsRepositoryProvider).resume));
        unawaited(_quietly(ref.read(syncServiceProvider).push));
      }
    }, fireImmediately: true);
    return _load(ref.watch(coursesRepositoryProvider));
  }

  /// Stored courses show at once and update in the background. Only a device
  /// without any has to wait for the server.
  Stream<List<Course>> _load(CoursesRepository repository) async* {
    if (await repository.hasStoredCourses()) {
      unawaited(_quietly(() => _refreshAll(repository)).then((_) => _sync()));
    } else {
      await repository.refreshCourses();
      unawaited(_quietly(repository.refreshAllLessons).then((_) => _sync()));
    }
    yield* repository.watchCourses();
  }

  Future<void> _refreshAll(CoursesRepository repository) async {
    await repository.refreshCourses();
    await repository.refreshAllLessons();
  }

  /// Needs the lessons, because progress is stored with them.
  Future<void> _sync() async {
    if (!ref.mounted) return;
    await _quietly(ref.read(syncServiceProvider).sync);
  }

  Future<void> _quietly(Future<void> Function() refresh) async {
    try {
      await refresh();
    } on Failure {
      // The stored courses stay on screen and can be refreshed by hand.
    }
  }

  /// Throws a `Failure` when the server cannot be reached.
  Future<void> refresh() async {
    if (state.hasError) {
      ref.invalidateSelf();
      await future;
    } else {
      await _refreshAll(_repository);
      await _sync();
    }
  }

  Future<void> savePosition(String lessonId, Duration position) async {
    await _repository.savePosition(lessonId, position);
    if (ref.mounted) ref.read(syncServiceProvider).schedulePush();
  }

  Future<void> setCompleted(String lessonId, {required bool completed}) async {
    await _repository.setCompleted(lessonId, completed: completed);
    if (ref.mounted) unawaited(_quietly(ref.read(syncServiceProvider).push));
  }

  /// Throws a `Failure` when the video cannot be downloaded.
  Future<void> download(String lessonId) =>
      ref.read(downloadsRepositoryProvider).download(lessonId);

  /// Cancels a running download or deletes a finished one.
  Future<void> removeDownload(String lessonId) =>
      ref.read(downloadsRepositoryProvider).remove(lessonId);
}

final coursesViewModelProvider =
    StreamNotifierProvider<CoursesViewModel, List<Course>>(
      CoursesViewModel.new,
      // Requests are already repeated by the API client.
      retry: (_, _) => null,
    );

/// The stored courses, or an empty list while they load.
final coursesProvider = Provider<List<Course>>(
  (ref) => ref.watch(coursesViewModelProvider).value ?? const [],
);

final pendingChangesProvider = StreamProvider<int>(
  (ref) => ref.watch(coursesRepositoryProvider).watchPendingChanges(),
);

final courseProvider = Provider.family<Course?, String>((ref, id) {
  final courses = ref.watch(coursesProvider);
  return courses.where((c) => c.id == id).firstOrNull;
});

/// Fetches the lessons of a course that has none on this device yet.
final loadLessonsProvider = FutureProvider.autoDispose.family<void, String>(
  (ref, courseId) =>
      ref.watch(coursesRepositoryProvider).refreshLessons(courseId),
  retry: (_, _) => null,
);

final downloadedLessonsProvider = Provider<List<CourseLesson>>((ref) {
  return [
    for (final course in ref.watch(coursesProvider))
      for (final lesson in course.lessons)
        if (lesson.isDownloaded) (course: course, lesson: lesson),
  ];
});
