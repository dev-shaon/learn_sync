import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_sync/core/error/api_error_mapper.dart';
import 'package:learn_sync/core/error/failure.dart';
import 'package:learn_sync/core/network/auth_interceptor.dart';
import 'package:learn_sync/core/network/dio_client.dart';
import 'package:learn_sync/core/network/retry_interceptor.dart';

import '../helpers/fake_token_storage.dart';

/// Answers requests in memory, so these tests never use the network.
class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.statuses, {this.onFetch});

  /// Status per request; the last one repeats. Null means no connection.
  final List<int?> statuses;
  final void Function()? onFetch;
  final requests = <RequestOptions>[];
  final authHeaders = <Object?>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    onFetch?.call();
    final status = statuses[requests.length.clamp(0, statuses.length - 1)];
    requests.add(options);
    authHeaders.add(options.headers['Authorization']);
    if (status == null) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'offline',
      );
    }
    return ResponseBody.fromString(
      '{}',
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Dio buildDio(FakeAdapter adapter, FakeTokenStorage storage) {
  const baseUrl = 'https://api.example.test/v1';
  final dio = createDio(baseUrl: baseUrl, tokenStorage: storage)
    ..httpClientAdapter = adapter;
  // Requests repeated after a 401 must use the fake adapter too.
  final authIndex = dio.interceptors.indexWhere((i) => i is AuthInterceptor);
  dio.interceptors[authIndex] = AuthInterceptor(
    baseUrl: baseUrl,
    tokenStorage: storage,
    client: Dio(BaseOptions(baseUrl: baseUrl))..httpClientAdapter = adapter,
  );
  final index = dio.interceptors.indexWhere((i) => i is RetryInterceptor);
  dio.interceptors[index] = RetryInterceptor(dio, baseDelay: Duration.zero);
  return dio;
}

Future<Failure> failureOf(Future<Object?> request) async {
  try {
    await request;
  } catch (error) {
    return mapApiError(error);
  }
  throw TestFailure('Expected the request to fail');
}

void main() {
  test('refuses to start without a base URL', () {
    expect(
      () => createDio(baseUrl: '', tokenStorage: FakeTokenStorage(null)),
      throwsStateError,
    );
  });

  test('sends the token to the API but not to other hosts', () async {
    final adapter = FakeAdapter([200]);
    final dio = buildDio(adapter, FakeTokenStorage('abc'));
    await dio.get<Object?>('/items');
    await dio.get<Object?>('https://cdn.example.test/video.mp4');

    expect(
      adapter.requests.first.uri.toString(),
      'https://api.example.test/v1/items',
    );
    expect(adapter.authHeaders, ['Bearer abc', null]);
  });

  test('a rejected token is removed', () async {
    final storage = FakeTokenStorage('old');
    final failure = await failureOf(
      buildDio(FakeAdapter([401]), storage).get<Object?>('/items'),
    );
    expect(failure.type, FailureType.unauthorized);
    expect(storage.token, isNull);
  });

  test('a late 401 keeps the token from a newer login', () async {
    final storage = FakeTokenStorage('old');
    final adapter = FakeAdapter([401], onFetch: () => storage.token = 'new');
    await failureOf(buildDio(adapter, storage).get<Object?>('/items'));
    expect(storage.token, 'new');
  });

  test('GET recovers from temporary failures', () async {
    final adapter = FakeAdapter([null, 503, 200]);
    final response = await buildDio(
      adapter,
      FakeTokenStorage(null),
    ).get<Object?>('/items');
    expect(response.statusCode, 200);
    expect(adapter.requests, hasLength(3));
  });

  test('GET stops after two retries', () async {
    final adapter = FakeAdapter([null]);
    final failure = await failureOf(
      buildDio(adapter, FakeTokenStorage(null)).get<Object?>('/items'),
    );
    expect(failure.type, FailureType.offline);
    expect(failure.canRetry, isTrue);
    expect(adapter.requests, hasLength(3));
  });

  test('POST is never repeated', () async {
    final adapter = FakeAdapter([503]);
    final failure = await failureOf(
      buildDio(adapter, FakeTokenStorage(null)).post<Object?>('/items'),
    );
    expect(failure.type, FailureType.server);
    expect(adapter.requests, hasLength(1));
  });

  for (final (status, type) in [
    (403, FailureType.forbidden),
    (404, FailureType.notFound),
    (422, FailureType.invalidRequest),
    (429, FailureType.rateLimited),
    (500, FailureType.server),
  ]) {
    test('status $status becomes ${type.name}', () async {
      final failure = await failureOf(
        buildDio(
          FakeAdapter([status]),
          FakeTokenStorage(null),
        ).get<Object?>('/items'),
      );
      expect(failure.type, type);
    });
  }
}
