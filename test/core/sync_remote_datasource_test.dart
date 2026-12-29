import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_sync/core/sync/sync_remote_datasource.dart';

class _SyncAdapter implements HttpClientAdapter {
  RequestOptions? request;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    request = options;
    return ResponseBody.fromString(
      '{"success":true,"data":{"changes":[],"cursor":"next","hasMore":false}}',
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test(
    'pull requests the configured endpoint and parses the response',
    () async {
      final adapter = _SyncAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test/v1'))
        ..httpClientAdapter = adapter;
      addTearDown(dio.close);

      final result = await ApiSyncRemoteDataSource(dio).pull();

      expect(adapter.request?.method, 'GET');
      expect(
        adapter.request?.uri.toString(),
        'https://api.example.test/v1/sync/pull?limit=200',
      );
      expect(result.success, isTrue);
      expect(result.data.cursor, 'next');
      expect(result.data.changes, isEmpty);
    },
  );
}
