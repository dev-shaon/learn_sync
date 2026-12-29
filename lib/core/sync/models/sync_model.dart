enum Entity { course, lesson, enrollment, progress, note }

enum Op { upsert }

enum Category { design, programming, backend, mobile }

enum InstructorName { imranInstructor, nadiaTeacher }

enum Level { beginner, intermediate, advanced }

enum Status { published, completed, inProgress }

enum LessonType { video, article, audio }

class SyncModel {
  const SyncModel({required this.success, required this.data});

  final bool success;
  final Data data;

  factory SyncModel.fromJson(Map<String, dynamic> json) => SyncModel(
    success: _required<bool>(json, 'success'),
    data: Data.fromJson(_requiredMap(json, 'data')),
  );
}

class Data {
  const Data({
    required this.changes,
    required this.cursor,
    required this.hasMore,
  });

  final List<Change> changes;
  final String cursor;
  final bool hasMore;

  factory Data.fromJson(Map<String, dynamic> json) => Data(
    changes: _requiredList(json, 'changes')
        .map((item) => Change.fromJson(_asMap(item, 'changes item')))
        .toList(growable: false),
    cursor: _required<String>(json, 'cursor'),
    hasMore: _required<bool>(json, 'hasMore'),
  );
}

class Change {
  const Change({
    required this.entity,
    required this.id,
    required this.op,
    required this.record,
  });

  final Entity entity;
  final String id;
  final Op op;
  final Record record;

  factory Change.fromJson(Map<String, dynamic> json) => Change(
    entity: _enumValue(Entity.values, _required<String>(json, 'entity')),
    id: _required<String>(json, 'id'),
    op: _enumValue(Op.values, _required<String>(json, 'op')),
    record: Record.fromJson(_requiredMap(json, 'record')),
  );
}

class Record {
  const Record({
    required this.id,
    this.title,
    this.description,
    this.category,
    this.level,
    this.status,
    this.thumbnailUrl,
    this.instructorId,
    this.instructorName,
    this.lessonCount,
    this.studentCount,
    this.isEnrolled,
    this.isBookmarked,
    this.price,
    this.ratingAverage,
    this.ratingCount,
    required this.rev,
    this.createdAt,
    required this.updatedAt,
    this.courseId,
    this.type,
    this.content,
    this.mediaId,
    this.durationSeconds,
    this.position,
    this.isPreview,
    this.isLocked,
    this.lessonId,
    this.positionSeconds,
    this.clientUpdatedAt,
    this.body,
    this.atSeconds,
  });

  final String id;
  final String? title;
  final String? description;
  final Category? category;
  final Level? level;
  final Status? status;
  final String? thumbnailUrl;
  final String? instructorId;
  final InstructorName? instructorName;
  final int? lessonCount;
  final int? studentCount;
  final bool? isEnrolled;
  final bool? isBookmarked;
  final int? price;
  final int? ratingAverage;
  final int? ratingCount;
  final int rev;
  final DateTime? createdAt;
  final DateTime updatedAt;
  final String? courseId;
  final LessonType? type;
  final String? content;
  final String? mediaId;
  final int? durationSeconds;
  final int? position;
  final bool? isPreview;
  final bool? isLocked;
  final String? lessonId;
  final int? positionSeconds;
  final DateTime? clientUpdatedAt;
  final String? body;
  final int? atSeconds;

  factory Record.fromJson(Map<String, dynamic> json) => Record(
    id: _required<String>(json, 'id'),
    title: _optional<String>(json, 'title'),
    description: _optional<String>(json, 'description'),
    category: _optionalEnum(Category.values, json, 'category'),
    level: _optionalEnum(Level.values, json, 'level'),
    status: _optionalEnum(Status.values, json, 'status'),
    thumbnailUrl: _optional<String>(json, 'thumbnailUrl'),
    instructorId: _optional<String>(json, 'instructorId'),
    instructorName: _optionalEnum(
      InstructorName.values,
      json,
      'instructorName',
    ),
    lessonCount: _optionalInt(json, 'lessonCount'),
    studentCount: _optionalInt(json, 'studentCount'),
    isEnrolled: _optional<bool>(json, 'isEnrolled'),
    isBookmarked: _optional<bool>(json, 'isBookmarked'),
    price: _optionalInt(json, 'price'),
    ratingAverage: _optionalInt(json, 'ratingAverage'),
    ratingCount: _optionalInt(json, 'ratingCount'),
    rev: _requiredInt(json, 'rev'),
    createdAt: _optionalDateTime(json, 'createdAt'),
    updatedAt: _requiredDateTime(json, 'updatedAt'),
    courseId: _optional<String>(json, 'courseId'),
    type: _optionalEnum(LessonType.values, json, 'type'),
    content: _optional<String>(json, 'content'),
    mediaId: _optional<String>(json, 'mediaId'),
    durationSeconds: _optionalInt(json, 'durationSeconds'),
    position: _optionalInt(json, 'position'),
    isPreview: _optional<bool>(json, 'isPreview'),
    isLocked: _optional<bool>(json, 'isLocked'),
    lessonId: _optional<String>(json, 'lessonId'),
    positionSeconds: _optionalInt(json, 'positionSeconds'),
    clientUpdatedAt: _optionalDateTime(json, 'clientUpdatedAt'),
    body: _optional<String>(json, 'body'),
    atSeconds: _optionalInt(json, 'atSeconds'),
  );
}

T _required<T>(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is T) return value;
  throw FormatException('Missing or invalid "$key"');
}

T? _optional<T>(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is T) return value;
  throw FormatException('Invalid "$key"');
}

int _requiredInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is int) return value;
  throw FormatException('Missing or invalid "$key"');
}

int? _optionalInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is int) return value;
  throw FormatException('Invalid "$key"');
}

DateTime? _optionalDateTime(Map<String, dynamic> json, String key) {
  final value = _optional<String>(json, key);
  if (value == null) return null;
  return _parseDateTime(value, key);
}

DateTime _requiredDateTime(Map<String, dynamic> json, String key) {
  return _parseDateTime(_required<String>(json, key), key);
}

DateTime _parseDateTime(String value, String key) {
  try {
    return DateTime.parse(value);
  } on FormatException {
    throw FormatException('Invalid "$key" date');
  }
}

T? _optionalEnum<T extends Enum>(
  List<T> values,
  Map<String, dynamic> json,
  String key,
) {
  final value = _optional<String>(json, key);
  if (value == null) return null;
  return _enumValue(values, value);
}

T _enumValue<T extends Enum>(List<T> values, String value) {
  final normalized = value.toUpperCase().replaceAll('-', '_');
  for (final item in values) {
    final enumName = item.name
        .replaceAllMapped(RegExp('[A-Z]'), (match) => '_${match.group(0)}')
        .toUpperCase();
    if (enumName == normalized) return item;
  }
  throw FormatException('Unknown enum value "$value"');
}

Map<String, dynamic> _requiredMap(Map<String, dynamic> json, String key) =>
    _asMap(json[key], key);

Map<String, dynamic> _asMap(Object? value, String key) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  throw FormatException('Missing or invalid "$key"');
}

List<Object?> _requiredList(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is List) return value;
  throw FormatException('Missing or invalid "$key"');
}
