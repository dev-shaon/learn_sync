import 'lesson.dart';

class Course {
  const Course({
    required this.id,
    required this.title,
    required this.description,
    required this.lessons,
    this.thumbnailUrl,
  });

  final String id;
  final String title;
  final String description;
  final String? thumbnailUrl;
  final List<Lesson> lessons;

  int get completedCount => lessons.where((l) => l.isCompleted).length;

  double get progress => lessons.isEmpty ? 0 : completedCount / lessons.length;

  bool get isInProgress =>
      progress < 1 &&
      lessons.any((l) => l.isCompleted || l.lastPosition > Duration.zero);

  /// A partly watched lesson first, then the first unfinished one.
  Lesson? get nextLesson {
    final unfinished = lessons.where((l) => !l.isCompleted);
    return unfinished
            .where((l) => l.lastPosition > Duration.zero)
            .firstOrNull ??
        unfinished.firstOrNull ??
        lessons.firstOrNull;
  }

  Lesson? lessonById(String id) => lessons.where((l) => l.id == id).firstOrNull;

  Course copyWith({List<Lesson>? lessons}) {
    return Course(
      id: id,
      title: title,
      description: description,
      thumbnailUrl: thumbnailUrl,
      lessons: lessons ?? this.lessons,
    );
  }
}
