// lib/providers/registration_provider.dart
import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:mime/mime.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/api_service.dart';
import '../core/constants/api_constants.dart';

// Registration State
class RegistrationState {
  final int currentStep;
  final bool isLoading;
  final bool isSubmitted;
  final String? error;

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

  // API Response Data
  final String? registrationToken;
  final int? driverId;
  final int? userId;

  const RegistrationState({
    this.currentStep = 0,
    this.isLoading = false,
    this.isSubmitted = false,
    this.error,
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
    this.registrationToken,
    this.driverId,
    this.userId,
  });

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
      vehicleYear.isNotEmpty &&
      vehicleYear.length == 4;

  bool get areDocumentsComplete =>
      driversLicenseFront != null &&
      driversLicenseFront!.path.isNotEmpty &&
      driversLicenseBack != null &&
      driversLicenseBack!.path.isNotEmpty &&
      vehicleRegistration != null &&
      vehicleRegistration!.path.isNotEmpty &&
      insuranceCertificate != null &&
      insuranceCertificate!.path.isNotEmpty;

  RegistrationState copyWith({
    int? currentStep,
    bool? isLoading,
    bool? isSubmitted,
    String? error,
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
    String? registrationToken,
    int? driverId,
    int? userId,
  }) {
    return RegistrationState(
      currentStep: currentStep ?? this.currentStep,
      isLoading: isLoading ?? this.isLoading,
      isSubmitted: isSubmitted ?? this.isSubmitted,
      error: error,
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
      registrationToken: registrationToken ?? this.registrationToken,
      driverId: driverId ?? this.driverId,
      userId: userId ?? this.userId,
    );
  }
}

// Registration Notifier
class RegistrationNotifier extends StateNotifier<RegistrationState> {
  RegistrationNotifier() : super(const RegistrationState());

  // Step Navigation
  void goToStep(int step) {
    state = state.copyWith(currentStep: step, error: null);
  }

  // Personal Info Setters
  void setFullName(String value) => state = state.copyWith(fullName: value);
  void setEmail(String value) => state = state.copyWith(email: value);
  void setPhone(String value) => state = state.copyWith(phone: value);
  void setPassword(String value) => state = state.copyWith(password: value);

  // Vehicle Info Setters
  // Vehicle Info Setters
  void setVehicleType(String value) =>
      state = state.copyWith(vehicleType: value);
  void setLicensePlate(String value) =>
      state = state.copyWith(licensePlate: value); // ADDED =
  void setVehicleModel(String value) =>
      state = state.copyWith(vehicleModel: value); // ADDED =
  void setVehicleYear(String value) =>
      state = state.copyWith(vehicleYear: value); // ADDED =

  // Document Setters
  void setDriversLicenseFront(File? file) =>
      state = state.copyWith(driversLicenseFront: file);
  void setDriversLicenseBack(File? file) =>
      state = state.copyWith(driversLicenseBack: file);
  void setVehicleRegistration(File? file) =>
      state = state.copyWith(vehicleRegistration: file);
  void setInsuranceCertificate(File? file) =>
      state = state.copyWith(insuranceCertificate: file);

  // Step 1: Submit Personal Info
  Future<bool> submitPersonalInfo() async {
    if (!state.isPersonalInfoValid) {
      state = state.copyWith(
          error: 'Por favor complete todos los campos correctamente');
      return false;
    }

    state = state.copyWith(isLoading: true, error: null);

    try {
      final response = await ApiService.post(ApiConstants.registerPersonal, {
        'full_name': state.fullName,
        'email': state.email,
        'phone': state.phone,
        'password': state.password,
      });

      if (response['success'] == true) {
        final data = response['data'];
        state = state.copyWith(
          isLoading: false,
          userId: data['user_id'],
          driverId: data['driver_id'],
          registrationToken: data['registration_token'],
          currentStep: 1, // Move to vehicle step
        );

        // Set token for subsequent requests
        if (data['registration_token'] != null) {
          ApiService.setToken(data['registration_token']);
        }

        return true;
      } else {
        state = state.copyWith(
          isLoading: false,
          error:
              response['message'] ?? 'Error al registrar información personal',
        );
        return false;
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Error de conexión: ${e.toString()}',
      );
      return false;
    }
  }

