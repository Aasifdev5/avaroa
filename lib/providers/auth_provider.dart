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
  final String? errorCode;
  final String? approvalStatus;
  final bool? isVerified;
  final User? user;
  final String? token;
  final String? driverStatus;

  AuthState({
    this.isAuthenticated = false,
    this.isLoading = false,
    this.error,
    this.errorCode,
    this.approvalStatus,
    this.isVerified,
    this.user,
    this.token,
    this.driverStatus,
  });

  AuthState copyWith({
    bool? isAuthenticated,
    bool? isLoading,
    String? error,
    String? errorCode,
    String? approvalStatus,
    bool? isVerified,
    User? user,
    String? token,
    String? driverStatus,
  }) {
    return AuthState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
      errorCode: errorCode ?? this.errorCode,
      approvalStatus: approvalStatus ?? this.approvalStatus,
      isVerified: isVerified ?? this.isVerified,
      user: user ?? this.user,
      token: token ?? this.token,
      driverStatus: driverStatus ?? this.driverStatus,
    );
  }

  /// ✅ Getter en AuthState para poder usarlo desde ref.watch(authProvider)
  bool get isFullyVerified {
    return approvalStatus == 'approved' && (isVerified ?? false);
  }

  bool get canGoOnline {
    return driverStatus == 'available' || driverStatus == 'offline';
  }

  bool get isPendingApproval {
    return approvalStatus == 'pending' || approvalStatus == 'under_review';
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier() : super(AuthState());

  Future<bool> validateSession() async {
    state = state.copyWith(isLoading: true);

    try {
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
          approvalStatus: data['approval_status'] ?? 'pending',
          isVerified: data['is_verified'] ?? false,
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
        state = state.copyWith(isLoading: false, isAuthenticated: false);
        return false;
      }
    } catch (e) {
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
    state = state.copyWith(
      isLoading: true,
      error: null,
      errorCode: null,
      approvalStatus: null,
      isVerified: null,
    );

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

        await ApiService.setToken(token);

        state = state.copyWith(
          isAuthenticated: true,
          isLoading: false,
          token: token,
          driverStatus: driverData['status'] as String?,
          approvalStatus: driverData['approval_status'] as String?,
          isVerified: driverData['is_verified'] as bool?,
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
          error: response['message'] ?? 'Error al iniciar sesión',
          errorCode: response['code'],
          approvalStatus: response['approval_status'],
          isVerified: response['is_verified'],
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
      // Ignore
    }
    await ApiService.clearToken();
    state = AuthState();
  }

  void clearError() {
    state = state.copyWith(
      error: null,
      errorCode: null,
      approvalStatus: null,
      isVerified: null,
    );
  }
}
