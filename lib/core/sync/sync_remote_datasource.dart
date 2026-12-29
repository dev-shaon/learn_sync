import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/api_endpoints.dart';
import '../database/app_database.dart';
import '../network/dio_client.dart';
import 'models/progress_record.dart';

/// The mutations the server accepted, and what it stores for them now.
typedef PushResult = ({Set<String> applied, List<ProgressRecord> records});

abstract interface class SyncRemoteDataSource {
  /// All progress of the student, from every device.
  Future<List<ProgressRecord>> pullProgress();

  Future<PushResult> pushProgress(List<OutboxRow> changes);
}

class ApiSyncRemoteDataSource implements SyncRemoteDataSource {
  const ApiSyncRemoteDataSource(this._dio);

  final Dio _dio;

  @override
  Future<List<ProgressRecord>> pullProgress() async {
    final progress = <ProgressRecord>[];
    String? cursor;
    while (true) {
      final response = await _dio.get<Map<String, dynamic>>(
        ApiEndpoints.syncPull,
        queryParameters: {'cursor': ?cursor},
      );
      if (response.data case {
        'data': {
          'changes': final List<dynamic> changes,
          'hasMore': final bool hasMore,
          'cursor': final Object? next,
        },
      }) {
        for (final change in changes) {
          if (change case {
            'entity': 'progress',
            'op': 'upsert',
            'record': final Map<String, dynamic> record,
          }) {
            progress.add(ProgressRecord.fromJson(record));
          }
        }
        // The same cursor again would never end.
        if (!hasMore || next is! String || next == cursor) return progress;
        cursor = next;
      } else {
        throw const FormatException('Unexpected sync pull response');
      }
    }
  }

  @override
  Future<PushResult> pushProgress(List<OutboxRow> changes) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.syncPush,
      data: {
        'mutations': [
          for (final change in changes)
            {
              'mutationId': change.mutationId,
              'type': 'progress.upsert',
              'data': {
                'lessonId': change.lessonId,
                'positionSeconds': change.positionSeconds,
                'status': change.isCompleted
                    ? ProgressRecord.completed
                    : ProgressRecord.inProgress,
                'clientUpdatedAt': change.changedAt.toUtc().toIso8601String(),
              },
            },
        ],
      },
    );
    if (response.data case {'data': {'results': final List<dynamic> results}}) {
      final applied = <String>{};
      final records = <ProgressRecord>[];
      for (final result in results) {
        if (result case {
          'mutationId': final String mutationId,
          'status': 'applied',
        }) {
          applied.add(mutationId);
          if (result['record'] case final Map<String, dynamic> record) {
            records.add(ProgressRecord.fromJson(record));
          }
        }
      }
      return (applied: applied, records: records);
    }
    throw const FormatException('Unexpected sync push response');
  }
}

final syncRemoteDataSourceProvider = Provider<SyncRemoteDataSource>(
  (ref) => ApiSyncRemoteDataSource(ref.watch(dioProvider)),
);
