import 'package:dio/dio.dart';

import 'failure.dart';

/// Converts any error thrown by an API call into a [Failure].
Failure mapApiError(Object error) {
  if (error is Failure) return error;
  if (error is! DioException) return _unexpected;

  return switch (error.type) {
    DioExceptionType.connectionError => const Failure(
      FailureType.offline,
      'Could not connect. Check your internet connection and try again.',
    ),
    DioExceptionType.connectionTimeout ||
    DioExceptionType.sendTimeout ||
    DioExceptionType.receiveTimeout => const Failure(
      FailureType.timeout,
      'The connection is too slow right now. Please try again.',
    ),
    DioExceptionType.cancel => const Failure(
      FailureType.cancelled,
      'The request was cancelled.',
    ),
    DioExceptionType.badResponse => _fromStatus(error.response?.statusCode),
    _ => _unexpected,
  };
}

const _unexpected = Failure(
  FailureType.unexpected,
  'Something went wrong. Please try again.',
);

Failure _fromStatus(int? status) => switch (status) {
  401 => const Failure(FailureType.unauthorized, 'Please log in again.'),
  403 => const Failure(
    FailureType.forbidden,
    'You do not have access to this content.',
  ),
  404 => const Failure(
    FailureType.notFound,
    'This content could not be found.',
  ),
  429 => const Failure(
    FailureType.rateLimited,
    'Too many requests. Please wait a moment and try again.',
  ),
  final s? when s >= 400 && s < 500 => const Failure(
    FailureType.invalidRequest,
    'Please check your details and try again.',
  ),
  final s? when s >= 500 => const Failure(
    FailureType.server,
    'The service is having a problem. Please try again soon.',
  ),
  _ => _unexpected,
};
