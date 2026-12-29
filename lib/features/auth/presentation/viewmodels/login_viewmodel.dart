import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/failure.dart';
import '../../../courses/presentation/viewmodels/courses_viewmodel.dart';
import '../../data/repositories/auth_repository_impl.dart';

class LoginState {
  const LoginState({
    this.obscurePassword = true,
    this.isLoading = false,
    this.errorMessage,
  });

  final bool obscurePassword;
  final bool isLoading;
  final String? errorMessage;

  LoginState copyWith({
    bool? obscurePassword,
    bool? isLoading,
    String? Function()? errorMessage,
  }) {
    return LoginState(
      obscurePassword: obscurePassword ?? this.obscurePassword,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
    );
  }
}

class LoginViewModel extends Notifier<LoginState> {
  @override
  LoginState build() => const LoginState();

  void togglePassword() {
    state = state.copyWith(obscurePassword: !state.obscurePassword);
  }

  Future<void> login(String email, String password) async {
    if (state.isLoading) return;
    state = state.copyWith(isLoading: true, errorMessage: () => null);

    String? errorMessage;
    try {
      await ref.read(loginUseCaseProvider)(email: email, password: password);
      // Loads the courses again and continues paused downloads.
      ref.invalidate(coursesViewModelProvider);
    } on Failure catch (failure) {
      errorMessage = failure.message;
    }
    if (!ref.mounted) return;

    state = state.copyWith(isLoading: false, errorMessage: () => errorMessage);
  }
}

final loginViewModelProvider =
    NotifierProvider.autoDispose<LoginViewModel, LoginState>(
      LoginViewModel.new,
    );
