import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_sync/app/app.dart';
import 'package:learn_sync/app/router.dart';
import 'package:learn_sync/app/routes.dart';
import 'package:learn_sync/core/error/failure.dart';
import 'package:learn_sync/core/storage/token_storage.dart';
import 'package:learn_sync/features/auth/data/datasources/auth_remote_datasource.dart';

import 'helpers/fake_auth_remote_datasource.dart';
import 'helpers/fake_courses_remote_datasource.dart';
import 'helpers/fake_downloads_repository.dart';
import 'helpers/fake_token_storage.dart';
import 'helpers/test_overrides.dart';

Future<void> pumpApp(
  WidgetTester tester, {
  String? at,
  Size size = const Size(360, 690),
  double textScale = 1,
  FakeCoursesRemoteDataSource? coursesRemote,
  FakeDownloadsRepository? downloads,
  bool isConnected = true,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);

  final container = ProviderContainer.test(
    overrides: [
      ...testDeviceOverrides(
        coursesRemote: coursesRemote,
        downloads: downloads,
        isConnected: isConnected,
      ),
      // Screens other than login need a signed-in student.
      tokenStorageProvider.overrideWithValue(
        FakeTokenStorage(at == null ? null : 'token-1'),
      ),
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
  if (at != null) container.read(routerProvider).go(at);
  await tester.pumpAndSettle();
}

Future<void> scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    150,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('login validates, then opens home', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'a@b.c');
    await tester.enterText(find.byType(TextFormField).last, 'secret');
    await tester.tap(find.text('Log in'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.textContaining('Hello, '), findsOneWidget);
  });

  testWidgets('home links to the lesson, downloads and courses', (
    tester,
  ) async {
    await pumpApp(tester, at: AppRoutes.home);
    await scrollTo(tester, find.text('Resume lesson'));
    await tester.tap(find.text('Resume lesson'));
    await tester.pumpAndSettle();
    expect(find.text('7:20'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await scrollTo(tester, find.text('Downloaded Videos'));
    await tester.tap(find.text('Downloaded Videos'));
    await tester.pumpAndSettle();
    expect(find.text('Introduction to motion'), findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.text('See all'));
    await tester.tap(find.text('See all'));
    await tester.pumpAndSettle();
    expect(find.text('Search courses'), findsOneWidget);
  });

  testWidgets('course search filters, clears and opens details', (
    tester,
  ) async {
    await pumpApp(tester, at: AppRoutes.courses);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No matching courses'), findsOneWidget);
    await tester.tap(find.text('Clear search'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'math');
    await tester.pumpAndSettle();
    expect(find.text('Physics Fundamentals'), findsNothing);
    await tester.tap(find.text('Higher Mathematics'));
    await tester.pumpAndSettle();
    expect(find.text('Course Details'), findsOneWidget);
  });

  testWidgets('lesson can be downloaded, cancelled and deleted', (
    tester,
  ) async {
    await pumpApp(
      tester,
      at: AppRoutes.course('physics'),
      size: const Size(400, 1600),
    );
    expect(find.text('Downloading 45%'), findsOneWidget);
    await tester.tap(
      find.byTooltip('Cancel download of Work, energy and power'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Download Work, energy and power'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byTooltip('Delete download of Work, energy and power'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Download Work, energy and power'), findsOneWidget);
  });

  testWidgets('a failed download is explained', (tester) async {
    final downloads = FakeDownloadsRepository()
      ..error = const Failure(FailureType.forbidden, 'No access.');
    await pumpApp(
      tester,
      at: AppRoutes.course('physics'),
      size: const Size(400, 1600),
      downloads: downloads,
    );
    expect(downloads.resumes, 1);
    await tester.tap(find.byIcon(Icons.download_outlined).first);
    await tester.pumpAndSettle();
    expect(find.textContaining('was not downloaded. No access.'), findsOne);
  });

  testWidgets('an unfinished download waits for internet', (tester) async {
    final downloads = FakeDownloadsRepository();
    await pumpApp(
      tester,
      at: AppRoutes.course('physics'),
      size: const Size(400, 1600),
      downloads: downloads,
      isConnected: false,
    );
    expect(find.text('Waiting for internet • 45%'), findsOneWidget);
    expect(downloads.resumes, 0);
  });

  testWidgets('a reading lesson shows its text', (tester) async {
    final remote = FakeCoursesRemoteDataSource();
    final lessons = remote.lessons['physics']!;
    lessons[0] = apiLesson(
      lessons[0].id,
      courseId: 'physics',
      title: 'Reading',
      type: 'article',
      content: 'Motion is a change of place.',
    );
    await pumpApp(
      tester,
      at: AppRoutes.course('physics'),
      size: const Size(400, 1600),
      coursesRemote: remote,
    );
    expect(find.byTooltip('Download Reading'), findsNothing);
    await tester.tap(find.text('Reading').first);
    await tester.pumpAndSettle();
    expect(find.text('Motion is a change of place.'), findsOneWidget);
    expect(find.byType(Slider), findsNothing);
    // The sample lesson is already completed.
    await tester.tap(find.text('Completed'));
    await tester.pumpAndSettle();
    expect(find.text('Mark as completed'), findsOneWidget);
  });

  testWidgets('player controls keep position and completion', (tester) async {
    await pumpApp(tester, at: AppRoutes.home);
    await scrollTo(tester, find.text('Resume lesson'));
    await tester.tap(find.text('Resume lesson'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Play'));
    await tester.tap(find.byTooltip('Forward 10 seconds'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Pause'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Resume lesson'));
    await tester.pumpAndSettle();
    expect(find.text('7:30'), findsOneWidget);
    await tester.tap(find.text('Mark as completed'));
    await tester.pumpAndSettle();
    expect(find.text('Completed'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('60%'), findsWidgets);
  });

  testWidgets('deleting asks first and ends in the empty state', (
    tester,
  ) async {
    await pumpApp(tester, at: AppRoutes.downloads);
    await tester.tap(find.byIcon(Icons.delete_outline).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.delete_outline), findsNWidgets(2));

    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byIcon(Icons.delete_outline).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
    }
    expect(find.text('No downloaded videos'), findsOneWidget);
  });

  // An overflow is reported as an exception and fails these tests.
  for (final (name, size, scale) in [
    ('small phone with large text', const Size(320, 568), 1.6),
    ('landscape phone', const Size(690, 360), 1.0),
    ('tablet', const Size(1024, 1366), 1.0),
  ]) {
    testWidgets('screens fit on a $name', (tester) async {
      for (final route in [
        AppRoutes.home,
        AppRoutes.courses,
        AppRoutes.downloads,
        AppRoutes.course('physics'),
        AppRoutes.lesson('physics', 'physics-3'),
        AppRoutes.course('missing'),
      ]) {
        await pumpApp(tester, at: route, size: size, textScale: scale);
        expect(tester.takeException(), isNull, reason: route);
        await tester.pumpWidget(const SizedBox());
      }
    });
  }
}
