import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_sync/core/database/app_database.dart';
import 'package:learn_sync/features/courses/data/repositories/courses_repository_impl.dart';

import '../helpers/fake_courses_remote_datasource.dart';

/// The database as the first version of the app created it.
const _version1 = '''
CREATE TABLE courses (id TEXT NOT NULL, title TEXT NOT NULL,
  description TEXT NOT NULL, sort_order INTEGER NOT NULL, PRIMARY KEY (id));
CREATE TABLE lessons (id TEXT NOT NULL,
  course_id TEXT NOT NULL REFERENCES courses (id) ON DELETE CASCADE,
  title TEXT NOT NULL, duration_seconds INTEGER NOT NULL,
  size_mb INTEGER NOT NULL, sort_order INTEGER NOT NULL, PRIMARY KEY (id));
CREATE TABLE lesson_progress (
  lesson_id TEXT NOT NULL REFERENCES lessons (id) ON DELETE CASCADE,
  position_seconds INTEGER NOT NULL DEFAULT 0,
  is_completed INTEGER NOT NULL DEFAULT 0 CHECK (is_completed IN (0, 1)),
  updated_at INTEGER NOT NULL, PRIMARY KEY (lesson_id));
CREATE TABLE downloads (
  lesson_id TEXT NOT NULL REFERENCES lessons (id) ON DELETE CASCADE,
  is_complete INTEGER NOT NULL CHECK (is_complete IN (0, 1)),
  progress REAL NOT NULL DEFAULT 0, PRIMARY KEY (lesson_id));
CREATE TABLE outbox_mutations (mutation_id TEXT NOT NULL,
  lesson_id TEXT NOT NULL UNIQUE REFERENCES lessons (id) ON DELETE CASCADE,
  position_seconds INTEGER NOT NULL,
  is_completed INTEGER NOT NULL CHECK (is_completed IN (0, 1)),
  changed_at INTEGER NOT NULL, PRIMARY KEY (mutation_id));
INSERT INTO courses VALUES ('c1', 'Course', '', 0);
INSERT INTO lessons VALUES ('l1', 'c1', 'Lesson', 600, 0, 1);
INSERT INTO lesson_progress VALUES ('l1', 90, 1, 1700000000);
INSERT INTO downloads VALUES ('l1', 1, 1);
INSERT INTO outbox_mutations VALUES ('m1', 'l1', 90, 1, 1700000000);
PRAGMA user_version = 1;
''';

/// A development build added these without a new version.
const _extraColumns = '''
ALTER TABLE courses ADD COLUMN thumbnail_url TEXT NULL;
ALTER TABLE lessons ADD COLUMN type TEXT NULL;
''';

void main() {
  for (final (name, sql) in [
    ('version 1', _version1),
    ('a development build', '$_version1 $_extraColumns'),
  ]) {
    test('an update from $name keeps progress and downloads', () async {
      final db = AppDatabase(
        NativeDatabase.memory(setup: (raw) => raw.execute(sql)),
      );
      addTearDown(db.close);
      final remote = FakeCoursesRemoteDataSource()
        ..courses = [
          apiCourse('c1', thumbnailUrl: 'https://api.example.test/picture'),
        ]
        ..lessons = {
          'c1': [
            apiLesson('l1', courseId: 'c1', type: 'article', content: 'Text'),
          ],
        };
      final repository = CoursesRepositoryImpl(db, remote);

      var course = (await repository.watchCourses().first).single;
      expect(course.thumbnailUrl, isNull);
      expect(course.lessons.single.isArticle, isFalse);
      expect(course.lessons.single.lastPosition, const Duration(seconds: 90));
      expect(course.lessons.single.isCompleted, isTrue);
      expect(course.lessons.single.isDownloaded, isTrue);
      expect(await repository.watchPendingChanges().first, 1);

      await repository.refreshCourses();
      await repository.refreshAllLessons();
      course = (await repository.watchCourses().first).single;
      expect(course.thumbnailUrl, 'https://api.example.test/picture');
      expect(course.lessons.single.isArticle, isTrue);
      expect(course.lessons.single.content, 'Text');
      expect(course.lessons.single.lastPosition, const Duration(seconds: 90));
    });
  }
}
