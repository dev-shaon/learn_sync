import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/error/api_error_mapper.dart';
import '../../../../core/error/failure.dart';
import '../../../player/data/datasources/playback_remote_datasource.dart';
import '../../domain/repositories/downloads_repository.dart';
import '../datasources/media_downloader.dart';

/// Downloads one video at a time, so the first is ready as soon as possible on
/// a slow connection. Runs only while the app does; [resume] continues later.
class DownloadsRepositoryImpl implements DownloadsRepository {
  DownloadsRepositoryImpl(
    this._db,
    this._playback,
    this._downloader, {
    required this._getDirectory,
    this.retryDelay = const Duration(seconds: 5),
  });

  static const _maxRetryDelay = Duration(minutes: 1);

  final AppDatabase _db;
  final PlaybackRemoteDataSource _playback;
  final MediaDownloader _downloader;
  final Future<Directory> Function() _getDirectory;

  /// Wait after a lost connection. Doubles until data arrives again.
  final Duration retryDelay;

  final _jobs = <String, _DownloadJob>{};
  final _removing = <String>{};
  Future<void> _queue = Future.value();
  Future<Directory>? _directory;

  @override
  Future<void> download(String lessonId) {
    final running = _jobs[lessonId];
    if (running != null) return running.done;

    final job = _jobs[lessonId] = _DownloadJob();
    return job.done = _run(
      lessonId,
      job,
    ).whenComplete(() => _jobs.remove(lessonId));
  }

  @override
  Future<void> resume() async {
    try {
      await _openDirectory();
      final unfinished = await (_db.select(
        _db.downloads,
      )..where((d) => d.isComplete.equals(false))).get();
      for (final DownloadRow(:lessonId) in unfinished) {
        if (_removing.contains(lessonId)) continue;
        final running = _jobs[lessonId];
        running == null ? download(lessonId).ignore() : running.retryNow();
      }
    } catch (error) {
      throw _toFailure(error);
    }
  }

  @override
  Future<void> remove(String lessonId) async {
    if (!_removing.add(lessonId)) return;
    try {
      if (_jobs[lessonId] case final job?) {
        job.cancelToken.cancel();
        await job.done.catchError((_) {});
      }
      for (final file in [await _video(lessonId), await _part(lessonId)]) {
        if (await file.exists()) await file.delete();
      }
      await _deleteRow(lessonId);
    } catch (error) {
      throw _toFailure(error);
    } finally {
      _removing.remove(lessonId);
    }
  }

  @override
  Future<File?> downloadedVideo(String lessonId) async {
    final row = await (_db.select(
      _db.downloads,
    )..where((d) => d.lessonId.equals(lessonId))).getSingleOrNull();
    if (row == null || !row.isComplete) return null;
    final video = await _video(lessonId);
    return await video.exists() ? video : null;
  }

  @override
  Future<void> pause() async {
    final jobs = _jobs.values.toList();
    for (final job in jobs) {
      job.cancelToken.cancel();
    }
    for (final job in jobs) {
      await job.done.catchError((_) {});
    }
  }

  @override
  Future<void> removeAll() async {
    try {
      await pause();
      final directory = await _openDirectory();
      await for (final file in directory.list()) {
        await file.delete();
      }
      await _db.delete(_db.downloads).go();
    } catch (error) {
      throw _toFailure(error);
    }
  }

  Future<void> _run(String lessonId, _DownloadJob job) async {
    final previous = _queue;
    final finished = Completer<void>();
    _queue = Future.wait([previous, finished.future]);
    try {
      if (await downloadedVideo(lessonId) != null) return;
      await _db
          .into(_db.downloads)
          .insertOnConflictUpdate(
            DownloadsCompanion.insert(lessonId: lessonId, isComplete: false),
          );
      await job.orCancelled(previous);

      var delay = retryDelay;
      while (true) {
        final receivedBefore = job.received;
        try {
          return await _transfer(lessonId, job);
        } catch (error) {
          if (job.isCancelled) return;
          final type = _toFailure(error).type;
          if (type != FailureType.offline && type != FailureType.timeout) {
            rethrow;
          }
        }
        if (job.received != receivedBefore) delay = retryDelay;
        await job.waitToRetry(delay);
        delay *= 2;
        if (delay > _maxRetryDelay) delay = _maxRetryDelay;
      }
    } catch (error) {
      if (job.isCancelled) return;
      // An ended session keeps it, to continue after the next login.
      if (_toFailure(error).type != FailureType.unauthorized) {
        await _deleteRow(lessonId);
      }
      if (_isStorageError(error)) {
        final part = await _part(lessonId);
        if (await part.exists()) await part.delete();
      }
      throw _toFailure(error);
    } finally {
      finished.complete();
    }
  }

