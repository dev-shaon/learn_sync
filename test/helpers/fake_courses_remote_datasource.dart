import 'package:learn_sync/features/courses/data/datasources/courses_remote_datasource.dart';
import 'package:learn_sync/features/courses/data/models/courses_model.dart';
import 'package:learn_sync/features/courses/data/models/lessons_model.dart';
import 'package:learn_sync/features/courses/data/sample/sample_data.dart';

class FakeCoursesRemoteDataSource implements CoursesRemoteDataSource {
  Object? error;
  bool isComplete = true;

  /// Errors for the lessons of single courses, by course id.
  final lessonErrors = <String, Object>{};
  final lessonRequests = <String>[];

  /// The sample lessons unless a test replaces them, by course id.
  Map<String, List<LessonModel>> lessons = {
    for (final course in sampleCourses)
      course.id: [
        for (final (index, lesson) in course.lessons.indexed)
          apiLesson(
            lesson.id,
            courseId: course.id,
            title: lesson.title,
            durationSeconds: lesson.duration.inSeconds,
            position: index + 1,
          ),
      ],
  };

  /// How long the server takes to answer.
  Duration delay = Duration.zero;

  /// The sample courses unless a test replaces them.
  List<Datum> courses = [
    for (final course in sampleCourses)
      apiCourse(
        course.id,
        title: course.title,
        description: course.description,
      ),
  ];

  @override
  Future<CourseList> getCourses() async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (error case final error?) throw error;
    return (courses: courses, isComplete: isComplete);
  }

  @override
  Future<List<LessonModel>> getLessons(String courseId) async {
    lessonRequests.add(courseId);
    if (lessonErrors[courseId] ?? error case final error?) throw error;
    return lessons[courseId] ?? const [];
  }
}

LessonModel apiLesson(
  String id, {
  required String courseId,
  String title = 'Lesson',
  int? durationSeconds = 600,
  int position = 1,
  String type = 'video',
  String? content,
}) => LessonModel(
  id: id,
  courseId: courseId,
  title: title,
  type: type,
  content: content,
  mediaId: null,
  durationSeconds: durationSeconds,
  position: position,
  isPreview: false,
  isLocked: false,
  rev: 1,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

Datum apiCourse(
  String id, {
  String title = 'Course',
  String description = 'Description',
  bool isEnrolled = true,
  String? thumbnailUrl,
}) => Datum(
  id: id,
  title: title,
  description: description,
  category: null,
  level: null,
  status: null,
  thumbnailUrl: thumbnailUrl,
  instructorId: 'i1',
  instructorName: 'Imran Instructor',
  lessonCount: 0,
  studentCount: 0,
  isEnrolled: isEnrolled,
  isBookmarked: false,
  price: 0,
  ratingAverage: null,
  ratingCount: 0,
  rev: 1,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);
