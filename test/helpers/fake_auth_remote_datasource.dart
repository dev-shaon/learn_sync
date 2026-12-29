import 'package:learn_sync/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:learn_sync/features/auth/data/models/user_profile.dart';

class FakeAuthRemoteDataSource implements AuthRemoteDataSource {
  Object? error;
  Object? profileError;
  final calls = <(String, String)>[];

  UserProfile profile = UserProfile(
    id: 'user-1',
    name: 'Sample Student',
    email: 'student@example.com',
    role: 'student',
    isActive: true,
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  );

  @override
  Future<String> login({
    required String email,
    required String password,
  }) async {
    calls.add((email, password));
    if (error case final error?) throw error;
    return 'token-1';
  }

  int logouts = 0;
  Object? logoutError;

  @override
  Future<void> logout() async {
    logouts++;
    if (logoutError case final error?) throw error;
  }

  @override
  Future<UserProfile> getProfile() async {
    if (profileError case final error?) throw error;
    return profile;
  }
}
