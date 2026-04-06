// lib/providers/forgot_password_provider.dart
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants/api_constants.dart';
import '../core/utils/dio_client.dart';

enum ForgotPasswordStep { email, otp, newPassword, success }

class ForgotPasswordState {
  final ForgotPasswordStep step;
  final String email;
  final String otp;
  final String newPassword;
  final String confirmPassword;
  final bool isLoading;
  final String? error;
  final int countdown;
  final String? resetToken;
  final String? maskedEmail;
  final List<String> channels; // ['whatsapp', 'email'] or single

  ForgotPasswordState({
    this.step = ForgotPasswordStep.email,
    this.email = '',
    this.otp = '',
    this.newPassword = '',
    this.confirmPassword = '',
    this.isLoading = false,
    this.error,
    this.countdown = 0,
    this.resetToken,
    this.maskedEmail,
    this.channels = const [],
  });

  ForgotPasswordState copyWith({
    ForgotPasswordStep? step,
    String? email,
    String? otp,
    String? newPassword,
    String? confirmPassword,
    bool? isLoading,
    String? error,
    int? countdown,
    String? resetToken,
    String? maskedEmail,
    List<String>? channels,
  }) {
    return ForgotPasswordState(
      step: step ?? this.step,
      email: email ?? this.email,
      otp: otp ?? this.otp,
      newPassword: newPassword ?? this.newPassword,
      confirmPassword: confirmPassword ?? this.confirmPassword,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      countdown: countdown ?? this.countdown,
      resetToken: resetToken ?? this.resetToken,
      maskedEmail: maskedEmail ?? this.maskedEmail,
      channels: channels ?? this.channels,
    );
  }

  bool get canResendOtp => countdown == 0;
  bool get passwordsMatch =>
      newPassword == confirmPassword && newPassword.isNotEmpty;
  bool get isValidPassword => newPassword.length >= 6;

  // Helper to check if both channels were used
  bool get sentToBoth => channels.length > 1;
  String get channelDisplay => channels.join(' y ');
}

class ForgotPasswordNotifier extends StateNotifier<ForgotPasswordState> {
  final Dio _dio = DioClient.instance;

  ForgotPasswordNotifier() : super(ForgotPasswordState());

  void setEmail(String value) =>
      state = state.copyWith(email: value.trim(), error: null);
  void setOtp(String value) => state = state.copyWith(otp: value, error: null);
  void setNewPassword(String value) =>
      state = state.copyWith(newPassword: value, error: null);
  void setConfirmPassword(String value) =>
      state = state.copyWith(confirmPassword: value, error: null);

