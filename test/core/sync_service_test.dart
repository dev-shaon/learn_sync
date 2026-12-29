import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_sync/core/database/app_database.dart';
import 'package:learn_sync/core/error/failure.dart';
import 'package:learn_sync/core/sync/models/progress_record.dart';
import 'package:learn_sync/core/sync/sync_queue_dao.dart';
import 'package:learn_sync/core/sync/sync_remote_datasource.dart';
import 'package:learn_sync/core/sync/sync_service.dart';
import 'package:learn_sync/features/courses/data/repositories/courses_repository_impl.dart';
import 'package:learn_sync/features/courses/domain/entities/lesson.dart';

import '../helpers/fake_courses_remote_datasource.dart';
import '../helpers/test_overrides.dart';

class _Server implements SyncRemoteDataSource {
  final pushes = <List<OutboxRow>>[];
  final rejected = <String>{};
  List<ProgressRecord> progress = [];
  Object? error;
  Future<void> Function()? onPush;

  @override
  Future<List<ProgressRecord>> pullProgress() async {
    if (error case final error?) throw error;
    return progress;
  }

  @override
  Future<PushResult> pushProgress(List<OutboxRow> changes) async {
    if (error case final error?) throw error;
    pushes.add(changes);
    await onPush?.call();
    return (
      applied: {
        for (final change in changes)
          if (!rejected.contains(change.lessonId)) change.mutationId,
      },
      records: const <ProgressRecord>[],
    );
  }
}

void main() {
  late AppDatabase db;
  late CoursesRepositoryImpl repository;
  late _Server server;
  late ProgressSyncService service;

  final offline = DioException.connectionError(
    requestOptions: RequestOptions(),
    reason: 'offline',
  );

  ProgressRecord record(DateTime updatedAt, {String lessonId = 'l1'}) =>
      ProgressRecord(
        lessonId: lessonId,
        positionSeconds: 99,
        isCompleted: true,
        updatedAt: updatedAt,
      );

  Future<Lesson> lesson([String id = 'l1']) async =>
      (await repository.watchCourses().first).single.lessonById(id)!;

  Future<int> pending() => repository.watchPendingChanges().first;

  setUp(() async {
    db = createTestDatabase();
    addTearDown(db.close);
    repository = CoursesRepositoryImpl(
      db,
      FakeCoursesRemoteDataSource()
        ..courses = [apiCourse('c1')]
        ..lessons = {
          'c1': [
            for (var i = 1; i <= 60; i++)
              apiLesson('l$i', courseId: 'c1', position: i),
          ],
        },
    );
    await repository.refreshCourses();
    await repository.refreshAllLessons();
    server = _Server();
    service = ProgressSyncService(
      SyncQueueDao(db),
      server,
      pushDelay: const Duration(milliseconds: 20),
      finishTimeout: const Duration(milliseconds: 50),
    );
    addTearDown(service.dispose);
  });

  test('progress is sent once and leaves the queue', () async {
    await repository.savePosition('l1', const Duration(seconds: 30));
    await service.push();
    await service.push();
    expect(server.pushes.single.single.positionSeconds, 30);
    expect(await pending(), 0);
    expect((await lesson()).lastPosition, const Duration(seconds: 30));
  });

  test('offline progress waits and is sent later', () async {
    server.error = offline;
    await repository.savePosition('l1', const Duration(seconds: 30));
    await expectLater(service.push(), throwsA(isA<Failure>()));
    expect(await pending(), 1);

    server.error = null;
    await service.push();
    expect(await pending(), 0);
  });

  test('a rejected change does not hold up others', () async {
    server.rejected.add('l1');
    await repository.savePosition('l1', const Duration(seconds: 30));
    await repository.savePosition('l2', const Duration(seconds: 30));
    await service.push();
    expect(server.pushes, hasLength(1));
    expect((await db.select(db.outboxMutations).getSingle()).lessonId, 'l1');
  });

  test('a change made while sending is sent too', () async {
    await repository.savePosition('l1', const Duration(seconds: 30));
    server.onPush = () async {
      server.onPush = null;
      await repository.savePosition('l1', const Duration(seconds: 35));
    };
    await service.push();
    expect(server.pushes.map((p) => p.single.positionSeconds), [30, 35]);
    expect(await pending(), 0);
  });

  test('many changes are sent in parts', () async {
    for (var i = 1; i <= 60; i++) {
      await repository.savePosition('l$i', Duration(seconds: i));
    }
    await service.push();
    expect(server.pushes.map((p) => p.length), [50, 10]);
    expect(await pending(), 0);
  });

  test('progress from another device is restored', () async {
    server.progress = [
      record(DateTime.utc(2026)),
      record(DateTime.utc(2026), lessonId: 'unknown'),
    ];
    await service.sync();
    final restored = await lesson();
    expect(restored.lastPosition, const Duration(seconds: 99));
    expect(restored.isCompleted, isTrue);
    expect(await pending(), 0);
  });

  test('the newest progress wins', () async {
    await repository.savePosition('l1', const Duration(seconds: 30));
    server.progress = [record(DateTime.utc(2020))];
    await service.sync();
    expect((await lesson()).lastPosition, const Duration(seconds: 30));

    final later = DateTime.now().add(const Duration(minutes: 1));
    server.progress = [record(later)];
    await service.sync();
    expect((await lesson()).lastPosition, const Duration(seconds: 99));
  });

  test('scheduled changes are sent together', () async {
    await repository.savePosition('l1', const Duration(seconds: 30));
    service.schedulePush();
    await repository.savePosition('l2', const Duration(seconds: 30));
    service.schedulePush();
    expect(server.pushes, isEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(server.pushes.single, hasLength(2));
  });

  test('a logout does not wait for a slow server', () async {
    final answer = Completer<void>();
    server.onPush = () => answer.future;
    await repository.savePosition('l1', const Duration(seconds: 30));
    await service.finish();

    // The late answer belongs to the previous session.
    answer.complete();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(await pending(), 1);
  });

  test('a logout offline keeps the progress', () async {
    server.error = offline;
    await repository.savePosition('l1', const Duration(seconds: 30));
    await service.finish();
    expect(await pending(), 1);
  });
}
