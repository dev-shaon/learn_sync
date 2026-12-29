import '../../../../core/sync/sync_service.dart';
import '../../../downloads/domain/repositories/downloads_repository.dart';
import '../repositories/auth_repository.dart';

class LogoutUseCase {
  const LogoutUseCase(this._repository, this._downloads, this._sync);

  final AuthRepository _repository;
  final DownloadsRepository _downloads;
  final SyncService _sync;

  Future<void> call() async {
    // Both need the session. What is left continues after the next login.
    await _downloads.pause();
    await _sync.finish();
    await _repository.logout();
  }
}
