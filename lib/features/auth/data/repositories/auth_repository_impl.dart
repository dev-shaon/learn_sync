import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/api_error_mapper.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/storage/token_storage.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/usecases/login_usecase.dart';
import '../datasources/auth_remote_datasource.dart';

class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl(this._remote, this._tokenStorage);

  final AuthRemoteDataSource _remote;
  final TokenStorage _tokenStorage;

  @override
  Future<void> login({required String email, required String password}) async {
    try {
      final token = await _remote.login(email: email, password: password);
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
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepositoryImpl(
    ref.watch(authRemoteDataSourceProvider),
    ref.watch(tokenStorageProvider),
  ),
);

final loginUseCaseProvider = Provider<LoginUseCase>(
  (ref) => LoginUseCase(ref.watch(authRepositoryProvider)),
);
