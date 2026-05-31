import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants/api_constants.dart';
import '../services/api_service.dart';
import '../services/reverb_service.dart';
import '../data/models/job_model.dart';
import '../data/models/notification_model.dart';
import '../core/enums/app_enums.dart';

final jobProvider = StateNotifierProvider<JobNotifier, JobState>((ref) {
  return JobNotifier();
});

class JobState {
  final List<JobOffer> availableOffers;
  final Job? activeJob;
  final List<Job> jobHistory;
  final bool isLoading;
  final String? error;
  final bool hasActiveJobCheck;
  final bool isWebSocketConnected;
  final List<AppNotification> notifications;

  JobState({
    this.availableOffers = const [],
    this.activeJob,
    this.jobHistory = const [],
    this.isLoading = false,
    this.error,
    this.hasActiveJobCheck = false,
    this.isWebSocketConnected = false,
    this.notifications = const [],
  });

  JobState copyWith({
    List<JobOffer>? availableOffers,
    Job? activeJob,
    List<Job>? jobHistory,
    bool? isLoading,
    String? error,
    bool? hasActiveJobCheck,
    bool? isWebSocketConnected,
    List<AppNotification>? notifications,
    bool clearError = false,
    bool clearActiveJob = false,
  }) {
    return JobState(
      availableOffers: availableOffers ?? this.availableOffers,
      activeJob: clearActiveJob ? null : (activeJob ?? this.activeJob),
      jobHistory: jobHistory ?? this.jobHistory,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      hasActiveJobCheck: hasActiveJobCheck ?? this.hasActiveJobCheck,
      isWebSocketConnected: isWebSocketConnected ?? this.isWebSocketConnected,
      notifications: notifications ?? this.notifications,
    );
  }
}

class JobNotifier extends StateNotifier<JobState> {
  JobNotifier() : super(JobState());

  StreamSubscription? _webSocketSubscription;
  StreamSubscription? _statusSubscription;
  Timer? _connectionMonitorTimer;
  final _reverb = ReverbService();
  int? _currentDriverId;
  String? _authToken;
  bool _isWebSocketInitialized = false;

  bool get isWebSocketInitialized => _isWebSocketInitialized;
  bool get isWebSocketConnected => _reverb.isConnected;

  // ==================== WORKING HOURS (Bolivia UTC-4) ====================
  bool get isWithinBotWorkingHours {
    final nowUtc = DateTime.now().toUtc();
    final boliviaTime = nowUtc.subtract(const Duration(hours: 4));
    final hour = boliviaTime.hour;
    return hour >= 8 && hour < 23;
  }

  String get workingHoursMessage {
    return 'Nuestro horario de atencion es de 8:00 AM a 11:00 PM (hora Bolivia, UTC-4). '
        'Por favor, intenta de nuevo durante nuestro horario de trabajo.';
  }

  // ==================== POD / MIXED FLOW LOGIC ====================
  bool requiresPod(Job? job) {
    if (job == null) return true;
    return job.serviceType.requiresPod;
  }

  bool offerRequiresPod(JobOffer? offer) {
    if (offer == null) return true;
    return offer.serviceType.requiresPod;
  }

  // ==================== FARE CALCULATION ====================
  double calculateFare({
    required double baseFare,
    required double distanceKm,
    required double perKmRate,
    required double minimumFare,
  }) {
    if (distanceKm <= 0) return minimumFare > 0 ? minimumFare : baseFare;
    final calculated = baseFare + (distanceKm * perKmRate);
    return calculated < minimumFare ? minimumFare : calculated;
  }

  int get unreadCount => state.notifications.where((n) => !n.isRead).length;

  void markNotificationAsRead(String notificationId) {
    final updated = state.notifications.map((n) {
      if (n.id == notificationId) return n.copyWith(isRead: true);
      return n;
    }).toList();
    state = state.copyWith(notifications: updated);
  }

  void markAllNotificationsAsRead() {
    final updated =
        state.notifications.map((n) => n.copyWith(isRead: true)).toList();
    state = state.copyWith(notifications: updated);
  }

  void clearNotification(String notificationId) {
    final updated =
        state.notifications.where((n) => n.id != notificationId).toList();
    state = state.copyWith(notifications: updated);
  }

  void clearAllNotifications() {
    state = state.copyWith(notifications: []);
  }

  AppNotification _createNotification({
    required String title,
    required String body,
    required NotificationType type,
    String? tripId,
    IconData icon = Icons.notifications,
  }) {
    return AppNotification(
      id: '${type.name}_${tripId ?? ""}_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      body: body,
      time: DateTime.now(),
      type: type,
      tripId: tripId,
      icon: icon,
    );
  }

  // ==================== CRITICAL FIX: App Resume Handler ====================
  /// Call this when app resumes from background to restore jobs
  Future<void> onAppResumed() async {
    debugPrint('App resumed - refreshing jobs...');

    // CRITICAL FIX #1: Re-fetch available jobs from API on resume
    // WebSocket jobs are ephemeral - they disappear when connection drops
    await fetchAvailableJobs();

    // CRITICAL FIX #2: Re-check active delivery
    await getActiveDelivery();

    // CRITICAL FIX #3: Ensure WebSocket is connected
    if (_currentDriverId != null) {
      ensureWebSocketConnection(_currentDriverId!);
    }
  }

