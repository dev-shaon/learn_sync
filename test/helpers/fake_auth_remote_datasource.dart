import 'package:learn_sync/features/auth/data/datasources/auth_remote_datasource.dart';

class FakeAuthRemoteDataSource implements AuthRemoteDataSource {
  Object? error;
  final calls = <(String, String)>[];

  @override
  Future<String> login({
    required String email,
    required String password,
  }) async {
    calls.add((email, password));
    if (error case final error?) throw error;
    return 'token-1';
  }
}
