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
                'clientUpdatedAt': change.changedAt.toUtc().toIso8601String(),
              },
            },
        ],
      },
    );
    if (response.data case {'data': {'results': final List<dynamic> results}}) {
      final sent = {for (final change in changes) change.mutationId: change};
      final applied = <String>{};
      final records = <ProgressRecord>[];
      for (final result in results) {
        if (result case {
          'mutationId': final String mutationId,
          'status': 'applied',
        }) {
          final record = switch (result['record']) {
            final Map<String, dynamic> json => ProgressRecord.fromJson(json),
            _ => null,
          };
          final change = sent[mutationId];
          if (change != null && !await _saveCompletion(change, record)) {
            continue;
          }
          applied.add(mutationId);
          if (record != null) records.add(record);
        }
      }
      return (applied: applied, records: records);
    }
    throw const FormatException('Unexpected sync push response');
  }

  /// The sync request stores only the position, so a changed completion needs
  /// its own request. That request has no time of change, so it is sent only
  /// when [stored] shows that the server has nothing newer than [change].
  ///
  /// Returns false when the server refused it; [change] is then sent again.
  Future<bool> _saveCompletion(OutboxRow change, ProgressRecord? stored) async {
    if (stored != null &&
        (stored.isCompleted == change.isCompleted ||
            stored.updatedAt.isAfter(change.changedAt))) {
      return true;
    }
    try {
      await _dio.put<void>(
        ApiEndpoints.lessonProgress(change.lessonId),
        data: {
          'positionSeconds': change.positionSeconds,
          'completed': change.isCompleted,
        },
      );
      return true;
    } on DioException catch (error) {
      // Other changes can still be saved, unless the connection is gone.
      if (error.type == DioExceptionType.badResponse) return false;
      rethrow;
    }
  }
}

final syncRemoteDataSourceProvider = Provider<SyncRemoteDataSource>(
  (ref) => ApiSyncRemoteDataSource(ref.watch(dioProvider)),
);
