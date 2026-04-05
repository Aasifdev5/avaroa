class DeliveryOffer {
  final String id;
  final String pickupAddress;
  final String deliveryAddress;
  final double pickupLat;
  final double pickupLng;
  final double deliveryLat;
  final double deliveryLng;
  final String customerName;
  final String customerPhone;
  final int estimatedDuration;
  final DateTime expiresAt;
  final DateTime createdAt;

  DeliveryOffer({
    required this.id,
    required this.pickupAddress,
    required this.deliveryAddress,
    required this.pickupLat,
    required this.pickupLng,
    required this.deliveryLat,
    required this.deliveryLng,
    required this.customerName,
    required this.customerPhone,
    required this.estimatedDuration,
    required this.expiresAt,
    required this.createdAt,
  });

  factory DeliveryOffer.fromJson(Map<String, dynamic> json) {
    return DeliveryOffer(
      id: json['id']?.toString() ?? '',
      pickupAddress: json['pickup_address'] ?? '',
      deliveryAddress: json['delivery_address'] ?? '',
      pickupLat: (json['pickup_lat'] ?? 0).toDouble(),
      pickupLng: (json['pickup_lng'] ?? 0).toDouble(),
      deliveryLat: (json['delivery_lat'] ?? 0).toDouble(),
      deliveryLng: (json['delivery_lng'] ?? 0).toDouble(),
      customerName: json['customer_name'] ?? 'Guest',
      customerPhone: json['customer_phone'] ?? '',
      estimatedDuration: json['estimated_duration'] ?? 10,
      expiresAt: json['expires_at'] != null
          ? DateTime.parse(json['expires_at'])
          : DateTime.now().add(const Duration(seconds: 30)),
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
    );
  }
}

// Simple class for an Active Trip
class Delivery {
  final String id;
  final String status;

  Delivery({required this.id, required this.status});

  factory Delivery.fromJson(Map<String, dynamic> json) {
    return Delivery(
      id: json['id'].toString(),
      status: json['status'] ?? 'pending',
    );
  }
}
