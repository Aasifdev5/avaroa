import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/api_service.dart';
import '../core/constants/api_constants.dart';

/// Field-level validation errors from backend
class FieldErrors {
  final Map<String, List<String>> errors;

  const FieldErrors(this.errors);

  bool get hasErrors => errors.isNotEmpty;

  String? getError(String field) {
    final fieldErrors = errors[field];
    if (fieldErrors != null && fieldErrors.isNotEmpty) {
      return fieldErrors.first;
    }
    return null;
  }

  List<String> get allMessages {
    return errors.values.expand((e) => e).toList();
  }

  String get firstMessage {
    return allMessages.isNotEmpty ? allMessages.first : '';
  }

  /// Check if any of the given fields have errors
  bool hasAnyError(List<String> fields) {
    return fields.any((field) => getError(field) != null);
  }
}

class RegistrationState {
  final int currentStep;
  final bool isLoading;
  final bool isSubmitted;
  final String? error;
  final FieldErrors fieldErrors;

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

  // Documents — 7 requeridos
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
    this.fieldErrors = const FieldErrors({}),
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
      password.length >= 8;

  bool get isVehicleInfoValid =>
      vehicleType.isNotEmpty &&
      licensePlate.isNotEmpty &&
      vehicleModel.isNotEmpty &&
      vehicleYear.isNotEmpty &&
      vehicleYear.length == 4 &&
      vehicleColor.isNotEmpty;

  /// Map frontend vehicle type to backend value (all 6 types)
  String get backendVehicleType {
    // Store the exact value as selected from dropdown (moto, automovil, etc.)
    return vehicleType;
  }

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

  /// Check if any document has been uploaded (for showing warning messages)
  bool get hasAnyDocument =>
      idCardFront != null ||
      idCardBack != null ||
      driversLicenseFront != null ||
      driversLicenseBack != null ||
      ruat != null ||
      soat != null ||
      insuranceCertificate != null;

  RegistrationState copyWith({
    int? currentStep,
    bool? isLoading,
    bool? isSubmitted,
    String? error,
    FieldErrors? fieldErrors,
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
    bool clearError = false,
  }) {
    return RegistrationState(
      currentStep: currentStep ?? this.currentStep,
      isLoading: isLoading ?? this.isLoading,
      isSubmitted: isSubmitted ?? this.isSubmitted,
      error: clearError ? null : (error ?? this.error),
      fieldErrors: fieldErrors ?? this.fieldErrors,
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
    state = state.copyWith(
        currentStep: step, error: null, fieldErrors: const FieldErrors({}));
  }

  // ─── Personal Info Setters ───
  void setFullName(String value) {
    state = state.copyWith(
      fullName: value,
      fieldErrors: _clearFieldError('full_name'),
    );
  }

  void setEmail(String value) {
    state = state.copyWith(
      email: value,
      fieldErrors: _clearFieldError('email'),
    );
  }

  void setPhone(String value) {
    state = state.copyWith(
      phone: value,
      fieldErrors: _clearFieldError('phone'),
    );
  }

  void setPassword(String value) {
    state = state.copyWith(
      password: value,
      fieldErrors: _clearFieldError('password'),
    );
  }

  // ─── Vehicle Info Setters ───
  void setVehicleType(String value) {
    state = state.copyWith(
      vehicleType: value,
      fieldErrors: _clearFieldError('vehicle_type'),
    );
  }

  void setLicensePlate(String value) {
    state = state.copyWith(
      licensePlate: value,
      fieldErrors: _clearFieldError('license_plate'),
    );
  }

  void setVehicleModel(String value) {
    state = state.copyWith(
      vehicleModel: value,
      fieldErrors: _clearFieldError('vehicle_model'),
    );
  }

  void setVehicleYear(String value) {
    state = state.copyWith(
      vehicleYear: value,
      fieldErrors: _clearFieldError('vehicle_year'),
    );
  }

  void setVehicleColor(String value) {
    state = state.copyWith(
      vehicleColor: value,
      fieldErrors: _clearFieldError('vehicle_color'),
    );
  }

  // ─── Document Setters ───
  void setIdCardFront(File? file) {
    state = state.copyWith(
      idCardFront: file,
      fieldErrors: _clearFieldError('id_card_front'),
    );
  }

  void setIdCardBack(File? file) {
    state = state.copyWith(
      idCardBack: file,
      fieldErrors: _clearFieldError('id_card_back'),
    );
  }

  void setDriversLicenseFront(File? file) {
    state = state.copyWith(
      driversLicenseFront: file,
      fieldErrors: _clearFieldError('drivers_license_front'),
    );
  }

  void setDriversLicenseBack(File? file) {
    state = state.copyWith(
      driversLicenseBack: file,
      fieldErrors: _clearFieldError('drivers_license_back'),
    );
  }

  void setRuat(File? file) {
    state = state.copyWith(
      ruat: file,
      fieldErrors: _clearFieldError('ruat'),
    );
  }

  void setSoat(File? file) {
    state = state.copyWith(
      soat: file,
      fieldErrors: _clearFieldError('soat'),
    );
  }

  void setInsuranceCertificate(File? file) {
    state = state.copyWith(
      insuranceCertificate: file,
      fieldErrors: _clearFieldError('insurance_certificate'),
    );
  }

  /// Clear a specific field error when user starts typing
  FieldErrors _clearFieldError(String field) {
    final newErrors = Map<String, List<String>>.from(state.fieldErrors.errors);
    newErrors.remove(field);
    return FieldErrors(newErrors);
  }

  /// Extract field errors from backend 422 response
  FieldErrors _extractFieldErrors(dynamic response) {
    try {
      if (response is Map && response['errors'] != null) {
        final errors = response['errors'] as Map<String, dynamic>;
        final parsed = <String, List<String>>{};
        errors.forEach((key, value) {
          if (value is List) {
            parsed[key] = value.map((e) => e.toString()).toList();
          } else {
            parsed[key] = [value.toString()];
          }
        });
        return FieldErrors(parsed);
      }
    } catch (_) {}
    return const FieldErrors({});
  }

  // ─── CLIENT-SIDE VALIDATION WITH PER-FIELD ERRORS ───

  /// Validate personal info and return field errors map
  Map<String, List<String>> _validatePersonalInfoClientSide() {
    final errors = <String, List<String>>{};

    if (state.fullName.trim().isEmpty) {
      errors['full_name'] = ['El nombre completo es requerido'];
    } else if (state.fullName.trim().length < 3) {
      errors['full_name'] = ['El nombre debe tener al menos 3 caracteres'];
    } else if (state.fullName.trim().length > 255) {
      errors['full_name'] = ['El nombre no debe exceder 255 caracteres'];
    }

    if (state.email.trim().isEmpty) {
      errors['email'] = ['El correo electrónico es requerido'];
    } else if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$')
        .hasMatch(state.email.trim())) {
      errors['email'] = ['El correo electrónico no es válido'];
    }

    if (state.phone.trim().isEmpty) {
      errors['phone'] = ['El teléfono es requerido'];
    } else if (state.phone.trim().length < 8) {
      errors['phone'] = ['El teléfono debe tener al menos 8 dígitos'];
    } else if (state.phone.trim().length > 20) {
      errors['phone'] = ['El teléfono no debe exceder 20 dígitos'];
    }

    if (state.password.isEmpty) {
      errors['password'] = ['La contraseña es requerida'];
    } else if (state.password.length < 8) {
      errors['password'] = ['La contraseña debe tener al menos 8 caracteres'];
    }

    return errors;
  }

