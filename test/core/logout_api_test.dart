import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_sync/core/network/auth_interceptor.dart';
import 'package:learn_sync/features/auth/data/datasources/auth_remote_datasource.dart';

import '../helpers/fake_token_storage.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.answer);

  final (int, String) Function(RequestOptions options) answer;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final (status, body) = answer(options);
    return ResponseBody.fromString(
      body,
      status,
      headers: {
        if (body.isNotEmpty)
          Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  const baseUrl = 'https://api.example.test/v1';
  const storage = FlutterSecureStorage();

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    FlutterSecureStorage.setMockInitialValues({'refresh_token': 'refresh-1'});
  });

  for (final status in [204, 500]) {
    test('status $status forgets the refresh token', () async {
      final adapter = _Adapter((_) => (status, ''));
      final dio = Dio(BaseOptions(baseUrl: baseUrl))
        ..httpClientAdapter = adapter;
      final logout = ApiAuthRemoteDataSource(dio, storage).logout();
      status == 204
          ? await logout
          : await expectLater(logout, throwsA(isA<DioException>()));
      expect(adapter.requests.single.method, 'POST');
      expect(adapter.requests.single.uri.path, '/v1/auth/logout');
      expect(await storage.read(key: 'refresh_token'), isNull);
    });
  }

  test('a refresh that ends after the logout does not log in again', () async {
    final token = FakeTokenStorage('old');
    final adapter = _Adapter((options) {
      if (options.path != '/auth/refresh') {
        return (
          401,
          jsonEncode({
            'error': {'code': 'TOKEN_EXPIRED'},
          }),
        );
      }
      token.token = null;
      return (
        200,
        jsonEncode({
          'data': {'accessToken': 'new', 'refreshToken': 'refresh-2'},
        }),
      );
    });
    final dio = Dio(BaseOptions(baseUrl: baseUrl))..httpClientAdapter = adapter;
    dio.interceptors.add(
      AuthInterceptor(
        baseUrl: baseUrl,
        tokenStorage: token,
        client: Dio(BaseOptions(baseUrl: baseUrl))..httpClientAdapter = adapter,
      ),
    );
    await expectLater(dio.get<Object?>('/items'), throwsA(isA<DioException>()));
    expect(adapter.requests, hasLength(2));
    expect(token.token, isNull);
    expect(await storage.read(key: 'refresh_token'), 'refresh-1');
  });
}
