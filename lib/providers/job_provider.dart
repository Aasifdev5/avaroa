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
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final response = await ApiService.get(ApiConstants.deliveriesAvailable);
      final List<dynamic> deliveries = response['deliveries'] ?? [];

      final offers = deliveries
          .map((d) => JobOffer(
                id: d['id'].toString(),
                vehicleType: _parseVehicleType(d['vehicle_type']),
                pickupAddress: d['pickup']?['address'] ?? '',
                deliveryAddress: d['delivery']?['address'] ?? '',
                pickupLat: d['pickup']?['lat']?.toDouble() ?? 0,
                pickupLng: d['pickup']?['lng']?.toDouble() ?? 0,
                deliveryLat: d['delivery']?['lat']?.toDouble() ?? 0,
                deliveryLng: d['delivery']?['lng']?.toDouble() ?? 0,
                customerName: d['customer']?['name'] ?? 'Customer',
                customerPhone: d['customer']?['phone'] ?? '',
                weight: d['weight']?.toDouble() ?? 0,
                cargoType: d['cargo_type'] ?? 'General',
                estimatedDuration: d['estimated_duration'] ?? 30,
                expiresAt: DateTime.parse(d['expires_at']),
                createdAt: DateTime.now(),
              ))
          .toList();

      state = state.copyWith(availableOffers: offers, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  // Get active delivery from API
  Future<void> getActiveDelivery() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final response = await ApiService.get(ApiConstants.deliveriesActive);

      if (response['has_active_delivery'] == true && response['trip'] != null) {
        final trip = response['trip'];
        final job = _tripToJob(trip);
        state = state.copyWith(activeJob: job, isLoading: false);
      } else {
        state = state.copyWith(activeJob: null, isLoading: false);
      }
    } catch (e) {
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
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      rethrow;
    }
  }

  // Reject job via API
  Future<void> rejectJob(String offerId) async {
    try {
      await ApiService.post(ApiConstants.deliveryReject(offerId), {});
      state = state.copyWith(
        availableOffers:
            state.availableOffers.where((o) => o.id != offerId).toList(),
      );
    } catch (e) {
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

      await ApiService.post(
        ApiConstants.deliveryUpdateStatus(jobId),
        {
          'status': statusString,
          if (reason != null) 'reason': reason,
        },
      );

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
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      rethrow;
    }
  }

  // Complete job with POD via API (Real implementation)
  Future<void> completeJob({
    required int tripId, // Required parameter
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
    } catch (e) {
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

      await ApiService.post(
        ApiConstants.deliveryUpdateStatus(jobId),
        {
          'status': 'cancelled',
          'reason': reason,
        },
      );

      final cancelledJob = state.activeJob!.copyWith(
        status: JobStatus.cancelled,
        cancellationReason: reason,
      );

      state = state.copyWith(
        activeJob: null,
        jobHistory: [cancelledJob, ...state.jobHistory],
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  // Fetch job history
  Future<void> fetchJobHistory() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final response = await ApiService.get(ApiConstants.deliveriesHistory);
      final List<dynamic> trips = response['data'] ?? [];

      final history = trips.map((t) => _tripToJob(t)).toList();
      state = state.copyWith(jobHistory: history, isLoading: false);
    } catch (e) {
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
      weight: trip['weight']?.toDouble() ?? 0,
      cargoType: trip['cargo_type'] ?? 'General',
      createdAt: DateTime.parse(trip['created_at']),
      status: _parseTripStatus(trip['status']),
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
      case 'truck':
        return VehicleType
            .pickup; // FIX: Changed from VehicleType.truck to VehicleType.pickup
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
        return JobStatus.arrivedAtPickup;
      case 'picked_up':
      case 'in_progress':
        return JobStatus.cargoPickedUp;
      case 'completed':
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
      case JobStatus.delivered:
        return 'completed';
      case JobStatus.cancelled:
        return 'cancelled';
      default:
        return 'in_progress';
    }
  }
}
