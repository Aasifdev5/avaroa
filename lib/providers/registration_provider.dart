// lib/providers/registration_provider.dart (Updated with API calls)
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants/api_constants.dart';
import '../core/utils/dio_client.dart';

final registrationProvider =
    StateNotifierProvider<RegistrationNotifier, RegistrationState>((ref) {
  return RegistrationNotifier();
});

class RegistrationState {
  // Personal Info
  final String fullName;
  final String email;
  final String phone;
  final String password;

  // Vehicle Info
  final String vehicleType;
  final String licensePlate;
  final String vehicleModel;
  final String vehicleYear;

  // Documents
  final File? driversLicenseFront;
  final File? driversLicenseBack;
  final File? vehicleRegistration;
  final File? insuranceCertificate;

  // UI State
  final int currentStep;
  final bool isLoading;
  final String? error;
  final bool isSubmitted;

  // API State
  final int? userId;
  final int? driverId;
  final String? authToken;

  RegistrationState({
    this.fullName = '',
    this.email = '',
    this.phone = '',
    this.password = '',
    this.vehicleType = '',
    this.licensePlate = '',
    this.vehicleModel = '',
    this.vehicleYear = '',
    this.driversLicenseFront,
    this.driversLicenseBack,
    this.vehicleRegistration,
    this.insuranceCertificate,
    this.currentStep = 0,
    this.isLoading = false,
    this.error,
    this.isSubmitted = false,
    this.userId,
    this.driverId,
    this.authToken,
  });

  RegistrationState copyWith({
    String? fullName,
    String? email,
    String? phone,
    String? password,
    String? vehicleType,
    String? licensePlate,
    String? vehicleModel,
    String? vehicleYear,
    File? driversLicenseFront,
    File? driversLicenseBack,
    File? vehicleRegistration,
    File? insuranceCertificate,
    int? currentStep,
    bool? isLoading,
    String? error,
    bool? isSubmitted,
    int? userId,
    int? driverId,
    String? authToken,
  }) {
    return RegistrationState(
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      password: password ?? this.password,
      vehicleType: vehicleType ?? this.vehicleType,
      licensePlate: licensePlate ?? this.licensePlate,
      vehicleModel: vehicleModel ?? this.vehicleModel,
      vehicleYear: vehicleYear ?? this.vehicleYear,
      driversLicenseFront: driversLicenseFront ?? this.driversLicenseFront,
      driversLicenseBack: driversLicenseBack ?? this.driversLicenseBack,
      vehicleRegistration: vehicleRegistration ?? this.vehicleRegistration,
      insuranceCertificate: insuranceCertificate ?? this.insuranceCertificate,
      currentStep: currentStep ?? this.currentStep,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      isSubmitted: isSubmitted ?? this.isSubmitted,
      userId: userId ?? this.userId,
      driverId: driverId ?? this.driverId,
      authToken: authToken ?? this.authToken,
    );
  }

  bool get isPersonalInfoValid =>
      fullName.isNotEmpty &&
      email.isNotEmpty &&
      email.contains('@') &&
      phone.isNotEmpty &&
      phone.length >= 8 &&
      password.isNotEmpty &&
      password.length >= 6;

  bool get isVehicleInfoValid =>
      vehicleType.isNotEmpty &&
      licensePlate.isNotEmpty &&
      vehicleModel.isNotEmpty &&
      vehicleYear.isNotEmpty;

  bool get areDocumentsComplete =>
      driversLicenseFront != null &&
      driversLicenseFront!.path.isNotEmpty &&
      driversLicenseBack != null &&
      driversLicenseBack!.path.isNotEmpty &&
      vehicleRegistration != null &&
      vehicleRegistration!.path.isNotEmpty &&
      insuranceCertificate != null &&
      insuranceCertificate!.path.isNotEmpty;
}

class RegistrationNotifier extends StateNotifier<RegistrationState> {
  final Dio _dio = DioClient.instance;

  RegistrationNotifier() : super(RegistrationState());

  // Setters remain the same...
  void setFullName(String value) =>
      state = state.copyWith(fullName: value, error: null);
  void setEmail(String value) =>
      state = state.copyWith(email: value, error: null);
  void setPhone(String value) =>
      state = state.copyWith(phone: value, error: null);
  void setPassword(String value) =>
      state = state.copyWith(password: value, error: null);
  void setVehicleType(String value) =>
      state = state.copyWith(vehicleType: value, error: null);
  void setLicensePlate(String value) =>
      state = state.copyWith(licensePlate: value.toUpperCase(), error: null);
  void setVehicleModel(String value) =>
      state = state.copyWith(vehicleModel: value, error: null);
  void setVehicleYear(String value) =>
      state = state.copyWith(vehicleYear: value, error: null);
  void setDriversLicenseFront(File file) =>
      state = state.copyWith(driversLicenseFront: file, error: null);
  void setDriversLicenseBack(File file) =>
      state.copyWith(driversLicenseBack: file, error: null);
  void setVehicleRegistration(File file) =>
      state = state.copyWith(vehicleRegistration: file, error: null);
  void setInsuranceCertificate(File file) =>
      state = state.copyWith(insuranceCertificate: file, error: null);

