import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../constants/api_endpoints.dart';
import '../storage/token_storage.dart';

/// Adds the access token and refreshes it once when it expires.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required String baseUrl,
    required this._tokenStorage,
    this._storage = const FlutterSecureStorage(),
    Dio? client,
  }) : _apiOrigin = Uri.parse(baseUrl).origin,
       // No interceptors, so a failed refresh cannot loop.
       _client =
           client ??
           Dio(
             BaseOptions(
               baseUrl: baseUrl,
               connectTimeout: const Duration(seconds: 15),
               receiveTimeout: const Duration(seconds: 30),
             ),
           );

  static const _refreshKey = 'refresh_token';

  final String _apiOrigin;
  final TokenStorage _tokenStorage;
  final FlutterSecureStorage _storage;
  final Dio _client;
  Future<String>? _refreshing;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.uri.origin == _apiOrigin) {
      try {
        final token = await _tokenStorage.read();
        if (token != null) options.headers['Authorization'] = _bearer(token);
      } catch (error) {
        return handler.reject(
          DioException(requestOptions: options, error: error),
        );
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;
    final sent = options.headers['Authorization'];
    final body = err.response?.data;
    final code = switch (body) {
      {'error': {'code': final String value}} => value,
      _ => null,
    };

    if (err.response?.statusCode != 401 ||
        sent == null ||
        code == 'MEDIA_URL_EXPIRED') {
      return handler.next(err);
    }

    try {
      var token = await _tokenStorage.read();
      if (token == null) return handler.next(err);

      // If the token already changed, just retry with the new one.
      if (sent == _bearer(token)) {
        if (code != 'TOKEN_EXPIRED') {
          await _signOut();
          return handler.next(err);
        }
        // Requests that fail together share one refresh.
        token = await (_refreshing ??= _refresh().whenComplete(
          () => _refreshing = null,
        ));
      }

      options.headers['Authorization'] = _bearer(token);
      handler.resolve(await _client.fetch<dynamic>(options));
    } on DioException catch (error) {
      handler.next(error);
    } catch (_) {
      handler.next(err);
    }
  }

  Future<String> _refresh() async {
    final refreshToken = await _storage.read(key: _refreshKey);
    try {
      final response = await _client.post<Map<String, dynamic>>(
        ApiEndpoints.refresh,
        data: {'refreshToken': refreshToken},
      );
      final data = response.data?['data'];
      if (data case {
        'accessToken': final String access,
        'refreshToken': final String refresh,
      }) {
        if (await _tokenStorage.read() == null) {
          throw StateError('Logged out during the refresh');
        }
        await _storage.write(key: _refreshKey, value: refresh);
        await _tokenStorage.save(access);
        return access;
      }
      throw const FormatException('Unexpected refresh response');
    } on DioException catch (error) {
      // A network failure keeps the student signed in.
      if (error.response?.statusCode == 401) await _signOut();
      rethrow;
    }
  }

  Future<void> _signOut() async {
    await _tokenStorage.clear();
    await _storage.delete(key: _refreshKey);
  }

  String _bearer(String token) => 'Bearer $token';
}
