/// The progress of one lesson as the server knows it.
class ProgressRecord {
  const ProgressRecord({
    required this.lessonId,
    required this.positionSeconds,
    required this.isCompleted,
    required this.updatedAt,
  });

  static const completed = 'completed';
  static const inProgress = 'in_progress';

  final String lessonId;
  final int positionSeconds;
  final bool isCompleted;

  /// When the student made this change, on the device that made it.
  final DateTime updatedAt;

  factory ProgressRecord.fromJson(Map<String, dynamic> json) => ProgressRecord(
    lessonId: json['lessonId'] as String,
    positionSeconds: json['positionSeconds'] as int,
    isCompleted: json['status'] == completed,
    updatedAt: DateTime.parse(
      (json['clientUpdatedAt'] ?? json['updatedAt']) as String,
    ),
  );
}
