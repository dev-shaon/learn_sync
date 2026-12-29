import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract interface class ProfileStorage {
  Future<Map<String, dynamic>?> read();
  Future<void> save(Map<String, dynamic> profile);
  Future<void> clear();
}

/// Keeps the student's profile in the device's encrypted storage, so it shows
/// without internet.
class SecureProfileStorage implements ProfileStorage {
  const SecureProfileStorage(this._storage);

  static const _key = 'user_profile';

  final FlutterSecureStorage _storage;

  @override
  Future<Map<String, dynamic>?> read() async {
    final value = await _storage.read(key: _key);
    return value == null ? null : jsonDecode(value) as Map<String, dynamic>;
  }

  @override
  Future<void> save(Map<String, dynamic> profile) =>
      _storage.write(key: _key, value: jsonEncode(profile));

  @override
  Future<void> clear() => _storage.delete(key: _key);
}

final profileStorageProvider = Provider<ProfileStorage>(
  (ref) => const SecureProfileStorage(FlutterSecureStorage()),
);
