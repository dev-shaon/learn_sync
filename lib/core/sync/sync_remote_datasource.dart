import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/api_endpoints.dart';
import '../network/dio_client.dart';
import 'models/sync_model.dart';

abstract interface class SyncRemoteDataSource {
  Future<SyncModel> pull();
}

class ApiSyncRemoteDataSource implements SyncRemoteDataSource {
  const ApiSyncRemoteDataSource(this._dio);

  final Dio _dio;

  @override
  Future<SyncModel> pull() async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.syncPull,
    );
    final body = response.data;
    if (body == null) {
      throw const FormatException('Empty sync pull response');
    }
    return SyncModel.fromJson(body);
  }
}

final syncRemoteDataSourceProvider = Provider<SyncRemoteDataSource>(
  (ref) => ApiSyncRemoteDataSource(ref.watch(dioProvider)),
);
