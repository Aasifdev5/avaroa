// lib/providers/driver_provider.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants/api_constants.dart';
import '../services/api_service.dart';
import '../core/utils/file_picker_helper.dart';
import '../core/enums/app_enums.dart';

class DriverProfile {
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

class DriverState {
  final DriverProfile? profile;
  final bool isLoading;
  final bool isUpdating;
  final String? error;
  final PickedFile? pendingPhoto;
  final DriverStatus status;

  DriverState({
    this.profile,
    this.isLoading = false,
    this.isUpdating = false,
    this.error,
    this.pendingPhoto,
    this.status = DriverStatus.offline,
  });

  DriverState copyWith({
    DriverProfile? profile,
    bool? isLoading,
    bool? isUpdating,
    String? error,
    PickedFile? pendingPhoto,
    DriverStatus? status,
  }) {
    return DriverState(
      profile: profile ?? this.profile,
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

        final String statusStr = data['status'] ?? 'offline';
        final bool isOnline = data['isOnline'] ?? false;

        DriverStatus driverStatus = DriverStatus.offline;
        if (isOnline || statusStr == 'online' || statusStr == 'available') {
          driverStatus = DriverStatus.online;
        }

        state = state.copyWith(
          isLoading: false,
          profile: DriverProfile(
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

        // CRITICAL FIX: Use POST with _method=PUT for Laravel file uploads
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
        // Text-only update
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
  /// CRITICAL FIX: Use correct status values for Laravel validation
  Future<bool> setAvailability(DriverStatus status) async {
    try {
      // CRITICAL FIX: Map to Laravel's expected values: offline, available, busy
      final String statusStr;
      switch (status) {
        case DriverStatus.online:
          statusStr = 'available'; // Laravel expects 'available', not 'online'
          break;
        case DriverStatus.offline:
          statusStr = 'offline';
          break;
        case DriverStatus.blocked:
          statusStr = 'offline'; // Blocked is offline
          break;
        case DriverStatus.onDelivery:
          statusStr = 'busy'; // On delivery = busy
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
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('goOffline error: $e');
      return false;
    }
  }

  /// Update location
  Future<bool> updateLocation(double latitude, double longitude) async {
    try {
      final response = await ApiService.post(
        ApiConstants.driverLocation,
        {
          'latitude': latitude,
          'longitude': longitude,
        },
      );
      return response['success'] == true;
    } catch (e) {
      return false;
    }
  }

  /// Get driver stats
  Future<void> fetchStats() async {
    try {
      final response = await ApiService.get(ApiConstants.driverStats);
      if (response['success'] == true) {
        // Handle stats data if needed
        debugPrint('Driver stats: ${response['data']}');
      }
    } catch (e) {
      debugPrint('fetchStats error: $e');
    }
  }
}

final driverProvider = StateNotifierProvider<DriverNotifier, DriverState>(
  (ref) => DriverNotifier(),
);
