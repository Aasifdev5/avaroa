import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants/api_constants.dart';
import '../services/api_service.dart';
import '../services/reverb_service.dart';
import '../data/models/job_model.dart';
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

  JobState({
    this.availableOffers = const [],
    this.activeJob,
    this.jobHistory = const [],
    this.isLoading = false,
    this.error,
    this.hasActiveJobCheck = false,
    this.isWebSocketConnected = false,
  });

  JobState copyWith({
    List<JobOffer>? availableOffers,
    Job? activeJob,
    List<Job>? jobHistory,
    bool? isLoading,
    String? error,
    bool? hasActiveJobCheck,
    bool? isWebSocketConnected,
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
    );
  }
}

class JobNotifier extends StateNotifier<JobState> {
  JobNotifier() : super(JobState());

  StreamSubscription? _webSocketSubscription;
  StreamSubscription? _connectionSubscription;
  final _reverb = ReverbService();
  int? _currentDriverId;

  // ==================== WEBSOCKET LIFECYCLE ====================

  void initializeWebSocket(int driverId) {
    _currentDriverId = driverId;

    // Listen to connection state changes
    _connectionSubscription?.cancel();
    _connectionSubscription = _reverb.connectionState.listen((connected) {
      debugPrint('🔌 WebSocket connection state changed: $connected');
      state = state.copyWith(isWebSocketConnected: connected);

      if (connected) {
        _subscribeToChannels(driverId);
      }
    });

    // Listen to all WebSocket events for debugging
    _webSocketSubscription?.cancel();
    _webSocketSubscription = _reverb.events.listen((event) {
      debugPrint('🔔 WEBSOCKET EVENT RECEIVED');
      debugPrint('Event name: ${event['event']}');
      debugPrint('Channel: ${event['channel']}');
      debugPrint('Data: ${jsonEncode(event['data'])}');
      _handleWebSocketEvent(event);
    });

    // Connect if not already connected
    if (!_reverb.isConnected) {
      _connectWebSocket(driverId);
    } else {
      _subscribeToChannels(driverId);
    }
  }

  Future<void> _connectWebSocket(int driverId) async {
    try {
      // First ensure ApiService is initialized
      await ApiService.initialize();

      // Check if authenticated
      final isAuth = await ApiService.isAuthenticated();
      debugPrint('🔐 WebSocket Auth status: $isAuth');

      if (!isAuth) {
        debugPrint('❌ Not authenticated, cannot connect WebSocket');
        state = state.copyWith(
          error: 'Authentication required for WebSocket connection',
          isWebSocketConnected: false,
        );
        return;
      }

      final token = await ApiService.getToken();
      debugPrint(
          '🔑 WebSocket Token: ${token != null ? "Present (${token.substring(0, token.length > 20 ? 20 : token.length)}...)" : "NULL"}');

      if (token != null && token.isNotEmpty) {
        debugPrint('🔌 Connecting WebSocket with token...');
        await _reverb.connect(authToken: token, driverId: driverId);
      } else {
        debugPrint('❌ No valid token available for WebSocket connection');
        state = state.copyWith(
          error: 'No authentication token available',
          isWebSocketConnected: false,
        );
      }
    } catch (e) {
      debugPrint('❌ WebSocket connection failed: $e');
      state = state.copyWith(
        error: 'WebSocket connection failed: $e',
        isWebSocketConnected: false,
      );
    }
  }

  void _subscribeToChannels(int driverId) {
    debugPrint('📡 Subscribing to channels for driver: $driverId');

    // Subscribe to public channel for new deliveries
    _reverb.subscribeToPublicChannel('delivery.requests.all');

    // Subscribe to private driver channel
    _reverb.subscribeToDriverChannel(driverId);

    // If there's an active job, subscribe to its trip channel
    if (state.activeJob != null) {
      _reverb.subscribeToTripChannel(int.parse(state.activeJob!.id));
    }

    // Debug: Check subscriptions
    _reverb.checkSubscriptions();
  }

