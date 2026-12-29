import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_sync/core/network/connectivity_service.dart';
import 'package:learn_sync/features/courses/domain/entities/lesson.dart';
import 'package:learn_sync/features/downloads/data/repositories/downloads_repository_impl.dart';
import 'package:learn_sync/features/player/data/datasources/playback_remote_datasource.dart';
import 'package:learn_sync/features/player/data/models/playback_model.dart';
import 'package:learn_sync/features/player/presentation/widgets/lesson_player.dart';

import '../../helpers/fake_downloads_repository.dart';
import '../../helpers/fake_player.dart';

void main() {
  late FakePlayer player;
  late FakeDownloadsRepository downloads;
  late StreamController<bool> connection;
  late List<Duration> saved;

  setUp(() {
    player = FakePlayer();
    downloads = FakeDownloadsRepository();
    connection = StreamController<bool>();
    // Not awaited: closing never finishes when no test listened.
    addTearDown(() {
      connection.close();
    });
    saved = [];
  });

  Future<void> pumpPlayer(
    WidgetTester tester, {
    Duration lastPosition = const Duration(minutes: 5),
    double textScale = 1,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          downloadsRepositoryProvider.overrideWithValue(downloads),
          playbackRemoteDataSourceProvider.overrideWithValue(player),
          videoControllerFactoryProvider.overrideWithValue(player.create),
          isConnectedProvider.overrideWith((ref) => connection.stream),
        ],
        child: MaterialApp(
          home: MediaQuery.withClampedTextScaling(
            minScaleFactor: textScale,
            child: Scaffold(
              body: LessonPlayer(
                lesson: Lesson(
                  id: 'l1',
                  title: 'Lesson',
                  duration: const Duration(minutes: 30),
                  sizeMb: 0,
                  lastPosition: lastPosition,
                ),
                onPositionChanged: saved.add,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  final offline = DioException.connectionError(
    requestOptions: RequestOptions(),
    reason: 'offline',
  );

  test('reads the playback response', () {
    final playback = PlaybackModel.fromJson({
      'lessonId': 'l1',
      'kind': 'video',
      'mimeType': 'video/mp4',
      'sizeBytes': 94371476,
      'durationSeconds': 1950,
      'url': 'https://media.example.test/stream?token=x',
      'urlExpiresAt': '2026-12-29T10:21:47.000Z',
      'hlsUrl': null,
      'resumeAtSeconds': 12,
    });
    expect(playback.hlsUrl, isNull);
    expect(playback.resumeAt, const Duration(seconds: 12));
    expect(playback.urlExpiresAt, DateTime.utc(2026, 12, 29, 10, 21, 47));
  });

  testWidgets('starts where the student stopped on this device', (
    tester,
  ) async {
    player.resumeAt = const Duration(minutes: 9);
    await pumpPlayer(tester);
    expect(find.text('5:00'), findsOneWidget);
    expect(player.current.url.path, endsWith('.m3u8'));
  });

  testWidgets('uses the server position for a lesson new to this device', (
    tester,
  ) async {
    player.resumeAt = const Duration(minutes: 9);
    await pumpPlayer(tester, lastPosition: Duration.zero);
    expect(find.text('9:00'), findsOneWidget);
  });

  testWidgets('falls back to the whole file', (tester) async {
    player.hlsFails = true;
    await pumpPlayer(tester);
    expect(player.current.url.path, endsWith('.mp4'));
    expect(player.controllers.first.isDisposed, isTrue);
    expect(find.byTooltip('Play'), findsOneWidget);
  });

  testWidgets('saves while playing, on pause and on leaving', (tester) async {
    await pumpPlayer(tester);
    await tester.tap(find.byTooltip('Play'));
    player.current.playTo(const Duration(minutes: 5, seconds: 2));
    expect(saved, isEmpty);
    player.current.playTo(const Duration(minutes: 5, seconds: 6));
    expect(saved, [const Duration(minutes: 5, seconds: 6)]);

    player.current.playTo(const Duration(minutes: 5, seconds: 7));
    await tester.pump();
    await tester.tap(find.byTooltip('Pause'));
    expect(saved.last, const Duration(minutes: 5, seconds: 7));

    player.current.playTo(const Duration(minutes: 5, seconds: 8));
    await tester.pumpWidget(const SizedBox());
    expect(saved.last, const Duration(minutes: 5, seconds: 8));
    expect(player.current.isDisposed, isTrue);
  });

  testWidgets('a lost connection keeps the position and can be retried', (
    tester,
  ) async {
    await pumpPlayer(tester);
    await tester.tap(find.byTooltip('Play'));
    player.current.playTo(const Duration(minutes: 7));
    player.current.fail();
    await tester.pumpAndSettle();
    expect(find.textContaining('The video stopped'), findsOneWidget);
    expect(find.text('7:00'), findsOneWidget);
    expect(saved.last, const Duration(minutes: 7));

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(player.requests, 2);
    expect(player.current.value.position, const Duration(minutes: 7));
    expect(find.byTooltip('Pause'), findsOneWidget);
  });

  testWidgets('offline shows why, then loads when the connection returns', (
    tester,
  ) async {
    player.error = offline;
    connection.add(false);
    await pumpPlayer(tester);
    expect(find.textContaining('Could not connect'), findsOneWidget);
    expect(find.text('5:00'), findsOneWidget);

    player.error = null;
    connection.add(true);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Play'), findsOneWidget);
  });

  testWidgets('an expired link is renewed once without asking', (tester) async {
    player.urlExpiresAt = DateTime.utc(2020);
    await pumpPlayer(tester);
    await tester.tap(find.byTooltip('Play'));
    player.current.playTo(const Duration(minutes: 7));
    player.current.fail();
    await tester.pumpAndSettle();
    expect(player.requests, 2);
    expect(player.current.value.position, const Duration(minutes: 7));
    expect(find.byTooltip('Pause'), findsOneWidget);

    player.current.fail();
    await tester.pumpAndSettle();
    expect(player.requests, 2);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('the controls hide while playing and return on a tap', (
    tester,
  ) async {
    double opacity() =>
        tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity;

    await pumpPlayer(tester);
    await tester.pump(const Duration(seconds: 4));
    expect(opacity(), 1, reason: 'the video is paused');

    await tester.tap(find.byTooltip('Play'));
    await tester.pump(const Duration(seconds: 2));
    expect(opacity(), 1);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(opacity(), 0);

    // The first tap only shows them and does not pause.
    final center = tester.getCenter(find.byType(AnimatedOpacity));
    await tester.tapAt(center);
    await tester.pumpAndSettle();
    expect(opacity(), 1);
    expect(player.current.value.isPlaying, isTrue);

    await tester.tapAt(center);
    await tester.pump(const Duration(seconds: 4));
    expect(player.current.value.isPlaying, isFalse);
    expect(opacity(), 1);
  });

  testWidgets('the error fits a small phone with large text', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(320, 568);
    addTearDown(tester.view.reset);
    player.error = offline;
    await pumpPlayer(tester, textScale: 1.6);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a downloaded lesson plays without internet', (tester) async {
    downloads.video = File('l1.mp4').absolute;
    player.error = Exception('offline');
    await pumpPlayer(tester);
    await tester.pumpAndSettle();
    expect(player.requests, 0);
    expect(player.current.url.isScheme('file'), isTrue);
    expect(player.current.value.position, const Duration(minutes: 5));
    expect(find.byTooltip('Play'), findsOneWidget);
  });

  testWidgets('a broken download falls back to the online video', (
    tester,
  ) async {
    downloads.video = File('l1.mp4').absolute;
    player.fileFails = true;
    await pumpPlayer(tester);
    await tester.pumpAndSettle();
    expect(player.controllers.first.isDisposed, isTrue);
    expect(player.current.url.isScheme('https'), isTrue);
    expect(find.byTooltip('Play'), findsOneWidget);
  });
}