  /// Validate vehicle info and return field errors map
  Map<String, List<String>> _validateVehicleInfoClientSide() {
    final errors = <String, List<String>>{};

    if (state.vehicleType.isEmpty) {
      errors['vehicle_type'] = ['El tipo de vehículo es requerido'];
    }

    if (state.licensePlate.trim().isEmpty) {
      errors['license_plate'] = ['La placa es requerida'];
    } else if (state.licensePlate.trim().length > 20) {
      errors['license_plate'] = ['La placa no debe exceder 20 caracteres'];
    }

    if (state.vehicleModel.trim().isEmpty) {
      errors['vehicle_model'] = ['El modelo es requerido'];
    } else if (state.vehicleModel.trim().length > 255) {
      errors['vehicle_model'] = ['El modelo no debe exceder 255 caracteres'];
    }

    if (state.vehicleYear.trim().isEmpty) {
      errors['vehicle_year'] = ['El año es requerido'];
    } else {
      final year = int.tryParse(state.vehicleYear.trim());
      if (year == null) {
        errors['vehicle_year'] = ['El año debe ser un número'];
      } else if (year < 1990) {
        errors['vehicle_year'] = ['El año debe ser 1990 o posterior'];
      } else if (year > DateTime.now().year + 1) {
        errors['vehicle_year'] = [
          'El año no puede ser mayor a ${DateTime.now().year + 1}'
        ];
      }
    }

    if (state.vehicleColor.trim().isEmpty) {
      errors['vehicle_color'] = ['El color del vehículo es requerido'];
    } else if (state.vehicleColor.trim().length > 50) {
      errors['vehicle_color'] = ['El color no debe exceder 50 caracteres'];
    }

    return errors;
  }

