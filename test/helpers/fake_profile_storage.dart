import 'package:learn_sync/core/storage/profile_storage.dart';

class FakeProfileStorage implements ProfileStorage {
  FakeProfileStorage([this.profile]);

  Map<String, dynamic>? profile;

  @override
  Future<Map<String, dynamic>?> read() async => profile;

  @override
  Future<void> save(Map<String, dynamic> profile) async =>
      this.profile = profile;

  @override
  Future<void> clear() async => profile = null;
}
