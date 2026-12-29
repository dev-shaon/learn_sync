import '../../../downloads/domain/repositories/downloads_repository.dart';
import '../repositories/auth_repository.dart';

class LogoutUseCase {
  const LogoutUseCase(this._repository, this._downloads);

  final AuthRepository _repository;
  final DownloadsRepository _downloads;

  Future<void> call() async {
    // They need the session and continue after the next login.
    await _downloads.pause();
    await _repository.logout();
  }
}
