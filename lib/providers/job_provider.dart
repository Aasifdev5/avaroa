// lib/providers/job_provider.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants/api_constants.dart';
import '../services/api_service.dart';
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

  JobState({
    this.availableOffers = const [],
    this.activeJob,
    this.jobHistory = const [],
    this.isLoading = false,
    this.error,
  });

  JobState copyWith({
    List<JobOffer>? availableOffers,
    Job? activeJob,
    List<Job>? jobHistory,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return JobState(
      availableOffers: availableOffers ?? this.availableOffers,
      activeJob: activeJob ?? this.activeJob,
      jobHistory: jobHistory ?? this.jobHistory,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class JobNotifier extends StateNotifier<JobState> {
  JobNotifier() : super(JobState());

  // Fetch available deliveries from API
  Future<void> fetchAvailableJobs() async {
    debugPrint('🚀 fetchAvailableJobs() STARTED');
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      await ApiService.initialize();

      final url = ApiConstants.deliveriesAvailable;
      debugPrint('📡 API URL: $url');

      final response = await ApiService.get(url);
      debugPrint('📥 RAW RESPONSE: $response');

      if (response['success'] != true) {
        debugPrint('❌ API returned success=false: ${response['message']}');
        throw Exception(response['message'] ?? 'Failed to fetch jobs');
      }

      // CRITICAL FIX: Handle both 'deliveries' and empty response
      final List<dynamic> deliveries = response['deliveries'] ?? [];
      debugPrint('📦 Deliveries count: ${deliveries.length}');

      if (deliveries.isEmpty) {
        debugPrint('⚠️ No deliveries in response');
        state = state.copyWith(availableOffers: [], isLoading: false);
        return;
      }

      final offers = deliveries.map((d) {
        debugPrint('📝 Processing delivery ID: ${d['id']}');

        // CRITICAL FIX: Handle snake_case from PHP backend
        // PHP sends: expires_at, pickup_address, delivery_address, etc.

        DateTime createdAt;
        try {
          // Try both snake_case and camelCase
          final createdAtStr = d['created_at'] ?? d['createdAt'];
          createdAt = DateTime.parse(createdAtStr);
        } catch (e) {
          debugPrint('⚠️ Error parsing created_at: $e, using NOW()');
          createdAt = DateTime.now();
        }

        DateTime expiresAt;
        try {
          // Try both snake_case and camelCase
          final expiresAtStr = d['expires_at'] ?? d['expiresAt'];
          expiresAt = DateTime.parse(expiresAtStr);

          // Ensure minimum 1 hour from created
          final oneHourFromCreated = createdAt.add(const Duration(hours: 1));
          if (expiresAt.isBefore(oneHourFromCreated)) {
            expiresAt = oneHourFromCreated;
          }
        } catch (e) {
          debugPrint('⚠️ Error parsing expires_at: $e, using +1 hour');
          expiresAt = createdAt.add(const Duration(hours: 1));
        }

        // CRITICAL FIX: Handle all snake_case fields from PHP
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
      }).toList();

      debugPrint('✅ Final offers count: ${offers.length}');
      state = state.copyWith(availableOffers: offers, isLoading: false);
      debugPrint('🎉 fetchAvailableJobs() COMPLETED');
    } catch (e, stackTrace) {
      debugPrint('💥 ERROR in fetchAvailableJobs: $e');
      debugPrint(stackTrace.toString());
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  // Helper: Safe double conversion
  double _toDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  // Accept job via API
  Future<void> acceptJob(String offerId) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await ApiService.initialize();

      // CRITICAL FIX: Use correct endpoint format matching PHP
      final response = await ApiService.post(
        ApiConstants.deliveryAccept(offerId),
        {},
      );

      if (response['success'] != true) {
        throw Exception(response['message'] ?? 'Failed to accept job');
      }

      final offer = state.availableOffers.firstWhere((o) => o.id == offerId);
      final job = offer.toJob('DRIVER_001').copyWith(
            status: JobStatus.onWayToPickup,
            acceptedAt: DateTime.now(),
          );

      state = state.copyWith(
        activeJob: job,
        availableOffers:
            state.availableOffers.where((o) => o.id != offerId).toList(),
        isLoading: false,
      );
    } catch (e, stackTrace) {
      debugPrint('Error accepting job: $e');
      debugPrint(stackTrace.toString());
      state = state.copyWith(isLoading: false, error: e.toString());
      rethrow;
    }
  }

  // Reject job via API
  Future<void> rejectJob(String offerId) async {
    try {
      await ApiService.initialize();

      // CRITICAL FIX: Use correct endpoint format matching PHP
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
    } catch (e, stackTrace) {
      debugPrint('Error rejecting job: $e');
      debugPrint(stackTrace.toString());
      state = state.copyWith(error: e.toString());
    }
  }

  // Get active delivery from API
  Future<void> getActiveDelivery() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await ApiService.initialize();

      final response = await ApiService.get(ApiConstants.deliveriesActive);

      if (response['success'] != true) {
        throw Exception(
            response['message'] ?? 'Failed to fetch active delivery');
      }

      // CRITICAL FIX: PHP returns 'has_active_delivery' and 'trip'
      if (response['has_active_delivery'] == true && response['trip'] != null) {
        final trip = response['trip'];
        final job = _tripToJob(trip);
        state = state.copyWith(activeJob: job, isLoading: false);
      } else {
        state = state.copyWith(activeJob: null, isLoading: false);
      }
    } catch (e, stackTrace) {
      debugPrint('Error getting active delivery: $e');
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  // Update job status via API
  Future<void> updateJobStatus(JobStatus newStatus, {String? reason}) async {
    if (state.activeJob == null) return;

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await ApiService.initialize();

      final jobId = state.activeJob!.id;
      final statusString = _jobStatusToString(newStatus);

      final response = await ApiService.post(
        ApiConstants.deliveryUpdateStatus(jobId),
        {
          'status': statusString,
          if (reason != null) 'reason': reason,
        },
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
    } catch (e, stackTrace) {
      debugPrint('Error updating job status: $e');
      state = state.copyWith(isLoading: false, error: e.toString());
      rethrow;
    }
  }

  // Complete job with POD via API
  Future<void> completeJob({
    required int tripId,
    required List<String> photos,
    required String? signature,
    required String receiverName,
    String? notes,
    double? lat,
    double? lng,
  }) async {
    if (signature == null) {
      throw Exception('Signature is required');
    }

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
    } catch (e, stackTrace) {
      debugPrint('Error completing job: $e');
      state = state.copyWith(isLoading: false, error: e.toString());
      rethrow;
    }
  }

  // Cancel job via API
  Future<void> cancelJob(String reason) async {
    if (state.activeJob == null) return;

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await ApiService.initialize();

      final jobId = state.activeJob!.id;

      final response = await ApiService.post(
        ApiConstants.deliveryUpdateStatus(jobId),
        {
          'status': 'cancelled',
          'reason': reason,
        },
      );

      if (response['success'] != true) {
        throw Exception(response['message'] ?? 'Failed to cancel job');
      }

      final cancelledJob = state.activeJob!.copyWith(
        status: JobStatus.cancelled,
        cancellationReason: reason,
      );

      state = state.copyWith(
        activeJob: null,
        jobHistory: [cancelledJob, ...state.jobHistory],
        isLoading: false,
      );
    } catch (e, stackTrace) {
      debugPrint('Error cancelling job: $e');
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  // Fetch job history
  Future<void> fetchJobHistory() async {
    // Prevent concurrent calls
    if (state.isLoading) return;

    state = state.copyWith(isLoading: true, clearError: true);

    try {
      await ApiService.initialize();

      final response = await ApiService.get(ApiConstants.deliveriesHistory);

      debugPrint('📜 History API Response: $response');

      if (response['success'] != true) {
        throw Exception(response['message'] ?? 'Failed to fetch history');
      }

      // Extract data array - handle different possible structures
      List<dynamic> tripsData;
      if (response['data'] is List) {
        tripsData = response['data'];
      } else if (response['trips'] is List) {
        tripsData = response['trips'];
      } else if (response['history'] is List) {
        tripsData = response['history'];
      } else {
        debugPrint('⚠️ No recognized data key in response');
        tripsData = [];
      }

      debugPrint('📜 Found ${tripsData.length} history items');

      final history = tripsData
          .map((trip) {
            try {
              return _tripToJob(trip);
            } catch (e, stackTrace) {
              debugPrint('❌ Error parsing trip ${trip['id']}: $e');
              debugPrint('Trip data: $trip');
              return null;
            }
          })
          .where((job) => job != null)
          .cast<Job>()
          .toList();

      debugPrint('✅ Successfully parsed ${history.length} jobs');
      state = state.copyWith(jobHistory: history, isLoading: false);
    } catch (e, stackTrace) {
      debugPrint('❌ Error in fetchJobHistory: $e');
      debugPrint(stackTrace.toString());
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  // Helper: Convert API trip to Job model
  Job _tripToJob(dynamic trip) {
    // CRITICAL FIX: Handle both snake_case and camelCase from PHP
    return Job(
      id: trip['id'].toString(),
      driverId:
          trip['driver_id']?.toString() ?? trip['driverId']?.toString() ?? '',
      vehicleType:
          _parseVehicleType(trip['vehicle_type'] ?? trip['vehicleType']),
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
      customerName: trip['customer']?['name'] ??
          trip['customer_name'] ??
          trip['customerName'] ??
          'Customer',
      customerPhone: trip['customer']?['phone'] ??
          trip['customer_phone'] ??
          trip['customerPhone'] ??
          '',
      weight: _toDouble(trip['weight']),
      cargoType: trip['cargo_type'] ?? trip['cargoType'],
      createdAt: trip['created_at'] != null
          ? DateTime.parse(trip['created_at'])
          : trip['createdAt'] != null
              ? DateTime.parse(trip['createdAt'])
              : DateTime.now(),
      status: _parseTripStatus(trip['status']),
      distance: _toDouble(trip['distance']),
      fareTotal:
          _toDouble(trip['fare_total'] ?? trip['fareTotal'] ?? trip['price']),
      commission: _toDouble(trip['commission']),
    );
  }

  // Helper: Parse vehicle type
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
      default:
        return VehicleType.pickup;
    }
  }

  // Helper: Parse trip status to JobStatus
  JobStatus _parseTripStatus(String? status) {
    switch (status?.toLowerCase()) {
      case 'accepted':
        return JobStatus.onWayToPickup;
      case 'driver_arrived':
      case 'arrived_at_pickup':
        return JobStatus.arrivedAtPickup;
      case 'picked_up':
      case 'in_progress':
      case 'en_route':
        return JobStatus.cargoPickedUp;
      case 'completed':
      case 'delivered':
        return JobStatus.delivered;
      case 'cancelled':
        return JobStatus.cancelled;
      default:
        return JobStatus.onWayToPickup;
    }
  }

  // Helper: Convert JobStatus to API string
  String _jobStatusToString(JobStatus status) {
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
}
