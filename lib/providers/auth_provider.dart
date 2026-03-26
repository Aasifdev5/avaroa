import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../data/models/user_model.dart';

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier();
});

class AuthState {
  final bool isAuthenticated;
  final bool isLoading;
  final String? error;
  final User? user;

  AuthState({
    this.isAuthenticated = false,
    this.isLoading = false,
    this.error,
    this.user,
  });

  AuthState copyWith({
    bool? isAuthenticated,
    bool? isLoading,
    String? error,
    User? user,
  }) {
    return AuthState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
      user: user ?? this.user,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier() : super(AuthState());

  Future<void> login(String email, String password) async {
    // Start loading and clear previous errors
    state = state.copyWith(isLoading: true, error: null);

    // Simulate network delay
    await Future.delayed(const Duration(seconds: 2));

    // Specific Credential Validation
    if (email == 'aasifdev5@gmail.com' && password == '987654321') {
      state = state.copyWith(
        isAuthenticated: true,
        isLoading: false,
        user: User(
          id: '1',
          name: 'Aasif Ahmed',
          email: email,
          phone: '+1 234 567 890',
          photoUrl: 'https://i.pravatar.cc/300?img=11',
        ),
      );
    } else {
      // Return error if credentials don't match
      state = state.copyWith(
        isLoading: false,
        isAuthenticated: false,
        error: 'Invalid email or password. Please try again.',
      );
    }
  }

  Future<void> register(
    String name,
    String email,
    String phone,
    String password,
  ) async {
    state = state.copyWith(isLoading: true, error: null);
    await Future.delayed(const Duration(seconds: 2));

    state = state.copyWith(
      isAuthenticated: true,
      isLoading: false,
      user: User(
        id: '1',
        name: name,
        email: email,
        phone: phone,
        photoUrl: 'https://i.pravatar.cc/300?img=11',
      ),
    );
  }

  void logout() {
    state = AuthState();
  }

  void clearError() {
    state = state.copyWith(error: null);
  }
}
