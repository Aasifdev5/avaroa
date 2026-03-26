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
    );
  }
}

class Document {
  final String id;
  final String type;
  final String name;
  final String status;
  final String? url;
  final DateTime? expiryDate;

  Document({
    required this.id,
    required this.type,
    required this.name,
    required this.status,
    this.url,
    this.expiryDate,
  });

  Document copyWith({
    String? id,
    String? type,
    String? name,
    String? status,
    String? url,
    DateTime? expiryDate,
  }) {
    return Document(
      id: id ?? this.id,
      type: type ?? this.type,
      name: name ?? this.name,
      status: status ?? this.status,
      url: url ?? this.url,
      expiryDate: expiryDate ?? this.expiryDate,
    );
  }
}