  void initializeWebSocket(int driverId) {
    // CRITICAL FIX: If already initialized and connected, just ensure subscriptions
    if (_isWebSocketInitialized && _reverb.isConnected) {
      debugPrint('WebSocket already initialized and connected');
      _subscribeToChannels(driverId);
      return;
    }

    _currentDriverId = driverId;
    _isWebSocketInitialized = true;

    _statusSubscription?.cancel();
    _webSocketSubscription?.cancel();
    _connectionMonitorTimer?.cancel();

    _statusSubscription = _reverb.statusStream.listen((status) {
      final connected = status == WebSocketStatus.connected;
      debugPrint('WebSocket status changed: $status -> connected=$connected');

      if (state.isWebSocketConnected != connected) {
        state = state.copyWith(isWebSocketConnected: connected);
      }

      if (connected && _currentDriverId != null) {
        _subscribeToChannels(_currentDriverId!);
        // CRITICAL FIX #4: When WebSocket reconnects, fetch available jobs from API
        // because any jobs broadcast while disconnected are lost forever
        debugPrint(
            'WebSocket reconnected - fetching available jobs from API...');
        fetchAvailableJobs();
      }
    });

    _webSocketSubscription = _reverb.events.listen((event) {
      debugPrint('WEBSOCKET EVENT RECEIVED');
      debugPrint('Event name: ${event["event"]}');
      debugPrint('Channel: ${event["channel"]}');
      debugPrint('Data: ${jsonEncode(event["data"])}');
      _handleWebSocketEvent(event);
    });

    if (!_reverb.isConnected && !_reverb.isConnecting) {
      _connectWebSocket(driverId);
    } else if (_reverb.isConnected) {
      _subscribeToChannels(driverId);
    }

    _startConnectionMonitor();
  }

  void ensureWebSocketConnection(int driverId) {
    if (_reverb.isConnected) {
      debugPrint('WebSocket already connected');
      return;
    }

    debugPrint('Ensuring WebSocket connection...');
    _currentDriverId = driverId;

    if (!_isWebSocketInitialized) {
      initializeWebSocket(driverId);
    } else if (!_reverb.isConnecting) {
      _connectWebSocket(driverId);
    }
  }

  void forceReconnectWebSocket(int driverId) {
    debugPrint('Force reconnecting WebSocket...');
    _reverb.disconnect();
    _connectWebSocket(driverId);
  }