  // Step 2: Submit Vehicle Info
  Future<bool> submitVehicleInfo() async {
    if (!state.isVehicleInfoValid) {
      state = state.copyWith(
          error: 'Por favor complete todos los campos del vehículo');
      return false;
    }

    if (state.driverId == null) {
      state =
          state.copyWith(error: 'Error: No se encontró el ID del conductor');
      return false;
    }

    state = state.copyWith(isLoading: true, error: null);

    try {
      final response = await ApiService.post(ApiConstants.registerVehicle, {
        'driver_id': state.driverId,
        'vehicle_type': state.vehicleType,
        'license_plate': state.licensePlate,
        'vehicle_model': state.vehicleModel,
        'vehicle_year': state.vehicleYear,
      });

      if (response['success'] == true) {
        state = state.copyWith(
          isLoading: false,
          currentStep: 2, // Move to documents step
        );
        return true;
      } else {
        state = state.copyWith(
          isLoading: false,
          error: response['message'] ??
              'Error al registrar información del vehículo',
        );
        return false;
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Error de conexión: ${e.toString()}',
      );
      return false;
    }
  }

  // Step 3: Submit Documents (Multipart)
  Future<bool> submitDocuments() async {
    if (!state.areDocumentsComplete) {
      state = state.copyWith(
          error: 'Por favor suba todos los documentos requeridos');
      return false;
    }

    if (state.driverId == null) {
      state =
          state.copyWith(error: 'Error: No se encontró el ID del conductor');
      return false;
    }

    state = state.copyWith(isLoading: true, error: null);

    try {
      // Use the uploadFile method for each document with specific field names
      final formData = {
        'driver_id': state.driverId.toString(),
        'drivers_license_front': await MultipartFile.fromFile(
          state.driversLicenseFront!.path,
          filename:
              'license_front_${DateTime.now().millisecondsSinceEpoch}.jpg',
        ),
        'drivers_license_back': await MultipartFile.fromFile(
          state.driversLicenseBack!.path,
          filename: 'license_back_${DateTime.now().millisecondsSinceEpoch}.jpg',
        ),
        'vehicle_registration': await MultipartFile.fromFile(
          state.vehicleRegistration!.path,
          filename: 'registration_${DateTime.now().millisecondsSinceEpoch}.jpg',
        ),
        'insurance_certificate': await MultipartFile.fromFile(
          state.insuranceCertificate!.path,
          filename: 'insurance_${DateTime.now().millisecondsSinceEpoch}.jpg',
        ),
      };

      final response = await ApiService.uploadMultipleFiles(
        ApiConstants.registerDocuments,
        fields: formData,
      );

      if (response['success'] == true) {
        final data = response['data'];

        // Update token to auth token (for pending status)
        if (data['auth_token'] != null) {
          ApiService.setToken(data['auth_token']);
        }

        state = state.copyWith(
          isLoading: false,
          isSubmitted: true,
          registrationToken: data['auth_token'],
        );
        return true;
      } else {
        state = state.copyWith(
          isLoading: false,
          error: response['message'] ?? 'Error al subir documentos',
        );
        return false;
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Error al subir documentos: ${e.toString()}',
      );
      return false;
    }
  }

  // Combined submission for Step 3 button
  Future<void> submitRegistration() async {
    await submitDocuments();
  }

  void clearError() {
    state = state.copyWith(error: null);
  }

  void reset() {
    state = const RegistrationState();
    ApiService.clearToken();
  }
}

// Provider
final registrationProvider =
    StateNotifierProvider<RegistrationNotifier, RegistrationState>(
  (ref) => RegistrationNotifier(),
);
