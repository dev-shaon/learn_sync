abstract interface class AuthRepository {
  /// Logs in and stores the access token. Throws a `Failure` on any error.
  Future<void> login({required String email, required String password});
}
