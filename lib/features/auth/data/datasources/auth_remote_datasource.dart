import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../../core/network/dio_client.dart';

abstract interface class AuthRemoteDataSource {
  Future<String> login({required String email, required String password});
}

class ApiAuthRemoteDataSource implements AuthRemoteDataSource {
  const ApiAuthRemoteDataSource(this._dio, this._storage);

  static const _loginPath = '/auth/login';

  static const _refreshTokenKey = 'refresh_token';

  final Dio _dio;
  final FlutterSecureStorage _storage;

  @override
  Future<String> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        _loginPath,
        data: {'email': email, 'password': password},
      );
      final data = response.data?['data'];

      if (kDebugMode) {
        debugPrint('Login status: ${response.statusCode}');
        debugPrint('Has access token: ${data?['accessToken'] != null}');
        debugPrint('Has refresh token: ${data?['refreshToken'] != null}');
        
      }

      if (data case {
        'accessToken': final String accessToken,
        'refreshToken': final String refreshToken,
      }) {
        await _storage.write(key: _refreshTokenKey, value: refreshToken);
        return accessToken;
      }
      throw const FormatException('Unexpected login response');
    } on DioException catch (error) {
      if (kDebugMode) debugPrint('Login failed: ${error.response?.data}');
      rethrow;
    }
  }
}

final authRemoteDataSourceProvider = Provider<AuthRemoteDataSource>(
  (ref) => ApiAuthRemoteDataSource(
    ref.watch(dioProvider),
    const FlutterSecureStorage(),
  ),
);
