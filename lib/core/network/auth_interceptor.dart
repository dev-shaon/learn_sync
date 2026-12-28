import 'package:dio/dio.dart';

import '../storage/token_storage.dart';

/// Adds the access token to API requests and forgets it once it is rejected.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({required String baseUrl, required this._tokenStorage})
    : _apiOrigin = Uri.parse(baseUrl).origin;

  final String _apiOrigin;
  final TokenStorage _tokenStorage;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    // Never send the token to other hosts, such as a video CDN.
    if (options.uri.origin == _apiOrigin) {
      try {
        final token = await _tokenStorage.read();
        if (token != null) options.headers['Authorization'] = _bearer(token);
      } catch (error, stackTrace) {
        return handler.reject(
          DioException(
            requestOptions: options,
            error: error,
            stackTrace: stackTrace,
          ),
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
    final sent = err.requestOptions.headers['Authorization'];
    if (err.response?.statusCode == 401 && sent != null) {
      try {
        // A late response must not remove a token from a newer login.
        final current = await _tokenStorage.read();
        if (current != null && sent == _bearer(current)) {
          await _tokenStorage.clear();
        }
      } catch (_) {
        // The original 401 is the error the caller needs to see.
      }
    }
    handler.next(err);
  }

  String _bearer(String token) => 'Bearer $token';
}
