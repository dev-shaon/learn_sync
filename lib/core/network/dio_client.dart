import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/api_endpoints.dart';
import '../storage/token_storage.dart';
import 'auth_interceptor.dart';
import 'retry_interceptor.dart';

Dio createDio({required String baseUrl, required TokenStorage tokenStorage}) {
  if (baseUrl.isEmpty) {
    throw StateError('Set ApiEndpoints.baseUrl before using the API.');
  }

  final dio = Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 15),
      sendTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
      headers: {Headers.acceptHeader: Headers.jsonContentType},
    ),
  );
  dio.interceptors.addAll([
    AuthInterceptor(baseUrl: baseUrl, tokenStorage: tokenStorage),
    RetryInterceptor(dio),
    // Headers and bodies stay out of the log: they hold tokens and passwords.
    if (kDebugMode)
      LogInterceptor(
        requestHeader: false,
        responseHeader: false,
        logPrint: (line) => debugPrint('$line'),
      ),
  ]);
  return dio;
}

final dioProvider = Provider<Dio>((ref) {
  final dio = createDio(
    baseUrl: ApiEndpoints.baseUrl,
    tokenStorage: ref.watch(tokenStorageProvider),
  );
  ref.onDispose(dio.close);
  return dio;
});