  void _handleWebSocketEvent(Map<String, dynamic> event) {
    final eventName = event['event'];
    final channel = event['channel'];
    final data = event['data'];

    debugPrint('══════════════════════════════════════════');
    debugPrint('🎯 PROCESSING EVENT: $eventName');
    debugPrint('📡 CHANNEL: $channel');
    debugPrint('📦 DATA TYPE: ${data.runtimeType}');
    debugPrint('📦 DATA: ${jsonEncode(data)}');
    debugPrint('══════════════════════════════════════════');

    // Handle different event types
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

    // NEW: Handle trip completed event
    if (eventName == 'trip.completed' ||
        eventName == 'App\\Events\\TripCompleted') {
      _handleTripCompleted(data);
      return;
    }
    debugPrint('⚠️ Unknown event type: $eventName');
  }

  void _handleNewDelivery(dynamic data) {
    try {
      debugPrint('🔄 Processing new delivery...');
      debugPrint('Raw data: $data');

      // Handle different data structures
      Map<String, dynamic> actualData;
      if (data is String) {
        actualData = jsonDecode(data);
      } else if (data is Map) {
        actualData = Map<String, dynamic>.from(data);
      } else {
        debugPrint('❌ Unknown data type: ${data.runtimeType}');
        return;
      }

      // Extract job data
      final jobData = actualData['job'] ?? actualData;
      if (jobData == null) {
        debugPrint('❌ No job data in delivery event');
        return;
      }

      final tripId = jobData['id']?.toString();
      if (tripId == null) {
        debugPrint('❌ No trip ID in job data');
        return;
      }

      // Check if job already exists
      if (state.availableOffers.any((o) => o.id == tripId)) {
        debugPrint('ℹ️ Trip $tripId already exists, skipping');
        return;
      }

      // Parse and add the new offer
      final offer = _parseJobOfferFromWebSocket(actualData);
      final updatedOffers = [offer, ...state.availableOffers];

      state = state.copyWith(availableOffers: updatedOffers);
      debugPrint(
          '✅✅✅ NEW DELIVERY ADDED: ${offer.id} - ${offer.pickupAddress}');
      debugPrint('Total offers: ${updatedOffers.length}');
    } catch (e, stackTrace) {
      debugPrint('❌❌❌ Error handling new delivery: $e');
      debugPrint(stackTrace.toString());
    }
  }

  void _handleDeliveryAccepted(dynamic data) {
    try {
      debugPrint('🔄 Processing delivery accepted...');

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

      // If this is our accepted job, ignore removal
      if (state.activeJob?.id == tripId) {
        debugPrint('✅ Confirmed our acceptance of trip $tripId');
        return;
      }

      // Remove from available offers if accepted by another driver
      if (state.availableOffers.any((o) => o.id == tripId)) {
        final updated =
            state.availableOffers.where((o) => o.id != tripId).toList();
        state = state.copyWith(availableOffers: updated);
        debugPrint(
            'ℹ️ Job $tripId accepted by another driver, removed from list');
      }
    } catch (e) {
      debugPrint('❌ Error handling delivery accepted: $e');
    }
  }

  void _handleDeliveryExpired(dynamic data) {
    try {
      debugPrint('🔄 Processing delivery expired...');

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
      state = state.copyWith(availableOffers: updated);
      debugPrint('🕐 Delivery expired and removed: $tripId');
    } catch (e) {
      debugPrint('❌ Error handling expiry: $e');
    }
  }

  void _handleStatusChanged(dynamic data) {
    try {
      debugPrint('🔄 Processing status change...');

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
        final status = _parseTripStatus(newStatus);
        final updatedJob = state.activeJob!.copyWith(status: status);
        state = state.copyWith(activeJob: updatedJob);
        debugPrint('✅ Status updated for active job $tripId: $newStatus');
      }
    } catch (e) {
      debugPrint('❌ Error handling status change: $e');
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
      expiresAt = DateTime.now().add(const Duration(minutes: 1));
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
      pickupAddress: pickup['address'] ?? '',
      deliveryAddress: delivery['address'] ?? '',
      pickupLat: _toDouble(pickup['lat']),
      pickupLng: _toDouble(pickup['lng']),
      deliveryLat: _toDouble(delivery['lat']),
      deliveryLng: _toDouble(delivery['lng']),
      customerName: customer['name'] ?? 'Customer',
      customerPhone: customer['phone'] ?? '',
      weight: _toDouble(cargo['weight']),
      cargoType: cargo['type'],
      estimatedDuration: pricing['estimated_duration'] ?? 20,
      expiresAt: expiresAt,
      createdAt: createdAt,
      estimatedFare: _toDouble(pricing['estimated_fare']),
      distance: null,
    );
  }