  Future<bool> submitPersonalInfo() async {
    // Client-side validation
    final clientErrors = _validatePersonalInfoClientSide();
    if (clientErrors.isNotEmpty) {
      state = state.copyWith(
        fieldErrors: FieldErrors(clientErrors),
        error: FieldErrors(clientErrors).firstMessage,
      );
      return false;
    }

    state = state.copyWith(
        isLoading: true, error: null, fieldErrors: const FieldErrors({}));

    try {
      final response = await ApiService.post(ApiConstants.registerPersonal, {
        'full_name': state.fullName.trim(),
        'email': state.email.trim(),
        'phone': state.phone.trim(),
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
          await ApiService.setToken(data['registration_token']);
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
    } on DioException catch (e) {
      if (e.response?.statusCode == 422) {
        final fieldErrors = _extractFieldErrors(e.response?.data);
        state = state.copyWith(
          isLoading: false,
          fieldErrors: fieldErrors,
          error: fieldErrors.hasErrors
              ? fieldErrors.firstMessage
              : 'Error de validación',
        );
      } else {
        state = state.copyWith(
          isLoading: false,
          error: 'Error de conexión: ${e.message}',
        );
      }
      return false;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Error de conexión: ${e.toString()}',
      );
      return false;
    }
  }

  Future<bool> submitVehicleInfo() async {
    // Client-side validation
    final clientErrors = _validateVehicleInfoClientSide();
    if (clientErrors.isNotEmpty) {
      state = state.copyWith(
        fieldErrors: FieldErrors(clientErrors),
        error: FieldErrors(clientErrors).firstMessage,
      );
      return false;
    }

    if (state.driverId == null) {
      state =
          state.copyWith(error: 'Error: No se encontró el ID del conductor');
      return false;
    }

    state = state.copyWith(
        isLoading: true, error: null, fieldErrors: const FieldErrors({}));

    try {
      final response = await ApiService.post(ApiConstants.registerVehicle, {
        'driver_id': state.driverId,
        'vehicle_type': state.backendVehicleType,
        'license_plate': state.licensePlate.trim().toUpperCase(),
        'vehicle_model': state.vehicleModel.trim(),
        'vehicle_year': int.parse(state.vehicleYear.trim()),
        'vehicle_color': state.vehicleColor.trim(),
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
    } on DioException catch (e) {
      if (e.response?.statusCode == 422) {
        final fieldErrors = _extractFieldErrors(e.response?.data);
        state = state.copyWith(
          isLoading: false,
          fieldErrors: fieldErrors,
          error: fieldErrors.hasErrors
              ? fieldErrors.firstMessage
              : 'Error de validación',
        );
      } else {
        state = state.copyWith(
          isLoading: false,
          error: 'Error de conexión: ${e.message}',
        );
      }
      return false;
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
      // Build per-document errors
      final errors = <String, List<String>>{};
      if (state.idCardFront == null || state.idCardFront!.path.isEmpty) {
        errors['id_card_front'] = ['Foto anverso de carnet requerida'];
      }
      if (state.idCardBack == null || state.idCardBack!.path.isEmpty) {
        errors['id_card_back'] = ['Foto reverso de carnet requerida'];
      }
      if (state.driversLicenseFront == null ||
          state.driversLicenseFront!.path.isEmpty) {
        errors['drivers_license_front'] = [
          'Foto anverso de licencia requerida'
        ];
      }
      if (state.driversLicenseBack == null ||
          state.driversLicenseBack!.path.isEmpty) {
        errors['drivers_license_back'] = ['Foto reverso de licencia requerida'];
      }
      if (state.ruat == null || state.ruat!.path.isEmpty) {
        errors['ruat'] = ['RUAT requerido'];
      }
      if (state.soat == null || state.soat!.path.isEmpty) {
        errors['soat'] = ['SOAT requerido'];
      }
      if (state.insuranceCertificate == null ||
          state.insuranceCertificate!.path.isEmpty) {
        errors['insurance_certificate'] = ['Seguro vehicular requerido'];
      }

      state = state.copyWith(
        fieldErrors: FieldErrors(errors),
        error: 'Por favor suba todos los documentos requeridos',
      );
      return false;
    }

    if (state.driverId == null) {
      state =
          state.copyWith(error: 'Error: No se encontró el ID del conductor');
      return false;
    }

    state = state.copyWith(
        isLoading: true, error: null, fieldErrors: const FieldErrors({}));

    try {
      final formData = FormData.fromMap({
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
      });

      final response = await ApiService.uploadMultipleFiles(
        ApiConstants.registerDocuments,
        fields: {
          'driver_id': state.driverId.toString(),
          'id_card_front':
              formData.files.firstWhere((f) => f.key == 'id_card_front').value,
          'id_card_back':
              formData.files.firstWhere((f) => f.key == 'id_card_back').value,
          'drivers_license_front': formData.files
              .firstWhere((f) => f.key == 'drivers_license_front')
              .value,
          'drivers_license_back': formData.files
              .firstWhere((f) => f.key == 'drivers_license_back')
              .value,
          'ruat': formData.files.firstWhere((f) => f.key == 'ruat').value,
          'soat': formData.files.firstWhere((f) => f.key == 'soat').value,
          'insurance_certificate': formData.files
              .firstWhere((f) => f.key == 'insurance_certificate')
              .value,
        },
      );

      if (response['success'] == true) {
        final data = response['data'];

        if (data['auth_token'] != null) {
          await ApiService.setToken(data['auth_token']);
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
    } on DioException catch (e) {
      if (e.response?.statusCode == 422) {
        final fieldErrors = _extractFieldErrors(e.response?.data);
        state = state.copyWith(
          isLoading: false,
          fieldErrors: fieldErrors,
          error: fieldErrors.hasErrors
              ? fieldErrors.firstMessage
              : 'Error de validación',
        );
      } else {
        state = state.copyWith(
          isLoading: false,
          error: 'Error al subir documentos: ${e.message}',
        );
      }
      return false;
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
