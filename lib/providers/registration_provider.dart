// lib/providers/registration_provider.dart
import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:mime/mime.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/api_service.dart';
import '../core/constants/api_constants.dart';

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
  final String vehicleColor;

  // Documents — 7 nuevos
  final File? idCardFront;
  final File? idCardBack;
  final File? driversLicenseFront;
  final File? driversLicenseBack;
  final File? ruat;
  final File? soat;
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
    this.vehicleColor = '',
    this.idCardFront,
    this.idCardBack,
    this.driversLicenseFront,
    this.driversLicenseBack,
    this.ruat,
    this.soat,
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
      vehicleYear.length == 4 &&
      vehicleColor.isNotEmpty;

  // ✅ Mapeo a backend type
  String get backendVehicleType {
    switch (vehicleType) {
      case 'Moto Restaurant':
        return 'moto_restaurant';
      case 'Moto Veloz':
        return 'moto_veloz';
      case 'Moto Socorro':
        return 'moto_socorro';
      case 'Moto Taxi':
        return 'moto_taxi';
      case 'Móvil':
        return 'movil';
      case 'Móvil Vagoneta':
        return 'movil_vagoneta';
      case 'Móvil Ipsum':
        return 'movil_ipsum';
      case 'Móvil Parrilla':
        return 'movil_parrilla';
      default:
        return 'movil';
    }
  }

  // ✅ 7 documentos requeridos
  bool get areDocumentsComplete =>
      idCardFront != null &&
      idCardFront!.path.isNotEmpty &&
      idCardBack != null &&
      idCardBack!.path.isNotEmpty &&
      driversLicenseFront != null &&
      driversLicenseFront!.path.isNotEmpty &&
      driversLicenseBack != null &&
      driversLicenseBack!.path.isNotEmpty &&
      ruat != null &&
      ruat!.path.isNotEmpty &&
      soat != null &&
      soat!.path.isNotEmpty &&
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
    String? vehicleColor,
    File? idCardFront,
    File? idCardBack,
    File? driversLicenseFront,
    File? driversLicenseBack,
    File? ruat,
    File? soat,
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
      vehicleColor: vehicleColor ?? this.vehicleColor,
      idCardFront: idCardFront ?? this.idCardFront,
      idCardBack: idCardBack ?? this.idCardBack,
      driversLicenseFront: driversLicenseFront ?? this.driversLicenseFront,
      driversLicenseBack: driversLicenseBack ?? this.driversLicenseBack,
      ruat: ruat ?? this.ruat,
      soat: soat ?? this.soat,
      insuranceCertificate: insuranceCertificate ?? this.insuranceCertificate,
      registrationToken: registrationToken ?? this.registrationToken,
      driverId: driverId ?? this.driverId,
      userId: userId ?? this.userId,
    );
  }
}

class RegistrationNotifier extends StateNotifier<RegistrationState> {
  RegistrationNotifier() : super(const RegistrationState());

  void goToStep(int step) {
    state = state.copyWith(currentStep: step, error: null);
  }

  void setFullName(String value) => state = state.copyWith(fullName: value);
  void setEmail(String value) => state = state.copyWith(email: value);
  void setPhone(String value) => state = state.copyWith(phone: value);
  void setPassword(String value) => state = state.copyWith(password: value);

  void setVehicleType(String value) =>
      state = state.copyWith(vehicleType: value);
  void setLicensePlate(String value) =>
      state = state.copyWith(licensePlate: value);
  void setVehicleModel(String value) =>
      state = state.copyWith(vehicleModel: value);
  void setVehicleYear(String value) =>
      state = state.copyWith(vehicleYear: value);
  void setVehicleColor(String value) =>
      state = state.copyWith(vehicleColor: value);

  // Document setters — 7 nuevos
  void setIdCardFront(File? file) => state = state.copyWith(idCardFront: file);
  void setIdCardBack(File? file) => state = state.copyWith(idCardBack: file);
  void setDriversLicenseFront(File? file) =>
      state = state.copyWith(driversLicenseFront: file);
  void setDriversLicenseBack(File? file) =>
      state = state.copyWith(driversLicenseBack: file);
  void setRuat(File? file) => state = state.copyWith(ruat: file);
  void setSoat(File? file) => state = state.copyWith(soat: file);
  void setInsuranceCertificate(File? file) =>
      state = state.copyWith(insuranceCertificate: file);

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
          currentStep: 1,
        );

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
        'vehicle_type': state.backendVehicleType,
        'license_plate': state.licensePlate,
        'vehicle_model': state.vehicleModel,
        'vehicle_year': state.vehicleYear,
        'vehicle_color': state.vehicleColor,
      });

      if (response['success'] == true) {
        state = state.copyWith(
          isLoading: false,
          currentStep: 2,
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
      final formData = {
        'driver_id': state.driverId.toString(),
        'id_card_front': await MultipartFile.fromFile(
          state.idCardFront!.path,
          filename: 'id_front_${DateTime.now().millisecondsSinceEpoch}.jpg',
        ),
        'id_card_back': await MultipartFile.fromFile(
          state.idCardBack!.path,
          filename: 'id_back_${DateTime.now().millisecondsSinceEpoch}.jpg',
        ),
        'drivers_license_front': await MultipartFile.fromFile(
          state.driversLicenseFront!.path,
          filename:
              'license_front_${DateTime.now().millisecondsSinceEpoch}.jpg',
        ),
        'drivers_license_back': await MultipartFile.fromFile(
          state.driversLicenseBack!.path,
          filename: 'license_back_${DateTime.now().millisecondsSinceEpoch}.jpg',
        ),
        'ruat': await MultipartFile.fromFile(
          state.ruat!.path,
          filename: 'ruat_${DateTime.now().millisecondsSinceEpoch}.jpg',
        ),
        'soat': await MultipartFile.fromFile(
          state.soat!.path,
          filename: 'soat_${DateTime.now().millisecondsSinceEpoch}.jpg',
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

final registrationProvider =
    StateNotifierProvider<RegistrationNotifier, RegistrationState>(
  (ref) => RegistrationNotifier(),
);
