import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show TableOrViewStatements;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_sync/app/app.dart';
import 'package:learn_sync/core/database/app_database.dart';
import 'package:learn_sync/core/storage/token_storage.dart';
import 'package:learn_sync/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:learn_sync/features/auth/data/repositories/auth_repository_impl.dart';

import '../../helpers/fake_auth_remote_datasource.dart';
import '../../helpers/fake_downloads_repository.dart';
import '../../helpers/fake_profile_storage.dart';
import '../../helpers/fake_sync_service.dart';
import '../../helpers/fake_token_storage.dart';
import '../../helpers/test_overrides.dart';

void main() {
  late AppDatabase db;
  late FakeAuthRemoteDataSource remote;
  late FakeTokenStorage token;
  late FakeProfileStorage profile;
  late FakeDownloadsRepository downloads;
  late FakeSyncService sync;

  ProviderContainer createContainer() => ProviderContainer.test(
    overrides: [
      ...testDeviceOverrides(
        database: db,
        profileStorage: profile,
        downloads: downloads,
        sync: sync,
      ),
      authRemoteDataSourceProvider.overrideWithValue(remote),
      tokenStorageProvider.overrideWithValue(token),
    ],
  );

  setUp(() {
    db = createTestDatabase();
    addTearDown(db.close);
    remote = FakeAuthRemoteDataSource();
    token = FakeTokenStorage('token-1');
    profile = FakeProfileStorage();
    downloads = FakeDownloadsRepository(db);
    sync = FakeSyncService();
  });

  Future<void> openProfile(WidgetTester tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: createContainer(),
        child: const LearnSyncApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hello, Sample Student'));
    await tester.pumpAndSettle();
  }

  Future<void> logOut(WidgetTester tester) async {
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yes, log out'));
    await tester.pumpAndSettle();
  }

  testWidgets('home opens the profile, and logout can be cancelled', (
    tester,
  ) async {
    await openProfile(tester);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('student@example.com'), findsOneWidget);
    expect(find.text('Jan 1, 2026'), findsOneWidget);

    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(token.token, 'token-1');
    expect(remote.logouts, 0);
  });

  testWidgets('logout opens login, and a new login loads home again', (
    tester,
  ) async {
    await openProfile(tester);
    await logOut(tester);
    expect(find.text('Password'), findsOneWidget);
    expect(token.token, isNull);
    expect(remote.logouts, 1);
    expect(downloads.pauses, 1);
    expect(sync.finishes, 1);

    final resumes = downloads.resumes;
    final syncs = sync.syncs;
    await tester.enterText(
      find.byType(TextFormField).first,
      'Student@example.com',
    );
    await tester.enterText(find.byType(TextFormField).last, 'secret');
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    expect(find.text('Hello, Sample Student'), findsOneWidget);
    expect(downloads.resumes, resumes + 1);
    expect(sync.syncs, syncs + 1);
  });

  testWidgets('logout works without internet', (tester) async {
    remote.logoutError = DioException.connectionError(
      requestOptions: RequestOptions(),
      reason: 'offline',
    );
    await openProfile(tester);
    await logOut(tester);
    expect(find.text('Password'), findsOneWidget);
    expect(token.token, isNull);
  });

  testWidgets('profile fits on a small phone with large text', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await openProfile(tester);
    expect(find.text('Log out'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (name, email, isKept) in [
    ('the same student keeps', 'STUDENT@example.com', true),
    ('another student does not see', 'other@example.com', false),
  ]) {
    test('$name the data on this device', () async {
      profile.profile = remote.profile.toJson();
      await db
          .into(db.courses)
          .insert(
            CoursesCompanion.insert(
              id: 'c1',
              title: 'Course',
              description: '',
              sortOrder: 0,
            ),
          );
      await db
          .into(db.lessons)
          .insert(
            LessonsCompanion.insert(
              id: 'l1',
              courseId: 'c1',
              title: 'Lesson',
              durationSeconds: 60,
              sizeMb: 0,
              sortOrder: 0,
            ),
          );
      await db
          .into(db.lessonProgress)
          .insert(
            LessonProgressCompanion.insert(
              lessonId: 'l1',
              updatedAt: DateTime(2026),
            ),
          );
      await downloads.download('l1');

      await createContainer()
          .read(authRepositoryProvider)
          .login(email: email, password: 'secret');
      final count = isKept ? 1 : 0;
      expect(await db.courses.count().getSingle(), count);
      expect(await db.lessonProgress.count().getSingle(), count);
      expect(await db.downloads.count().getSingle(), count);
      expect(profile.profile == null, !isKept);
      expect(token.token, 'token-1');
    });
  }
}
