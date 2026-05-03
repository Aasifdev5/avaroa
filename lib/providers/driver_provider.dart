// lib/providers/driver_provider.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import '../core/constants/api_constants.dart';
import '../services/api_service.dart';
import '../core/utils/file_picker_helper.dart';
import '../core/enums/app_enums.dart';

class DriverProfile {
  final int? id;
  final String fullName;
  final String email;
  final String phone;
  final String? photoUrl;
  final String? licenseNumber;
  final String? vehicleType;
  final String? vehicleNumber;
  final String? vehicleModel; // NUEVO: Modelo del vehículo
  final int? vehicleYear; // NUEVO: Año del vehículo
  final double rating;
  final int totalTrips;
  final bool isOnline;
  final String status;

  DriverProfile({
    this.id,
    required this.fullName,
    required this.email,
    required this.phone,
    this.photoUrl,
    this.licenseNumber,
    this.vehicleType,
    this.vehicleNumber,
    this.vehicleModel, // NUEVO
    this.vehicleYear, // NUEVO
    this.rating = 5.0,
    this.totalTrips = 0,
    this.isOnline = false,
    this.status = 'offline',
  });

  DriverProfile copyWith({
    int? id,
    String? fullName,
    String? email,
    String? phone,
    String? photoUrl,
    String? licenseNumber,
    String? vehicleType,
    String? vehicleNumber,
    String? vehicleModel, // NUEVO
    int? vehicleYear, // NUEVO
    double? rating,
    int? totalTrips,
    bool? isOnline,
    String? status,
  }) {
    return DriverProfile(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      photoUrl: photoUrl ?? this.photoUrl,
      licenseNumber: licenseNumber ?? this.licenseNumber,
      vehicleType: vehicleType ?? this.vehicleType,
      vehicleNumber: vehicleNumber ?? this.vehicleNumber,
      vehicleModel: vehicleModel ?? this.vehicleModel, // NUEVO
      vehicleYear: vehicleYear ?? this.vehicleYear, // NUEVO
      rating: rating ?? this.rating,
      totalTrips: totalTrips ?? this.totalTrips,
      isOnline: isOnline ?? this.isOnline,
      status: status ?? this.status,
    );
  }
}

/// Stats model matching Laravel backend response
class DriverStats {
  final double score;
  final double acceptanceRate;
  final int penalties;
  final int totalTrips;
  final int todayTrips;
  final double todayEarnings;
  final double onlineHoursToday;
  final int onlineMinutes;
  final double utilizationRate;

  DriverStats({
    this.score = 5.0,
    this.acceptanceRate = 0.0,
    this.penalties = 0,
    this.totalTrips = 0,
    this.todayTrips = 0,
    this.todayEarnings = 0.0,
    this.onlineHoursToday = 0.0,
    this.onlineMinutes = 0,
    this.utilizationRate = 0.0,
  });

  factory DriverStats.fromJson(Map<String, dynamic> json) {
    return DriverStats(
      score: (json['score'] ?? 5.0).toDouble(),
      acceptanceRate: (json['acceptanceRate'] ?? 0.0).toDouble(),
      penalties: json['penalties'] ?? 0,
      totalTrips: json['totalTrips'] ?? 0,
      todayTrips: json['todayTrips'] ?? 0,
      todayEarnings: (json['todayEarnings'] ?? 0.0).toDouble(),
      onlineHoursToday: (json['onlineHoursToday'] ?? 0.0).toDouble(),
      onlineMinutes: json['onlineMinutes'] ?? 0,
      utilizationRate: (json['utilizationRate'] ?? 0.0).toDouble(),
    );
  }
}

class DriverLocation {
  final double latitude;
  final double longitude;
  final DateTime? lastUpdated;

  DriverLocation({
    required this.latitude,
    required this.longitude,
    this.lastUpdated,
  });

  factory DriverLocation.fromJson(Map<String, dynamic> json) {
    return DriverLocation(
      latitude: (json['latitude'] ?? 0.0).toDouble(),
      longitude: (json['longitude'] ?? 0.0).toDouble(),
      lastUpdated: json['lastUpdated'] != null
          ? DateTime.tryParse(json['lastUpdated'])
          : null,
    );
  }
}

class DriverState {
  final DriverProfile? profile;
  final DriverStats? stats;
  final DriverLocation? location;
  final bool isLoading;
  final bool isUpdating;
  final String? error;
  final PickedFile? pendingPhoto;
  final DriverStatus status;

