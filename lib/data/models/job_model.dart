// lib/data/models/job_model.dart

import 'package:intl/intl.dart';
import '../../core/enums/app_enums.dart'; // Import enums from here ONLY

class Job {
  final String id;
  final String driverId;
  final VehicleType vehicleType;
  final String pickupAddress;
  final String deliveryAddress;
  final double pickupLat;
  final double pickupLng;
  final double deliveryLat;
  final double deliveryLng;
  final String customerName;
  final String customerPhone;
  final double? weight;
  final String? cargoType;
  final DateTime createdAt;
  final JobStatus status;
  final double? distance; // in kilometers
  final double? fareTotal;
  final double? commission; // ADDED: Commission amount
  final DateTime? acceptedAt;
  final DateTime? pickedUpAt;
  final DateTime? deliveredAt;
  final int? durationMinutes;
  final List<String>? podPhotos;
  final String? signature;
  final String? receiverName;
  final String? cancellationReason;

  Job({
    required this.id,
    required this.driverId,
    required this.vehicleType,
    required this.pickupAddress,
    required this.deliveryAddress,
    required this.pickupLat,
    required this.pickupLng,
    required this.deliveryLat,
    required this.deliveryLng,
    required this.customerName,
    required this.customerPhone,
    this.weight,
    this.cargoType,
    required this.createdAt,
    required this.status,
    this.distance,
    this.fareTotal,
    this.commission, // ADDED
    this.acceptedAt,
    this.pickedUpAt,
    this.deliveredAt,
    this.durationMinutes,
    this.podPhotos,
    this.signature,
    this.receiverName,
    this.cancellationReason,
  });

  /// Formatted distance string (e.g., "2.5 km" or "800 m")
  String get formattedDistance {
    if (distance == null) return '-- km';

    if (distance! < 1) {
      // Show in meters if less than 1 km
      return '${(distance! * 1000).toStringAsFixed(0)} m';
    } else {
      // Show in kilometers
      return '${distance!.toStringAsFixed(1)} km';
    }
  }

  /// Formatted fare string
  String get formattedFare {
    if (fareTotal == null) return '0.00';
    return fareTotal!.toStringAsFixed(2);
  }

  /// Commission amount (calculated if not provided)
  double get commissionAmount {
    if (commission != null) return commission!;
    if (fareTotal == null) return 0;
    return fareTotal! * 0.15; // 15% default commission
  }

  /// Formatted duration string
  String get formattedDuration {
    if (durationMinutes == null) return '-- min';
    if (durationMinutes! < 60) {
      return '$durationMinutes min';
    }
    final hours = durationMinutes! ~/ 60;
    final mins = durationMinutes! % 60;
    return mins > 0 ? '${hours}h ${mins}m' : '${hours}h';
  }

  /// Status display text
  String get statusText {
    switch (status) {
      case JobStatus.onWayToPickup:
        return 'En route to pickup';
      case JobStatus.arrivedAtPickup:
        return 'Arrived at pickup';
      case JobStatus.cargoPickedUp:
        return 'Cargo picked up';
      case JobStatus.enRouteToDelivery:
        return 'En route to delivery';
      case JobStatus.delivered:
        return 'Delivered';
      case JobStatus.cancelled:
        return 'Cancelled';
      default:
        return 'Unknown';
    }
  }

  Job copyWith({
    String? id,
    String? driverId,
    VehicleType? vehicleType,
    String? pickupAddress,
    String? deliveryAddress,
    double? pickupLat,
    double? pickupLng,
    double? deliveryLat,
    double? deliveryLng,
    String? customerName,
    String? customerPhone,
    double? weight,
    String? cargoType,
    DateTime? createdAt,
    JobStatus? status,
    double? distance,
    double? fareTotal,
    double? commission, // ADDED
    DateTime? acceptedAt,
    DateTime? pickedUpAt,
    DateTime? deliveredAt,
    int? durationMinutes,
    List<String>? podPhotos,
    String? signature,
    String? receiverName,
    String? cancellationReason,
  }) {
    return Job(
      id: id ?? this.id,
      driverId: driverId ?? this.driverId,
      vehicleType: vehicleType ?? this.vehicleType,
      pickupAddress: pickupAddress ?? this.pickupAddress,
      deliveryAddress: deliveryAddress ?? this.deliveryAddress,
      pickupLat: pickupLat ?? this.pickupLat,
      pickupLng: pickupLng ?? this.pickupLng,
      deliveryLat: deliveryLat ?? this.deliveryLat,
      deliveryLng: deliveryLng ?? this.deliveryLng,
      customerName: customerName ?? this.customerName,
      customerPhone: customerPhone ?? this.customerPhone,
      weight: weight ?? this.weight,
      cargoType: cargoType ?? this.cargoType,
      createdAt: createdAt ?? this.createdAt,
      status: status ?? this.status,
      distance: distance ?? this.distance,
      fareTotal: fareTotal ?? this.fareTotal,
      commission: commission ?? this.commission, // ADDED
      acceptedAt: acceptedAt ?? this.acceptedAt,
      pickedUpAt: pickedUpAt ?? this.pickedUpAt,
      deliveredAt: deliveredAt ?? this.deliveredAt,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      podPhotos: podPhotos ?? this.podPhotos,
      signature: signature ?? this.signature,
      receiverName: receiverName ?? this.receiverName,
      cancellationReason: cancellationReason ?? this.cancellationReason,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'driver_id': driverId,
      'vehicle_type': vehicleType.name,
      'pickup_address': pickupAddress,
      'delivery_address': deliveryAddress,
      'pickup_lat': pickupLat,
      'pickup_lng': pickupLng,
      'delivery_lat': deliveryLat,
      'delivery_lng': deliveryLng,
      'customer_name': customerName,
      'customer_phone': customerPhone,
      'weight': weight,
      'cargo_type': cargoType,
      'created_at': createdAt.toIso8601String(),
      'status': status.name,
      'distance': distance,
      'fare_total': fareTotal,
      'commission': commission, // ADDED
      'accepted_at': acceptedAt?.toIso8601String(),
      'picked_up_at': pickedUpAt?.toIso8601String(),
      'delivered_at': deliveredAt?.toIso8601String(),
      'duration_minutes': durationMinutes,
      'pod_photos': podPhotos,
      'signature': signature,
      'receiver_name': receiverName,
      'cancellation_reason': cancellationReason,
    };
  }

