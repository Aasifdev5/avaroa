// lib/core/enums/app_enums.dart
import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

/// Service Type - Delivery/Cargo only
enum ServiceType {
  none,
  delivery, // Cargo/Delivery mode only (no taxi)
}

/// Driver Status
enum DriverStatus {
  offline, // Cannot receive offers
  online, // Available for delivery offers
  blocked, // LOW_BALANCE - cannot go online
  onDelivery, // Active delivery in progress
}

/// Delivery Status Workflow (Cargo-focused)
/// assigned -> onWayToPickup -> arrivedAtPickup -> cargoPickedUp -> enRouteToDelivery -> delivered
enum DeliveryStatus {
  assigned, // Offer received, not yet accepted
  onWayToPickup, // ACCEPTED: EN ROUTE to pickup
  arrivedAtPickup, // ARRIVED at pickup location
  cargoPickedUp, // PICKED UP: cargo loaded
  enRouteToDelivery, // In transit to destination
  delivered, // DELIVERED: completed, commission deducted
  cancelled, // CANCELLED: with reason
}

// Alias for backward compatibility - JobStatus maps to DeliveryStatus
typedef JobStatus = DeliveryStatus;

/// Vehicle Types (7 types - all for delivery/cargo)
enum VehicleType {
  motorcycle, // 🏍️ Moto - small packages
  mototaxi, // 🛺 Torito - medium packages
  car, // 🚗 Automóvil - documents/small cargo
  suv, // 🚙 Vagoneta - medium cargo
  minivan, // 🚐 Minivan - large cargo
  pickup, // 🛻 Camioneta - heavy cargo
  bicycle, // 🚲 Bicicleta - eco-friendly delivery
}

extension VehicleTypeExtension on VehicleType {
  String get displayName {
    switch (this) {
      case VehicleType.motorcycle:
        return 'Moto';
      case VehicleType.mototaxi:
        return 'Torito';
      case VehicleType.car:
        return 'Automóvil';
      case VehicleType.suv:
        return 'Vagoneta';
      case VehicleType.minivan:
        return 'Minivan';
      case VehicleType.pickup:
        return 'Camioneta';
      case VehicleType.bicycle:
        return 'Bicicleta';
    }
  }

  String get icon {
    switch (this) {
      case VehicleType.motorcycle:
        return '🏍️';
      case VehicleType.mototaxi:
        return '🛺';
      case VehicleType.car:
        return '🚗';
      case VehicleType.suv:
        return '🚙';
      case VehicleType.minivan:
        return '🚐';
      case VehicleType.pickup:
        return '🛻';
      case VehicleType.bicycle:
        return '🚲';
    }
  }

  /// Cargo capacity description for delivery
  String get capacityDescription {
    switch (this) {
      case VehicleType.motorcycle:
        return 'Hasta 20kg - Paquetes pequeños';
      case VehicleType.mototaxi:
        return 'Hasta 50kg - Paquetes medianos';
      case VehicleType.car:
        return 'Hasta 100kg - Documentos/Carga ligera';
      case VehicleType.suv:
        return 'Hasta 200kg - Carga mediana';
      case VehicleType.minivan:
        return 'Hasta 500kg - Carga grande';
      case VehicleType.pickup:
        return 'Hasta 1000kg - Carga pesada';
      case VehicleType.bicycle:
        return 'Hasta 15kg - Entregas eco';
    }
  }

  /// All vehicle types use same per-minute rate (configurable per type in future)
  double get ratePerMinute => 1.20; // Bs per minute
}

/// Transaction Types for Wallet
enum TransactionType {
  topup, // Approved top-up (admin validated via WhatsApp)
  commissionDebit, // 13% per completed delivery
  adjustment, // Manual adjustment by admin
}

/// Top-up Request Status
enum TopUpStatus {
  pending, // Awaiting admin validation of WhatsApp receipt
  approved, // Credited to wallet
  rejected, // Rejected by admin
}

/// Extension for UI
extension ServiceTypeExtension on ServiceType {
  String get displayName => 'Delivery Driver';
  String get icon => '🚚';
  Color get color => AppColors.cargoPrimary; // Use cargo color for delivery
}

// DEPRECATED: Legacy enums for migration (will be removed)
@Deprecated('Use DriverStatus instead')
enum AvailabilityStatus { offline, online, busy, onTrip }

@Deprecated('Use DeliveryStatus instead')
enum TaxiJobStatus {
  lookingForRide,
  arriving,
  arrived,
  tripStarted,
  tripCompleted,
  cancelled,
}

@Deprecated('Use VehicleType instead')
enum RideType { economy, comfort, premium, xl }

@Deprecated('Use DeliveryStatus instead')
enum CargoJobStatus {
  assigned,
  onWayToPickup,
  arrivedAtPickup,
  cargoPickedUp,
  enRouteToDelivery,
  delivered,
  cancelled,
}