  void goToStep(int step) =>
      state = state.copyWith(currentStep: step, error: null);

  /// STEP 1: Submit personal info to API
  Future<bool> submitPersonalInfo() async {
    if (!state.isPersonalInfoValid) {
      state = state.copyWith(error: 'Información personal incompleta');
      return false;
    }

    state = state.copyWith(isLoading: true, error: null);

    try {
      final response = await _dio.post(
        '${ApiConstants.baseUrl}/auth/register/personal',
        data: {
          'full_name': state.fullName,
          'email': state.email,
          'phone': state.phone,
          'password': state.password,
        },
      );

      if (response.data['success'] == true) {
        final data = response.data['data'];
        state = state.copyWith(
          isLoading: false,
          userId: data['user_id'],
          driverId: data['driver_id'],
          authToken: data['registration_token'],
          currentStep: 1,
        );

        // Store token for subsequent requests
        await DioClient.setAuthToken(data['registration_token']);
        return true;
      } else {
        state = state.copyWith(
          isLoading: false,
          error: response.data['message'] ?? 'Error desconocido',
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

  /// STEP 2: Submit vehicle info to API
  Future<bool> submitVehicleInfo() async {
    if (!state.isVehicleInfoValid) {
      state = state.copyWith(error: 'Información del vehículo incompleta');
      return false;
    }

    if (state.driverId == null) {
      state =
          state.copyWith(error: 'Error: No se encontró el ID del conductor');
      return false;
    }

    state = state.copyWith(isLoading: true, error: null);

    try {
      final response = await _dio.post(
        '${ApiConstants.baseUrl}/auth/register/vehicle',
        data: {
          'driver_id': state.driverId,
          'vehicle_type': state.vehicleType,
          'license_plate': state.licensePlate,
          'vehicle_model': state.vehicleModel,
          'vehicle_year': state.vehicleYear,
        },
      );

      if (response.data['success'] == true) {
        state = state.copyWith(
          isLoading: false,
          currentStep: 2,
        );
        return true;
      } else {
        state = state.copyWith(
          isLoading: false,
          error: response.data['message'] ?? 'Error al guardar vehículo',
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

  /// STEP 3: Submit documents and complete registration
  Future<bool> submitRegistration() async {
    if (!state.areDocumentsComplete) {
      state = state.copyWith(error: 'Faltan documentos por subir');
      return false;
    }

    if (state.driverId == null) {
      state =
          state.copyWith(error: 'Error: No se encontró el ID del conductor');
      return false;
    }

    state = state.copyWith(isLoading: true, error: null);

    try {
      // Create multipart form data
      final formData = FormData.fromMap({
        'driver_id': state.driverId,
        'drivers_license_front': await MultipartFile.fromFile(
          state.driversLicenseFront!.path,
          filename: 'license_front.jpg',
        ),
        'drivers_license_back': await MultipartFile.fromFile(
          state.driversLicenseBack!.path,
          filename: 'license_back.jpg',
        ),
        'vehicle_registration': await MultipartFile.fromFile(
          state.vehicleRegistration!.path,
          filename: 'registration.jpg',
        ),
        'insurance_certificate': await MultipartFile.fromFile(
          state.insuranceCertificate!.path,
          filename: 'insurance.jpg',
        ),
      });

      final response = await _dio.post(
        '${ApiConstants.baseUrl}/auth/register/documents',
        data: formData,
        options: Options(
          headers: {
            'Content-Type': 'multipart/form-data',
          },
        ),
      );

      if (response.data['success'] == true) {
        final data = response.data['data'];

        // Update stored token to auth token (pending status)
        await DioClient.setAuthToken(data['auth_token']);

        state = state.copyWith(
          isLoading: false,
          isSubmitted: true,
          authToken: data['auth_token'],
        );
        return true;
      } else {
        state = state.copyWith(
          isLoading: false,
          error: response.data['message'] ?? 'Error al subir documentos',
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

  /// Check registration status (for verification pending screen)
  Future<Map<String, dynamic>?> checkStatus() async {
    if (state.driverId == null) return null;

    try {
      final response = await _dio.get(
        '${ApiConstants.baseUrl}/auth/register/status/${state.driverId}',
      );

      if (response.data['success'] == true) {
        return response.data['data'];
      }
      return null;
    } catch (e) {
      return null;
    }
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

  void reset() => state = RegistrationState();
}