  void _startConnectionMonitor() {
    _connectionMonitorTimer?.cancel();
    _connectionMonitorTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      final actualConnected = _reverb.isConnected;
      if (state.isWebSocketConnected != actualConnected) {
        debugPrint('[Monitor] Syncing state: connected=$actualConnected');
        state = state.copyWith(isWebSocketConnected: actualConnected);
      }

      if (!actualConnected &&
          !_reverb.isConnecting &&
          _currentDriverId != null &&
          _authToken != null) {
        debugPrint('[Monitor] WebSocket offline, reconnecting...');
        _connectWebSocket(_currentDriverId!);
      }
    });
  }

  Future<void> _connectWebSocket(int driverId) async {
    try {
      await ApiService.initialize();
      final token = await ApiService.getToken();

      if (token == null || token.isEmpty) {
        debugPrint('No token for WebSocket');
        state = state.copyWith(
          isWebSocketConnected: false,
          error: 'Autenticacion requerida para conexion WebSocket',
        );
        return;
      }

      _authToken = token;
      debugPrint('Starting WebSocket connection...');
      await _reverb.connect(authToken: token, driverId: driverId);
    } catch (e) {
      debugPrint('WebSocket connect exception: $e');
      state = state.copyWith(
        isWebSocketConnected: false,
        error: 'Fallo conexion WebSocket: $e',
      );
    }
  }

  void _subscribeToChannels(int driverId) {
    debugPrint('Subscribing to channels for driver: $driverId');

    _reverb.subscribeToPublicChannel('delivery.requests.all');
    _reverb.subscribeToDriverChannel(driverId);

    if (state.activeJob != null) {
      _reverb.subscribeToTripChannel(int.parse(state.activeJob!.id));
    }

    _reverb.checkSubscriptions();
  }

  void _handleWebSocketEvent(Map<String, dynamic> event) {
    final eventName = event['event'];
    final channel = event['channel'];
    final data = event['data'];

    debugPrint('========================================');
    debugPrint('PROCESSING EVENT: $eventName');
    debugPrint('CHANNEL: $channel');
    debugPrint('DATA: ${jsonEncode(data)}');
    debugPrint('========================================');

    if (eventName == 'delivery.new' ||
        eventName == 'App\\Events\\NewDeliveryRequest' ||
        eventName.contains('NewDeliveryRequest')) {
      _handleNewDelivery(data);
      return;
    }

    if (eventName == 'delivery.accepted' ||
        eventName == 'App\\Events\\DeliveryAccepted') {
      _handleDeliveryAccepted(data);
      return;
    }

    if (eventName == 'delivery.expired' ||
        eventName == 'App\\Events\\DeliveryExpired') {
      _handleDeliveryExpired(data);
      return;
    }

    if (eventName == 'status.changed' ||
        eventName == 'App\\Events\\TripStatusChanged') {
      _handleStatusChanged(data);
      return;
    }

    if (eventName == 'trip.completed' ||
        eventName == 'App\\Events\\TripCompleted') {
      _handleTripCompleted(data);
      return;
    }

    if (eventName == 'trip.cancelled' ||
        eventName == 'App\\Events\\TripCancelled') {
      _handleTripCancelled(data);
      return;
    }

    debugPrint('Unknown event type: $eventName');
  }

  void _handleNewDelivery(dynamic data) {
    try {
      debugPrint('Processing new delivery...');
      Map<String, dynamic> actualData;
      if (data is String) {
        actualData = jsonDecode(data);
      } else if (data is Map) {
        actualData = Map<String, dynamic>.from(data);
      } else {
        debugPrint('Unknown data type: ${data.runtimeType}');
        return;
      }

      final jobData = actualData['job'] ?? actualData;
      if (jobData == null) {
        debugPrint('No job data in event');
        return;
      }

      final tripId = jobData['id']?.toString();
      if (tripId == null) return;

      if (state.availableOffers.any((o) => o.id == tripId)) {
        debugPrint('Trip $tripId already exists, skipping');
        return;
      }

      final offer = _parseJobOfferFromWebSocket(actualData);
      final updatedOffers = [offer, ...state.availableOffers];

      final notification = _createNotification(
        title: 'Nueva Solicitud de Envio!',
        body: 'Desde: ${offer.pickupAddress}\nHasta: ${offer.deliveryAddress}',
        type: NotificationType.newJob,
        tripId: offer.id,
        icon: Icons.local_shipping,
      );

      state = state.copyWith(
        availableOffers: updatedOffers,
        notifications: [notification, ...state.notifications],
      );
      debugPrint('NEW DELIVERY ADDED: ${offer.id}');
    } catch (e, stackTrace) {
      debugPrint('Error in new delivery: $e');
      debugPrint(stackTrace.toString());
    }
  }

  void _handleDeliveryAccepted(dynamic data) {
    try {
      Map<String, dynamic> actualData;
      if (data is String) {
        actualData = jsonDecode(data);
      } else if (data is Map) {
        actualData = Map<String, dynamic>.from(data);
      } else {
        return;
      }

      final tripId = actualData['trip_id']?.toString();
      if (tripId == null) return;

      if (state.activeJob?.id == tripId) {
        debugPrint('Confirmed our acceptance of trip $tripId');
        return;
      }

      if (state.availableOffers.any((o) => o.id == tripId)) {
        final offer = state.availableOffers.firstWhere((o) => o.id == tripId);
        final updated =
            state.availableOffers.where((o) => o.id != tripId).toList();

        final notification = _createNotification(
          title: 'Trabajo No Disponible',
          body:
              'El envio a ${offer.deliveryAddress} fue aceptado por otro conductor',
          type: NotificationType.jobTaken,
          tripId: tripId,
          icon: Icons.person_outline,
        );

        state = state.copyWith(
          availableOffers: updated,
          notifications: [notification, ...state.notifications],
        );
        debugPrint('Trip $tripId accepted by another driver');
      }
    } catch (e) {
      debugPrint('Error in delivery accepted: $e');
    }
  }

  void _handleDeliveryExpired(dynamic data) {
    try {
      Map<String, dynamic> actualData;
      if (data is String) {
        actualData = jsonDecode(data);
      } else if (data is Map) {
        actualData = Map<String, dynamic>.from(data);
      } else {
        return;
      }

      final tripId = actualData['trip_id']?.toString();
      if (tripId == null) return;

      final updated =
          state.availableOffers.where((o) => o.id != tripId).toList();

      String body = 'La solicitud de envio ha expirado';
      try {
        final offer = state.availableOffers.firstWhere((o) => o.id == tripId);
        body =
            'El envio de ${offer.pickupAddress} a ${offer.deliveryAddress} ha expirado';
      } catch (_) {}

      final notification = _createNotification(
        title: 'Envio Expirado',
        body: body,
        type: NotificationType.jobExpired,
        tripId: tripId,
        icon: Icons.timer_off,
      );

      state = state.copyWith(
        availableOffers: updated,
        notifications: [notification, ...state.notifications],
      );
      debugPrint('Expired delivery removed: $tripId');
    } catch (e) {
      debugPrint('Error in expiry: $e');
    }
  }

  void _handleStatusChanged(dynamic data) {
    try {
      Map<String, dynamic> actualData;
      if (data is String) {
        actualData = jsonDecode(data);
      } else if (data is Map) {
        actualData = Map<String, dynamic>.from(data);
      } else {
        return;
      }

      final tripData = actualData['trip'] ?? actualData;
      if (tripData == null) return;

      final tripId = tripData['id']?.toString();
      final newStatus = tripData['status'];

      if (tripId == null || newStatus == null) return;

      if (state.activeJob?.id == tripId) {
        final normalizedStatus = newStatus.toString().toLowerCase().trim();

        if (normalizedStatus == 'cancelled' ||
            normalizedStatus == 'completed' ||
            normalizedStatus == 'delivered') {
          final endedJob = state.activeJob!.copyWith(
            status: normalizedStatus == 'cancelled'
                ? JobStatus.cancelled
                : JobStatus.delivered,
          );

          _reverb.unsubscribeFromChannel('delivery.trip.$tripId');

          final displayId = tripId.length > 8 ? tripId.substring(0, 8) : tripId;

          final notification = _createNotification(
            title: normalizedStatus == 'cancelled'
                ? 'Viaje Finalizado'
                : 'Viaje Completado',
            body: 'Viaje #$displayId esta ahora $normalizedStatus',
            type: normalizedStatus == 'cancelled'
                ? NotificationType.tripCancelled
                : NotificationType.tripCompleted,
            tripId: tripId,
            icon: normalizedStatus == 'cancelled'
                ? Icons.cancel_outlined
                : Icons.check_circle_outline,
          );

          state = state.copyWith(
            activeJob: null,
            jobHistory: [endedJob, ...state.jobHistory],
            clearActiveJob: true,
            notifications: [notification, ...state.notifications],
          );

          debugPrint('Trip $tripId ended via status change: $newStatus');
          return;
        }

        final status = _parseTripStatus(newStatus);
        final updatedJob = state.activeJob!.copyWith(status: status);
        state = state.copyWith(activeJob: updatedJob);
        debugPrint('Status updated for active trip $tripId: $newStatus');
      }
    } catch (e) {
      debugPrint('Error in status change: $e');
    }
  }

  void _handleTripCancelled(dynamic data) {
    try {
      debugPrint('Processing trip cancellation...');

      Map<String, dynamic> actualData;
      if (data is String) {
        actualData = jsonDecode(data);
      } else if (data is Map) {
        actualData = Map<String, dynamic>.from(data);
      } else {
        return;
      }

      final tripId = actualData['trip_id']?.toString();
      if (tripId == null) {
        debugPrint('No trip_id in cancellation');
        return;
      }

      debugPrint('Cancellation received for trip: $tripId');
      debugPrint('Current active job: ${state.activeJob?.id}');

      if (state.activeJob?.id == tripId) {
        final cancelledJob = state.activeJob!.copyWith(
          status: JobStatus.cancelled,
          cancellationReason: actualData['reason']?.toString(),
        );

        _reverb.unsubscribeFromChannel('delivery.trip.$tripId');

        final notification = _createNotification(
          title: 'Viaje Cancelado',
          body: actualData['reason'] != null
              ? 'Motivo: ${actualData['reason']}'
              : 'Tu viaje activo ha sido cancelado',
          type: NotificationType.tripCancelled,
          tripId: tripId,
          icon: Icons.cancel_outlined,
        );

        state = state.copyWith(
          activeJob: null,
          jobHistory: [cancelledJob, ...state.jobHistory],
          clearActiveJob: true,
          notifications: [notification, ...state.notifications],
        );

        debugPrint('Active trip CANCELLED via WebSocket: $tripId');
      } else {
        debugPrint('Cancellation does not match active job');
      }

      if (state.availableOffers.any((o) => o.id == tripId)) {
        final updated =
            state.availableOffers.where((o) => o.id != tripId).toList();
        state = state.copyWith(availableOffers: updated);
        debugPrint('Cancelled trip removed from available offers: $tripId');
      }
    } catch (e, stackTrace) {
      debugPrint('Error in trip cancelled: $e');
      debugPrint(stackTrace.toString());
    }
  }

  void _handleTripCompleted(dynamic data) {
    try {
      debugPrint('TRIP COMPLETED EVENT RECEIVED!');

      Map<String, dynamic> actualData;
      if (data is String) {
        actualData = jsonDecode(data);
      } else if (data is Map) {
        actualData = Map<String, dynamic>.from(data);
      } else {
        debugPrint('Unknown data type in trip completed');
        return;
      }

      final tripId = actualData['trip_id']?.toString();
      final driverId = actualData['driver_id'];

      debugPrint('Trip $tripId completed by driver $driverId');
      debugPrint('Current active job: ${state.activeJob?.id}');

      if (tripId != null && state.activeJob?.id == tripId) {
        final completedJob = state.activeJob!.copyWith(
          status: JobStatus.delivered,
          deliveredAt: DateTime.now(),
        );

        final displayId = tripId.length > 8 ? tripId.substring(0, 8) : tripId;

        final notification = _createNotification(
          title: 'Envio Entregado!',
          body: 'Excelente trabajo! El viaje #$displayId ha sido entregado.',
          type: NotificationType.tripCompleted,
          tripId: tripId,
          icon: Icons.check_circle_outline,
        );

        state = state.copyWith(
          activeJob: null,
          jobHistory: [completedJob, ...state.jobHistory],
          clearActiveJob: true,
          notifications: [notification, ...state.notifications],
        );

        _reverb.unsubscribeFromChannel('delivery.trip.$tripId');

        debugPrint('Forcing refresh of available jobs after completion...');
        _refreshAvailableJobsAfterCompletion();
      } else if (tripId != null &&
          state.availableOffers.any((o) => o.id == tripId)) {
        final updated =
            state.availableOffers.where((o) => o.id != tripId).toList();
        state = state.copyWith(availableOffers: updated);
      }
    } catch (e) {
      debugPrint('Error in trip completed: $e');
    }
  }

  Future<void> _refreshAvailableJobsAfterCompletion() async {
    try {
      debugPrint('Refreshing available jobs after trip completion...');
      await ApiService.initialize();
      final response = await ApiService.get(ApiConstants.deliveriesAvailable);

      if (response['success'] == true) {
        final List<dynamic> deliveries = response['deliveries'] ?? [];
        final offers = deliveries.map((d) => _parseJobOfferFromApi(d)).toList();

        state = state.copyWith(availableOffers: offers);
        debugPrint(
            'Refreshed ${offers.length} available jobs after completion');
      } else {
        debugPrint('Failed to refresh available jobs after completion');
      }
    } catch (e) {
      debugPrint('Error refreshing available jobs after completion: $e');
    }
  }

  JobOffer _parseJobOfferFromWebSocket(dynamic data) {
    final job = data['job'] ?? data;
    final pricing = job['pricing'] ?? {};
    final pickup = job['pickup'] ?? {};
    final delivery = job['delivery'] ?? {};
    final cargo = job['cargo'] ?? {};
    final customer = job['customer'] ?? {};

    DateTime expiresAt;
    try {
      expiresAt = DateTime.parse(data['expires_at'] ?? job['expires_at']);
    } catch (e) {
      expiresAt = DateTime.now().add(const Duration(minutes: 5));
    }

    DateTime createdAt;
    try {
      createdAt = DateTime.parse(job['created_at']);
    } catch (e) {
      createdAt = DateTime.now();
    }

    return JobOffer(
      id: job['id']?.toString() ?? '',
      vehicleType: _parseVehicleType(job['vehicle_required']),
      serviceType: _parseServiceType(
          job['service_type'] ?? job['serviceType'] ?? job['type'] ?? ''),
      pickupAddress: pickup['address'] ?? '',
      deliveryAddress: delivery['address'] ?? '',
      pickupLat: _toDouble(pickup['lat']),
      pickupLng: _toDouble(pickup['lng']),
      deliveryLat: _toDouble(delivery['lat']),
      deliveryLng: _toDouble(delivery['lng']),
      customerName: customer['name'] ?? 'Cliente',
      customerPhone: customer['phone'] ?? '',
      weight: _toDouble(cargo['weight']),
      cargoType: cargo['type'],
      estimatedDuration: pricing['estimated_duration'] ?? 20,
      expiresAt: expiresAt,
      createdAt: createdAt,
      estimatedFare: _toDouble(pricing['estimated_fare']),
      distance: null,
      customerNote: job['customer_note'] ?? customer['note'],
      baseFare: _toDouble(pricing['base_fare']),
      perKmRate: _toDouble(pricing['per_km_rate']),
      minimumFare: _toDouble(pricing['minimum_fare']),
      numPassengers: job['num_passengers'] != null
          ? (job['num_passengers'] as num).toInt()
          : null,
    );
  }

  Future<void> fetchAvailableJobs() async {
    debugPrint('fetchAvailableJobs()');
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      await ApiService.initialize();
      final response = await ApiService.get(ApiConstants.deliveriesAvailable);

      if (response['success'] != true) {
        throw Exception(response['message'] ?? 'Error al cargar trabajos');
      }

      final List<dynamic> deliveries = response['deliveries'] ?? [];
      final offers = deliveries.map((d) => _parseJobOfferFromApi(d)).toList();

      state = state.copyWith(availableOffers: offers, isLoading: false);
      debugPrint('${offers.length} trabajos disponibles cargados');
    } catch (e, stackTrace) {
      debugPrint('ERROR fetchAvailableJobs: $e');
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> getActiveDelivery() async {
    debugPrint('getActiveDelivery()');
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      await ApiService.initialize();
      final response = await ApiService.get(ApiConstants.deliveriesActive);

      final trip = response['trip'];
      final tripStatus = trip?['status']?.toString().toLowerCase() ?? '';

      final activeStatuses = [
        'accepted',
        'driver_arrived',
        'picked_up',
        'in_progress'
      ];

      final isCancelled = tripStatus == 'cancelled' ||
          trip?['cancelled_at'] != null ||
          trip?['cancelled_by'] != null;

      final isCompleted =
          tripStatus == 'completed' || tripStatus == 'delivered';

      final bool hasActive = response['has_active_delivery'] == true &&
          trip != null &&
          activeStatuses.contains(tripStatus) &&
          !isCancelled &&
          !isCompleted;

      if (hasActive) {
        final job = _tripToJob(trip);

        if (_reverb.isConnected) {
          _reverb.subscribeToTripChannel(int.parse(job.id));
        }

        state = state.copyWith(
            activeJob: job, isLoading: false, hasActiveJobCheck: true);
        debugPrint('Active delivery found: ${job.id}');
      } else {
        state = state.copyWith(
            activeJob: null, isLoading: false, hasActiveJobCheck: true);
        debugPrint(
            'No valid active delivery (status: $tripStatus, cancelled: $isCancelled, completed: $isCompleted)');
      }
    } catch (e, stackTrace) {
      debugPrint('Error getActiveDelivery: $e');
      state = state.copyWith(
          isLoading: false, error: e.toString(), hasActiveJobCheck: true);
    }
  }

  Future<void> acceptJob(String offerId) async {
    try {
      final offer = state.availableOffers.firstWhere(
        (o) => o.id == offerId,
        orElse: () => throw Exception('Oferta no encontrada'),
      );

      final response = await ApiService.post(
        ApiConstants.deliveryAccept(offerId),
        {},
      );

      if (response['success'] != true) {
        throw Exception(response['message'] ?? 'Error al aceptar trabajo');
      }

      final job = offer.toJob('CURRENT_DRIVER').copyWith(
            status: JobStatus.onWayToPickup,
            acceptedAt: DateTime.now(),
          );

      _reverb.subscribeToTripChannel(int.parse(offerId));

      final notification = _createNotification(
        title: 'Trabajo Aceptado!',
        body: 'Aceptaste el envio a ${offer.deliveryAddress}',
        type: NotificationType.newJob,
        tripId: offerId,
        icon: Icons.thumb_up,
      );

      state = state.copyWith(
        activeJob: job,
        availableOffers:
            state.availableOffers.where((o) => o.id != offerId).toList(),
        isLoading: false,
        clearError: true,
        notifications: [notification, ...state.notifications],
      );
      debugPrint('Trabajo aceptado: $offerId');
    } catch (e, stackTrace) {
      debugPrint('Error aceptando trabajo: $e');
      state = state.copyWith(isLoading: false, error: e.toString());
      rethrow;
    }
  }

  Future<void> rejectJob(String offerId) async {
    try {
      await ApiService.initialize();
      final response = await ApiService.post(
        ApiConstants.deliveryReject(offerId),
        {},
      );

      if (response['success'] != true) {
        throw Exception(response['message'] ?? 'Error al rechazar trabajo');
      }

      state = state.copyWith(
        availableOffers:
            state.availableOffers.where((o) => o.id != offerId).toList(),
      );
      debugPrint('Trabajo rechazado: $offerId');
    } catch (e) {
      state = state.copyWith(error: e.toString());
      debugPrint('Error rechazando trabajo: $e');
    }
  }

  Future<void> updateJobStatus(JobStatus newStatus, {String? reason}) async {
    if (state.activeJob == null) return;

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await ApiService.initialize();

      final jobId = state.activeJob!.id;
      final statusString = _jobStatusToApiString(newStatus);

      final response = await ApiService.post(
        ApiConstants.deliveryUpdateStatus(jobId),
        {'status': statusString, if (reason != null) 'reason': reason},
      );

      if (response['success'] != true) {
        throw Exception(response['message'] ?? 'Error al actualizar estado');
      }

      DateTime? pickedUpAt = state.activeJob!.pickedUpAt;
      if (newStatus == JobStatus.cargoPickedUp && pickedUpAt == null) {
        pickedUpAt = DateTime.now();
      }

      final updatedJob = state.activeJob!.copyWith(
        status: newStatus,
        pickedUpAt: pickedUpAt,
      );

      state = state.copyWith(activeJob: updatedJob, isLoading: false);
      debugPrint('Estado actualizado: $newStatus');
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      rethrow;
    }
  }

  Future<void> completeJob({
    required int tripId,
    required List<String> photos,
    required String? signature,
    required String receiverName,
    String? notes,
    double? lat,
    double? lng,
  }) async {
    if (signature == null) throw Exception('Firma requerida');

    state = state.copyWith(isLoading: true, clearError: true);

    try {
      await ApiService.initialize();

      final response = await ApiService.uploadPod(
        ApiConstants.deliveryComplete(tripId.toString()),
        photoPaths: photos,
        signaturePath: signature,
        receiverName: receiverName,
        notes: notes,
        lat: lat,
        lng: lng,
      );

      if (response['success'] != true) {
        throw Exception(response['message'] ?? 'Error al completar entrega');
      }

      final now = DateTime.now();
      final pickedUpAt = state.activeJob?.pickedUpAt ??
          now.subtract(const Duration(minutes: 20));
      final durationMinutes = now.difference(pickedUpAt).inMinutes;

      final completedJob = state.activeJob?.copyWith(
        status: JobStatus.delivered,
        deliveredAt: now,
        pickedUpAt: pickedUpAt,
        durationMinutes: durationMinutes,
        podPhotos: photos,
        signature: signature,
        receiverName: receiverName,
      );

      final notification = _createNotification(
        title: 'Envio Completado!',
        body: 'Has completado la entrega exitosamente!',
        type: NotificationType.tripCompleted,
        tripId: tripId.toString(),
        icon: Icons.check_circle,
      );

      if (completedJob != null) {
        state = state.copyWith(
          activeJob: null,
          jobHistory: [completedJob, ...state.jobHistory],
          isLoading: false,
          clearActiveJob: true,
          notifications: [notification, ...state.notifications],
        );
      }

      _reverb.unsubscribeFromChannel('delivery.trip.$tripId');

      debugPrint('Refreshing available jobs after API completion...');
      await fetchAvailableJobs();

      debugPrint('Entrega completada: $tripId');
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      rethrow;
    }
  }

  Future<void> completeTripSimple({
    required int tripId,
    double? lat,
    double? lng,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      await ApiService.initialize();

      final response = await ApiService.post(
        ApiConstants.deliveryCompleteSimple(tripId.toString()),
        {
          'lat': lat,
          'lng': lng,
        },
      );

      if (response['success'] != true) {
        throw Exception(response['message'] ?? 'Error al finalizar viaje');
      }

      final now = DateTime.now();
      final pickedUpAt = state.activeJob?.pickedUpAt ??
          now.subtract(const Duration(minutes: 20));
      final durationMinutes = now.difference(pickedUpAt).inMinutes;

      final completedJob = state.activeJob?.copyWith(
        status: JobStatus.delivered,
        deliveredAt: now,
        pickedUpAt: pickedUpAt,
        durationMinutes: durationMinutes,
      );

      final notification = _createNotification(
        title: 'Viaje Finalizado!',
        body: 'Has completado el viaje exitosamente.',
        type: NotificationType.tripCompleted,
        tripId: tripId.toString(),
        icon: Icons.check_circle,
      );

      if (completedJob != null) {
        state = state.copyWith(
          activeJob: null,
          jobHistory: [completedJob, ...state.jobHistory],
          isLoading: false,
          clearActiveJob: true,
          notifications: [notification, ...state.notifications],
        );
      }

      _reverb.unsubscribeFromChannel('delivery.trip.$tripId');
      await fetchAvailableJobs();

      debugPrint('Viaje simple completado: $tripId');
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      rethrow;
    }
  }

  Future<void> cancelJob(String reason) async {
    if (state.activeJob == null) return;

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final jobId = state.activeJob!.id;

      final cancelledJob = state.activeJob!.copyWith(
        status: JobStatus.cancelled,
        cancellationReason: reason,
      );

      final jobToHistory = cancelledJob;

      _reverb.unsubscribeFromChannel('delivery.trip.$jobId');

      final notification = _createNotification(
        title: 'Trabajo Cancelado',
        body:
            'Cancelaste el trabajo activo${reason.isNotEmpty ? ': $reason' : ''}',
        type: NotificationType.tripCancelled,
        tripId: jobId,
        icon: Icons.cancel,
      );

      state = state.copyWith(
        activeJob: null,
        jobHistory: [jobToHistory, ...state.jobHistory],
        clearActiveJob: true,
        notifications: [notification, ...state.notifications],
      );

      final response = await ApiService.post(
        ApiConstants.deliveryUpdateStatus(jobId),
        {'status': 'cancelled', 'reason': reason},
      );

      if (response['success'] != true) {
        debugPrint('API cancel returned false but UI already updated');
      }

      state = state.copyWith(isLoading: false);
      debugPrint('Trabajo cancelado: $jobId');
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      debugPrint('Error cancelando trabajo: $e');
    }
  }

  Future<void> fetchJobHistory() async {
    if (state.isLoading) return;

    state = state.copyWith(isLoading: true, clearError: true);

    try {
      await ApiService.initialize();
      final response = await ApiService.get(ApiConstants.deliveriesHistory);

      if (response['success'] != true) {
        throw Exception(response['message'] ?? 'Error al cargar historial');
      }

      List<dynamic> tripsData;
      if (response['data'] is List) {
        tripsData = response['data'];
      } else if (response['trips'] is List) {
        tripsData = response['trips'];
      } else if (response['history'] is List) {
        tripsData = response['history'];
      } else {
        tripsData = [];
      }

      final history = tripsData
          .map((trip) {
            try {
              return _tripToJob(trip);
            } catch (e) {
              debugPrint('Error parseando trip ${trip["id"]}: $e');
              return null;
            }
          })
          .where((job) => job != null)
          .cast<Job>()
          .toList();

      state = state.copyWith(jobHistory: history, isLoading: false);
      debugPrint('${history.length} items en historial');
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      debugPrint('Error cargando historial: $e');
    }
  }

  Future<Map<String, dynamic>?> fetchPodDetails(int tripId) async {
    try {
      await ApiService.initialize();
      final response = await ApiService.get(
        ApiConstants.deliveryGetPod(tripId.toString()),
      );

      if (response['success'] != true) {
        throw Exception(response['message'] ?? 'Error al cargar POD');
      }

      return response;
    } catch (e) {
      debugPrint('Error cargando POD: $e');
      return null;
    }
  }

  JobOffer _parseJobOfferFromApi(dynamic d) {
    DateTime createdAt;
    try {
      final createdAtStr = d['created_at'] ?? d['createdAt'];
      createdAt = DateTime.parse(createdAtStr);
    } catch (e) {
      createdAt = DateTime.now();
    }

    DateTime expiresAt;
    try {
      final expiresAtStr = d['expires_at'] ?? d['expiresAt'];
      expiresAt = DateTime.parse(expiresAtStr);
      final fiveMinFromCreated = createdAt.add(const Duration(minutes: 5));
      if (expiresAt.isBefore(fiveMinFromCreated)) {
        expiresAt = fiveMinFromCreated;
      }
    } catch (e) {
      expiresAt = createdAt.add(const Duration(minutes: 5));
    }

    return JobOffer(
      id: d['id']?.toString() ?? '',
      vehicleType: _parseVehicleType(d['vehicle_type'] ?? d['vehicleType']),
      serviceType: _parseServiceType(
          d['service_type'] ?? d['serviceType'] ?? d['type'] ?? ''),
      pickupAddress: d['pickup_address'] ?? d['pickupAddress'] ?? '',
      deliveryAddress: d['delivery_address'] ?? d['deliveryAddress'] ?? '',
      pickupLat: _toDouble(d['pickup_lat'] ?? d['pickupLat']),
      pickupLng: _toDouble(d['pickup_lng'] ?? d['pickupLng']),
      deliveryLat: _toDouble(d['delivery_lat'] ?? d['deliveryLat']),
      deliveryLng: _toDouble(d['delivery_lng'] ?? d['deliveryLng']),
      customerName: d['customer_name'] ?? d['customerName'] ?? 'Cliente',
      customerPhone: d['customer_phone'] ?? d['customerPhone'] ?? '',
      weight: _toDouble(d['weight']),
      cargoType: d['cargo_type'] ?? d['cargoType'],
      estimatedDuration:
          d['estimated_duration'] ?? d['estimatedDuration'] ?? 30,
      expiresAt: expiresAt,
      createdAt: createdAt,
      estimatedFare: _toDouble(d['estimated_fare'] ?? d['estimatedFare']),
      distance: _toDouble(d['distance']),
      customerNote: d['customer_note'] ?? d['note'],
      baseFare: _toDouble(d['base_fare'] ?? d['baseFare']),
      perKmRate: _toDouble(d['per_km_rate'] ?? d['perKmRate']),
      minimumFare: _toDouble(d['minimum_fare'] ?? d['minimumFare']),
      numPassengers: d['num_passengers'] != null
          ? (d['num_passengers'] as num).toInt()
          : d['numPassengers'] != null
              ? (d['numPassengers'] as num).toInt()
              : null,
    );
  }

  Job _tripToJob(dynamic trip) {
    debugPrint('Parseando trip ID: ${trip["id"]}');

    dynamic customerData = trip['customer'];
    String customerName = 'Cliente';
    String customerPhone = '';

    if (customerData is Map) {
      customerName = customerData['name'] ??
          trip['customer_name'] ??
          trip['customerName'] ??
          'Cliente';
      customerPhone = customerData['phone'] ??
          customerData['whatsapp_number'] ??
          trip['customer_phone'] ??
          trip['customerPhone'] ??
          '';
    } else {
      customerName = trip['customer_name'] ?? trip['customerName'] ?? 'Cliente';
      customerPhone = trip['customer_phone'] ?? trip['customerPhone'] ?? '';
    }

    DateTime? acceptedAt;
    try {
      acceptedAt = trip['accepted_at'] != null
          ? DateTime.parse(trip['accepted_at'].toString())
          : null;
    } catch (e) {
      debugPrint('Error parsing accepted_at: $e');
    }

    DateTime? pickedUpAt;
    try {
      pickedUpAt = trip['picked_up_at'] != null
          ? DateTime.parse(trip['picked_up_at'].toString())
          : null;
    } catch (e) {
      debugPrint('Error parsing picked_up_at: $e');
    }

    DateTime? deliveredAt;
    try {
      deliveredAt = trip['completed_at'] != null
          ? DateTime.parse(trip['completed_at'].toString())
          : trip['delivered_at'] != null
              ? DateTime.parse(trip['delivered_at'].toString())
              : null;
    } catch (e) {
      debugPrint('Error parsing delivered_at: $e');
    }

    DateTime createdAt;
    try {
      createdAt = trip['created_at'] != null
          ? DateTime.parse(trip['created_at'].toString())
          : trip['createdAt'] != null
              ? DateTime.parse(trip['createdAt'].toString())
              : DateTime.now();
    } catch (e) {
      createdAt = DateTime.now();
    }

    String? vehicleTypeStr = trip['vehicle_type'] ?? trip['vehicleType'];
    if (vehicleTypeStr == null && trip['vehicle'] is Map) {
      vehicleTypeStr = trip['vehicle']['type'];
    }

    return Job(
      id: trip['id']?.toString() ?? '',
      driverId:
          trip['driver_id']?.toString() ?? trip['driverId']?.toString() ?? '',
      vehicleType: _parseVehicleType(vehicleTypeStr),
      serviceType: _parseServiceType(
          trip['service_type'] ?? trip['serviceType'] ?? trip['type'] ?? ''),
      pickupAddress: trip['origin_address'] ??
          trip['origin_url'] ??
          trip['pickupAddress'] ??
          '',
      deliveryAddress: trip['destination_address'] ??
          trip['destination_url'] ??
          trip['deliveryAddress'] ??
          '',
      pickupLat: _toDouble(
          trip['origin_lat'] ?? trip['originLat'] ?? trip['pickupLat']),
      pickupLng: _toDouble(
          trip['origin_lng'] ?? trip['originLng'] ?? trip['pickupLng']),
      deliveryLat: _toDouble(trip['destination_lat'] ??
          trip['destinationLat'] ??
          trip['deliveryLat']),
      deliveryLng: _toDouble(trip['destination_lng'] ??
          trip['destinationLng'] ??
          trip['deliveryLng']),
      customerName: customerName,
      customerPhone: customerPhone,
      weight: _toDouble(trip['weight']),
      cargoType: trip['cargo_type'] ?? trip['cargoType'],
      createdAt: createdAt,
      status: _parseTripStatus(trip['status']),
      distance: _toDouble(trip['distance']),
      fareTotal: _toDouble(trip['fare_total'] ??
          trip['fareTotal'] ??
          trip['price'] ??
          trip['estimated_fare']),
      commission: _toDouble(trip['commission']),
      acceptedAt: acceptedAt,
      pickedUpAt: pickedUpAt,
      deliveredAt: deliveredAt,
      baseFare: _toDouble(trip['base_fare'] ?? trip['baseFare']),
      perKmRate: _toDouble(trip['per_km_rate'] ?? trip['perKmRate']),
      minimumFare: _toDouble(trip['minimum_fare'] ?? trip['minimumFare']),
      numPassengers: trip['num_passengers'] != null
          ? (trip['num_passengers'] as num).toInt()
          : trip['numPassengers'] != null
              ? (trip['numPassengers'] as num).toInt()
              : null,
    );
  }

  VehicleType _parseVehicleType(String? type) {
    switch (type?.toLowerCase()) {
      case 'motorcycle':
        return VehicleType.motorcycle;
      case 'car':
        return VehicleType.car;
      case 'van':
      case 'minivan':
        return VehicleType.minivan;
      case 'truck':
        return VehicleType.truck;
      case 'torito':
        return VehicleType.torito;
      case 'bicycle':
        return VehicleType.bicycle;
      default:
        return VehicleType.car;
    }
  }

  ServiceType _parseServiceType(String? type) {
    switch (type?.toLowerCase().trim()) {
      case 'mototaxi':
      case 'passenger':
      case 'people':
      case 'personas':
      case 'pasajero':
      case 'pasajeros':
        return ServiceType.mototaxi;
      case 'taxi':
        return ServiceType.taxi;
      case 'moto_flash':
      case 'motoflash':
      case 'flash':
        return ServiceType.motoFlash;
      case 'cargo':
      case 'carga':
        return ServiceType.cargo;
      case 'delivery':
      case 'entrega':
      case 'paquete':
      case 'paquetes':
        return ServiceType.delivery;
      case 'small_cargo':
      case 'smallcargo':
      case 'carga_pequena':
      case 'carga_pequena':
        return ServiceType.smallCargo;
      default:
        return ServiceType.delivery;
    }
  }

  JobStatus _parseTripStatus(String? status) {
    final normalizedStatus = status?.toLowerCase().trim() ?? '';
    debugPrint('Parseando status: "$normalizedStatus"');

    switch (normalizedStatus) {
      case 'accepted':
        return JobStatus.onWayToPickup;
      case 'driver_arrived':
      case 'arrived_at_pickup':
        return JobStatus.arrivedAtPickup;
      case 'picked_up':
        return JobStatus.cargoPickedUp;
      case 'in_progress':
      case 'en_route':
      case 'enroute':
        return JobStatus.enRouteToDelivery;
      case 'completed':
      case 'delivered':
        return JobStatus.delivered;
      case 'cancelled':
        return JobStatus.cancelled;
      default:
        return JobStatus.onWayToPickup;
    }
  }

  String _jobStatusToApiString(JobStatus status) {
    switch (status) {
      case JobStatus.onWayToPickup:
        return 'driver_arrived';
      case JobStatus.arrivedAtPickup:
        return 'picked_up';
      case JobStatus.cargoPickedUp:
        return 'in_progress';
      case JobStatus.enRouteToDelivery:
        return 'in_progress';
      case JobStatus.delivered:
        return 'completed';
      case JobStatus.cancelled:
        return 'cancelled';
      default:
        return 'in_progress';
    }
  }

  double _toDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  void checkWebSocketStatus() {
    final diagnostics = _reverb.getDiagnostics();
    debugPrint('WebSocket Diagnostics: $diagnostics');
  }

  @override
  void dispose() {
    _webSocketSubscription?.cancel();
    _statusSubscription?.cancel();
    _connectionMonitorTimer?.cancel();
    _reverb.disconnect();
    super.dispose();
  }
}
