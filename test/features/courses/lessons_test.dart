import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_sync/core/database/app_database.dart';
import 'package:learn_sync/core/error/failure.dart';
import 'package:learn_sync/features/courses/data/datasources/courses_remote_datasource.dart';
import 'package:learn_sync/features/courses/data/repositories/courses_repository_impl.dart';
import 'package:learn_sync/features/courses/domain/entities/lesson.dart';

import '../../helpers/fake_courses_remote_datasource.dart';
import '../../helpers/test_overrides.dart';

class _JsonAdapter implements HttpClientAdapter {
  _JsonAdapter(this.body);

  final Object body;
  Uri? uri;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    uri = options.uri;
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

DioException _status(int status) {
  final options = RequestOptions();
  return DioException.badResponse(
    statusCode: status,
    requestOptions: options,
    response: Response(requestOptions: options, statusCode: status),
  );
}

void main() {
  test('reads lessons from the course path', () async {
    final adapter = _JsonAdapter({
      'success': true,
      'data': [
        {
          'id': 'l1',
          'courseId': 'c1',
          'title': 'Full lecture',
          'type': 'video',
          'content': null,
          'mediaId': 'm1',
          'durationSeconds': 1950,
          'position': 1,
          'isPreview': false,
          'isLocked': false,
          'rev': 307,
          'createdAt': '2026-12-28T14:28:38.531Z',
          'updatedAt': '2026-12-28T14:28:38.531Z',
        },
      ],
    });
    final lessons = await ApiCoursesRemoteDataSource(
      Dio(BaseOptions(baseUrl: 'https://api.example.test/v1'))
        ..httpClientAdapter = adapter,
    ).getLessons('c1');

    expect(adapter.uri!.path, '/v1/courses/c1/lessons');
    expect(lessons.single.title, 'Full lecture');
    expect(lessons.single.durationSeconds, 1950);
  });

  group('storing lessons', () {
    late AppDatabase db;
    late FakeCoursesRemoteDataSource remote;
    late CoursesRepositoryImpl repository;

    setUp(() async {
      db = createTestDatabase();
      remote = FakeCoursesRemoteDataSource()
        ..courses = [apiCourse('c1'), apiCourse('c2')]
        ..lessons = {
          'c1': [
            apiLesson('b', courseId: 'c1', position: 2),
            apiLesson('a', courseId: 'c1', durationSeconds: null),
          ],
          'c2': [apiLesson('z', courseId: 'c2')],
        };
      repository = CoursesRepositoryImpl(db, remote);
      await repository.refreshCourses();
    });
    tearDown(() => db.close());

    Future<List<Lesson>> lessonsOf(String courseId) async =>
        (await repository.watchCourses().first)
            .singleWhere((c) => c.id == courseId)
            .lessons;

    test('stores them in course order', () async {
      await repository.refreshAllLessons();
      final lessons = await lessonsOf('c1');
      expect(lessons.map((l) => l.id), ['a', 'b']);
      expect(lessons.first.duration, Duration.zero);
      expect(await lessonsOf('c2'), hasLength(1));
    });

    test('a refresh keeps progress and removes deleted lessons', () async {
      await repository.refreshAllLessons();
      await repository.savePosition('b', const Duration(seconds: 75));
      remote.lessons['c1'] = [apiLesson('b', courseId: 'c1', title: 'Renamed')];
      await repository.refreshLessons('c1');

      final lesson = (await lessonsOf('c1')).single;
      expect(lesson.title, 'Renamed');
      expect(lesson.lastPosition, const Duration(seconds: 75));
      expect(await lessonsOf('c2'), hasLength(1));
    });

    test('one unavailable course does not stop the others', () async {
      remote.lessonErrors['c1'] = _status(403);
      await expectLater(
        repository.refreshAllLessons(),
        throwsA(
          isA<Failure>().having((f) => f.type, 'type', FailureType.forbidden),
        ),
      );
      expect(await lessonsOf('c2'), hasLength(1));
    });

    test('stops at once when offline', () async {
      remote.error = DioException.connectionError(
        requestOptions: RequestOptions(),
        reason: 'offline',
      );
      await expectLater(
        repository.refreshAllLessons(),
        throwsA(isA<Failure>()),
      );
      expect(remote.lessonRequests, ['c1']);
    });
  });
}