  DriverProfile? get driver => profile;

  DriverState({
    this.profile,
    this.stats,
    this.location,
    this.isLoading = false,
    this.isUpdating = false,
    this.error,
    this.pendingPhoto,
    this.status = DriverStatus.offline,
  });

  DriverState copyWith({
    DriverProfile? profile,
    DriverStats? stats,
    DriverLocation? location,
    bool? isLoading,
    bool? isUpdating,
    String? error,
    PickedFile? pendingPhoto,
    DriverStatus? status,
  }) {
    return DriverState(
      profile: profile ?? this.profile,
      stats: stats ?? this.stats,
      location: location ?? this.location,
      isLoading: isLoading ?? this.isLoading,
      isUpdating: isUpdating ?? this.isUpdating,
      error: error,
      pendingPhoto: pendingPhoto ?? this.pendingPhoto,
      status: status ?? this.status,
    );
  }
}

class DriverNotifier extends StateNotifier<DriverState> {
  DriverNotifier() : super(DriverState());

  /// Normalizar tipos de vehículo del backend a códigos de la app
  static String normalizeVehicleType(String? rawType) {
    if (rawType == null || rawType.isEmpty) return 'CAR';
    final type = rawType.toLowerCase().trim();

    switch (type) {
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
        final upper = rawType.toUpperCase();
        if ([
          'MOTORCYCLE',
          'MOTOTAXI',
          'CAR',
          'SUV',
          'MINIVAN',
          'PICKUP',
          'BICYCLE'
        ].contains(upper)) {
          return upper;
        }
        return 'CAR';
    }
  }

  Future<void> fetchProfile() async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final response = await ApiService.get(ApiConstants.driverProfile);

