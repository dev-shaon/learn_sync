import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/dio_client.dart';
import '../models/user_profile.dart';

abstract interface class AuthRemoteDataSource {
  Future<String> login({required String email, required String password});
  Future<UserProfile> getProfile();

  /// Ends the session on the server and forgets the refresh token, even when
  /// the server cannot be reached.
  Future<void> logout();
}

class ApiAuthRemoteDataSource implements AuthRemoteDataSource {
  const ApiAuthRemoteDataSource(this._dio, this._storage);

  static const _refreshTokenKey = 'refresh_token';
  static const _logoutTimeout = Duration(seconds: 5);

  final Dio _dio;
  final FlutterSecureStorage _storage;

  @override
  Future<String> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        ApiEndpoints.login,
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

  @override
  Future<UserProfile> getProfile() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(ApiEndpoints.me);
      if (kDebugMode) {
        debugPrint('Profile status: ${response.statusCode}');
      }
      final body = response.data;
      final raw = body?['data'] is Map<String, dynamic>
          ? body!['data'] as Map<String, dynamic>
          : body;
      if (raw == null) {
        throw const FormatException('Unexpected profile response');
      }
      return UserProfile.fromJson(raw);
    } on DioException catch (error) {
      if (kDebugMode) {
        debugPrint(
          'Profile failed (${error.response?.statusCode}): '
          '${error.response?.data}',
        );
      }
      rethrow;
    }
  }

  @override
  Future<void> logout() async {
    try {
      await _dio.post<void>(ApiEndpoints.logout).timeout(_logoutTimeout);
    } finally {
      await _storage.delete(key: _refreshTokenKey);
    }
  }
}

final authRemoteDataSourceProvider = Provider<AuthRemoteDataSource>(
  (ref) => ApiAuthRemoteDataSource(
    ref.watch(dioProvider),
    const FlutterSecureStorage(),
  ),
);
