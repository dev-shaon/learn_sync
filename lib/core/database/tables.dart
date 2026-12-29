import 'package:drift/drift.dart';

@DataClassName('CourseRow')
class Courses extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get description => text()();
  TextColumn get thumbnailUrl => text().nullable()();
  IntColumn get sortOrder => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('LessonRow')
class Lessons extends Table {
  TextColumn get id => text()();
  TextColumn get courseId =>
      text().references(Courses, #id, onDelete: KeyAction.cascade)();
  TextColumn get title => text()();
  IntColumn get durationSeconds => integer()();
  IntColumn get sizeMb => integer()();

  /// `video`, `audio` or `article`. Null until the first refresh after an
  /// update from schema version 1.
  TextColumn get type => text().nullable()();

  /// The text of an article.
  TextColumn get content => text().nullable()();
  IntColumn get sortOrder => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('ProgressRow')
class LessonProgress extends Table {
  TextColumn get lessonId =>
      text().references(Lessons, #id, onDelete: KeyAction.cascade)();
  IntColumn get positionSeconds => integer().withDefault(const Constant(0))();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {lessonId};
}

/// Downloads belong to this device and are never synced.
@DataClassName('DownloadRow')
class Downloads extends Table {
  TextColumn get lessonId =>
      text().references(Lessons, #id, onDelete: KeyAction.cascade)();
  BoolColumn get isComplete => boolean()();
  RealColumn get progress => real().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {lessonId};
}

/// Progress changes that still have to be sent to the server. Each lesson
/// has at most one row, holding its latest state.
@DataClassName('OutboxRow')
class OutboxMutations extends Table {
  TextColumn get mutationId => text()();
  TextColumn get lessonId =>
      text().unique().references(Lessons, #id, onDelete: KeyAction.cascade)();
  IntColumn get positionSeconds => integer()();
  BoolColumn get isCompleted => boolean()();
  DateTimeColumn get changedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {mutationId};
}