      if (response['success'] == true) {
        final data = response['data'];
        final profileData = data['profile'] ?? {};

        final int? driverId = data['id'] ??
            data['driver_id'] ??
            profileData['id'] ??
            profileData['driver_id'] ??
            profileData['user_id'];

        final String statusStr = data['status'] ?? 'offline';
        final bool isOnline = data['isOnline'] ?? false;

        DriverStatus driverStatus = DriverStatus.offline;
        if (isOnline || statusStr == 'online' || statusStr == 'available') {
          driverStatus = DriverStatus.online;
        }

        // Normalizar tipo de vehículo del backend
        final String rawVehicleType = profileData['vehicleType'] ?? 'CAR';
        final String normalizedType = normalizeVehicleType(rawVehicleType);

        // Parsear modelo y año del vehículo (nuevos campos)
        final String? vehicleModel = profileData['vehicleModel'];
        final int? vehicleYear = profileData['vehicleYear'] != null
            ? (profileData['vehicleYear'] as num).toInt()
            : null;

        state = state.copyWith(
          isLoading: false,
          profile: DriverProfile(
            id: driverId,
            fullName: profileData['fullName'] ?? '',
            email: profileData['email'] ?? '',
            phone: profileData['phone'] ?? '',
            photoUrl: profileData['photoUrl'],
            licenseNumber: profileData['licenseNumber'],
            vehicleType: normalizedType,
            vehicleNumber: profileData['vehicleNumber'],
            vehicleModel: vehicleModel, // NUEVO
            vehicleYear: vehicleYear, // NUEVO
            rating: (profileData['rating'] ?? 5.0).toDouble(),
            totalTrips: profileData['totalTrips'] ?? 0,
            isOnline: isOnline,
            status: statusStr,
          ),
          status: driverStatus,
        );

        debugPrint(
            '🚗 Vehículo cargado: tipo=$normalizedType, placa=${profileData['vehicleNumber']}, modelo=$vehicleModel, año=$vehicleYear');
      } else {
        state = state.copyWith(
          isLoading: false,
          error: response['message'] ?? 'Error al cargar perfil',
        );
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.toString(),
      );
    }
  }

  Future<bool> updateProfile({
    String? fullName,
    String? phone,
    PickedFile? photo,
  }) async {
    state = state.copyWith(isUpdating: true, error: null);

    try {
      if (photo != null) {
        debugPrint('📸 Iniciando subida de foto...');
        debugPrint('📸 Ruta del archivo: ${photo.path}');

        final response = await ApiService.uploadFile(
          ApiConstants.driverUpdateProfile,
          filePath: photo.path,
          fieldName: 'photo',
          fields: {
            if (fullName != null) 'full_name': fullName,
            if (phone != null) 'phone': phone,
          },
          method: 'post',
        );

        debugPrint('📸 Respuesta de subida: $response');

        if (response['success'] == true) {
          final data = response['data'];
          final newPhotoUrl = data['photoUrl'] as String?;

          state = state.copyWith(
            isUpdating: false,
            profile: state.profile?.copyWith(
              fullName: data['fullName'] ?? state.profile?.fullName,
              phone: data['phone'] ?? state.profile?.phone,
              photoUrl: newPhotoUrl,
            ),
            pendingPhoto: null,
          );

          debugPrint('✅ Perfil actualizado con foto: $newPhotoUrl');
          return true;
        } else {
          state = state.copyWith(
            isUpdating: false,
            error: response['message'] ?? 'Error al subir foto',
          );
          return false;
        }
      } else {
        final Map<String, dynamic> data = {};
        if (fullName != null) data['full_name'] = fullName;
        if (phone != null) data['phone'] = phone;

        final response = await ApiService.put(
          ApiConstants.driverUpdateProfile,
          data,
        );

        if (response['success'] == true) {
          final responseData = response['data'];

          state = state.copyWith(
            isUpdating: false,
            profile: state.profile?.copyWith(
              fullName: responseData['fullName'] ?? state.profile?.fullName,
              phone: responseData['phone'] ?? state.profile?.phone,
              photoUrl: responseData['photoUrl'] ?? state.profile?.photoUrl,
            ),
            pendingPhoto: null,
          );
          return true;
        } else {
          state = state.copyWith(
            isUpdating: false,
            error: response['message'] ?? 'Error al actualizar',
          );
          return false;
        }
      }
    } catch (e) {
      debugPrint('❌ Error al actualizar perfil: $e');
      state = state.copyWith(
        isUpdating: false,
        error: e.toString(),
      );
      return false;
    }
  }

  void setPendingPhoto(PickedFile file) {
    state = state.copyWith(pendingPhoto: file);
  }

  void removePendingPhoto() {
    state = state.copyWith(pendingPhoto: null);
  }

  Future<bool> setAvailability(DriverStatus status) async {
    try {
      final String statusStr;
      switch (status) {
        case DriverStatus.online:
          statusStr = 'available';
          break;
        case DriverStatus.offline:
          statusStr = 'offline';
          break;
        case DriverStatus.blocked:
          statusStr = 'offline';
          break;
        case DriverStatus.onDelivery:
          statusStr = 'busy';
          break;
      }

      debugPrint('Cambiando disponibilidad a: $statusStr');

      final response = await ApiService.post(
        ApiConstants.driverAvailability,
        {'status': statusStr},
      );

      if (response['success'] == true) {
        final data = response['data'];
        final bool isOnline = data['isOnline'] ?? false;
        final String responseStatus = data['status'] ?? 'offline';

        DriverStatus newStatus = DriverStatus.offline;
        if (isOnline || responseStatus == 'available') {
          newStatus = DriverStatus.online;
        }

        state = state.copyWith(
          profile: state.profile?.copyWith(
            isOnline: isOnline,
            status: responseStatus,
          ),
          status: newStatus,
        );
        return true;
      }
      return false;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }

  Future<bool> goOnline() async {
    try {
      debugPrint('📍 Obteniendo ubicación actual antes de conectarse...');
      final position = await _getCurrentPosition();

      if (position != null) {
        debugPrint(
            '📍 Actualizando ubicación en servidor: ${position.latitude}, ${position.longitude}');
        await updateLocation(position.latitude, position.longitude);
      } else {
        debugPrint(
            '⚠️ No se pudo obtener ubicación, continuando sin actualizar');
      }

      final response = await ApiService.post(ApiConstants.driverOnline, {});
      if (response['success'] == true) {
        final data = response['data'];

        state = state.copyWith(
          profile: state.profile?.copyWith(
            isOnline: true,
            status: data['status'] ?? 'available',
          ),
          status: DriverStatus.online,
        );

        await _fetchStatsAndLocation();

        return true;
      }
      return false;
    } catch (e) {
      debugPrint('Error al conectarse: $e');
      return false;
    }
  }

  Future<bool> goOffline() async {
    try {
      final response = await ApiService.post(ApiConstants.driverOffline, {});
      if (response['success'] == true) {
        final data = response['data'];

        state = state.copyWith(
          profile: state.profile?.copyWith(
            isOnline: false,
            status: data['status'] ?? 'offline',
          ),
          status: DriverStatus.offline,
        );

        await _fetchStatsAndLocation();

        return true;
      }
      return false;
    } catch (e) {
      debugPrint('Error al desconectarse: $e');
      return false;
    }
  }

  Future<Position?> _getCurrentPosition() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        debugPrint('❌ Servicios de ubicación desactivados');
        return null;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          debugPrint('❌ Permisos de ubicación denegados');
          return null;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        debugPrint('❌ Permisos de ubicación denegados permanentemente');
        return null;
      }

      final Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      debugPrint(
          '✅ Ubicación GPS obtenida: ${position.latitude}, ${position.longitude}');
      return position;
    } catch (e) {
      debugPrint('❌ Error al obtener posición: $e');
      return null;
    }
  }

  Future<void> _fetchStatsAndLocation() async {
    await Future.wait([
      fetchStats(),
      fetchLocation(),
    ]);
  }

  Future<bool> updateLocation(double latitude, double longitude) async {
    try {
      final response = await ApiService.post(
        ApiConstants.driverUpdateLocation,
        {
          'latitude': latitude,
          'longitude': longitude,
        },
      );

      if (response['success'] == true) {
        state = state.copyWith(
          location: DriverLocation(
            latitude: latitude,
            longitude: longitude,
            lastUpdated: DateTime.now(),
          ),
        );
        debugPrint('✅ Ubicación actualizada en servidor');
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('❌ Error al actualizar ubicación: $e');
      return false;
    }
  }

  Future<bool> updateCurrentLocation() async {
    final position = await _getCurrentPosition();
    if (position != null) {
      return await updateLocation(position.latitude, position.longitude);
    }
    return false;
  }

  Future<void> fetchStats() async {
    try {
      final response = await ApiService.get(ApiConstants.driverStats);
      if (response['success'] == true) {
        final statsData = response['data'];
        debugPrint('📊 Estadísticas crudas de API: $statsData');
        state = state.copyWith(
          stats: DriverStats.fromJson(statsData),
        );
        debugPrint(
            '📊 Estadísticas parseadas - viajesHoy: ${state.stats?.todayTrips}, gananciasHoy: ${state.stats?.todayEarnings}');
      }
    } catch (e) {
      debugPrint('❌ Error al obtener estadísticas: $e');
    }
  }

  Future<void> refreshStats() async {
    debugPrint('🔄 Actualizando estadísticas del conductor...');
    await fetchStats();
  }

  Future<void> fetchLocation() async {
    try {
      final response = await ApiService.get(ApiConstants.driverGetLocation);
      if (response['success'] == true) {
        final locationData = response['data'];
        state = state.copyWith(
          location: DriverLocation.fromJson(locationData),
        );
        debugPrint(
            '📍 Ubicación del conductor obtenida del servidor: $locationData');
      }
    } catch (e) {
      debugPrint('❌ Error al obtener ubicación: $e');
    }
  }

  Future<void> fetchStatus() async {
    try {
      final response = await ApiService.get(ApiConstants.driverStatus);
      if (response['success'] == true) {
        final data = response['data'];
        final bool isOnline = data['isOnline'] ?? false;
        final String statusStr = data['status'] ?? 'offline';

        DriverStatus driverStatus = DriverStatus.offline;
        if (isOnline || statusStr == 'available') {
          driverStatus = DriverStatus.online;
        }

        state = state.copyWith(
          profile: state.profile?.copyWith(
            isOnline: isOnline,
            status: statusStr,
          ),
          status: driverStatus,
        );
        debugPrint('📍 Estado del conductor obtenido: $data');
      }
    } catch (e) {
      debugPrint('❌ Error al obtener estado: $e');
    }
  }

  void startLocationTracking() {
    Future.delayed(const Duration(seconds: 30), () async {
      if (state.status == DriverStatus.online) {
        debugPrint('📍 Actualizando ubicación automáticamente (cada 30s)');
        await updateCurrentLocation();
        if (state.status == DriverStatus.online) {
          startLocationTracking();
        }
      }
    });
  }

  int? getDriverId() {
    return state.profile?.id;
  }
}

final driverProvider = StateNotifierProvider<DriverNotifier, DriverState>(
  (ref) => DriverNotifier(),
);
