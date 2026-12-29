import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_sync/features/courses/data/datasources/courses_remote_datasource.dart';

/// Serves [pageCount] pages with one course each.
class _PagedAdapter implements HttpClientAdapter {
  _PagedAdapter({required this.pageCount, this.ignoresPage = false});

  final int pageCount;
  final bool ignoresPage;
  final uris = <Uri>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    uris.add(options.uri);
    final page = ignoresPage
        ? 1
        : int.parse(options.uri.queryParameters['page']!);
    return ResponseBody.fromString(
      jsonEncode({
        'success': true,
        'data': [
          {
            'id': 'course-$page',
            'title': 'Flutter for Beginners',
            'description': 'A practical course.',
            'category': 'Mobile',
            'level': 'beginner',
            'status': 'published',
            'thumbnailUrl': null,
            'instructorId': 'i1',
            'instructorName': 'Imran Instructor',
            'lessonCount': 4,
            'studentCount': 11,
            'isEnrolled': true,
            'isBookmarked': false,
            'price': 0,
            'ratingAverage': 5,
            'ratingCount': 1,
            'rev': 1,
            'createdAt': '2026-12-27T16:26:45.479Z',
            'updatedAt': '2026-12-27T17:26:45.480Z',
          },
        ],
        'meta': {
          'page': page,
          'limit': 1,
          'total': pageCount,
          'totalPages': pageCount,
          'hasNext': page < pageCount,
          'hasPrev': page > 1,
        },
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

ApiCoursesRemoteDataSource _build(_PagedAdapter adapter) =>
    ApiCoursesRemoteDataSource(
      Dio(BaseOptions(baseUrl: 'https://api.example.test/v1'))
        ..httpClientAdapter = adapter,
    );

void main() {
  test('reads every page', () async {
    final adapter = _PagedAdapter(pageCount: 2);
    final result = await _build(adapter).getCourses();
    expect(result.courses.map((c) => c.id), ['course-1', 'course-2']);
    expect(result.isComplete, isTrue);
    expect(adapter.uris.first.path, '/v1/courses');
  });

  test('stops when the server ignores the page', () async {
    final adapter = _PagedAdapter(pageCount: 2, ignoresPage: true);
    final result = await _build(adapter).getCourses();
    expect(result.courses, hasLength(1));
    expect(result.isComplete, isFalse);
    expect(adapter.uris, hasLength(2));
  });
}
