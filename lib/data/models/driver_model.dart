// lib/models/driver_profile.dart
import '../../core/enums/app_enums.dart';

class DriverProfile {
  final String fullName;
  final String phone;
  final String email;
  final String licenseNumber;
  final String vehicleType;
  final String vehicleNumber;
  final double rating;
  final int totalTrips;
  final String? photoUrl;
  final bool isOnline; // ADDED: Online status
  final String status; // ADDED: String status from API
  final DriverStatus driverStatus; // ADDED: Enum status for UI logic

  DriverProfile({
    required this.fullName,
    required this.phone,
    required this.email,
    required this.licenseNumber,
    required this.vehicleType,
    required this.vehicleNumber,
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
      rating: rating ?? this.rating,
      totalTrips: totalTrips ?? this.totalTrips,
      photoUrl: photoUrl ?? this.photoUrl,
      isOnline: isOnline ?? this.isOnline,
      status: status ?? this.status,
      driverStatus: driverStatus ?? this.driverStatus,
    );
  }

  /// Create from API response data
  factory DriverProfile.fromJson(Map<String, dynamic> json) {
    final String statusStr = json['status'] ?? 'offline';
    final bool isOnline = json['isOnline'] ?? false;

    // Map string status to enum
    DriverStatus drvStatus = DriverStatus.offline;
    if (isOnline || statusStr == 'online' || statusStr == 'available') {
      drvStatus = DriverStatus.online;
    } else if (statusStr == 'blocked') {
      drvStatus = DriverStatus.blocked;
    }

    return DriverProfile(
      fullName: json['fullName'] ?? '',
      phone: json['phone'] ?? '',
      email: json['email'] ?? '',
      licenseNumber: json['licenseNumber'] ?? '',
      vehicleType: json['vehicleType'] ?? 'CAR',
      vehicleNumber: json['vehicleNumber'] ?? '',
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
      'rating': rating,
      'totalTrips': totalTrips,
      'photoUrl': photoUrl,
      'isOnline': isOnline,
      'status': status,
    };
  }
}
