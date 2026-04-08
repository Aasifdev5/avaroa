// lib/providers/job_provider.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants/api_constants.dart';
import '../services/api_service.dart';
import '../data/models/job_model.dart';
import '../core/enums/app_enums.dart'; // ADD THIS BACK - imports JobStatus and VehicleType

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
      final url = ApiConstants.deliveriesAvailable;
      debugPrint('📡 API URL: $url');

      final response = await ApiService.get(url);
      debugPrint('📥 RAW RESPONSE: $response');

      if (response['success'] != true) {
        debugPrint('❌ API returned success=false: ${response['message']}');
        throw Exception(response['message'] ?? 'Failed to fetch jobs');
      }

      final List<dynamic> deliveries = response['deliveries'] ?? [];
      debugPrint('📦 Deliveries count: ${deliveries.length}');

      if (deliveries.isEmpty) {
        debugPrint('⚠️ No deliveries in response');
      }

      final offers = deliveries.map((d) {
        debugPrint('📝 Processing delivery: $d');

        // Parse created_at safely
        DateTime createdAt;
        try {
          createdAt = DateTime.parse(d['created_at']);
        } catch (e) {
          debugPrint('⚠️ Error parsing created_at: $e, using NOW()');
          createdAt = DateTime.now();
        }

        // Parse expires_at safely - enforce 1 hour minimum from created_at
        DateTime expiresAt;
        try {
          expiresAt = DateTime.parse(d['expires_at']);
          final oneHourFromCreated = createdAt.add(const Duration(hours: 1));
          if (expiresAt.isBefore(oneHourFromCreated)) {
            debugPrint('⚠️ Expires_at too short, extending to 1 hour');
            expiresAt = oneHourFromCreated;
          }
        } catch (e) {
          debugPrint('⚠️ Error parsing expires_at: $e, using +1 hour');
          expiresAt = createdAt.add(const Duration(hours: 1));
        }

        debugPrint('⏰ createdAt: $createdAt, expiresAt: $expiresAt');

        return JobOffer(
          id: d['id']?.toString() ?? '',
          vehicleType: _parseVehicleType(d['vehicle_type']),
          pickupAddress: d['pickup_address'] ?? '',
          deliveryAddress: d['delivery_address'] ?? '',
          pickupLat: (d['pickup_lat'] ?? 0).toDouble(),
          pickupLng: (d['pickup_lng'] ?? 0).toDouble(),
          deliveryLat: (d['delivery_lat'] ?? 0).toDouble(),
          deliveryLng: (d['delivery_lng'] ?? 0).toDouble(),
          customerName: d['customer_name'] ?? 'Customer',
          customerPhone: d['customer_phone'] ?? '',
          weight: d['weight']?.toDouble(),
          cargoType: d['cargo_type'],
          estimatedDuration: d['estimated_duration'] ?? 30,
          expiresAt: expiresAt,
          createdAt: createdAt,
          estimatedFare: d['estimated_fare']?.toDouble(),
          distance: d['distance']?.toDouble(),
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

  // Get active delivery from API
  Future<void> getActiveDelivery() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final response = await ApiService.get(ApiConstants.deliveriesActive);

      if (response['success'] != true) {
        throw Exception(
            response['message'] ?? 'Failed to fetch active delivery');
      }

      if (response['has_active_delivery'] == true && response['trip'] != null) {
        final trip = response['trip'];
        final job = _tripToJob(trip);
        state = state.copyWith(activeJob: job, isLoading: false);
      } else {
        state = state.copyWith(activeJob: null, isLoading: false);
      }
    } catch (e, stackTrace) {
      debugPrint('Error getting active delivery: $e');
      debugPrint(stackTrace.toString());
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  // Accept job via API
  Future<void> acceptJob(String offerId) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final response = await ApiService.post(
        ApiConstants.deliveryAccept(offerId),
        {},
      );

      if (response['success'] != true) {
        throw Exception(response['message'] ?? 'Failed to accept job');
      }

      // Remove from available, set as active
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
      final response =
          await ApiService.post(ApiConstants.deliveryReject(offerId), {});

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

  // Update job status via API
  Future<void> updateJobStatus(JobStatus newStatus, {String? reason}) async {
    if (state.activeJob == null) return;

    state = state.copyWith(isLoading: true, clearError: true);
    try {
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

      // Update local state
      DateTime? pickedUpAt = state.activeJob!.pickedUpAt;
      DateTime? deliveredAt = state.activeJob!.deliveredAt;

      if (newStatus == JobStatus.cargoPickedUp && pickedUpAt == null) {
        pickedUpAt = DateTime.now();
      }

      final updatedJob = state.activeJob!.copyWith(
        status: newStatus,
        pickedUpAt: pickedUpAt,
        deliveredAt: deliveredAt,
      );

      state = state.copyWith(activeJob: updatedJob, isLoading: false);
    } catch (e, stackTrace) {
      debugPrint('Error updating job status: $e');
      debugPrint(stackTrace.toString());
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

      // Calculate final metrics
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

      return response;
    } catch (e, stackTrace) {
      debugPrint('Error completing job: $e');
      debugPrint(stackTrace.toString());
      state = state.copyWith(isLoading: false, error: e.toString());
      rethrow;
    }
  }

  // Cancel job via API
  Future<void> cancelJob(String reason) async {
    if (state.activeJob == null) return;

    state = state.copyWith(isLoading: true, clearError: true);
    try {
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
      debugPrint(stackTrace.toString());
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  // Fetch job history
  Future<void> fetchJobHistory() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final response = await ApiService.get(ApiConstants.deliveriesHistory);

      if (response['success'] != true) {
        throw Exception(response['message'] ?? 'Failed to fetch history');
      }

      final List<dynamic> trips = response['data'] ?? [];

      final history = trips.map((t) => _tripToJob(t)).toList();
      state = state.copyWith(jobHistory: history, isLoading: false);
    } catch (e, stackTrace) {
      debugPrint('Error fetching job history: $e');
      debugPrint(stackTrace.toString());
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  // Helper: Convert API trip to Job model
  Job _tripToJob(dynamic trip) {
    return Job(
      id: trip['id'].toString(),
      driverId: trip['driver_id']?.toString() ?? '',
      vehicleType: _parseVehicleType(trip['vehicle_type']),
      pickupAddress: trip['origin_address'] ?? trip['origin_url'] ?? '',
      deliveryAddress:
          trip['destination_address'] ?? trip['destination_url'] ?? '',
      pickupLat: trip['origin_lat']?.toDouble() ?? 0,
      pickupLng: trip['origin_lng']?.toDouble() ?? 0,
      deliveryLat: trip['destination_lat']?.toDouble() ?? 0,
      deliveryLng: trip['destination_lng']?.toDouble() ?? 0,
      customerName: trip['customer']?['name'] ?? 'Customer',
      customerPhone: trip['customer']?['phone'] ?? '',
      weight: trip['weight']?.toDouble(),
      cargoType: trip['cargo_type'],
      createdAt: trip['created_at'] != null
          ? DateTime.parse(trip['created_at'])
          : DateTime.now(),
      status: _parseTripStatus(trip['status']),
      distance: trip['distance']?.toDouble(),
      fareTotal: trip['fare_total']?.toDouble(),
      commission: trip['commission']?.toDouble(),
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
