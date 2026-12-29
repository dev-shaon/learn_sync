import '../entities/course.dart';

abstract interface class CoursesRepository {
  /// Emits the locally stored courses, then again after every change.
  Stream<List<Course>> watchCourses();

  /// Whether courses can be shown without asking the server.
  Future<bool> hasStoredCourses();

  /// Stores the enrolled courses from the server. Throws a `Failure` on any
  /// error and leaves the stored courses as they were.
  Future<void> refreshCourses();

  /// Stores the lessons of one course. Throws a `Failure` like
  /// [refreshCourses].
  Future<void> refreshLessons(String courseId);

  /// Stores the lessons of every stored course, so all of them open offline.
  /// One unavailable course does not stop the others; its `Failure` is thrown
  /// at the end.
  Future<void> refreshAllLessons();

  /// Removes every course with its lessons, progress and unsent changes.
  Future<void> clear();

  /// Number of lessons whose latest progress is not on the server yet.
  Stream<int> watchPendingChanges();

  Future<void> savePosition(String lessonId, Duration position);
  Future<void> setCompleted(String lessonId, {required bool completed});
}
