import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_sync/core/database/app_database.dart';
import 'package:learn_sync/core/error/failure.dart';
import 'package:learn_sync/features/downloads/data/datasources/media_downloader.dart';
import 'package:learn_sync/features/downloads/data/repositories/downloads_repository_impl.dart';
import 'package:learn_sync/features/player/data/datasources/playback_remote_datasource.dart';
import 'package:learn_sync/features/player/data/models/playback_model.dart';

import '../../helpers/test_overrides.dart';

/// These tests use a real server and real files; only the API is fake.
void main() {
  late AppDatabase db;
  late Directory directory;
  late _MediaServer server;
  late _Playback playback;
  late DownloadsRepositoryImpl repository;

  DownloadsRepositoryImpl createRepository({
    Duration retryDelay = const Duration(milliseconds: 10),
  }) => DownloadsRepositoryImpl(
    db,
    playback,
    HttpMediaDownloader(Dio()),
    getDirectory: () async => directory,
    retryDelay: retryDelay,
  );

  File file(String name) => File('${directory.path}/$name');

  Future<DownloadRow?> row([String id = 'l1']) => (db.select(
    db.downloads,
  )..where((d) => d.lessonId.equals(id))).getSingleOrNull();

  Future<void> addRow(String id, {required bool isComplete}) => db
      .into(db.downloads)
      .insert(DownloadsCompanion.insert(lessonId: id, isComplete: isComplete));

  Future<void> until(FutureOr<bool> Function() condition) async {
    while (!await condition()) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  setUp(() async {
    db = createTestDatabase();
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
    for (final (index, id) in ['l1', 'l2'].indexed) {
      await db
          .into(db.lessons)
          .insert(
            LessonsCompanion.insert(
              id: id,
              courseId: 'c1',
              title: id,
              durationSeconds: 60,
              sizeMb: 0,
              sortOrder: index,
            ),
          );
    }
    directory = await Directory.systemTemp.createTemp('learn_sync_test');
    server = await _MediaServer.start();
    playback = _Playback(server);
    repository = createRepository();
    addTearDown(() async {
      await repository.pause();
      await server.close();
      await db.close();
      await directory.delete(recursive: true);
    });
  });

  test('stores the whole video for offline use', () async {
    await repository.download('l1');
    final video = await repository.downloadedVideo('l1');
    expect(await video!.readAsBytes(), server.video);
    expect((await row())!.isComplete, isTrue);
    expect(file('l1.mp4.part').existsSync(), isFalse);

    await repository.download('l1');
    expect(server.ranges, hasLength(1));
  });

  test('continues after a lost connection', () async {
    server.dropAfter = 400000;
    await repository.download('l1');
    expect(await file('l1.mp4').readAsBytes(), server.video);
    expect(server.ranges, hasLength(2));
    expect(server.ranges.first, isNull);
    expect(server.ranges.last, matches(r'^bytes=[1-9]\d*-$'));
  });

  test('continues after a restart', () async {
    await file('l1.mp4.part').writeAsBytes(server.video.sublist(0, 1000));
    await addRow('l1', isComplete: false);
    await repository.resume();
    await until(() async => (await row())!.isComplete);
    expect(server.ranges, ['bytes=1000-']);
    expect(await file('l1.mp4').readAsBytes(), server.video);
  });

  test('starts again when the server cannot continue', () async {
    server.supportsRange = false;
    await addRow('l1', isComplete: false);
    await file('l1.mp4.part').writeAsBytes(Uint8List(1000));
    await repository.download('l1');
    expect(await file('l1.mp4').readAsBytes(), server.video);
  });

  test('starts again when the received part is too long', () async {
    await addRow('l1', isComplete: false);
    await file('l1.mp4.part').writeAsBytes(Uint8List(server.video.length + 10));
    await repository.download('l1');
    expect(await file('l1.mp4').readAsBytes(), server.video);
  });

  test('waits while offline and continues when it is back', () async {
    repository = createRepository(retryDelay: const Duration(hours: 1));
    playback.error = DioException.connectionError(
      requestOptions: RequestOptions(),
      reason: 'offline',
    );
    final done = repository.download('l1');
    await until(() => playback.requests == 1);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect((await row())!.isComplete, isFalse);

    playback.error = null;
    await repository.resume();
    await done;
    expect((await row())!.isComplete, isTrue);
  });

  test('reports an error that waiting cannot fix', () async {
    server.status = HttpStatus.forbidden;
    await expectLater(
      repository.download('l1'),
      throwsA(
        isA<Failure>().having((f) => f.type, 'type', FailureType.forbidden),
      ),
    );
    expect(await row(), isNull);

    // The next lesson is not held up by it.
    server.status = null;
    await repository.download('l2');
    expect((await row('l2'))!.isComplete, isTrue);
  });

  test('cancelling stops the transfer and removes the file', () async {
    server.pauseAfter = 400000;
    final first = repository.download('l1');
    final second = repository.download('l2');
    await until(() async => ((await row())?.progress ?? 0) > 0);
    expect((await row('l2'))!.isComplete, isFalse);
    expect(playback.requests, 1);

    server.pauseAfter = null;
    await repository.remove('l1');
    await first;
    expect(await row(), isNull);
    await second;
    expect(directory.listSync(), hasLength(1));
    expect(await file('l2.mp4').readAsBytes(), server.video);
  });

  test('a waiting download can be cancelled', () async {
    server.pauseAfter = 400000;
    repository.download('l1').ignore();
    final second = repository.download('l2');
    await until(() async => await row('l2') != null);
    await repository.remove('l2');
    await second;
    expect(await row('l2'), isNull);
    await repository.remove('l1');
  });

  test('deletes a finished download', () async {
    await repository.download('l1');
    await repository.remove('l1');
    expect(await row(), isNull);
    expect(await repository.downloadedVideo('l1'), isNull);
    expect(directory.listSync(), isEmpty);
  });

  test('pausing keeps what was received', () async {
    server.pauseAfter = 400000;
    final done = repository.download('l1');
    await until(() async => ((await row())?.progress ?? 0) > 0);
    await repository.pause();
    await done;
    expect((await row())!.isComplete, isFalse);
    expect(file('l1.mp4.part').lengthSync(), greaterThan(0));

    server.pauseAfter = null;
    await repository.resume();
    await until(() async => (await row())!.isComplete);
    expect(await file('l1.mp4').readAsBytes(), server.video);
  });

  test('removes everything for the next student', () async {
    await repository.download('l1');
    server.pauseAfter = 400000;
    repository.download('l2').ignore();
    await until(() async => ((await row('l2'))?.progress ?? 0) > 0);
    await repository.removeAll();
    expect(directory.listSync(), isEmpty);
    expect(await db.select(db.downloads).get(), isEmpty);
  });

  test('an ended session keeps the download for the next login', () async {
    server.status = HttpStatus.unauthorized;
    await expectLater(repository.download('l1'), throwsA(isA<Failure>()));
    expect((await row())!.isComplete, isFalse);
  });

  test('start repairs what does not match the stored files', () async {
    // Marked as downloaded, but there is no file.
    await addRow('l1', isComplete: true);
    // Finished, but closed before it was stored.
    await addRow('l2', isComplete: false);
    await file('l2.mp4').writeAsBytes([1]);
    await file('gone.mp4').writeAsBytes([1]);

    await repository.resume();
    expect(await row(), isNull);
    expect((await row('l2'))!.isComplete, isTrue);
    expect(file('l2.mp4').existsSync(), isTrue);
    expect(file('gone.mp4').existsSync(), isFalse);
    expect(playback.requests, 0);
  });
}

class _Playback implements PlaybackRemoteDataSource {
  _Playback(this._server);

  final _MediaServer _server;
  Object? error;
  int requests = 0;

  @override
  Future<PlaybackModel> getPlayback(String lessonId) async {
    requests++;
    if (error case final error?) throw error;
    return PlaybackModel(
      lessonId: lessonId,
      url: _server.url,
      hlsUrl: null,
      urlExpiresAt: DateTime.utc(2100),
      resumeAt: Duration.zero,
      sizeBytes: _server.video.length,
    );
  }
}

class _MediaServer {
  _MediaServer._(this._server) {
    _server.listen(_answer);
  }

  static Future<_MediaServer> start() async =>
      _MediaServer._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  final HttpServer _server;
  final video = Uint8List.fromList([
    for (var i = 0; i < 1000000; i++) i * 7 % 251,
  ]);
  final ranges = <String?>[];
  bool supportsRange = true;

  /// Answers with this error instead of the video.
  int? status;

  /// Closes the connection after this many bytes, once.
  int? dropAfter;

  /// Sends nothing more after this many bytes.
  int? pauseAfter;

  Uri get url => Uri.parse('http://127.0.0.1:${_server.port}/video.mp4');

  Future<void> close() => _server.close(force: true);

  Future<void> _answer(HttpRequest request) async {
    final range = request.headers.value(HttpHeaders.rangeHeader);
    ranges.add(range);
    final response = request.response;
    if (status case final status?) {
      response.statusCode = status;
      return response.close().then((_) {});
    }

    var start = 0;
    if (range != null && supportsRange) {
      start = int.parse(RegExp(r'\d+').firstMatch(range)![0]!);
      if (start >= video.length) {
        response.statusCode = HttpStatus.requestedRangeNotSatisfiable;
        response.headers.set(
          HttpHeaders.contentRangeHeader,
          'bytes */${video.length}',
        );
        return response.close().then((_) {});
      }
      response.statusCode = HttpStatus.partialContent;
      response.headers.set(
        HttpHeaders.contentRangeHeader,
        'bytes $start-${video.length - 1}/${video.length}',
      );
    }
    response.contentLength = video.length - start;

    final end = dropAfter ?? pauseAfter ?? video.length;
    try {
      response.add(video.sublist(start, end));
      if (end == video.length) return await response.close();
      await response.flush();
      if (dropAfter == null) return;
      dropAfter = null;
      // Closing before everything was sent breaks the connection.
      await response.close();
    } catch (_) {
      // The app closed the connection.
    }
  }
}