  factory Job.fromJson(Map<String, dynamic> json) {
    return Job(
      id: json['id']?.toString() ?? '',
      driverId: json['driver_id']?.toString() ?? '',
      vehicleType: VehicleType.values.firstWhere(
        (e) => e.name == json['vehicle_type'],
        orElse: () => VehicleType.pickup,
      ),
      pickupAddress: json['pickup_address'] ?? '',
      deliveryAddress: json['delivery_address'] ?? '',
      pickupLat: (json['pickup_lat'] ?? 0).toDouble(),
      pickupLng: (json['pickup_lng'] ?? 0).toDouble(),
      deliveryLat: (json['delivery_lat'] ?? 0).toDouble(),
      deliveryLng: (json['delivery_lng'] ?? 0).toDouble(),
      customerName: json['customer_name'] ?? 'Customer',
      customerPhone: json['customer_phone'] ?? '',
      weight: json['weight']?.toDouble(),
      cargoType: json['cargo_type'],
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
      status: JobStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => JobStatus.onWayToPickup,
      ),
      distance: json['distance']?.toDouble(),
      fareTotal: json['fare_total']?.toDouble(),
      commission: json['commission']?.toDouble(), // ADDED
      acceptedAt: json['accepted_at'] != null
          ? DateTime.parse(json['accepted_at'])
          : null,
      pickedUpAt: json['picked_up_at'] != null
          ? DateTime.parse(json['picked_up_at'])
          : null,
      deliveredAt: json['delivered_at'] != null
          ? DateTime.parse(json['delivered_at'])
          : null,
      durationMinutes: json['duration_minutes'],
      podPhotos: json['pod_photos']?.cast<String>(),
      signature: json['signature'],
      receiverName: json['receiver_name'],
      cancellationReason: json['cancellation_reason'],
    );
  }
}

// JobOffer class for available jobs
class JobOffer {
  final String id;
  final VehicleType vehicleType;
  final String pickupAddress;
  final String deliveryAddress;
  final double pickupLat;
  final double pickupLng;
  final double deliveryLat;
  final double deliveryLng;
  final String customerName;
  final String customerPhone;
  final double? weight;
  final String? cargoType;
  final int estimatedDuration;
  final DateTime expiresAt;
  final DateTime createdAt;
  final double? estimatedFare; // ADDED: Estimated fare amount
  final double? distance; // ADDED: Distance in km

  JobOffer({
    required this.id,
    required this.vehicleType,
    required this.pickupAddress,
    required this.deliveryAddress,
    required this.pickupLat,
    required this.pickupLng,
    required this.deliveryLat,
    required this.deliveryLng,
    required this.customerName,
    required this.customerPhone,
    this.weight,
    this.cargoType,
    required this.estimatedDuration,
    required this.expiresAt,
    required this.createdAt,
    this.estimatedFare, // ADDED
    this.distance, // ADDED
  });

  /// Formatted estimated fare
  String get formattedEstimatedFare {
    if (estimatedFare == null) return '--';
    return estimatedFare!.toStringAsFixed(2);
  }

  /// Formatted distance
  String get formattedDistance {
    if (distance == null) return '-- km';
    if (distance! < 1) {
      return '${(distance! * 1000).toStringAsFixed(0)} m';
    }
    return '${distance!.toStringAsFixed(1)} km';
  }

  /// Convert offer to active Job
  Job toJob(String driverId) {
    return Job(
      id: id,
      driverId: driverId,
      vehicleType: vehicleType,
      pickupAddress: pickupAddress,
      deliveryAddress: deliveryAddress,
      pickupLat: pickupLat,
      pickupLng: pickupLng,
      deliveryLat: deliveryLat,
      deliveryLng: deliveryLng,
      customerName: customerName,
      customerPhone: customerPhone,
      weight: weight,
      cargoType: cargoType,
      createdAt: createdAt,
      status: JobStatus.onWayToPickup,
      fareTotal: estimatedFare,
      distance: distance,
    );
  }
}

// REMOVED: Duplicate enum definitions (now in app_enums.dart only)
// enum VehicleType { ... }
// enum JobStatus { ... }
