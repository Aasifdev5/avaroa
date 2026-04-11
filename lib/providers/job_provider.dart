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
  final bool hasActiveJobCheck;

  JobState({
    this.availableOffers = const [],
    this.activeJob,
    this.jobHistory = const [],
    this.isLoading = false,
    this.error,
    this.hasActiveJobCheck = false,
  });

  JobState copyWith({
    List<JobOffer>? availableOffers,
    Job? activeJob,
    List<Job>? jobHistory,
    bool? isLoading,
    String? error,
    bool? hasActiveJobCheck,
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
    );
  }
}

class JobNotifier extends StateNotifier<JobState> {
  JobNotifier() : super(JobState());

  // ==================== AVAILABLE JOBS ====================

  Future<void> fetchAvailableJobs() async {
    debugPrint('🚀 fetchAvailableJobs() STARTED');
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      await ApiService.initialize();

      final response = await ApiService.get(ApiConstants.deliveriesAvailable);
      debugPrint('📥 RAW RESPONSE: $response');

      if (response['success'] != true) {
        throw Exception(response['message'] ?? 'Failed to fetch jobs');
      }

      final List<dynamic> deliveries = response['deliveries'] ?? [];
      debugPrint('📦 Deliveries count: ${deliveries.length}');

      if (deliveries.isEmpty) {
        state = state.copyWith(availableOffers: [], isLoading: false);
        return;
      }

      final offers = deliveries.map((d) {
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
      }).toList();

      state = state.copyWith(availableOffers: offers, isLoading: false);
    } catch (e, stackTrace) {
      debugPrint('💥 ERROR in fetchAvailableJobs: $e');
      debugPrint(stackTrace.toString());
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  // ==================== ACTIVE JOB ====================

  Future<void> getActiveDelivery() async {
    debugPrint('🚀 getActiveDelivery() STARTED');
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      await ApiService.initialize();

      final response = await ApiService.get(ApiConstants.deliveriesActive);
      debugPrint('📥 Active Delivery Response: $response');

      // Handle both response formats - some APIs return success, others return has_active_delivery directly
      final bool hasActiveDelivery = response['has_active_delivery'] == true ||
          (response['trip'] != null && response['success'] != false);

      if (hasActiveDelivery && response['trip'] != null) {
        final trip = response['trip'];
        try {
          final job = _tripToJob(trip);
          debugPrint(
              '✅ Active job parsed: ${job.id} with status: ${job.status}');
          state = state.copyWith(
              activeJob: job, isLoading: false, hasActiveJobCheck: true);
        } catch (e, stackTrace) {
          debugPrint('❌ Error parsing trip to job: $e');
          debugPrint(stackTrace.toString());
          state = state.copyWith(
              activeJob: null,
              isLoading: false,
              hasActiveJobCheck: true,
              error: 'Failed to parse active delivery data: $e');
        }
      } else {
        debugPrint('ℹ️ No active delivery');
        state = state.copyWith(
            activeJob: null, isLoading: false, hasActiveJobCheck: true);
      }
    } catch (e, stackTrace) {
      debugPrint('❌ Error getting active delivery: $e');
      debugPrint(stackTrace.toString());
      state = state.copyWith(
          isLoading: false, error: e.toString(), hasActiveJobCheck: true);
    }
  }

  // ==================== ACCEPT JOB ====================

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

      state = state.copyWith(
        activeJob: job,
        availableOffers:
            state.availableOffers.where((o) => o.id != offerId).toList(),
        isLoading: false,
      );
    } catch (e, stackTrace) {
      debugPrint('Error accepting job: $e');
      state = state.copyWith(isLoading: false, error: e.toString());
      rethrow;
    }
  }

  // ==================== REJECT JOB ====================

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
      debugPrint('✅ Job $offerId rejected successfully');
    } catch (e, stackTrace) {
      debugPrint('Error rejecting job: $e');
      state = state.copyWith(error: e.toString());
    }
  }

  // ==================== UPDATE STATUS ====================

  Future<void> updateJobStatus(JobStatus newStatus, {String? reason}) async {
    if (state.activeJob == null) return;

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await ApiService.initialize();

      final jobId = state.activeJob!.id;
      final statusString = _jobStatusToApiString(newStatus);

      debugPrint('📝 Updating job $jobId to status: $statusString');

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
      debugPrint('✅ Status updated to: $newStatus');
    } catch (e, stackTrace) {
      debugPrint('Error updating job status: $e');
      state = state.copyWith(isLoading: false, error: e.toString());
      rethrow;
    }
  }

  // ==================== COMPLETE JOB ====================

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
      debugPrint('✅ Job completed successfully');
    } catch (e, stackTrace) {
      debugPrint('Error completing job: $e');
      state = state.copyWith(isLoading: false, error: e.toString());
      rethrow;
    }
  }

  // ==================== CANCEL JOB ====================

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

  // ==================== JOB HISTORY ====================

  Future<void> fetchJobHistory() async {
    if (state.isLoading) return;

    state = state.copyWith(isLoading: true, clearError: true);

    try {
      await ApiService.initialize();

      final response = await ApiService.get(ApiConstants.deliveriesHistory);
      debugPrint('📜 History API Response: $response');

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
    } catch (e, stackTrace) {
      debugPrint('❌ Error in fetchJobHistory: $e');
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  // ==================== GET POD ====================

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

  // ==================== HELPERS ====================

  // FIXED: Better null safety and error handling
  Job _tripToJob(dynamic trip) {
    debugPrint(
        '📝 Parsing trip ID: ${trip['id']} with status: ${trip['status']}');

    // Extract customer data safely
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

    // Parse dates safely
    DateTime? acceptedAt;
    DateTime? pickedUpAt;
    DateTime? deliveredAt;

    try {
      acceptedAt = trip['accepted_at'] != null
          ? DateTime.parse(trip['accepted_at'].toString())
          : null;
    } catch (e) {
      debugPrint('⚠️ Error parsing accepted_at: $e');
    }

    try {
      pickedUpAt = trip['picked_up_at'] != null
          ? DateTime.parse(trip['picked_up_at'].toString())
          : null;
    } catch (e) {
      debugPrint('⚠️ Error parsing picked_up_at: $e');
    }

    try {
      deliveredAt = trip['completed_at'] != null
          ? DateTime.parse(trip['completed_at'].toString())
          : trip['delivered_at'] != null
              ? DateTime.parse(trip['delivered_at'].toString())
              : null;
    } catch (e) {
      debugPrint('⚠️ Error parsing completed/delivered_at: $e');
    }

    // Parse created_at safely
    DateTime createdAt;
    try {
      createdAt = trip['created_at'] != null
          ? DateTime.parse(trip['created_at'].toString())
          : trip['createdAt'] != null
              ? DateTime.parse(trip['createdAt'].toString())
              : DateTime.now();
    } catch (e) {
      debugPrint('⚠️ Error parsing created_at: $e, using now()');
      createdAt = DateTime.now();
    }

    // FIXED: Parse vehicle type from nested object if available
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
      default:
        return VehicleType.pickup;
    }
  }

  // FIXED: Proper status mapping - in_progress now maps to enRouteToDelivery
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
        debugPrint(
            '⚠️ Unknown status: "$normalizedStatus", defaulting to onWayToPickup');
        return JobStatus.onWayToPickup;
    }
  }

  // FIXED: Updated API mapping to match new status flow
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
}
