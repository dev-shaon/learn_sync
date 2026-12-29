import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/api_error_mapper.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/storage/profile_storage.dart';
import '../../../../core/storage/token_storage.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/usecases/login_usecase.dart';
import '../datasources/auth_remote_datasource.dart';
import '../models/user_profile.dart';

class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl(
    this._remote,
    this._tokenStorage,
    this._profileStorage,
  );

  final AuthRemoteDataSource _remote;
  final TokenStorage _tokenStorage;
  final ProfileStorage _profileStorage;

  @override
  Future<void> login({required String email, required String password}) async {
    try {
      final token = await _remote.login(email: email, password: password);
      // The stored profile may belong to another student.
      await _profileStorage.clear();
      await _tokenStorage.save(token);
    } catch (error) {
      final failure = mapApiError(error);
      // Here a 401 means wrong details, not an expired session.
      if (failure.type == FailureType.unauthorized) {
        throw const Failure(
          FailureType.unauthorized,
          'Incorrect email or password.',
        );
      }
      throw failure;
    }
  }

  @override
  Future<UserProfile?> getStoredProfile() async {
    try {
      final json = await _profileStorage.read();
      return json == null ? null : UserProfile.fromJson(json);
    } catch (_) {
      // Unreadable data is replaced by the next successful request.
      return null;
    }
  }

  @override
  Future<UserProfile> getProfile() async {
    try {
      final profile = await _remote.getProfile();
      await _profileStorage.save(profile.toJson());
      return profile;
    } catch (error) {
      throw mapApiError(error);
    }
  }
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepositoryImpl(
    ref.watch(authRemoteDataSourceProvider),
    ref.watch(tokenStorageProvider),
    ref.watch(profileStorageProvider),
  ),
);

final loginUseCaseProvider = Provider<LoginUseCase>(
  (ref) => LoginUseCase(ref.watch(authRepositoryProvider)),
);

/// The stored profile at once, then the current one from the server.
final userProfileProvider = StreamProvider.autoDispose<UserProfile>(
  (ref) => _loadProfile(ref.watch(authRepositoryProvider)),
  // Requests are already repeated by the API client.
  retry: (_, _) => null,
);

Stream<UserProfile> _loadProfile(AuthRepository repository) async* {
  final stored = await repository.getStoredProfile();
  if (stored != null) yield stored;
  try {
    yield await repository.getProfile();
  } on Failure {
    if (stored == null) rethrow;
  }
}
