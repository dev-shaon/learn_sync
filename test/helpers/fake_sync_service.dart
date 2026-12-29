import 'package:learn_sync/core/sync/sync_service.dart';

/// Counts the calls and sends nothing.
class FakeSyncService implements SyncService {
  int syncs = 0;
  int pushes = 0;
  int scheduled = 0;
  int finishes = 0;

  @override
  Future<void> sync() async => syncs++;

  @override
  Future<void> push() async => pushes++;

  @override
  void schedulePush() => scheduled++;

  @override
  Future<void> finish() async => finishes++;
}
