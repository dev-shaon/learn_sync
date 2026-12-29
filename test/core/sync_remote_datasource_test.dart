import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_sync/core/database/app_database.dart';
import 'package:learn_sync/core/sync/sync_remote_datasource.dart';

class _SyncAdapter implements HttpClientAdapter {
  _SyncAdapter(this.answers);

  final List<Object> answers;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final answer = answers[requests.length - 1];
    if (answer is int) return ResponseBody.fromString('', answer);
    if (answer is DioException) throw answer;
    return ResponseBody.fromString(
      jsonEncode({'success': true, 'data': answer}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// The record from a real response.
const _record = {
  'id': '779467aa-d0bc-4099-ab8d-85d723f6a7ae',
  'lessonId': 'l1',
  'positionSeconds': 9,
  'status': 'completed',
  'rev': 691,
  'clientUpdatedAt': '2026-12-29T04:27:36.086Z',
  'updatedAt': '2026-12-29T04:28:47.023Z',
};

void main() {
  (ApiSyncRemoteDataSource, _SyncAdapter) create(List<Object> answers) {
    final adapter = _SyncAdapter(answers);
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test/v1'))
      ..httpClientAdapter = adapter;
    addTearDown(dio.close);
    return (ApiSyncRemoteDataSource(dio), adapter);
  }

  test('pull reads every page and keeps only progress', () async {
    final (source, adapter) = create([
      {
        'changes': [
          {
            'entity': 'course',
            'id': 'c1',
            'op': 'upsert',
            'record': {'id': 'c1', 'instructorName': 'Imran Instructor'},
          },
        ],
        'cursor': 'next',
        'hasMore': true,
      },
      {
        'changes': [
          {'entity': 'progress', 'id': 'p1', 'op': 'upsert', 'record': _record},
        ],
        'cursor': 'end',
        'hasMore': false,
      },
    ]);
    final progress = await source.pullProgress();
    expect(adapter.requests.map((r) => r.uri.toString()), [
      'https://api.example.test/v1/sync/pull?limit=200',
      'https://api.example.test/v1/sync/pull?limit=200&cursor=next',
    ]);
    expect(progress.single.lessonId, 'l1');
    expect(progress.single.positionSeconds, 9);
    expect(progress.single.isCompleted, isTrue);
    expect(
      progress.single.updatedAt,
      DateTime.utc(2026, 12, 29, 4, 27, 36, 86),
    );
  });

  test('push sends the changes and reads which were applied', () async {
    final (source, adapter) = create([
      {
        'results': [
          {
            'mutationId': 'm1',
            'status': 'applied',
            'duplicate': false,
            'record': _record,
            'error': null,
          },
          {
            'mutationId': 'm2',
            'status': 'rejected',
            'duplicate': false,
            'record': null,
            'error': {'code': 'NOT_ENROLLED'},
          },
        ],
      },
    ]);
    final result = await source.pushProgress([
      for (final (id, isCompleted) in [('m1', true), ('m2', true)])
        OutboxRow(
          mutationId: id,
          lessonId: 'l-$id',
          positionSeconds: 12,
          isCompleted: isCompleted,
          changedAt: DateTime.utc(2026, 1, 1, 10),
        ),
    ]);
    expect(adapter.requests.single.uri.path, '/v1/sync/push');
    expect(adapter.requests.single.data, {
      'mutations': [
        for (final id in ['m1', 'm2'])
          {
            'mutationId': id,
            'type': 'progress.upsert',
            'data': {
              'lessonId': 'l-$id',
              'positionSeconds': 12,
              'clientUpdatedAt': '2026-01-01T10:00:00.000Z',
            },
          },
      ],
    });
    expect(result.applied, {'m1'});
    expect(result.records.single.positionSeconds, 9);
  });

  group('completion', () {
    final changedAt = DateTime.utc(2026, 1, 1, 10);

    OutboxRow change(String id, {bool isCompleted = true}) => OutboxRow(
      mutationId: id,
      lessonId: 'l-$id',
      positionSeconds: 12,
      isCompleted: isCompleted,
      changedAt: changedAt,
    );

    Map<String, Object> pushed(
      List<String> ids, {
      String status = 'in_progress',
      DateTime? updatedAt,
    }) => {
      'results': [
        for (final id in ids)
          {
            'mutationId': id,
            'status': 'applied',
            'record': {
              ..._record,
              'lessonId': 'l-$id',
              'status': status,
              'clientUpdatedAt': (updatedAt ?? changedAt).toIso8601String(),
            },
          },
      ],
    };

    test('is saved when the server does not have it', () async {
      final (source, adapter) = create([
        pushed(['m1']),
        _record,
      ]);
      final result = await source.pushProgress([change('m1')]);
      expect(adapter.requests.last.method, 'PUT');
      expect(adapter.requests.last.uri.path, '/v1/lessons/l-m1/progress');
      expect(adapter.requests.last.data, {
        'positionSeconds': 12,
        'completed': true,
      });
      expect(result.applied, {'m1'});
    });

    test('can be taken back', () async {
      final (source, adapter) = create([
        pushed(['m1'], status: 'completed'),
        _record,
      ]);
      await source.pushProgress([change('m1', isCompleted: false)]);
      expect(adapter.requests.last.data, {
        'positionSeconds': 12,
        'completed': false,
      });
    });

    test('is not sent when nothing changed', () async {
      final (source, adapter) = create([
        pushed(['m1']),
      ]);
      await source.pushProgress([change('m1', isCompleted: false)]);
      expect(adapter.requests, hasLength(1));
    });

    test('does not replace newer progress from another device', () async {
      final (source, adapter) = create([
        pushed(['m1'], updatedAt: changedAt.add(const Duration(hours: 1))),
      ]);
      final result = await source.pushProgress([change('m1')]);
      expect(adapter.requests, hasLength(1));
      expect(result.applied, {'m1'});
      expect(result.records.single.isCompleted, isFalse);
    });

    test('stays in the queue when refused, others are saved', () async {
      final (source, _) = create([
        pushed(['m1', 'm2']),
        403,
        _record,
      ]);
      final result = await source.pushProgress([change('m1'), change('m2')]);
      expect(result.applied, {'m2'});
    });

    test('stays in the queue when the connection is lost', () async {
      final (source, _) = create([
        pushed(['m1']),
        DioException.connectionError(
          requestOptions: RequestOptions(),
          reason: 'offline',
        ),
      ]);
      await expectLater(
        source.pushProgress([change('m1')]),
        throwsA(isA<DioException>()),
      );
    });
  });
}
