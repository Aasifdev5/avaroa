// lib/models/driver_profile.dart
import '../../core/enums/app_enums.dart';

class DriverProfile {
  final String fullName;
  final String phone;
  final String email;
  final String licenseNumber;
  final String vehicleType;
  final String vehicleNumber;
  final String? vehicleModel; // NUEVO: Modelo del vehículo
  final int? vehicleYear; // NUEVO: Año del vehículo
  final double rating;
  final int totalTrips;
  final String? photoUrl;
  final bool isOnline;
  final String status;
  final DriverStatus driverStatus;

  DriverProfile({
    required this.fullName,
    required this.phone,
    required this.email,
    required this.licenseNumber,
    required this.vehicleType,
    required this.vehicleNumber,
    this.vehicleModel, // NUEVO
    this.vehicleYear, // NUEVO
    this.rating = 5.0,
    this.totalTrips = 0,
    this.photoUrl,
    this.isOnline = false,
    this.status = 'offline',
    this.driverStatus = DriverStatus.offline,
  });

  DriverProfile copyWith({
    String? fullName,
    String? phone,
    String? email,
    String? licenseNumber,
    String? vehicleType,
    String? vehicleNumber,
    String? vehicleModel, // NUEVO
    int? vehicleYear, // NUEVO
    double? rating,
    int? totalTrips,
    String? photoUrl,
    bool? isOnline,
    String? status,
    DriverStatus? driverStatus,
  }) {
    return DriverProfile(
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      licenseNumber: licenseNumber ?? this.licenseNumber,
      vehicleType: vehicleType ?? this.vehicleType,
      vehicleNumber: vehicleNumber ?? this.vehicleNumber,
      vehicleModel: vehicleModel ?? this.vehicleModel, // NUEVO
      vehicleYear: vehicleYear ?? this.vehicleYear, // NUEVO
      rating: rating ?? this.rating,
      totalTrips: totalTrips ?? this.totalTrips,
      photoUrl: photoUrl ?? this.photoUrl,
      isOnline: isOnline ?? this.isOnline,
      status: status ?? this.status,
      driverStatus: driverStatus ?? this.driverStatus,
    );
  }

  /// Normalizar tipo de vehículo del backend a código de la app
  static String _normalizarTipoVehiculo(String? tipoRaw) {
    if (tipoRaw == null || tipoRaw.isEmpty) return 'CAR';
    final tipo = tipoRaw.toLowerCase().trim();

    switch (tipo) {
      case 'moto':
      case 'motorcycle':
      case 'motocicleta':
        return 'MOTORCYCLE';
      case 'mototaxi':
      case 'torito':
        return 'MOTOTAXI';
      case 'car':
      case 'automovil':
      case 'automóvil':
      case 'auto':
        return 'CAR';
      case 'suv':
      case 'vagoneta':
      case 'vagonetta':
        return 'SUV';
      case 'minivan':
      case 'van':
      case 'minibus':
        return 'MINIVAN';
      case 'pickup':
      case 'camioneta':
      case 'truck':
        return 'PICKUP';
      case 'bicycle':
      case 'bicicleta':
      case 'bike':
        return 'BICYCLE';
      default:
        final mayuscula = tipoRaw.toUpperCase();
        if ([
          'MOTORCYCLE',
          'MOTOTAXI',
          'CAR',
          'SUV',
          'MINIVAN',
          'PICKUP',
          'BICYCLE'
        ].contains(mayuscula)) {
          return mayuscula;
        }
        return 'CAR';
    }
  }

  /// Crear desde respuesta de la API
  factory DriverProfile.fromJson(Map<String, dynamic> json) {
    final String statusStr = json['status'] ?? 'offline';
    final bool isOnline = json['isOnline'] ?? false;

    // Mapear estado string a enum
    DriverStatus drvStatus = DriverStatus.offline;
    if (isOnline || statusStr == 'online' || statusStr == 'available') {
      drvStatus = DriverStatus.online;
    } else if (statusStr == 'blocked') {
      drvStatus = DriverStatus.blocked;
    }

    // Normalizar tipo de vehículo
    final String tipoNormalizado = _normalizarTipoVehiculo(json['vehicleType']);

    // Parsear modelo y año del vehículo
    final String? modelo = json['vehicleModel'] as String?;
    final int? anio = json['vehicleYear'] != null
        ? (json['vehicleYear'] as num).toInt()
        : null;

    return DriverProfile(
      fullName: json['fullName'] ?? '',
      phone: json['phone'] ?? '',
      email: json['email'] ?? '',
      licenseNumber: json['licenseNumber'] ?? '',
      vehicleType: tipoNormalizado,
      vehicleNumber: json['vehicleNumber'] ?? '',
      vehicleModel: modelo, // NUEVO
      vehicleYear: anio, // NUEVO
      rating: (json['rating'] ?? 5.0).toDouble(),
      totalTrips: json['totalTrips'] ?? 0,
      photoUrl: json['photoUrl'],
      isOnline: isOnline,
      status: statusStr,
      driverStatus: drvStatus,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'fullName': fullName,
      'phone': phone,
      'email': email,
      'licenseNumber': licenseNumber,
      'vehicleType': vehicleType,
      'vehicleNumber': vehicleNumber,
      'vehicleModel': vehicleModel, // NUEVO
      'vehicleYear': vehicleYear, // NUEVO
      'rating': rating,
      'totalTrips': totalTrips,
      'photoUrl': photoUrl,
      'isOnline': isOnline,
      'status': status,
    };
  }
}
