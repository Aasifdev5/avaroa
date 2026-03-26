// lib/providers/registration_provider.dart
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
    );
  }

  // Validation getters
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
      driversLicenseBack != null &&
      vehicleRegistration != null &&
      insuranceCertificate != null;

  Map<String, dynamic> toJson() => {
        'fullName': fullName,
        'email': email,
        'phone': phone,
        'password': password,
        'vehicleType': vehicleType,
        'licensePlate': licensePlate,
        'vehicleModel': vehicleModel,
        'vehicleYear': vehicleYear,
      };

  List<File> get allDocuments => [
        if (driversLicenseFront != null) driversLicenseFront!,
        if (driversLicenseBack != null) driversLicenseBack!,
        if (vehicleRegistration != null) vehicleRegistration!,
        if (insuranceCertificate != null) insuranceCertificate!,
      ];
}

class RegistrationNotifier extends StateNotifier<RegistrationState> {
  RegistrationNotifier() : super(RegistrationState());

  // Personal Info Setters - FIXED: All now properly assign to state
  void setFullName(String value) =>
      state = state.copyWith(fullName: value, error: null);

  void setEmail(String value) =>
      state = state.copyWith(email: value, error: null);

  // FIXED: Was missing "state = "
  void setPhone(String value) =>
      state = state.copyWith(phone: value, error: null);

  void setPassword(String value) =>
      state = state.copyWith(password: value, error: null);

  // Vehicle Info Setters
  void setVehicleType(String value) =>
      state = state.copyWith(vehicleType: value, error: null);

  void setLicensePlate(String value) =>
      state = state.copyWith(licensePlate: value.toUpperCase(), error: null);

  void setVehicleModel(String value) =>
      state = state.copyWith(vehicleModel: value, error: null);

  void setVehicleYear(String value) =>
      state = state.copyWith(vehicleYear: value, error: null);

  // Document Setters
  void setDriversLicenseFront(File file) =>
      state = state.copyWith(driversLicenseFront: file, error: null);

  void setDriversLicenseBack(File file) =>
      state = state.copyWith(driversLicenseBack: file, error: null);

  void setVehicleRegistration(File file) =>
      state = state.copyWith(vehicleRegistration: file, error: null);

  void setInsuranceCertificate(File file) =>
      state = state.copyWith(insuranceCertificate: file, error: null);

  void clearError() => state = state.copyWith(error: null);

  void nextStep() {
    if (state.currentStep < 2) {
      state = state.copyWith(currentStep: state.currentStep + 1, error: null);
    }
  }

  void previousStep() {
    if (state.currentStep > 0) {
      state = state.copyWith(currentStep: state.currentStep - 1, error: null);
    }
  }

  void goToStep(int step) =>
      state = state.copyWith(currentStep: step, error: null);

  Future<bool> submitRegistration() async {
    // Validate all data
    if (!state.isPersonalInfoValid) {
      state = state.copyWith(
          error: 'Información personal incompleta', currentStep: 0);
      return false;
    }

    if (!state.isVehicleInfoValid) {
      state = state.copyWith(
          error: 'Información del vehículo incompleta', currentStep: 1);
      return false;
    }

    if (!state.areDocumentsComplete) {
      state =
          state.copyWith(error: 'Faltan documentos por subir', currentStep: 2);
      return false;
    }

    state = state.copyWith(isLoading: true, error: null);

    try {
      // TODO: API INTEGRATION - Replace with actual API call
      // Simulate API delay
      await Future.delayed(const Duration(seconds: 3));

      state = state.copyWith(isLoading: false, isSubmitted: true);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'Error: ${e.toString()}');
      return false;
    }
  }

  void reset() => state = RegistrationState();
}
