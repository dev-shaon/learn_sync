import '../../data/models/user_profile.dart';

abstract interface class AuthRepository {
  /// Logs in and stores the access token. Throws a `Failure` on any error.
  Future<void> login({required String email, required String password});

  /// Ends the session, also without internet. The student's data stays on the
  /// device until someone else logs in.
  Future<void> logout();

  /// The profile from the last successful [getProfile], if any.
  Future<UserProfile?> getStoredProfile();

  /// Fetches the currently signed-in user's profile.
  Future<UserProfile> getProfile();
}
