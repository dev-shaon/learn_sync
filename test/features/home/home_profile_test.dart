import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_sync/app/app.dart';
import 'package:learn_sync/app/router.dart';
import 'package:learn_sync/app/routes.dart';
import 'package:learn_sync/core/storage/token_storage.dart';
import 'package:learn_sync/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:learn_sync/features/auth/data/models/user_profile.dart';

import '../../helpers/fake_auth_remote_datasource.dart';
import '../../helpers/fake_courses_remote_datasource.dart';
import '../../helpers/fake_profile_storage.dart';
import '../../helpers/fake_token_storage.dart';
import '../../helpers/test_overrides.dart';

void main() {
  testWidgets('home displays user profile details', (tester) async {
    final remote = FakeAuthRemoteDataSource()
      ..profile = UserProfile(
        id: 'u1',
        name: 'Ayesha',
        email: 'ayesha@example.com',
        role: 'student',
        isActive: true,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );

    final container = ProviderContainer.test(
      overrides: [
        ...testDeviceOverrides(),
        tokenStorageProvider.overrideWithValue(FakeTokenStorage('token-1')),
        authRemoteDataSourceProvider.overrideWithValue(remote),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const LearnSyncApp(),
      ),
    );
    container.read(routerProvider).go(AppRoutes.home);
    await tester.pumpAndSettle();

    expect(find.text('Hello, Ayesha'), findsOneWidget);
    expect(find.text('ayesha@example.com'), findsOneWidget);
    expect(find.text('student'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
  });

  testWidgets('home shows retry when profile fails to load', (tester) async {
    final remote = FakeAuthRemoteDataSource()
      ..profileError = DioException.connectionError(
        requestOptions: RequestOptions(),
        reason: 'offline',
      );

    final container = ProviderContainer.test(
      overrides: [
        ...testDeviceOverrides(),
        tokenStorageProvider.overrideWithValue(FakeTokenStorage('token-1')),
        authRemoteDataSourceProvider.overrideWithValue(remote),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const LearnSyncApp(),
      ),
    );
    container.read(routerProvider).go(AppRoutes.home);
    await tester.pumpAndSettle();

    expect(find.text('Hello, Student'), findsOneWidget);
    expect(find.byTooltip('Retry loading profile'), findsOneWidget);

    remote.profileError = null;
    await tester.tap(find.byTooltip('Retry loading profile'));
    await tester.pumpAndSettle();

    expect(find.text('Hello, Sample Student'), findsOneWidget);
    expect(find.text('student@example.com'), findsOneWidget);
  });

  testWidgets('home shows the stored profile offline', (tester) async {
    final remote = FakeAuthRemoteDataSource();
    final storage = FakeProfileStorage(remote.profile.toJson());
    remote.profileError = DioException.connectionError(
      requestOptions: RequestOptions(),
      reason: 'offline',
    );

    final container = ProviderContainer.test(
      overrides: [
        ...testDeviceOverrides(isConnected: false, profileStorage: storage),
        tokenStorageProvider.overrideWithValue(FakeTokenStorage('token-1')),
        authRemoteDataSourceProvider.overrideWithValue(remote),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const LearnSyncApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hello, Sample Student'), findsOneWidget);
    expect(find.byTooltip('Retry loading profile'), findsNothing);
  });

  testWidgets('home explains missing courses, then a retry works', (
    tester,
  ) async {
    final courses = FakeCoursesRemoteDataSource()
      ..error = DioException.connectionError(
        requestOptions: RequestOptions(),
        reason: 'offline',
      );
    final container = ProviderContainer.test(
      overrides: [
        ...testDeviceOverrides(coursesRemote: courses, storedCourses: const []),
        tokenStorageProvider.overrideWithValue(FakeTokenStorage('token-1')),
        authRemoteDataSourceProvider.overrideWithValue(
          FakeAuthRemoteDataSource(),
        ),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const LearnSyncApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not connect'), findsOneWidget);

    courses.error = null;
    await tester.ensureVisible(find.text('Try again'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Try again'), findsNothing);
    expect(find.text('Physics Fundamentals'), findsWidgets);
  });
}
