import 'dart:math';
import '../../core/enums/app_enums.dart';
import '../../core/constants/app_config.dart';

/// Unified Job Model - Time-based pricing (formerly Delivery)
/// Pricing: 1.20 Bs/min, round up. Commission: 13%, round up.
class Job {
  final String id;
  final String driverId;
  final VehicleType vehicleType;

  // Location data
  final String pickupAddress;
  final String deliveryAddress;
  final double pickupLat;
  final double pickupLng;
  final double deliveryLat;
  final double deliveryLng;

  // Customer info
  final String customerName;
  final String customerPhone;
  final String? customerNotes;

  // Cargo details
  final double? weight;
  final String? cargoType;
  final String? cargoDescription;

  // Time tracking (CRITICAL for pricing)
  final DateTime createdAt;
  final DateTime? acceptedAt;
  final DateTime? arrivedAtPickupAt;
  final DateTime? pickedUpAt; // START
  final DateTime? deliveredAt; // COMPLETE
  final int? durationMinutes; // deliveredAt - pickedUpAt

  // Financial - Integer only, round up
  final int fareTotal; // ceil(durationMinutes * 1.20)
  final double commissionRate; // 0.13
  final int commission; // ceil(fareTotal * 0.13)

  // Wallet integration (idempotency)
  final String? walletTransactionId;
  final DateTime? walletDebitedAt;

  // Proof of Delivery
  final List<String>? podPhotos;
  final String? signature;
  final String? receiverName;

  // Status workflow
  final JobStatus status;
  final String? cancellationReason;

  // Cached distance calculation
  double? _cachedDistance;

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
    this.customerNotes,
    this.weight,
    this.cargoType,
    this.cargoDescription,
    required this.createdAt,
    this.acceptedAt,
    this.arrivedAtPickupAt,
    this.pickedUpAt,
    this.deliveredAt,
    this.durationMinutes,
    this.fareTotal = 0,
    this.commissionRate = 0.13,
    this.commission = 0,
    this.walletTransactionId,
    this.walletDebitedAt,
    this.podPhotos,
    this.signature,
    this.receiverName,
    this.status = JobStatus.assigned,
    this.cancellationReason,
  });

  static int calculateFare(int minutes) {
    final raw = minutes * AppConfig.ratePerMinute; // 1.20
    return raw.ceil();
  }

  static int calculateCommission(int fare) {
    final raw = fare * AppConfig.commissionRate; // 0.13
    return raw.ceil();
  }

  bool get isCommissionDeducted => walletDebitedAt != null;

  bool get isPodComplete =>
      (podPhotos != null && podPhotos!.isNotEmpty) &&
      signature != null &&
      receiverName != null;

  /// Calculate distance between pickup and delivery in kilometers
  double get distance {
    _cachedDistance ??= _calculateDistance();
    return _cachedDistance!;
  }

  /// Distance in meters
  double get distanceInMeters => distance * 1000;

  /// Formatted distance string (e.g., "2.3 km" or "450 m")
  String get formattedDistance {
    if (distance < 1) {
      return '${distanceInMeters.round()} m';
    }
    return '${distance.toStringAsFixed(1)} km';
  }

  /// Calculate distance using Haversine formula
  double _calculateDistance() {
    const R = 6371; // Earth's radius in kilometers

    final lat1 = pickupLat * pi / 180;
    final lat2 = deliveryLat * pi / 180;
    final diffLat = (deliveryLat - pickupLat) * pi / 180;
    final diffLng = (deliveryLng - pickupLng) * pi / 180;

    final a = sin(diffLat / 2) * sin(diffLat / 2) +
        cos(lat1) * cos(lat2) * sin(diffLng / 2) * sin(diffLng / 2);
    final c = 2 * asin(sqrt(a));

    return R * c;
  }

  Job copyWith({
    DateTime? acceptedAt,
    DateTime? arrivedAtPickupAt,
    DateTime? pickedUpAt,
    DateTime? deliveredAt,
    int? durationMinutes,
    int? fareTotal,
    int? commission,
    String? walletTransactionId,
    DateTime? walletDebitedAt,
    List<String>? podPhotos,
    String? signature,
    String? receiverName,
    JobStatus? status,
    String? cancellationReason,
  }) =>
      Job(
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
        customerNotes: customerNotes,
        weight: weight,
        cargoType: cargoType,
        cargoDescription: cargoDescription,
        createdAt: createdAt,
        acceptedAt: acceptedAt ?? this.acceptedAt,
        arrivedAtPickupAt: arrivedAtPickupAt ?? this.arrivedAtPickupAt,
        pickedUpAt: pickedUpAt ?? this.pickedUpAt,
        deliveredAt: deliveredAt ?? this.deliveredAt,
        durationMinutes: durationMinutes ?? this.durationMinutes,
        fareTotal: fareTotal ?? this.fareTotal,
        commissionRate: commissionRate,
        commission: commission ?? this.commission,
        walletTransactionId: walletTransactionId ?? this.walletTransactionId,
        walletDebitedAt: walletDebitedAt ?? this.walletDebitedAt,
        podPhotos: podPhotos ?? this.podPhotos,
        signature: signature ?? this.signature,
        receiverName: receiverName ?? this.receiverName,
        status: status ?? this.status,
        cancellationReason: cancellationReason ?? this.cancellationReason,
      );

  factory Job.fromJson(Map<String, dynamic> json) => Job(
        id: json['id'],
        driverId: json['driver_id'],
        vehicleType: VehicleType.values.firstWhere(
          (e) => e.name == json['vehicle_type'],
          orElse: () => VehicleType.motorcycle,
        ),
        pickupAddress: json['pickup_address'],
        deliveryAddress: json['delivery_address'],
        pickupLat: json['pickup_lat'].toDouble(),
        pickupLng: json['pickup_lng'].toDouble(),
        deliveryLat: json['delivery_lat'].toDouble(),
        deliveryLng: json['delivery_lng'].toDouble(),
        customerName: json['customer_name'],
        customerPhone: json['customer_phone'],
        customerNotes: json['customer_notes'],
        weight: json['weight']?.toDouble(),
        cargoType: json['cargo_type'],
        cargoDescription: json['cargo_description'],
        createdAt: DateTime.parse(json['created_at']),
        acceptedAt: json['accepted_at'] != null
            ? DateTime.parse(json['accepted_at'])
            : null,
        arrivedAtPickupAt: json['arrived_at_pickup_at'] != null
            ? DateTime.parse(json['arrived_at_pickup_at'])
            : null,
        pickedUpAt: json['picked_up_at'] != null
            ? DateTime.parse(json['picked_up_at'])
            : null,
        deliveredAt: json['delivered_at'] != null
            ? DateTime.parse(json['delivered_at'])
            : null,
        durationMinutes: json['duration_minutes'],
        fareTotal: json['fare_total_int'] ?? 0,
        commissionRate: json['commission_rate']?.toDouble() ?? 0.13,
        commission: json['commission_int'] ?? 0,
        walletTransactionId: json['wallet_txn_id'],
        walletDebitedAt: json['wallet_debited_at'] != null
            ? DateTime.parse(json['wallet_debited_at'])
            : null,
        podPhotos: json['pod_photos'] != null
            ? List<String>.from(json['pod_photos'])
            : null,
        signature: json['signature'],
        receiverName: json['receiver_name'],
        status: JobStatus.values.firstWhere(
          (e) => e.name == json['status'],
          orElse: () => JobStatus.assigned,
        ),
        cancellationReason: json['cancellation_reason'],
      );

  Map<String, dynamic> toJson() => {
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
        'customer_notes': customerNotes,
        'weight': weight,
        'cargo_type': cargoType,
        'cargo_description': cargoDescription,
        'created_at': createdAt.toIso8601String(),
        'accepted_at': acceptedAt?.toIso8601String(),
        'arrived_at_pickup_at': arrivedAtPickupAt?.toIso8601String(),
        'picked_up_at': pickedUpAt?.toIso8601String(),
        'delivered_at': deliveredAt?.toIso8601String(),
        'duration_minutes': durationMinutes,
        'fare_total_int': fareTotal,
        'commission_rate': commissionRate,
        'commission_int': commission,
        'wallet_txn_id': walletTransactionId,
        'wallet_debited_at': walletDebitedAt?.toIso8601String(),
        'pod_photos': podPhotos,
        'signature': signature,
        'receiver_name': receiverName,
        'status': status.name,
        'cancellation_reason': cancellationReason,
      };
}

