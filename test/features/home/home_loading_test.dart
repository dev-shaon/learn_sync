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
import 'package:learn_sync/features/home/presentation/widgets/home_shimmer.dart';

import '../../helpers/fake_auth_remote_datasource.dart';
import '../../helpers/fake_courses_remote_datasource.dart';
import '../../helpers/fake_token_storage.dart';
import '../../helpers/test_overrides.dart';

void main() {
  Future<void> openHome(WidgetTester tester, List<Course> stored) async {
    tester.view.physicalSize = const Size(320, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer.test(
      overrides: [
        ...testDeviceOverrides(
          coursesRemote: FakeCoursesRemoteDataSource()
            ..delay = const Duration(seconds: 3),
          storedCourses: stored,
        ),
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
    container.read(routerProvider).go(AppRoutes.home);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('the first load fills home with a shimmer', (tester) async {
    await openHome(tester, const []);
    expect(find.byType(HomeShimmer), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('My Courses'), findsNothing);

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.byType(HomeShimmer), findsNothing);
    expect(find.text('My Courses'), findsOneWidget);
  });

  testWidgets('stored courses show without a shimmer', (tester) async {
    await openHome(tester, sampleCourses);
    expect(find.byType(HomeShimmer), findsNothing);
    expect(find.text('Continue Learning'), findsOneWidget);
    // Lets the refresh in the background finish.
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });
}
