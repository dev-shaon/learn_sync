import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_sync/core/database/app_database.dart';
import 'package:learn_sync/core/error/failure.dart';
import 'package:learn_sync/features/courses/data/repositories/courses_repository_impl.dart';
import 'package:learn_sync/features/courses/domain/entities/course.dart';
import 'package:learn_sync/features/courses/domain/entities/lesson.dart';

import '../../helpers/fake_courses_remote_datasource.dart';
import '../../helpers/test_overrides.dart';

const _courses = [
  Course(
    id: 'c1',
    title: 'Course',
    description: 'Description',
    lessons: [
      Lesson(
        id: 'l1',
        title: 'First',
        duration: Duration(minutes: 10),
        sizeMb: 5,
      ),
      Lesson(
        id: 'l2',
        title: 'Second',
        duration: Duration(minutes: 10),
        sizeMb: 5,
      ),
    ],
  ),
  Course(id: 'c2', title: 'Empty', description: '', lessons: []),
];

void main() {
  late AppDatabase db;
  late FakeCoursesRemoteDataSource remote;
  late CoursesRepositoryImpl repository;

  setUp(() {
    db = createTestDatabase();
    remote = FakeCoursesRemoteDataSource();
    repository = CoursesRepositoryImpl(db, remote, initialCourses: _courses);
  });
  tearDown(() => db.close());

  Future<Lesson> firstLesson() async =>
      (await repository.watchCourses().first).first.lessons.first;

  test('stores the initial courses once, in order', () async {
    await repository.watchCourses().first;
    final courses = await repository.watchCourses().first;
    expect(courses.map((c) => c.id), ['c1', 'c2']);
    expect(courses.first.lessons.map((l) => l.id), ['l1', 'l2']);
    expect(courses.last.lessons, isEmpty);
  });

  test('position and completion do not overwrite each other', () async {
    await firstLesson();
    await repository.savePosition('l1', const Duration(seconds: 90));
    await repository.setCompleted('l1', completed: true);
    await repository.savePosition('l1', const Duration(seconds: 120));

    final lesson = await firstLesson();
    expect(lesson.lastPosition, const Duration(seconds: 120));
    expect(lesson.isCompleted, isTrue);
  });

  test('queues only the latest state of each lesson', () async {
    await firstLesson();
    expect(await repository.watchPendingChanges().first, 0);
    await repository.savePosition('l1', const Duration(seconds: 10));
    final firstId =
        (await db.select(db.outboxMutations).getSingle()).mutationId;
    await repository.setCompleted('l1', completed: true);
    await repository.savePosition('l2', const Duration(seconds: 5));

    final queued = await db.select(db.outboxMutations).get();
    expect(queued, hasLength(2));
    final l1 = queued.singleWhere((m) => m.lessonId == 'l1');
    expect(l1.positionSeconds, 10);
    expect(l1.isCompleted, isTrue);
    expect(l1.mutationId, isNot(firstId));
  });

  test('downloads stay on the device and are not queued', () async {
    await firstLesson();
    await repository.markDownloaded('l1');
    expect((await firstLesson()).isDownloaded, isTrue);
    await repository.removeDownload('l1');
    expect((await firstLesson()).downloadStatus, DownloadStatus.none);
    expect(await repository.watchPendingChanges().first, 0);
  });

  test('a change for an unknown lesson is not half saved', () async {
    await firstLesson();
    await expectLater(
      repository.savePosition('missing', const Duration(seconds: 1)),
      throwsA(anything),
    );
    expect(await repository.watchPendingChanges().first, 0);
  });

  test('refresh stores only enrolled courses and keeps progress', () async {
    await firstLesson();
    await repository.savePosition('l1', const Duration(seconds: 30));
    remote.courses = [
      apiCourse('c3', title: 'New'),
      apiCourse('c1', title: 'Renamed'),
      apiCourse('c4', isEnrolled: false),
    ];
    await repository.refreshCourses();

    final courses = await repository.watchCourses().first;
    expect(courses.map((c) => c.title), ['New', 'Renamed']);
    expect(
      courses.last.lessons.first.lastPosition,
      const Duration(seconds: 30),
    );
    expect(await repository.watchPendingChanges().first, 1);
  });

  test('an incomplete refresh removes nothing', () async {
    await firstLesson();
    remote
      ..courses = [apiCourse('c3')]
      ..isComplete = false;
    await repository.refreshCourses();
    final courses = await repository.watchCourses().first;
    expect(courses.map((c) => c.id), unorderedEquals(['c1', 'c2', 'c3']));
  });

  test('a failed refresh keeps the stored courses', () async {
    await firstLesson();
    remote.error = const FormatException();
    await expectLater(repository.refreshCourses(), throwsA(isA<Failure>()));
    expect(await repository.watchCourses().first, hasLength(2));
  });

  test('progress survives closing and reopening the database', () async {
    final folder = Directory.systemTemp.createTempSync('learn_sync_test');
    addTearDown(() => folder.deleteSync(recursive: true));
    final file = File('${folder.path}/test.sqlite');

    final before = AppDatabase(NativeDatabase(file));
    final repoBefore = CoursesRepositoryImpl(
      before,
      FakeCoursesRemoteDataSource(),
      initialCourses: _courses,
    );
    await repoBefore.watchCourses().first;
    await repoBefore.savePosition('l1', const Duration(seconds: 42));
    await before.close();

    final after = AppDatabase(NativeDatabase(file));
    final repoAfter = CoursesRepositoryImpl(
      after,
      FakeCoursesRemoteDataSource(),
      initialCourses: _courses,
    );
    final lesson = (await repoAfter.watchCourses().first).first.lessons.first;
    expect(lesson.lastPosition, const Duration(seconds: 42));
    expect(await repoAfter.watchPendingChanges().first, 1);
    await after.close();
  });
}