  Future<void> _transfer(String lessonId, _DownloadJob job) async {
    // Asked again for every try, because the URL expires.
    final playback = await job.orCancelled(_playback.getPlayback(lessonId));
    final part = await _part(lessonId);
    var savedPercent = -1;
    await _downloader.download(
      playback.url,
      part,
      sizeBytes: playback.sizeBytes,
      cancelToken: job.cancelToken,
      onProgress: (received, total) async {
        job.received = received;
        if (total == null || total <= 0) return;
        final percent = received * 100 ~/ total;
        if (percent == savedPercent) return;
        savedPercent = percent;
        await _updateRow(
          lessonId,
          DownloadsCompanion(progress: Value((received / total).clamp(0, 1))),
        );
      },
    );

    final video = await part.rename((await _video(lessonId)).path);
    final updated = await _updateRow(
      lessonId,
      const DownloadsCompanion(isComplete: Value(true), progress: Value(1)),
    );
    // The lesson was removed from the course in the meantime.
    if (updated == 0) await video.delete();
  }

  Future<int> _updateRow(String lessonId, DownloadsCompanion change) =>
      (_db.update(
        _db.downloads,
      )..where((d) => d.lessonId.equals(lessonId))).write(change);

  Future<void> _deleteRow(String lessonId) => (_db.delete(
    _db.downloads,
  )..where((d) => d.lessonId.equals(lessonId))).go();

  Future<File> _video(String lessonId) async =>
      File('${(await _openDirectory()).path}/${_videoName(lessonId)}');

  Future<File> _part(String lessonId) async =>
      File('${(await _openDirectory()).path}/${_partName(lessonId)}');

  // Encoded, so an id can never point outside the directory.
  String _videoName(String lessonId) => '${Uri.encodeComponent(lessonId)}.mp4';
  String _partName(String lessonId) => '${_videoName(lessonId)}.part';

  Future<Directory> _openDirectory() async {
    try {
      return await (_directory ??= _prepareDirectory());
    } catch (_) {
      _directory = null;
      rethrow;
    }
  }

  /// Makes the stored files and the database agree once per start: the app may
  /// have been closed between changing one and the other.
  Future<Directory> _prepareDirectory() async {
    final directory = await (await _getDirectory()).create(recursive: true);
    final files = {
      await for (final entry in directory.list())
        if (entry is File) entry.path.split(RegExp(r'[/\\]')).last: entry,
    };
    for (final row in await _db.select(_db.downloads).get()) {
      final video = files.remove(_videoName(row.lessonId));
      if (video != null && !row.isComplete) {
        await _updateRow(
          row.lessonId,
          const DownloadsCompanion(isComplete: Value(true), progress: Value(1)),
        );
      } else if (video == null && row.isComplete) {
        await _deleteRow(row.lessonId);
      } else if (video == null) {
        files.remove(_partName(row.lessonId));
      }
    }
    // What is left belongs to no download.
    for (final file in files.values) {
      await file.delete();
    }
    return directory;
  }

  bool _isStorageError(Object error) =>
      error is FileSystemException ||
      (error is DioException && error.error is FileSystemException);

  Failure _toFailure(Object error) {
    if (_isStorageError(error)) {
      return const Failure(
        FailureType.unexpected,
        'Could not save the video. Free up some space and try again.',
      );
    }
    final cause = error is DioException ? error.error : error;
    // The connection was lost while receiving.
    if (cause is HttpException ||
        cause is SocketException ||
        cause is TlsException) {
      return const Failure(
        FailureType.offline,
        'Could not connect. Check your internet connection and try again.',
      );
    }
    return mapApiError(error);
  }
}

class _DownloadJob {
  final cancelToken = CancelToken();
  late final Future<void> done;
  int received = 0;
  Completer<void>? _retry;

  bool get isCancelled => cancelToken.isCancelled;

  /// Stops waiting for [future] when the download is cancelled.
  Future<T> orCancelled<T>(Future<T> future) =>
      Future.any([future, cancelToken.whenCancel.then((error) => throw error)]);

  Future<void> waitToRetry(Duration delay) async {
    final retry = _retry = Completer<void>();
    final timer = Timer(delay, retryNow);
    try {
      await orCancelled(retry.future);
    } finally {
      timer.cancel();
    }
  }

  void retryNow() {
    final retry = _retry;
    if (retry != null && !retry.isCompleted) retry.complete();
  }
}

final downloadsRepositoryProvider = Provider<DownloadsRepository>((ref) {
  final repository = DownloadsRepositoryImpl(
    ref.watch(appDatabaseProvider),
    ref.watch(playbackRemoteDataSourceProvider),
    ref.watch(mediaDownloaderProvider),
    getDirectory: () async =>
        Directory('${(await getApplicationSupportDirectory()).path}/downloads'),
  );
  ref.onDispose(repository.pause);
  return repository;
});
