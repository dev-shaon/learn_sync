import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_sync/app/app.dart';
import 'package:learn_sync/app/router.dart';
import 'package:learn_sync/app/routes.dart';
import 'package:learn_sync/core/storage/token_storage.dart';
import 'package:learn_sync/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:learn_sync/features/courses/data/sample/sample_data.dart';
import 'package:learn_sync/features/courses/domain/entities/course.dart';

import '../../helpers/fake_auth_remote_datasource.dart';
import '../../helpers/fake_courses_remote_datasource.dart';
import '../../helpers/fake_token_storage.dart';
import '../../helpers/test_overrides.dart';

void main() {
  late FakeCoursesRemoteDataSource remote;

  setUp(() {
    remote = FakeCoursesRemoteDataSource()
      ..error = DioException.connectionError(
        requestOptions: RequestOptions(),
        reason: 'offline',
      );
  });

  Future<void> openCourses(WidgetTester tester, List<Course> stored) async {
    final container = ProviderContainer.test(
      overrides: [
        ...testDeviceOverrides(coursesRemote: remote, storedCourses: stored),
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
    container.read(routerProvider).go(AppRoutes.courses);
    await tester.pumpAndSettle();
  }

  testWidgets('first launch offline explains the problem, then a retry works', (
    tester,
  ) async {
    await openCourses(tester, const []);
    expect(find.text('Could not load courses'), findsOneWidget);
    expect(find.textContaining('Could not connect'), findsOneWidget);
    expect(find.text('No courses yet'), findsNothing);

    remote.error = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Physics Fundamentals'), findsOneWidget);
  });

  testWidgets('first launch offline recovers by pulling to refresh', (
    tester,
  ) async {
    await openCourses(tester, const []);
    remote.error = null;
    await tester.fling(
      find.text('Could not load courses'),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();
    expect(find.text('Physics Fundamentals'), findsOneWidget);
  });

  testWidgets('stored courses open offline and a failed refresh says so', (
    tester,
  ) async {
    await openCourses(tester, sampleCourses);
    expect(find.text('Physics Fundamentals'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);

    await tester.fling(
      find.text('Physics Fundamentals'),
      const Offset(0, 400),
      1000,
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Could not connect'), findsOneWidget);
    expect(find.text('Physics Fundamentals'), findsOneWidget);
  });

  testWidgets('missing lessons explain the problem, then a retry works', (
    tester,
  ) async {
    remote
      ..error = null
      ..lessonErrors['physics'] = DioException.connectionError(
        requestOptions: RequestOptions(),
        reason: 'offline',
      );
    await openCourses(tester, const []);
    await tester.tap(find.text('Physics Fundamentals'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Try again'),
      150,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.textContaining('Could not connect'), findsOneWidget);

    remote.lessonErrors.clear();
    await tester.ensureVisible(find.text('Try again'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Introduction to motion'),
      150,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Introduction to motion'), findsOneWidget);
  });
}
