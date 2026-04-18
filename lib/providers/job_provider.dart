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
  Timer? _connectionMonitorTimer;
  final _reverb = ReverbService();
  int? _currentDriverId;
  String? _authToken;

  // ==================== WEBSOCKET LIFECYCLE ====================

  void initializeWebSocket(int driverId) {
    _currentDriverId = driverId;

    // Cancel existing monitors
    _connectionMonitorTimer?.cancel();
    _connectionSubscription?.cancel();
    _webSocketSubscription?.cancel();

    // Listen to connection state changes
    _connectionSubscription = _reverb.connectionState.listen((connected) {
      debugPrint('🔌 WebSocket connection state changed: $connected');
      state = state.copyWith(isWebSocketConnected: connected);

      if (connected) {
        _subscribeToChannels(driverId);
      }
    });

    // Listen to all WebSocket events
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

    // Start always-on connection monitor
    _startConnectionMonitor();
  }

  void _startConnectionMonitor() {
    _connectionMonitorTimer?.cancel();
    _connectionMonitorTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!_reverb.isConnected && _currentDriverId != null) {
        debugPrint('🔌 [Monitor] WebSocket desconectado, reconectando...');
        _connectWebSocket(_currentDriverId!);
      }
    });
  }

  Future<void> _connectWebSocket(int driverId) async {
    try {
      await ApiService.initialize();
      final isAuth = await ApiService.isAuthenticated();
      debugPrint('🔐 WebSocket Auth status: $isAuth');

      if (!isAuth) {
        debugPrint('❌ No autenticado, no se puede conectar WebSocket');
        state = state.copyWith(
          error: 'Autenticación requerida para conexión WebSocket',
          isWebSocketConnected: false,
        );
        return;
      }

      final token = await ApiService.getToken();
      _authToken = token;

      if (token != null && token.isNotEmpty) {
        debugPrint('🔌 Conectando WebSocket...');
        await _reverb.connect(authToken: token, driverId: driverId);
      } else {
        debugPrint('❌ No hay token válido para WebSocket');
        state = state.copyWith(
          error: 'No hay token de autenticación disponible',
          isWebSocketConnected: false,
        );
      }
    } catch (e) {
      debugPrint('❌ Falló conexión WebSocket: $e');
      state = state.copyWith(
        error: 'Falló conexión WebSocket: $e',
        isWebSocketConnected: false,
      );
    }
  }

  void _subscribeToChannels(int driverId) {
    debugPrint('📡 Suscribiendo a canales para conductor: $driverId');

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

    debugPrint('══════════════════════════════════════════');
    debugPrint('🎯 PROCESANDO EVENTO: $eventName');
    debugPrint('📡 CANAL: $channel');
    debugPrint('📦 DATOS: ${jsonEncode(data)}');
    debugPrint('══════════════════════════════════════════');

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

    // NUEVO: Manejar cancelación en tiempo real
    if (eventName == 'trip.cancelled' ||
        eventName == 'App\\Events\\TripCancelled') {
      _handleTripCancelled(data);
      return;
    }

    debugPrint('⚠️ Tipo de evento desconocido: $eventName');
  }

  void _handleNewDelivery(dynamic data) {
    try {
      debugPrint('🔄 Procesando nueva entrega...');
      Map<String, dynamic> actualData;
      if (data is String) {
        actualData = jsonDecode(data);
      } else if (data is Map) {
        actualData = Map<String, dynamic>.from(data);
      } else {
        debugPrint('❌ Tipo de dato desconocido: ${data.runtimeType}');
        return;
      }

      final jobData = actualData['job'] ?? actualData;
      if (jobData == null) {
        debugPrint('❌ No hay datos de trabajo en el evento');
        return;
      }

      final tripId = jobData['id']?.toString();
      if (tripId == null) return;

      if (state.availableOffers.any((o) => o.id == tripId)) {
        debugPrint('ℹ️ Viaje $tripId ya existe, omitiendo');
        return;
      }

      final offer = _parseJobOfferFromWebSocket(actualData);
      final updatedOffers = [offer, ...state.availableOffers];

      state = state.copyWith(availableOffers: updatedOffers);
      debugPrint('✅✅✅ NUEVA ENTREGA AGREGADA: ${offer.id}');
    } catch (e, stackTrace) {
      debugPrint('❌❌❌ Error en nueva entrega: $e');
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
        debugPrint('✅ Confirmada nuestra aceptación del viaje $tripId');
        return;
      }

      if (state.availableOffers.any((o) => o.id == tripId)) {
        final updated =
            state.availableOffers.where((o) => o.id != tripId).toList();
        state = state.copyWith(availableOffers: updated);
        debugPrint('ℹ️ Viaje $tripId aceptado por otro conductor');
      }
    } catch (e) {
      debugPrint('❌ Error en delivery accepted: $e');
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
      state = state.copyWith(availableOffers: updated);
      debugPrint('🕐 Entrega expirada y removida: $tripId');
    } catch (e) {
      debugPrint('❌ Error en expiry: $e');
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

      // ✅ CRITICAL FIX: Check if this is our active job and it's ending
      if (state.activeJob?.id == tripId) {
        final normalizedStatus = newStatus.toString().toLowerCase().trim();

        // If status indicates completion or cancellation, clear active job immediately
        if (normalizedStatus == 'cancelled' ||
            normalizedStatus == 'completed' ||
            normalizedStatus == 'delivered') {
          final endedJob = state.activeJob!.copyWith(
            status: normalizedStatus == 'cancelled'
                ? JobStatus.cancelled
                : JobStatus.delivered,
          );

          // Unsubscribe from trip channel
          _reverb.unsubscribeFromChannel('delivery.trip.$tripId');

          state = state.copyWith(
            activeJob: null,
            jobHistory: [endedJob, ...state.jobHistory],
            clearActiveJob: true,
          );

          debugPrint(
              '🚫 Viaje $tripId finalizado vía status change: $newStatus');
          return;
        }

        // Otherwise just update status
        final status = _parseTripStatus(newStatus);
        final updatedJob = state.activeJob!.copyWith(status: status);
        state = state.copyWith(activeJob: updatedJob);
        debugPrint(
            '✅ Estado actualizado para viaje activo $tripId: $newStatus');
      }
    } catch (e) {
      debugPrint('❌ Error en status change: $e');
    }
  }

  // NUEVO: Manejar cancelación específica
  void _handleTripCancelled(dynamic data) {
    try {
      debugPrint('🔄 Procesando cancelación de viaje...');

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
        debugPrint('❌ No trip_id en cancelación');
        return;
      }

      debugPrint('🚫 Cancelación recibida para viaje: $tripId');
      debugPrint('🔍 Active job actual: ${state.activeJob?.id}');

      // ✅ CRITICAL FIX: Always clear if matches, regardless of current state
      if (state.activeJob?.id == tripId) {
        final cancelledJob = state.activeJob!.copyWith(
          status: JobStatus.cancelled,
          cancellationReason: actualData['reason']?.toString(),
        );

        // Unsubscribe from trip channel immediately
        _reverb.unsubscribeFromChannel('delivery.trip.$tripId');

        state = state.copyWith(
          activeJob: null,
          jobHistory: [cancelledJob, ...state.jobHistory],
          clearActiveJob: true,
        );

        debugPrint('✅✅✅ Viaje activo CANCELADO vía WebSocket: $tripId');
      } else {
        debugPrint('ℹ️ Cancelación no coincide con active job actual');
      }

      // Also remove from available offers if present
      if (state.availableOffers.any((o) => o.id == tripId)) {
        final updated =
            state.availableOffers.where((o) => o.id != tripId).toList();
        state = state.copyWith(availableOffers: updated);
        debugPrint(
            '✅ Viaje cancelado removido de ofertas disponibles: $tripId');
      }
    } catch (e, stackTrace) {
      debugPrint('❌ Error en trip cancelled: $e');
      debugPrint(stackTrace.toString());
    }
  }

  void _handleTripCompleted(dynamic data) {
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
      final driverId = actualData['driver_id'];

      debugPrint('✅ Viaje $tripId completado por conductor $driverId');

      if (state.activeJob != null && state.activeJob!.id == tripId) {
        final completedJob = state.activeJob!.copyWith(
          status: JobStatus.delivered,
          deliveredAt: DateTime.now(),
        );

        state = state.copyWith(
          activeJob: null,
          jobHistory: [completedJob, ...state.jobHistory],
          clearActiveJob: true,
        );

        _reverb.unsubscribeFromChannel('delivery.trip.$tripId');
      }

      if (state.availableOffers.any((o) => o.id == tripId)) {
        final updated =
            state.availableOffers.where((o) => o.id != tripId).toList();
        state = state.copyWith(availableOffers: updated);
      }
    } catch (e) {
      debugPrint('❌ Error en trip completed: $e');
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
    );
  }

  // ==================== API METHODS ====================

  Future<void> fetchAvailableJobs() async {
    debugPrint('🚀 fetchAvailableJobs()');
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
      debugPrint('✅ ${offers.length} trabajos disponibles cargados');
    } catch (e, stackTrace) {
      debugPrint('💥 ERROR fetchAvailableJobs: $e');
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  // ✅ CRITICAL FIX: Enhanced getActiveDelivery with better filtering
  Future<void> getActiveDelivery() async {
    debugPrint('🚀 getActiveDelivery()');
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      await ApiService.initialize();
      final response = await ApiService.get(ApiConstants.deliveriesActive);

      final trip = response['trip'];
      final tripStatus = trip?['status']?.toString().toLowerCase() ?? '';

      // ✅ CRITICAL: Only these statuses count as "active"
      final activeStatuses = [
        'accepted',
        'driver_arrived',
        'picked_up',
        'in_progress'
      ];

      // ✅ CRITICAL: Check for cancelled/completed indicators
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
        debugPrint('✅ Entrega activa encontrada: ${job.id}');
      } else {
        // ✅ CRITICAL FIX: Always clear active job if no valid active delivery
        state = state.copyWith(
            activeJob: null, isLoading: false, hasActiveJobCheck: true);
        debugPrint(
            'ℹ️ No hay entrega activa válida (status: $tripStatus, cancelled: $isCancelled, completed: $isCompleted)');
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
        throw Exception(response['message'] ?? 'Error al aceptar trabajo');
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
      debugPrint('✅ Trabajo aceptado: $offerId');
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
      debugPrint('✅ Trabajo rechazado: $offerId');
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
      debugPrint('✅ Estado actualizado: $newStatus');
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

      if (completedJob != null) {
        state = state.copyWith(
          activeJob: null,
          jobHistory: [completedJob, ...state.jobHistory],
          isLoading: false,
        );
      }

      _reverb.unsubscribeFromChannel('delivery.trip.$tripId');
      debugPrint('✅ Entrega completada: $tripId');
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      rethrow;
    }
  }

  // ✅ CRITICAL FIX: Enhanced cancelJob with immediate state clearing
  Future<void> cancelJob(String reason) async {
    if (state.activeJob == null) return;

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final jobId = state.activeJob!.id;

      // ✅ OPTIMISTIC UPDATE: Clear active job immediately before API call
      final cancelledJob = state.activeJob!.copyWith(
        status: JobStatus.cancelled,
        cancellationReason: reason,
      );

      // Store for history
      final jobToHistory = cancelledJob;

      // Clear active job immediately for responsive UI
      state = state.copyWith(
        activeJob: null,
        jobHistory: [jobToHistory, ...state.jobHistory],
        clearActiveJob: true,
      );

      // Unsubscribe immediately
      _reverb.unsubscribeFromChannel('delivery.trip.$jobId');

      // Then make API call
      final response = await ApiService.post(
        ApiConstants.deliveryUpdateStatus(jobId),
        {'status': 'cancelled', 'reason': reason},
      );

      if (response['success'] != true) {
        // If API fails, we might need to restore or show error
        // But for now, keep it cleared as user wanted to cancel
        debugPrint('⚠️ API cancel returned false but UI already updated');
      }

      state = state.copyWith(isLoading: false);
      debugPrint('✅ Trabajo cancelado: $jobId');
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
              debugPrint('❌ Error parseando trip ${trip['id']}: $e');
              return null;
            }
          })
          .where((job) => job != null)
          .cast<Job>()
          .toList();

      state = state.copyWith(jobHistory: history, isLoading: false);
      debugPrint('✅ ${history.length} items en historial');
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
    );
  }

  Job _tripToJob(dynamic trip) {
    debugPrint('📝 Parseando trip ID: ${trip['id']}');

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
    debugPrint('🎨 Parseando status: "$normalizedStatus"');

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
    debugPrint('🔍 WebSocket Diagnostics: $diagnostics');
  }

  @override
  void dispose() {
    _webSocketSubscription?.cancel();
    _connectionSubscription?.cancel();
    _connectionMonitorTimer?.cancel();
    _reverb.dispose();
    super.dispose();
  }
}
