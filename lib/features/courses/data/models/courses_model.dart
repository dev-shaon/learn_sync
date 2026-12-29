import '../../../../core/sync/models/sync_model.dart'
    show Category, Level, Status;

/// One page of the `GET /courses` response.
class CoursesModel {
  const CoursesModel({
    required this.success,
    required this.data,
    required this.meta,
  });

  final bool success;
  final List<Datum> data;
  final Meta meta;

  List<Datum> get enrolled =>
      data.where((course) => course.isEnrolled).toList(growable: false);

  factory CoursesModel.fromJson(Map<String, dynamic> json) => CoursesModel(
    success: json['success'] as bool,
    data: (json['data'] as List)
        .map((item) => Datum.fromJson(item as Map<String, dynamic>))
        .toList(growable: false),
    meta: Meta.fromJson(json['meta'] as Map<String, dynamic>),
  );
}

class Datum {
  const Datum({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.level,
    required this.status,
    required this.thumbnailUrl,
    required this.instructorId,
    required this.instructorName,
    required this.lessonCount,
    required this.studentCount,
    required this.isEnrolled,
    required this.isBookmarked,
    required this.price,
    required this.ratingAverage,
    required this.ratingCount,
    required this.rev,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String description;

  /// Null when the server sends a value this app version does not know, so
  /// one new value cannot stop every course from loading.
  final Category? category;
  final Level? level;
  final Status? status;
  final String? thumbnailUrl;
  final String instructorId;

  /// A person's name, not a fixed set of values.
  final String instructorName;
  final int lessonCount;
  final int studentCount;
  final bool isEnrolled;
  final bool isBookmarked;
  final int price;
  final double? ratingAverage;
  final int ratingCount;
  final int rev;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory Datum.fromJson(Map<String, dynamic> json) => Datum(
    id: json['id'] as String,
    title: json['title'] as String,
    description: json['description'] as String,
    category: _enumOrNull(Category.values, json['category']),
    level: _enumOrNull(Level.values, json['level']),
    status: _enumOrNull(Status.values, json['status']),
    thumbnailUrl: json['thumbnailUrl'] as String?,
    instructorId: json['instructorId'] as String,
    instructorName: json['instructorName'] as String,
    lessonCount: json['lessonCount'] as int,
    studentCount: json['studentCount'] as int,
    isEnrolled: json['isEnrolled'] as bool,
    isBookmarked: json['isBookmarked'] as bool,
    price: json['price'] as int,
    ratingAverage: (json['ratingAverage'] as num?)?.toDouble(),
    ratingCount: json['ratingCount'] as int,
    rev: json['rev'] as int,
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
  );
}

class Meta {
  const Meta({
    required this.page,
    required this.limit,
    required this.total,
    required this.totalPages,
    required this.hasNext,
    required this.hasPrev,
  });

  final int page;
  final int limit;
  final int total;
  final int totalPages;
  final bool hasNext;
  final bool hasPrev;

  factory Meta.fromJson(Map<String, dynamic> json) => Meta(
    page: json['page'] as int,
    limit: json['limit'] as int,
    total: json['total'] as int,
    totalPages: json['totalPages'] as int,
    hasNext: json['hasNext'] as bool,
    hasPrev: json['hasPrev'] as bool,
  );
}

/// Matches `IN_PROGRESS` to `inProgress`.
T? _enumOrNull<T extends Enum>(List<T> values, Object? value) {
  if (value is! String) return null;
  final name = value.replaceAll('_', '').toLowerCase();
  return values.where((v) => v.name.toLowerCase() == name).firstOrNull;
}