  /// Step 1: Send OTP to BOTH WhatsApp AND Email
  Future<bool> sendResetEmail() async {
    if (state.email.isEmpty ||
        !RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(state.email)) {
      state = state.copyWith(error: 'Ingrese un correo válido');
      return false;
    }

    state = state.copyWith(isLoading: true, error: null);

    try {
      final response = await _dio.post(
        ApiConstants.forgotPasswordSendOtp,
        data: {'email': state.email},
      );

      if (response.data['success'] == true) {
        final data = response.data['data'];

        // Parse channels array from backend
        final channels = List<String>.from(data['channels'] ?? []);

        state = state.copyWith(
          isLoading: false,
          step: ForgotPasswordStep.otp,
          countdown: data['countdown'] ?? 60,
          maskedEmail: data['mask'],
          channels: channels,
        );
        _startCountdown();
        return true;
      } else {
        state = state.copyWith(
          isLoading: false,
          error: response.data['message'] ?? 'Error al enviar código',
        );
        return false;
      }
    } on DioException catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: _parseError(e),
      );
      return false;
    }
  }

  /// Step 2: Verify OTP
  Future<bool> verifyOtp() async {
    if (state.otp.length != 6) {
      state = state.copyWith(error: 'Ingrese el código de 6 dígitos');
      return false;
    }

    state = state.copyWith(isLoading: true, error: null);

    try {
      final response = await _dio.post(
        ApiConstants.forgotPasswordVerifyOtp,
        data: {
          'email': state.email,
          'otp': state.otp,
        },
      );

      if (response.data['success'] == true) {
        final data = response.data['data'];
        state = state.copyWith(
          isLoading: false,
          step: ForgotPasswordStep.newPassword,
          resetToken: data['reset_token'],
        );
        return true;
      } else {
        state = state.copyWith(
          isLoading: false,
          error: response.data['message'] ?? 'Código inválido',
        );
        return false;
      }
    } on DioException catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: _parseError(e),
      );
      return false;
    }
  }

  /// Step 3: Reset password
  Future<bool> resetPassword() async {
    if (!state.isValidPassword) {
      state = state.copyWith(error: 'Mínimo 6 caracteres');
      return false;
    }
    if (!state.passwordsMatch) {
      state = state.copyWith(error: 'Las contraseñas no coinciden');
      return false;
    }
    if (state.resetToken == null) {
      state = state.copyWith(error: 'Error de sesión. Solicite nuevo código.');
      return false;
    }

    state = state.copyWith(isLoading: true, error: null);

    try {
      final response = await _dio.post(
        ApiConstants.forgotPasswordReset,
        data: {
          'email': state.email,
          'reset_token': state.resetToken,
          'password': state.newPassword,
          'password_confirmation': state.confirmPassword,
        },
      );

      if (response.data['success'] == true) {
        final data = response.data['data'];

        if (data['auth_token'] != null) {
          await DioClient.setAuthToken(data['auth_token']);
        }

        state = state.copyWith(
          isLoading: false,
          step: ForgotPasswordStep.success,
        );
        return true;
      } else {
        state = state.copyWith(
          isLoading: false,
          error: response.data['message'] ?? 'Error al restablecer',
        );
        return false;
      }
    } on DioException catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: _parseError(e),
      );
      return false;
    }
  }

  /// Resend OTP - Dual Channel
  Future<bool> resendOtp() async {
    if (!state.canResendOtp) return false;

    state = state.copyWith(isLoading: true, countdown: 60);

    try {
      final response = await _dio.post(
        ApiConstants.forgotPasswordResendOtp,
        data: {'email': state.email},
      );

      if (response.data['success'] == true) {
        final data = response.data['data'] ?? {};
        final channels = List<String>.from(data['channels'] ?? []);

        state = state.copyWith(
          isLoading: false,
          countdown: data['countdown'] ?? 60,
          channels: channels,
        );
        _startCountdown();
        return true;
      } else {
        if (response.data['countdown'] != null) {
          state = state.copyWith(
            isLoading: false,
            countdown: response.data['countdown'],
          );
          _startCountdown();
        } else {
          state = state.copyWith(isLoading: false);
        }
        return false;
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 429 &&
          e.response?.data['countdown'] != null) {
        state = state.copyWith(
          isLoading: false,
          countdown: e.response!.data['countdown'],
        );
        _startCountdown();
      } else {
        state = state.copyWith(
          isLoading: false,
          error: _parseError(e),
        );
      }
      return false;
    }
  }

  void _startCountdown() {
    Future.doWhile(() async {
      await Future.delayed(const Duration(seconds: 1));
      if (state.countdown > 0 && mounted) {
        state = state.copyWith(countdown: state.countdown - 1);
        return true;
      }
      return false;
    });
  }

  String _parseError(DioException e) {
    if (e.response?.data != null && e.response!.data is Map) {
      final data = e.response!.data as Map;
      if (data.containsKey('errors')) {
        final errors = data['errors'] as Map;
        return errors.values.first.first.toString();
      }
      return data['message'] ?? 'Error de conexión';
    }
    return 'Error de conexión: ${e.message}';
  }

  void reset() => state = ForgotPasswordState();
}

final forgotPasswordProvider =
    StateNotifierProvider<ForgotPasswordNotifier, ForgotPasswordState>(
        (ref) => ForgotPasswordNotifier());
