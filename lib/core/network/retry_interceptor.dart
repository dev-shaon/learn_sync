import 'package:dio/dio.dart';

/// Retries GET requests that fail because of a weak connection or a briefly
/// unavailable server. Other methods are never repeated, since the server may
/// already have processed them.
class RetryInterceptor extends Interceptor {
  RetryInterceptor(
    this._dio, {
    this.maxRetries = 2,
    this.baseDelay = const Duration(seconds: 1),
  });

  static const _attemptKey = 'retry_attempt';

  final Dio _dio;
  final int maxRetries;
  final Duration baseDelay;

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;
    final attempt = options.extra[_attemptKey] as int? ?? 0;
    if (options.method != 'GET' ||
        attempt >= maxRetries ||
        !_isTemporary(err)) {
      return handler.next(err);
    }

    await Future<void>.delayed(baseDelay * (1 << attempt));
    options.extra[_attemptKey] = attempt + 1;
    try {
      handler.resolve(await _dio.fetch<dynamic>(options));
    } on DioException catch (error) {
      handler.next(error);
    }
  }

  bool _isTemporary(DioException err) => switch (err.type) {
    DioExceptionType.connectionError ||
    DioExceptionType.connectionTimeout ||
    DioExceptionType.receiveTimeout => true,
    DioExceptionType.badResponse => const {
      502,
      503,
      504,
    }.contains(err.response?.statusCode),
    _ => false,
  };
}
