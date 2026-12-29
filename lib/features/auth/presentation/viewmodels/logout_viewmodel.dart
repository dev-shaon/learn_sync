import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/auth_repository_impl.dart';

/// The state tells whether a logout is running.
class LogoutViewModel extends Notifier<bool> {
  @override
  bool build() => false;

  /// Throws a `Failure` when the session could not be removed.
  Future<void> logout() async {
    state = true;
    try {
      await ref.read(logoutUseCaseProvider)();
    } finally {
      if (ref.mounted) state = false;
    }
  }
}

final logoutViewModelProvider =
    NotifierProvider.autoDispose<LogoutViewModel, bool>(LogoutViewModel.new);
