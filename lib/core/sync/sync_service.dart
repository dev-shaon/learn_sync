import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/app_database.dart';
import '../error/api_error_mapper.dart';
import '../error/failure.dart';
import 'sync_queue_dao.dart';
import 'sync_remote_datasource.dart';

abstract interface class SyncService {
  /// Gets the progress from other devices, then sends what waits here. Throws
  /// a `Failure` on any error; unsent progress stays in the queue.
  Future<void> sync();

  /// Sends the waiting progress. Throws like [sync].
  Future<void> push();

  /// Sends the waiting progress within half a minute, together with other
  /// changes made until then.
  void schedulePush();

  /// Sends what is possible within a few seconds, then stops.
  Future<void> finish();
}

class ProgressSyncService implements SyncService {
  ProgressSyncService(
    this._queue,
    this._remote, {
    this.pushDelay = const Duration(seconds: 30),
    this.finishTimeout = const Duration(seconds: 5),
  });

  static const _batchSize = 50;

  final SyncQueueDao _queue;
  final SyncRemoteDataSource _remote;
  final Duration pushDelay;
  final Duration finishTimeout;

  Timer? _scheduled;
  Future<void>? _pushing;

  /// Increases with every logout, so an answer for the previous student is
  /// not stored for the next one.
  int _session = 0;

  @override
  Future<void> sync() async {
    final session = _session;
    try {
      final records = await _remote.pullProgress();
      if (session != _session) return;
      await _queue.storeNewer(records);
    } catch (error) {
      throw mapApiError(error);
    }
    await push();
  }

  @override
  Future<void> push() {
    _scheduled?.cancel();
    _scheduled = null;
    return _pushing ??= _push().whenComplete(() => _pushing = null);
  }

  @override
  void schedulePush() {
    _scheduled ??= Timer(pushDelay, () => push().ignore());
  }

  @override
  Future<void> finish() async {
    try {
      await push().timeout(finishTimeout);
    } on Failure {
      // It is sent after the next login of this student.
    } on TimeoutException {
      // Same as above.
    }
    dispose();
  }

  void dispose() {
    _session++;
    _scheduled?.cancel();
    _scheduled = null;
  }

  Future<void> _push() async {
    final session = _session;
    // Rejected changes stay in the queue, but are sent once per push.
    final sent = <String>{};
    try {
      while (true) {
        final waiting = [
          for (final change in await _queue.pending())
            if (!sent.contains(change.mutationId)) change,
        ];
        if (waiting.isEmpty || session != _session) return;

        final batch = waiting.sublist(0, min(_batchSize, waiting.length));
        sent.addAll(batch.map((change) => change.mutationId));
        final result = await _remote.pushProgress(batch);
        if (session != _session) return;
        await _queue.removeSent(result.applied);
        await _queue.storeNewer(result.records);
      }
    } catch (error) {
      throw mapApiError(error);
    }
  }
}

final syncServiceProvider = Provider<SyncService>((ref) {
  final service = ProgressSyncService(
    SyncQueueDao(ref.watch(appDatabaseProvider)),
    ref.watch(syncRemoteDataSourceProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});
