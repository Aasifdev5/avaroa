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
      rating: rating ?? this.rating,
      totalTrips: totalTrips ?? this.totalTrips,
      isOnline: isOnline ?? this.isOnline,
      status: status ?? this.status,
    );
  }
}

/// Stats model matching Laravel backend response - UPDATED with todayTrips and todayEarnings
class DriverStats {
  final double score;
  final double acceptanceRate;
  final int penalties;
  final int totalTrips;
  final int todayTrips; // ADDED
  final double todayEarnings; // ADDED
  final double onlineHoursToday;
  final int onlineMinutes;
  final double utilizationRate;

  DriverStats({
    this.score = 5.0,
    this.acceptanceRate = 0.0,
    this.penalties = 0,
    this.totalTrips = 0,
    this.todayTrips = 0, // ADDED
    this.todayEarnings = 0.0, // ADDED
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
      todayTrips: json['todayTrips'] ?? 0, // ADDED
      todayEarnings: (json['todayEarnings'] ?? 0.0).toDouble(), // ADDED
      onlineHoursToday: (json['onlineHoursToday'] ?? 0.0).toDouble(),
      onlineMinutes: json['onlineMinutes'] ?? 0,
      utilizationRate: (json['utilizationRate'] ?? 0.0).toDouble(),
    );
  }
}

/// Location model matching Laravel backend response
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

  // Add this getter for backward compatibility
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

  /// Fetch driver profile from API
  Future<void> fetchProfile() async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final response = await ApiService.get(ApiConstants.driverProfile);

      if (response['success'] == true) {
        final data = response['data'];
        final profileData = data['profile'];

        // Parse driver ID from various possible field names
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

        state = state.copyWith(
          isLoading: false,
          profile: DriverProfile(
            id: driverId,
            fullName: profileData['fullName'] ?? '',
            email: profileData['email'] ?? '',
            phone: profileData['phone'] ?? '',
            photoUrl: profileData['photoUrl'],
            licenseNumber: profileData['licenseNumber'],
            vehicleType: profileData['vehicleType'],
            vehicleNumber: profileData['vehicleNumber'],
            rating: (profileData['rating'] ?? 5.0).toDouble(),
            totalTrips: profileData['totalTrips'] ?? 0,
            isOnline: isOnline,
            status: statusStr,
          ),
          status: driverStatus,
        );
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

  /// Update profile (name, phone, photo)
  Future<bool> updateProfile({
    String? fullName,
    String? phone,
    PickedFile? photo,
  }) async {
    state = state.copyWith(isUpdating: true, error: null);

    try {
      if (photo != null) {
        debugPrint('📸 Starting photo upload...');
        debugPrint('📸 File path: ${photo.path}');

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

        debugPrint('📸 Upload response: $response');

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

          debugPrint('✅ Profile updated with photo: $newPhotoUrl');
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
      debugPrint('❌ Update profile error: $e');
      state = state.copyWith(
        isUpdating: false,
        error: e.toString(),
      );
      return false;
    }
  }

  /// Set pending photo for upload
  void setPendingPhoto(PickedFile file) {
    state = state.copyWith(pendingPhoto: file);
  }

  /// Remove pending photo
  void removePendingPhoto() {
    state = state.copyWith(pendingPhoto: null);
  }

  /// Set availability status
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

      debugPrint('Setting availability to: $statusStr');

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

  /// Go online using dedicated endpoint
  Future<bool> goOnline() async {
    try {
      debugPrint('📍 Getting current location before going online...');
      final position = await _getCurrentPosition();

      if (position != null) {
        debugPrint(
            '📍 Updating location to server: ${position.latitude}, ${position.longitude}');
        await updateLocation(position.latitude, position.longitude);
      } else {
        debugPrint(
            '⚠️ Could not get current location, proceeding without location update');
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
      debugPrint('goOnline error: $e');
      return false;
    }
  }

  /// Go offline using dedicated endpoint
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
      debugPrint('goOffline error: $e');
      return false;
    }
  }

  /// Private method to get current GPS position
  Future<Position?> _getCurrentPosition() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        debugPrint('❌ Location services are disabled');
        return null;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          debugPrint('❌ Location permissions denied');
          return null;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        debugPrint('❌ Location permissions permanently denied');
        return null;
      }

      final Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      debugPrint(
          '✅ Got GPS position: ${position.latitude}, ${position.longitude}');
      return position;
    } catch (e) {
      debugPrint('❌ Error getting position: $e');
      return null;
    }
  }

  /// Private method to fetch both stats and location
  Future<void> _fetchStatsAndLocation() async {
    await Future.wait([
      fetchStats(),
      fetchLocation(),
    ]);
  }

  /// Update location manually (POST to backend)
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
        debugPrint('✅ Location updated on server');
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('❌ updateLocation error: $e');
      return false;
    }
  }

  /// Get current location from GPS and update to server
  Future<bool> updateCurrentLocation() async {
    final position = await _getCurrentPosition();
    if (position != null) {
      return await updateLocation(position.latitude, position.longitude);
    }
    return false;
  }

  /// Get driver stats (GET endpoint)
  Future<void> fetchStats() async {
    try {
      final response = await ApiService.get(ApiConstants.driverStats);
      if (response['success'] == true) {
        final statsData = response['data'];
        debugPrint('📊 Raw stats from API: $statsData');
        state = state.copyWith(
          stats: DriverStats.fromJson(statsData),
        );
        debugPrint(
            '📊 Parsed stats - todayTrips: ${state.stats?.todayTrips}, todayEarnings: ${state.stats?.todayEarnings}');
      }
    } catch (e) {
      debugPrint('❌ fetchStats error: $e');
    }
  }

  /// Force refresh stats (call after job completion)
  Future<void> refreshStats() async {
    debugPrint('🔄 Refreshing driver stats...');
    await fetchStats();
  }

  /// Get driver location (GET endpoint)
  Future<void> fetchLocation() async {
    try {
      final response = await ApiService.get(ApiConstants.driverGetLocation);
      if (response['success'] == true) {
        final locationData = response['data'];
        state = state.copyWith(
          location: DriverLocation.fromJson(locationData),
        );
        debugPrint('📍 Driver location fetched from server: $locationData');
      }
    } catch (e) {
      debugPrint('❌ fetchLocation error: $e');
    }
  }

  /// Get current driver status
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
        debugPrint('📍 Driver status fetched: $data');
      }
    } catch (e) {
      debugPrint('❌ fetchStatus error: $e');
    }
  }

  /// Start location tracking when driver is online
  void startLocationTracking() {
    Future.delayed(const Duration(seconds: 30), () async {
      if (state.status == DriverStatus.online) {
        debugPrint('📍 Auto-updating location (30s interval)');
        await updateCurrentLocation();
        if (state.status == DriverStatus.online) {
          startLocationTracking();
        }
      }
    });
  }

  /// Get driver ID - Helper method for WebSocket initialization
  int? getDriverId() {
    return state.profile?.id;
  }
}

final driverProvider = StateNotifierProvider<DriverNotifier, DriverState>(
  (ref) => DriverNotifier(),
);
