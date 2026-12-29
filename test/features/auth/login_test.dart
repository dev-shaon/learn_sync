import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_sync/app/app.dart';
import 'package:learn_sync/core/storage/token_storage.dart';
import 'package:learn_sync/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:learn_sync/features/auth/data/repositories/auth_repository_impl.dart';

import '../../helpers/fake_auth_remote_datasource.dart';
import '../../helpers/fake_profile_storage.dart';
import '../../helpers/fake_token_storage.dart';
import '../../helpers/test_overrides.dart';

DioException httpError(int status) {
  final options = RequestOptions();
  return DioException.badResponse(
    statusCode: status,
    requestOptions: options,
    response: Response(requestOptions: options, statusCode: status),
  );
}

void main() {
  late FakeAuthRemoteDataSource remote;
  late FakeTokenStorage storage;

  Future<void> submitLogin(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...testDeviceOverrides(),
          authRemoteDataSourceProvider.overrideWithValue(remote),
          tokenStorageProvider.overrideWithValue(storage),
        ],
        child: const LearnSyncApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, ' a@b.c ');
    await tester.enterText(find.byType(TextFormField).last, ' secret ');
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
  }

  setUp(() {
    remote = FakeAuthRemoteDataSource();
    storage = FakeTokenStorage();
  });

  testWidgets('success stores the token and opens home', (tester) async {
    await submitLogin(tester);
    expect(remote.calls, [('a@b.c', ' secret ')]);
    expect(storage.token, 'token-1');
    expect(find.textContaining('Hello, '), findsOneWidget);
  });

  testWidgets('wrong password stays on login, then a retry works', (
    tester,
  ) async {
    remote.error = httpError(401);
    await submitLogin(tester);
    expect(find.text('Incorrect email or password.'), findsOneWidget);
    expect(storage.token, isNull);

    remote.error = null;
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Hello, '), findsOneWidget);
  });

  test('a login forgets the previous student', () async {
    final profile = FakeProfileStorage(remote.profile.toJson());
    final container = ProviderContainer.test(
      overrides: [
        ...testDeviceOverrides(profileStorage: profile),
        authRemoteDataSourceProvider.overrideWithValue(remote),
        tokenStorageProvider.overrideWithValue(storage),
      ],
    );
    await container
        .read(authRepositoryProvider)
        .login(email: 'a@b.c', password: 'secret');
    expect(profile.profile, isNull);
  });

  for (final (name, error, message) in [
    (
      'offline',
      DioException.connectionError(
        requestOptions: RequestOptions(),
        reason: 'offline',
      ),
      'Could not connect',
    ),
    ('server error', httpError(500), 'The service is having a problem'),
    ('unreadable response', const FormatException(), 'Something went wrong'),
  ]) {
    testWidgets('$name shows a message', (tester) async {
      remote.error = error;
      await submitLogin(tester);
      expect(find.textContaining(message), findsOneWidget);
      expect(find.text('Log in'), findsOneWidget);
    });
  }
}
