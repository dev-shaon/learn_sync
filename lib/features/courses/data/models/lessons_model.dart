/// The `GET /courses/{id}/lessons` response.
class LessonsModel {
  const LessonsModel({required this.success, required this.data});

  final bool success;
  final List<LessonModel> data;

  factory LessonsModel.fromJson(Map<String, dynamic> json) => LessonsModel(
    success: json['success'] as bool,
    data: (json['data'] as List)
        .map((item) => LessonModel.fromJson(item as Map<String, dynamic>))
        .toList(growable: false),
  );
}

class LessonModel {
  const LessonModel({
    required this.id,
    required this.courseId,
    required this.title,
    required this.type,
    required this.content,
    required this.mediaId,
    required this.durationSeconds,
    required this.position,
    required this.isPreview,
    required this.isLocked,
    required this.rev,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String courseId;
  final String title;
  final String type;
  final String? content;
  final String? mediaId;

  /// Null when a lesson has nothing to play.
  final int? durationSeconds;

  /// The place of the lesson in its course, not a playback position.
  final int position;
  final bool isPreview;
  final bool isLocked;
  final int rev;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory LessonModel.fromJson(Map<String, dynamic> json) => LessonModel(
    id: json['id'] as String,
    courseId: json['courseId'] as String,
    title: json['title'] as String,
    type: json['type'] as String,
    content: json['content'] as String?,
    mediaId: json['mediaId'] as String?,
    durationSeconds: json['durationSeconds'] as int?,
    position: json['position'] as int,
    isPreview: json['isPreview'] as bool,
    isLocked: json['isLocked'] as bool,
    rev: json['rev'] as int,
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
  );
}
