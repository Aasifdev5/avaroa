// lib/data/models/service_models.dart
import '../../core/enums/app_enums.dart';
import '../../core/constants/app_config.dart';

/// Unified Delivery Model - Time-based pricing system for Cargo/Delivery only
///
/// Pricing Formula:
///   fare_raw = minutes * 1.20
///   fare_int = ceil(fare_raw)
///
/// Commission Formula:
///   commission_int = ceil(fare_int * 0.13)
///
/// All amounts are integers (Bs), no decimals, always round up.
class Delivery {
  final String id;
  final String driverId;
  final VehicleType vehicleType; // One of 7 vehicle types

  // Location data
  final String pickupAddress;
  final String deliveryAddress; // Destination (renamed from destinationAddress)
  final double pickupLat;
  final double pickupLng;
  final double deliveryLat; // Renamed from destLat
  final double deliveryLng; // Renamed from destLng

  // Customer information
  final String customerName;
  final String customerPhone;
  final String? customerNotes; // Special instructions for pickup/delivery

  // Cargo details
  final double? weight; // kg (optional)
  final String? cargoType; // Description of cargo
  final String? cargoDescription; // Detailed description

  // Time tracking (CRITICAL for pricing)
  final DateTime createdAt; // When offer was created
  final DateTime? acceptedAt; // When driver accepted
  final DateTime? arrivedAtPickupAt; // When arrived at pickup
  final DateTime? pickedUpAt; // When cargo picked up (START)
  final DateTime? deliveredAt; // When delivered (COMPLETE)
  final int? durationMinutes; // Calculated: deliveredAt - pickedUpAt

  // Financial - Integer only, no decimals, round up
  final int fareTotal; // ceil(durationMinutes * 1.20)
  final double commissionRate; // Fixed 0.13 (13%)
  final int commission; // ceil(fareTotal * 0.13)

  // Wallet integration (CRITICAL for idempotency)
  final String? walletTransactionId; // Links to wallet_transactions
  final DateTime? walletDebitedAt; // NULL until commission deducted

  // Proof of Delivery (POD)
  final List<String>? podPhotos; // Photos at delivery
  final String? signature; // Digital signature
  final String? receiverName; // Who received the cargo

  // Status workflow: assigned -> onWayToPickup -> arrivedAtPickup -> cargoPickedUp -> enRouteToDelivery -> delivered
  final DeliveryStatus status;
  final String? cancellationReason;

  Delivery({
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
    this.status = DeliveryStatus.assigned,
    this.cancellationReason,
  });

  /// Calculate fare based on actual duration minutes
  /// Formula: 1.20 Bs per minute, round up, no decimals
  static int calculateFare(int minutes) {
    final raw = minutes * AppConfig.ratePerMinute; // 1.20
    return raw.ceil(); // Always round up
  }

  /// Calculate commission based on fare
  /// Formula: 13% of fare, round up, no decimals
  static int calculateCommission(int fare) {
    final raw = fare * AppConfig.commissionRate; // 0.13
    return raw.ceil(); // Always round up
  }

  /// Get estimated fare for display before delivery starts
  int getEstimatedFare(int estimatedMinutes) {
    return calculateFare(estimatedMinutes);
  }

  /// Get estimated commission for gating check
  int getEstimatedCommission(int estimatedMinutes) {
    final estimatedFare = calculateFare(estimatedMinutes);
    return calculateCommission(estimatedFare);
  }

  /// Check if commission has been deducted (idempotency)
  bool get isCommissionDeducted => walletDebitedAt != null;

  /// Check if POD (Proof of Delivery) is complete
  bool get isPodComplete =>
      (podPhotos != null && podPhotos!.isNotEmpty) &&
      signature != null &&
      receiverName != null;

