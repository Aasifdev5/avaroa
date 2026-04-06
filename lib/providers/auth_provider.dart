// lib/providers/auth_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/models/user_model.dart';
import '../services/api_service.dart';
import '../core/constants/api_constants.dart';

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier();
});

class AuthState {
  final bool isAuthenticated;
  final bool isLoading;
  final String? error;
  final User? user;
  final String? token;
  final String? driverStatus; // pending, under_review, available, etc.

  AuthState({
    this.isAuthenticated = false,
    this.isLoading = false,
    this.error,
    this.user,
    this.token,
    this.driverStatus,
  });

  AuthState copyWith({
    bool? isAuthenticated,
    bool? isLoading,
    String? error,
    User? user,
    String? token,
    String? driverStatus,
  }) {
    return AuthState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
      user: user ?? this.user,
      token: token ?? this.token,
      driverStatus: driverStatus ?? this.driverStatus,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier() : super(AuthState());

  // ✅ Add this method to validate existing session
  Future<bool> validateSession() async {
    state = state.copyWith(isLoading: true);

    try {
      // Try to fetch driver profile to validate token
      final response = await ApiService.get(ApiConstants.driverProfile);

      if (response['success'] == true) {
        final data = response['data'];
        final profileData = data['profile'];
        final token = await ApiService.getToken() ?? '';

        state = state.copyWith(
          isAuthenticated: true,
          isLoading: false,
          token: token,
          driverStatus: data['status'] ?? 'offline',
          user: User(
            id: profileData['id']?.toString() ?? '0',
            name: profileData['fullName'] ?? '',
            email: profileData['email'] ?? '',
            phone: profileData['phone'] ?? '',
            photoUrl: profileData['photoUrl'] ?? 'https://i.pravatar.cc/300',
          ),
        );
        return true;
      } else {
        await ApiService.clearToken();
        state = state.copyWith(
          isLoading: false,
          isAuthenticated: false,
        );
        return false;
      }
    } catch (e) {
      // Token is invalid or expired
      await ApiService.clearToken();
      state = state.copyWith(
        isLoading: false,
        isAuthenticated: false,
        error: e.toString(),
      );
      return false;
    }
  }

  Future<void> login(String email, String password) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final response = await ApiService.post(ApiConstants.login, {
        'email': email,
        'password': password,
      });

      if (response['success'] == true) {
        final data = response['data'];
        final token = data['token'] as String;
        final userData = data['user'] as Map<String, dynamic>;
        final driverData = data['driver'] as Map<String, dynamic>;

        // Set token for future requests
        await ApiService.setToken(token);

        state = state.copyWith(
          isAuthenticated: true,
          isLoading: false,
          token: token,
          driverStatus: driverData['status'] as String?,
          user: User(
            id: userData['id'].toString(),
            name: userData['name'] as String,
            email: userData['email'] as String,
            phone: userData['phone'] as String? ?? '',
            photoUrl: userData['profile_photo'] as String? ??
                'https://i.pravatar.cc/300',
          ),
        );
      } else {
        state = state.copyWith(
          isLoading: false,
          isAuthenticated: false,
          error: response['message'] ?? 'Login failed',
        );
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        isAuthenticated: false,
        error: e.toString(),
      );
    }
  }

  Future<void> logout() async {
    try {
      await ApiService.post(ApiConstants.logout, {});
    } catch (e) {
      // Ignore logout errors
    }

    // Clear token and state
    await ApiService.clearToken();
    state = AuthState();
  }

  void clearError() {
    state = state.copyWith(error: null);
  }

  // Check if driver can go online (approved status)
  bool get canGoOnline {
    final status = state.driverStatus;
    return status == 'available' || status == 'offline';
  }

  // Check if driver is pending approval
  bool get isPendingApproval {
    final status = state.driverStatus;
    return status == 'pending' || status == 'under_review';
  }
}
