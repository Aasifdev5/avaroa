import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/reverb_service.dart';
import '../services/api_service.dart';

import '../data/models/delivery.dart';

final deliveryProvider =
    StateNotifierProvider<DeliveryNotifier, DeliveryState>((ref) {
  return DeliveryNotifier();
});

class DeliveryState {
  final List<DeliveryOffer> availableDeliveries;
  final Delivery? activeDelivery;
  final bool isOnline;
  final String? error;

  DeliveryState({
    this.availableDeliveries = const [],
    this.activeDelivery,
    this.isOnline = false,
    this.error,
  });

  DeliveryState copyWith({
    List<DeliveryOffer>? availableDeliveries,
    Delivery? activeDelivery,
    bool? isOnline,
    String? error,
  }) {
    return DeliveryState(
      availableDeliveries: availableDeliveries ?? this.availableDeliveries,
      activeDelivery: activeDelivery ?? this.activeDelivery,
      isOnline: isOnline ?? this.isOnline,
      error: error,
    );
  }
}

class DeliveryNotifier extends StateNotifier<DeliveryState> {
  final ReverbService _reverb = ReverbService();
  final Map<String, Timer> _expiryTimers = {};
  StreamSubscription? _eventSub;
  Timer? _locationTimer;
  int? _driverId;

  DeliveryNotifier() : super(DeliveryState());

  Future<void> initialize(String token, int driverId) async {
    _driverId = driverId;
    ApiService.setToken(token);

    // Fixed: Added driverId parameter
    await _reverb.connect(authToken: token, driverId: driverId);

    // Fixed: Use correct method name
    _reverb.subscribeToChannel('delivery.requests.all');
    _reverb.subscribeToDriverChannel(driverId);

    _eventSub = _reverb.events.listen(_handleEvent);
  }

  void _handleEvent(Map<String, dynamic> event) {
    final eventName = event['event'];
    final data = event['data'];

    switch (eventName) {
      case 'delivery.new':
        _onNewDelivery(data);
        break;
      case 'delivery.accepted':
        _onDeliveryAccepted(data);
        break;
      case 'delivery.expired':
        _removeDelivery(data['trip_id'].toString());
        break;
      case 'trip.status.changed':
        _loadActiveDelivery(data['trip_id'].toString());
        break;
    }
  }

  void _onNewDelivery(Map<String, dynamic> data) {
    final delivery = DeliveryOffer.fromJson(data['job']);
    if (!state.availableDeliveries.any((d) => d.id == delivery.id)) {
      state = state.copyWith(
        availableDeliveries: [...state.availableDeliveries, delivery],
      );

      final timeLeft = delivery.expiresAt.difference(DateTime.now()).inSeconds;
      if (timeLeft > 0) {
        _expiryTimers[delivery.id]?.cancel();
        _expiryTimers[delivery.id] = Timer(Duration(seconds: timeLeft), () {
          _removeDelivery(delivery.id);
        });
      }
    }
  }

  void _onDeliveryAccepted(Map<String, dynamic> data) {
    final tripId = data['trip_id'].toString();
    if (data['driver']?['id'] == _driverId) {
      _loadActiveDelivery(tripId);
    } else {
      _removeDelivery(tripId);
    }
  }

  void _removeDelivery(String id) {
    _expiryTimers[id]?.cancel();
    _expiryTimers.remove(id);
    state = state.copyWith(
      availableDeliveries:
          state.availableDeliveries.where((d) => d.id != id).toList(),
    );
  }

  Future<void> acceptDelivery(String deliveryId) async {
    try {
      final response =
          await ApiService.post('/deliveries/$deliveryId/accept', {});
      state = state.copyWith(
        activeDelivery: Delivery.fromJson(response['trip']),
        availableDeliveries: [],
      );
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }

  Future<void> _loadActiveDelivery(String tripId) async {
    try {
      final response = await ApiService.get('/trips/$tripId');
      state =
          state.copyWith(activeDelivery: Delivery.fromJson(response['trip']));
    } catch (e) {
      state = state.copyWith(error: "Failed to load trip: $e");
    }
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    _locationTimer?.cancel();
    _expiryTimers.forEach((_, timer) => timer.cancel());
    _reverb.disconnect();
    super.dispose();
  }
}
