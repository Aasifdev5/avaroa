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
  final List<String> channels;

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

  Future<bool> sendResetEmail() async {
    if (state.email.isEmpty) {
      state = state.copyWith(error: 'El correo electronico es requerido');
      return false;
    }
    if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(state.email)) {
      state = state.copyWith(
          error: 'Ingrese un correo electronico valido (ejemplo@dominio.com)');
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
          error: response.data['message'] ?? 'Error al enviar codigo',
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

  Future<bool> verifyOtp() async {
    if (state.otp.isEmpty) {
      state = state.copyWith(error: 'Ingrese el codigo de verificacion');
      return false;
    }
    if (state.otp.length != 6) {
      state = state.copyWith(error: 'El codigo debe tener 6 digitos');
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
          error: response.data['message'] ?? 'Codigo invalido',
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

  Future<bool> resetPassword() async {
    if (state.newPassword.isEmpty) {
      state = state.copyWith(error: 'Ingrese la nueva contrasena');
      return false;
    }
    if (!state.isValidPassword) {
      state = state.copyWith(
          error: 'La contrasena debe tener al menos 6 caracteres');
      return false;
    }
    if (!state.passwordsMatch) {
      state = state.copyWith(error: 'Las contrasenas no coinciden');
      return false;
    }
    if (state.resetToken == null || state.resetToken!.isEmpty) {
      state =
          state.copyWith(error: 'Error de sesion. Solicite un nuevo codigo.');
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
          error:
              response.data['message'] ?? 'Error al restablecer la contrasena',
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
        final errors = data['errors'];
        if (errors is Map) {
          for (final value in errors.values) {
            if (value is List && value.isNotEmpty) {
              return value.first.toString();
            } else if (value is String) {
              return value;
            }
          }
        }
      }

      final message = data['message']?.toString();
      if (message != null &&
          message.isNotEmpty &&
          message.toLowerCase() != 'validation error') {
        return message;
      }
    }

    final statusCode = e.response?.statusCode;
    switch (statusCode) {
      case 400:
        return 'Solicitud invalida. Verifique los datos ingresados.';
      case 401:
        return 'No autorizado. Verifique sus credenciales.';
      case 403:
        return 'Acceso denegado. No tiene permisos para esta accion.';
      case 404:
        return 'Correo no encontrado. Verifique el email ingresado.';
      case 422:
        return 'Datos invalidos. Verifique la informacion ingresada.';
      case 429:
        return 'Demasiados intentos. Espere un momento antes de reintentar.';
      case 500:
        return 'Error del servidor. Intente mas tarde.';
      case 502:
        return 'Servicio no disponible. Intente mas tarde.';
      case 503:
        return 'Servicio en mantenimiento. Intente mas tarde.';
    }

    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return 'Tiempo de espera agotado. Verifique su conexion a internet.';
      case DioExceptionType.connectionError:
        return 'Sin conexion a internet. Verifique su red WiFi o datos moviles.';
      case DioExceptionType.badCertificate:
        return 'Error de seguridad. Verifique la conexion.';
      case DioExceptionType.badResponse:
        return 'Error en la respuesta del servidor. Intente nuevamente.';
      case DioExceptionType.cancel:
        return 'Solicitud cancelada.';
      case DioExceptionType.unknown:
      default:
        return 'Error de conexion. Verifique su internet e intente nuevamente.';
    }
  }

  void reset() => state = ForgotPasswordState();
}

final forgotPasswordProvider =
    StateNotifierProvider<ForgotPasswordNotifier, ForgotPasswordState>(
        (ref) => ForgotPasswordNotifier());