  Delivery copyWith({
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
    DeliveryStatus? status,
    String? cancellationReason,
  }) => Delivery(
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

  /// Create from JSON (for API integration)
  factory Delivery.fromJson(Map<String, dynamic> json) => Delivery(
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
    status: DeliveryStatus.values.firstWhere(
      (e) => e.name == json['status'],
      orElse: () => DeliveryStatus.assigned,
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

/// Delivery Offer - Incoming request via FCM
/// Shown in Delivery Offer Screen with 10-20s timer
class DeliveryOffer {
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
  final double? weight; // Estimated weight
  final String? cargoType;
  final int estimatedDuration; // Minutes (for fare estimation)
  final DateTime expiresAt; // 10-20 seconds from now
  final DateTime createdAt;

  DeliveryOffer({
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

  /// Get estimated fare for offer display
  int get estimatedFare => Delivery.calculateFare(estimatedDuration);

  /// Get estimated commission for gating check
  int get estimatedCommission => Delivery.calculateCommission(estimatedFare);

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  Delivery toDelivery(String driverId) => Delivery(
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
    status: DeliveryStatus.assigned,
  );
}

/// Delivery Summary - Shown after completion
class DeliverySummary {
  final String deliveryId;
  final int durationMinutes;
  final int fareTotal;
  final int commission;
  final int newBalance;
  final DateTime deliveredAt;
  final String? receiverName;
  final List<String>? podPhotos;

  DeliverySummary({
    required this.deliveryId,
    required this.durationMinutes,
    required this.fareTotal,
    required this.commission,
    required this.newBalance,
    required this.deliveredAt,
    this.receiverName,
    this.podPhotos,
  });

  int get driverEarnings => fareTotal - commission; // What driver keeps
}

// ============================================================================
// DEPRECATED: Legacy classes for backward compatibility during migration
// ============================================================================

@Deprecated(
  'Use Delivery instead. Single unified model replaces legacy system.',
)
abstract class BaseJob {
  final String id;
  final double price;
  final DateTime createdAt;
  final DateTime? completedAt;
  final String? cancellationReason;

  BaseJob({
    required this.id,
    required this.price,
    required this.createdAt,
    this.completedAt,
    this.cancellationReason,
  });
}

@Deprecated('Use Delivery instead')
class CargoJob extends BaseJob {
  final String pickupAddress;
  final String deliveryAddress;
  final double pickupLat;
  final double pickupLng;
  final double deliveryLat;
  final double deliveryLng;
  final String customerName;
  final String customerPhone;
  final double distance;
  final double weight;
  final String cargoType;
  final String? cargoDescription;
  final CargoJobStatus status;
  final List<String>? podPhotos;
  final String? signature;
  final String? receiverName;
  final DateTime? pickupTime;
  final DateTime? deliveryTime;

  CargoJob({
    required super.id,
    required super.price,
    required super.createdAt,
    super.completedAt,
    super.cancellationReason,
    required this.pickupAddress,
    required this.deliveryAddress,
    required this.pickupLat,
    required this.pickupLng,
    required this.deliveryLat,
    required this.deliveryLng,
    required this.customerName,
    required this.customerPhone,
    required this.distance,
    required this.weight,
    this.cargoType = 'General',
    this.cargoDescription,
    this.status = CargoJobStatus.assigned,
    this.podPhotos,
    this.signature,
    this.receiverName,
    this.pickupTime,
    this.deliveryTime,
  });

  /// Convert legacy CargoJob to new Delivery model
  Delivery toDelivery(String driverId) => Delivery(
    id: id,
    driverId: driverId,
    vehicleType: VehicleType.pickup, // Default for legacy cargo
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
    cargoDescription: cargoDescription,
    createdAt: createdAt,
    pickedUpAt: pickupTime,
    deliveredAt: deliveryTime,
    fareTotal: price.ceil(),
    commission: (price * 0.13).ceil(),
    podPhotos: podPhotos,
    signature: signature,
    receiverName: receiverName,
    status: _convertStatus(status),
    cancellationReason: cancellationReason,
  );

  DeliveryStatus _convertStatus(CargoJobStatus oldStatus) {
    switch (oldStatus) {
      case CargoJobStatus.assigned:
        return DeliveryStatus.assigned;
      case CargoJobStatus.onWayToPickup:
        return DeliveryStatus.onWayToPickup;
      case CargoJobStatus.arrivedAtPickup:
        return DeliveryStatus.arrivedAtPickup;
      case CargoJobStatus.cargoPickedUp:
        return DeliveryStatus.cargoPickedUp;
      case CargoJobStatus.enRouteToDelivery:
        return DeliveryStatus.enRouteToDelivery;
      case CargoJobStatus.delivered:
        return DeliveryStatus.delivered;
      case CargoJobStatus.cancelled:
        return DeliveryStatus.cancelled;
    }
  }

  CargoJob copyWith({
    CargoJobStatus? status,
    DateTime? pickupTime,
    DateTime? deliveryTime,
    List<String>? podPhotos,
    String? signature,
    String? receiverName,
    String? cancellationReason,
  }) {
    return CargoJob(
      id: id,
      price: price,
      createdAt: createdAt,
      completedAt: completedAt,
      cancellationReason: cancellationReason ?? this.cancellationReason,
      pickupAddress: pickupAddress,
      deliveryAddress: deliveryAddress,
      pickupLat: pickupLat,
      pickupLng: pickupLng,
      deliveryLat: deliveryLat,
      deliveryLng: deliveryLng,
      customerName: customerName,
      customerPhone: customerPhone,
      distance: distance,
      weight: weight,
      cargoType: cargoType,
      cargoDescription: cargoDescription,
      status: status ?? this.status,
      podPhotos: podPhotos ?? this.podPhotos,
      signature: signature ?? this.signature,
      receiverName: receiverName ?? this.receiverName,
      pickupTime: pickupTime ?? this.pickupTime,
      deliveryTime: deliveryTime ?? this.deliveryTime,
    );
  }
}