/// Job Offer - Incoming FCM request with timer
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
  final String? customerNotes;
  final double? weight;
  final String? cargoType;
  final int estimatedDuration; // Minutes for fare estimation
  final DateTime expiresAt; // 10-20 seconds
  final DateTime createdAt;

  // Cached distance calculation
  double? _cachedDistance;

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
    this.customerNotes,
    this.weight,
    this.cargoType,
    required this.estimatedDuration,
    required this.expiresAt,
    required this.createdAt,
  });

  int get estimatedFare => Job.calculateFare(estimatedDuration);
  int get estimatedCommission => Job.calculateCommission(estimatedFare);
  bool get isExpired => DateTime.now().isAfter(expiresAt);

  /// Calculate distance between pickup and delivery in kilometers
  double get distance {
    _cachedDistance ??= _calculateDistance();
    return _cachedDistance!;
  }

  /// Distance in meters
  double get distanceInMeters => distance * 1000;

  /// Formatted distance string (e.g., "2.3 km" or "450 m")
  String get formattedDistance {
    if (distance < 1) {
      return '${distanceInMeters.round()} m';
    }
    return '${distance.toStringAsFixed(1)} km';
  }

  /// Calculate distance using Haversine formula
  double _calculateDistance() {
    const R = 6371; // Earth's radius in kilometers

    final lat1 = pickupLat * pi / 180;
    final lat2 = deliveryLat * pi / 180;
    final diffLat = (deliveryLat - pickupLat) * pi / 180;
    final diffLng = (deliveryLng - pickupLng) * pi / 180;

    final a = sin(diffLat / 2) * sin(diffLat / 2) +
        cos(lat1) * cos(lat2) * sin(diffLng / 2) * sin(diffLng / 2);
    final c = 2 * asin(sqrt(a));

    return R * c;
  }

  Job toJob(String driverId) => Job(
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
        customerNotes: customerNotes,
        weight: weight,
        cargoType: cargoType,
        createdAt: createdAt,
        status: JobStatus.assigned,
      );
}

/// Job Summary - Shown after completion
class JobSummary {
  final String jobId;
  final int durationMinutes;
  final int fareTotal;
  final int commission;
  final int newBalance;
  final DateTime deliveredAt;
  final String? receiverName;
  final List<String>? podPhotos;

  JobSummary({
    required this.jobId,
    required this.durationMinutes,
    required this.fareTotal,
    required this.commission,
    required this.newBalance,
    required this.deliveredAt,
    this.receiverName,
    this.podPhotos,
  });

  int get driverEarnings => fareTotal - commission;
}