// Add this new method
  void _handleTripCompleted(dynamic data) {
    try {
      debugPrint('🔄 Processing trip completed...');

      Map<String, dynamic> actualData;
      if (data is String) {
        actualData = jsonDecode(data);
      } else if (data is Map) {
        actualData = Map<String, dynamic>.from(data);
      } else {
        return;
      }

      final tripId = actualData['trip_id']?.toString();
      final driverId = actualData['driver_id'];

      debugPrint('✅ Trip $tripId completed by driver $driverId');

      // If this is our active job, clear it
      if (state.activeJob != null && state.activeJob!.id == tripId) {
        debugPrint('🎉 Clearing completed active job: $tripId');

        // Add to history if not already there
        final completedJob = state.activeJob!.copyWith(
          status: JobStatus.delivered,
          deliveredAt: DateTime.now(),
        );

        state = state.copyWith(
          activeJob: null,
          jobHistory: [completedJob, ...state.jobHistory],
          clearActiveJob: true,
        );

        // Unsubscribe from trip channel
        _reverb.unsubscribeFromChannel('delivery.trip.$tripId');
      }

      // Also remove from available offers if present
      if (state.availableOffers.any((o) => o.id == tripId)) {
        final updated =
            state.availableOffers.where((o) => o.id != tripId).toList();
        state = state.copyWith(availableOffers: updated);
        debugPrint('✅ Removed completed trip $tripId from available offers');
      }
    } catch (e) {
      debugPrint('❌ Error handling trip completed: $e');
    }
  }

  // ==================== API METHODS ====================

  Future<void> fetchAvailableJobs() async {
    debugPrint('🚀 fetchAvailableJobs()');
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      await ApiService.initialize();
      final response = await ApiService.get(ApiConstants.deliveriesAvailable);

      if (response['success'] != true) {
        throw Exception(response['message'] ?? 'Failed to fetch jobs');
      }

      final List<dynamic> deliveries = response['deliveries'] ?? [];
      final offers = deliveries.map((d) => _parseJobOfferFromApi(d)).toList();

      state = state.copyWith(availableOffers: offers, isLoading: false);
      debugPrint('✅ Fetched ${offers.length} available jobs');
    } catch (e, stackTrace) {
      debugPrint('💥 ERROR fetchAvailableJobs: $e');
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> getActiveDelivery() async {
    debugPrint('🚀 getActiveDelivery()');
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      await ApiService.initialize();
      final response = await ApiService.get(ApiConstants.deliveriesActive);

      final bool hasActive = response['has_active_delivery'] == true ||
          (response['trip'] != null && response['success'] != false);

      if (hasActive && response['trip'] != null) {
        final job = _tripToJob(response['trip']);

        if (_reverb.isConnected) {
          _reverb.subscribeToTripChannel(int.parse(job.id));
        }

        state = state.copyWith(
            activeJob: job, isLoading: false, hasActiveJobCheck: true);
        debugPrint('✅ Active job found: ${job.id}');
      } else {
        state = state.copyWith(
            activeJob: null, isLoading: false, hasActiveJobCheck: true);
        debugPrint('ℹ️ No active job found');
      }
    } catch (e, stackTrace) {
      debugPrint('❌ Error getActiveDelivery: $e');
      state = state.copyWith(
          isLoading: false, error: e.toString(), hasActiveJobCheck: true);
    }
  }

  Future<void> acceptJob(String offerId) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await ApiService.initialize();
      final response = await ApiService.post(
        ApiConstants.deliveryAccept(offerId),
        {},
      );

      if (response['success'] != true) {
        throw Exception(response['message'] ?? 'Failed to accept job');
      }

      final offer = state.availableOffers.firstWhere((o) => o.id == offerId);
      final job = offer.toJob('CURRENT_DRIVER').copyWith(
            status: JobStatus.onWayToPickup,
            acceptedAt: DateTime.now(),
          );

      _reverb.subscribeToTripChannel(int.parse(offerId));

      state = state.copyWith(
        activeJob: job,
        availableOffers:
            state.availableOffers.where((o) => o.id != offerId).toList(),
        isLoading: false,
      );
      debugPrint('✅ Job accepted: $offerId');
    } catch (e, stackTrace) {
      debugPrint('Error accepting job: $e');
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
        throw Exception(response['message'] ?? 'Failed to reject job');
      }

      state = state.copyWith(
        availableOffers:
            state.availableOffers.where((o) => o.id != offerId).toList(),
      );
      debugPrint('✅ Job rejected: $offerId');
    } catch (e) {
      state = state.copyWith(error: e.toString());
      debugPrint('Error rejecting job: $e');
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
        throw Exception(response['message'] ?? 'Failed to update status');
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
      debugPrint('✅ Job status updated: $newStatus');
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
    if (signature == null) throw Exception('Signature is required');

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
        throw Exception(response['message'] ?? 'Failed to complete delivery');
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

      if (completedJob != null) {
        state = state.copyWith(
          activeJob: null,
          jobHistory: [completedJob, ...state.jobHistory],
          isLoading: false,
        );
      }

      // FIXED: Remove 'private-' prefix for unsubscribe
      _reverb.unsubscribeFromChannel('delivery.trip.$tripId');
      debugPrint('✅ Job completed: $tripId');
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
      final response = await ApiService.post(
        ApiConstants.deliveryUpdateStatus(jobId),
        {'status': 'cancelled', 'reason': reason},
      );

      if (response['success'] != true) {
        throw Exception(response['message'] ?? 'Failed to cancel job');
      }

      final cancelledJob = state.activeJob!.copyWith(
        status: JobStatus.cancelled,
        cancellationReason: reason,
      );

      // FIXED: Remove 'private-' prefix for unsubscribe
      _reverb.unsubscribeFromChannel('delivery.trip.$jobId');

      state = state.copyWith(
        activeJob: null,
        jobHistory: [cancelledJob, ...state.jobHistory],
        isLoading: false,
      );
      debugPrint('✅ Job cancelled: $jobId');
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      debugPrint('Error cancelling job: $e');
    }
  }

  Future<void> fetchJobHistory() async {
    if (state.isLoading) return;

    state = state.copyWith(isLoading: true, clearError: true);

    try {
      await ApiService.initialize();
      final response = await ApiService.get(ApiConstants.deliveriesHistory);

      if (response['success'] != true) {
        throw Exception(response['message'] ?? 'Failed to fetch history');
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
              debugPrint('❌ Error parsing trip ${trip['id']}: $e');
              return null;
            }
          })
          .where((job) => job != null)
          .cast<Job>()
          .toList();

      state = state.copyWith(jobHistory: history, isLoading: false);
      debugPrint('✅ Fetched ${history.length} job history items');
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      debugPrint('Error fetching job history: $e');
    }
  }

  Future<Map<String, dynamic>?> fetchPodDetails(int tripId) async {
    try {
      await ApiService.initialize();
      final response = await ApiService.get(
        ApiConstants.deliveryGetPod(tripId.toString()),
      );

      if (response['success'] != true) {
        throw Exception(response['message'] ?? 'Failed to fetch POD');
      }

      return response;
    } catch (e) {
      debugPrint('Error fetching POD: $e');
      return null;
    }
  }

  // ==================== PARSERS ====================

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
      final oneHourFromCreated = createdAt.add(const Duration(hours: 1));
      if (expiresAt.isBefore(oneHourFromCreated)) {
        expiresAt = oneHourFromCreated;
      }
    } catch (e) {
      expiresAt = createdAt.add(const Duration(hours: 1));
    }

    return JobOffer(
      id: d['id']?.toString() ?? '',
      vehicleType: _parseVehicleType(d['vehicle_type'] ?? d['vehicleType']),
      pickupAddress: d['pickup_address'] ?? d['pickupAddress'] ?? '',
      deliveryAddress: d['delivery_address'] ?? d['deliveryAddress'] ?? '',
      pickupLat: _toDouble(d['pickup_lat'] ?? d['pickupLat']),
      pickupLng: _toDouble(d['pickup_lng'] ?? d['pickupLng']),
      deliveryLat: _toDouble(d['delivery_lat'] ?? d['deliveryLat']),
      deliveryLng: _toDouble(d['delivery_lng'] ?? d['deliveryLng']),
      customerName: d['customer_name'] ?? d['customerName'] ?? 'Customer',
      customerPhone: d['customer_phone'] ?? d['customerPhone'] ?? '',
      weight: _toDouble(d['weight']),
      cargoType: d['cargo_type'] ?? d['cargoType'],
      estimatedDuration:
          d['estimated_duration'] ?? d['estimatedDuration'] ?? 30,
      expiresAt: expiresAt,
      createdAt: createdAt,
      estimatedFare: _toDouble(d['estimated_fare'] ?? d['estimatedFare']),
      distance: _toDouble(d['distance']),
    );
  }

  Job _tripToJob(dynamic trip) {
    debugPrint('📝 Parsing trip ID: ${trip['id']}');

    dynamic customerData = trip['customer'];
    String customerName = 'Customer';
    String customerPhone = '';

    if (customerData is Map) {
      customerName = customerData['name'] ??
          trip['customer_name'] ??
          trip['customerName'] ??
          'Customer';
      customerPhone = customerData['phone'] ??
          customerData['whatsapp_number'] ??
          trip['customer_phone'] ??
          trip['customerPhone'] ??
          '';
    } else {
      customerName =
          trip['customer_name'] ?? trip['customerName'] ?? 'Customer';
      customerPhone = trip['customer_phone'] ?? trip['customerPhone'] ?? '';
    }

    DateTime? acceptedAt;
    try {
      acceptedAt = trip['accepted_at'] != null
          ? DateTime.parse(trip['accepted_at'].toString())
          : null;
    } catch (e) {
      debugPrint('⚠️ Error parsing accepted_at: $e');
    }

    DateTime? pickedUpAt;
    try {
      pickedUpAt = trip['picked_up_at'] != null
          ? DateTime.parse(trip['picked_up_at'].toString())
          : null;
    } catch (e) {
      debugPrint('⚠️ Error parsing picked_up_at: $e');
    }

    DateTime? deliveredAt;
    try {
      deliveredAt = trip['completed_at'] != null
          ? DateTime.parse(trip['completed_at'].toString())
          : trip['delivered_at'] != null
              ? DateTime.parse(trip['delivered_at'].toString())
              : null;
    } catch (e) {
      debugPrint('⚠️ Error parsing delivered_at: $e');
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
    );
  }

  VehicleType _parseVehicleType(String? type) {
    switch (type?.toLowerCase()) {
      case 'motorcycle':
        return VehicleType.motorcycle;
      case 'pickup':
        return VehicleType.pickup;
      case 'van':
      case 'minivan':
        return VehicleType.minivan;
      case 'car':
        return VehicleType.car;
      case 'suv':
        return VehicleType.suv;
      case 'mototaxi':
        return VehicleType.mototaxi;
      case 'bicycle':
        return VehicleType.bicycle;
      case 'truck':
        return VehicleType.pickup;
      default:
        return VehicleType.pickup;
    }
  }

  JobStatus _parseTripStatus(String? status) {
    final normalizedStatus = status?.toLowerCase().trim() ?? '';
    debugPrint('🎨 Parsing status: "$normalizedStatus"');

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

  // Debug method to check WebSocket status
  void checkWebSocketStatus() {
    final diagnostics = _reverb.getDiagnostics();
    debugPrint('🔍 WebSocket Diagnostics: $diagnostics');
  }

  @override
  void dispose() {
    _webSocketSubscription?.cancel();
    _connectionSubscription?.cancel();
    _reverb.dispose();
    super.dispose();
  }
}
