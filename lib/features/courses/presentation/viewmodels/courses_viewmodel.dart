import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/sample/sample_data.dart';
import '../../domain/entities/course.dart';
import '../../domain/entities/lesson.dart';

typedef CourseLesson = ({Course course, Lesson lesson});

/// Holds purchased courses in memory. Changes are lost when the app restarts.
class CoursesViewModel extends Notifier<List<Course>> {
  @override
  List<Course> build() => sampleCourses;

  void savePosition(String lessonId, Duration position) =>
      _updateLesson(lessonId, (l) => l.copyWith(lastPosition: position));

  void setCompleted(String lessonId, {required bool completed}) =>
      _updateLesson(lessonId, (l) => l.copyWith(isCompleted: completed));

  /// Marks the lesson as downloaded; no file is transferred yet.
  void download(String lessonId) =>
      _setDownload(lessonId, DownloadStatus.downloaded);

  /// Cancels a running download or deletes a finished one.
  void removeDownload(String lessonId) =>
      _setDownload(lessonId, DownloadStatus.none);

  void _setDownload(String lessonId, DownloadStatus status) => _updateLesson(
    lessonId,
    (l) => l.copyWith(downloadStatus: status, downloadProgress: 0),
  );

  void _updateLesson(String lessonId, Lesson Function(Lesson) update) {
    state = [
      for (final course in state)
        course.lessonById(lessonId) == null
            ? course
            : course.copyWith(
                lessons: [
                  for (final lesson in course.lessons)
                    lesson.id == lessonId ? update(lesson) : lesson,
                ],
              ),
    ];
  }
}

final coursesViewModelProvider =
    NotifierProvider<CoursesViewModel, List<Course>>(CoursesViewModel.new);

final studentNameProvider = Provider<String>((ref) => sampleStudentName);

final courseProvider = Provider.family<Course?, String>((ref, id) {
  final courses = ref.watch(coursesViewModelProvider);
  return courses.where((c) => c.id == id).firstOrNull;
});

final downloadedLessonsProvider = Provider<List<CourseLesson>>((ref) {
  return [
    for (final course in ref.watch(coursesViewModelProvider))
      for (final lesson in course.lessons)
        if (lesson.isDownloaded) (course: course, lesson: lesson),
  ];
});
