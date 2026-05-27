import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

/// Service Type - Mixed flow: Taxi and Delivery
enum ServiceType {
  none,
  mototaxi, // 🛵 Motorcycle as passenger transport (NO POD)
  motoFlash, // ⚡ Motorcycle as delivery (POD required)
  taxi, // 🚕 Car/Minivan/Torito as passenger transport (NO POD)
  cargo, // 📦 Car/Minivan/Truck/Torito as cargo (POD required)
  delivery, // 📦 Bicycle/Motorcycle as delivery (POD required)
  smallCargo, // 📦 Torito small cargo (POD required)
}

/// Service Type Configuration - determines if POD is required
extension ServiceTypeExtension on ServiceType {
  bool get requiresPod {
    switch (this) {
      case ServiceType.mototaxi:
      case ServiceType.taxi:
        return false; // Passenger services - NO POD
      case ServiceType.motoFlash:
      case ServiceType.cargo:
      case ServiceType.delivery:
      case ServiceType.smallCargo:
        return true; // Delivery/Cargo services - POD required
      case ServiceType.none:
        return false;
    }
  }

  String get displayName {
    switch (this) {
      case ServiceType.mototaxi:
        return 'Mototaxi';
      case ServiceType.motoFlash:
        return 'Moto Flash';
      case ServiceType.taxi:
        return 'Taxi';
      case ServiceType.cargo:
        return 'Cargo';
      case ServiceType.delivery:
        return 'Delivery';
      case ServiceType.smallCargo:
        return 'Carga Pequeña';
      case ServiceType.none:
        return 'Ninguno';
    }
  }

  String get icon {
    switch (this) {
      case ServiceType.mototaxi:
        return '🛵';
      case ServiceType.motoFlash:
        return '⚡';
      case ServiceType.taxi:
        return '🚕';
      case ServiceType.cargo:
        return '📦';
      case ServiceType.delivery:
        return '📦';
      case ServiceType.smallCargo:
        return '📦';
      case ServiceType.none:
        return '';
    }
  }
}

/// Driver Status
enum DriverStatus {
  offline, // Cannot receive offers
  online, // Available for delivery offers
  blocked, // LOW_BALANCE - cannot go online
  onDelivery, // Active delivery in progress
}

/// Delivery Status Workflow (Mixed flow)
/// assigned -> onWayToPickup -> arrivedAtPickup -> cargoPickedUp -> enRouteToDelivery -> delivered
enum DeliveryStatus {
  assigned, // Offer received, not yet accepted
  onWayToPickup, // ACCEPTED: EN ROUTE to pickup
  arrivedAtPickup, // ARRIVED at pickup location
  cargoPickedUp, // PICKED UP: cargo loaded / passenger picked up
  enRouteToDelivery, // In transit to destination
  delivered, // DELIVERED: completed, commission deducted
  cancelled, // CANCELLED: with reason
}

// Alias for backward compatibility - JobStatus maps to DeliveryStatus
typedef JobStatus = DeliveryStatus;

/// Vehicle Types (6 official categories per client requirements)
enum VehicleType {
  motorcycle, // 🛵 Moto - Mototaxi, Moto Flash
  car, // 🚗 Auto - Taxi, Cargo
  minivan, // 🚐 Minivan - Taxi, Cargo
  truck, // 🚚 Camión - Cargo only (NO passengers)
  torito, // 🚜 Torito - Taxi, Small Cargo
  bicycle, // 🚲 Bicicleta - Delivery only
}

extension VehicleTypeExtension on VehicleType {
  String get displayName {
    switch (this) {
      case VehicleType.motorcycle:
        return 'Moto';
      case VehicleType.car:
        return 'Auto';
      case VehicleType.minivan:
        return 'Minivan';
      case VehicleType.truck:
        return 'Camión';
      case VehicleType.torito:
        return 'Torito';
      case VehicleType.bicycle:
        return 'Bicicleta';
    }
  }

  String get icon {
    switch (this) {
      case VehicleType.motorcycle:
        return '🛵';
      case VehicleType.car:
        return '🚗';
      case VehicleType.minivan:
        return '🚐';
      case VehicleType.truck:
        return '🚚';
      case VehicleType.torito:
        return '🚜';
      case VehicleType.bicycle:
        return '🚲';
    }
  }

  /// Vehicle category description
  String get description {
    switch (this) {
      case VehicleType.motorcycle:
        return 'Mototaxi y Moto Flash';
      case VehicleType.car:
        return 'Taxi y Cargo';
      case VehicleType.minivan:
        return 'Taxi y Cargo';
      case VehicleType.truck:
        return 'Cargo y Mudanzas (NO pasajeros)';
      case VehicleType.torito:
        return 'Taxi y Carga Pequeña';
      case VehicleType.bicycle:
        return 'Delivery (Solo entregas)';
    }
  }

  /// Available services for this vehicle type
  List<ServiceType> get availableServices {
    switch (this) {
      case VehicleType.motorcycle:
        return [ServiceType.mototaxi, ServiceType.motoFlash];
      case VehicleType.car:
        return [ServiceType.taxi, ServiceType.cargo];
      case VehicleType.minivan:
        return [ServiceType.taxi, ServiceType.cargo];
      case VehicleType.truck:
        return [ServiceType.cargo]; // NO passenger transport
      case VehicleType.torito:
        return [ServiceType.taxi, ServiceType.smallCargo];
      case VehicleType.bicycle:
        return [ServiceType.delivery]; // Delivery only
    }
  }

  /// Can this vehicle transport people?
  bool get canTransportPeople {
    switch (this) {
      case VehicleType.truck:
      case VehicleType.bicycle:
        return false;
      default:
        return true;
    }
  }

  /// Cargo capacity description
  String get capacityDescription {
    switch (this) {
      case VehicleType.motorcycle:
        return 'Hasta 50kg - Paquetes pequeños';
      case VehicleType.car:
        return 'Hasta 300kg - Documentos/Carga ligera';
      case VehicleType.minivan:
        return 'Hasta 600kg - Carga mediana';
      case VehicleType.truck:
        return 'Hasta 1500kg - Carga pesada/Mudanzas';
      case VehicleType.torito:
        return 'Hasta 80kg - Paquetes medianos';
      case VehicleType.bicycle:
        return 'Hasta 20kg - Entregas eco';
    }
  }

  /// All vehicle types use same per-minute rate (configurable per type in future)
  double get ratePerMinute => 1.15; // Bs per minute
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
extension ServiceTypeUIExtension on ServiceType {
  Color get color => AppColors.cargoPrimary;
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
