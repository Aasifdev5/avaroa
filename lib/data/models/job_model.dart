import 'package:intl/intl.dart';
import '../../core/enums/app_enums.dart';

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
  final double? distance;
  final double? fareTotal;
  final double? commission;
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
    this.commission,
    this.acceptedAt,
    this.pickedUpAt,
    this.deliveredAt,
    this.durationMinutes,
    this.podPhotos,
    this.signature,
    this.receiverName,
    this.cancellationReason,
  });

  String get formattedDistance {
    if (distance == null) return '-- km';
    if (distance! < 1) {
      return '${(distance! * 1000).toStringAsFixed(0)} m';
    } else {
      return '${distance!.toStringAsFixed(1)} km';
    }
  }

  String get formattedFare {
    if (fareTotal == null) return '0.00';
    return fareTotal!.toStringAsFixed(2);
  }

  double get commissionAmount {
    if (commission != null) return commission!;
    if (fareTotal == null) return 0;
    return fareTotal! * 0.15;
  }

  String get formattedDuration {
    if (durationMinutes == null) return '-- min';
    if (durationMinutes! < 60) {
      return '$durationMinutes min';
    }
    final hours = durationMinutes! ~/ 60;
    final mins = durationMinutes! % 60;
    return mins > 0 ? '${hours}h ${mins}m' : '${hours}h';
  }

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
    double? commission,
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
      commission: commission ?? this.commission,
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
}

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
  final double? estimatedFare;
  final double? distance;
  final String? customerNote; // ADDED for customer instructions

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
    this.estimatedFare,
    this.distance,
    this.customerNote,
  });

  String get formattedEstimatedFare {
    if (estimatedFare == null) return '--';
    return estimatedFare!.toStringAsFixed(2);
  }

  String get formattedDistance {
    if (distance == null) return '-- km';
    if (distance! < 1) {
      return '${(distance! * 1000).toStringAsFixed(0)} m';
    }
    return '${distance!.toStringAsFixed(1)} km';
  }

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
