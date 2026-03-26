import 'package:flutter_riverpod/flutter_riverpod.dart';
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

  JobState({
    this.availableOffers = const [],
    this.activeJob,
    this.jobHistory = const [],
    this.isLoading = false,
  });

  JobState copyWith({
    List<JobOffer>? availableOffers,
    Job? activeJob,
    List<Job>? jobHistory,
    bool? isLoading,
  }) {
    return JobState(
      availableOffers: availableOffers ?? this.availableOffers,
      activeJob: activeJob ?? this.activeJob,
      jobHistory: jobHistory ?? this.jobHistory,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class JobNotifier extends StateNotifier<JobState> {
  JobNotifier() : super(JobState()) {
    _loadMockData();
  }

  void _loadMockData() {
    final mockOffers = [
      JobOffer(
        id: 'JOB001',
        vehicleType: VehicleType.pickup,
        pickupAddress: '123 Main St, Downtown',
        deliveryAddress: '456 Oak Ave, Uptown',
        pickupLat: -17.7833,
        pickupLng: -63.1821,
        deliveryLat: -17.8000,
        deliveryLng: -63.1500,
        customerName: 'Alice Smith',
        customerPhone: '+1 555 0101',
        weight: 15.5,
        cargoType: 'General Cargo',
        estimatedDuration: 25,
        expiresAt: DateTime.now().add(const Duration(seconds: 20)),
        createdAt: DateTime.now(),
      ),
      JobOffer(
        id: 'JOB002',
        vehicleType: VehicleType.minivan,
        pickupAddress: '789 Pine Rd, Midtown',
        deliveryAddress: '321 Elm St, Suburbs',
        pickupLat: -17.7500,
        pickupLng: -63.2000,
        deliveryLat: -17.8200,
        deliveryLng: -63.1200,
        customerName: 'Bob Johnson',
        customerPhone: '+1 555 0102',
        weight: 25.0,
        cargoType: 'Electronics',
        estimatedDuration: 40,
        expiresAt: DateTime.now().add(const Duration(seconds: 15)),
        createdAt: DateTime.now().subtract(const Duration(minutes: 2)),
      ),
    ];

    final historyJobs = [
      Job(
        id: 'JOB000',
        driverId: 'DRIVER_001',
        vehicleType: VehicleType.pickup,
        pickupAddress: '555 Market St',
        deliveryAddress: '777 Mission Ave',
        pickupLat: -17.7900,
        pickupLng: -63.1800,
        deliveryLat: -17.7850,
        deliveryLng: -63.1750,
        customerName: 'Carol White',
        customerPhone: '+1 555 0100',
        weight: 10.0,
        cargoType: 'Documents',
        createdAt: DateTime.now().subtract(const Duration(days: 1)),
        pickedUpAt: DateTime.now().subtract(const Duration(days: 1, hours: 3)),
        deliveredAt: DateTime.now().subtract(
          const Duration(days: 1, hours: 2, minutes: 30),
        ),
        durationMinutes: 30,
        fareTotal: Job.calculateFare(30),
        commission: Job.calculateCommission(36),
        status: JobStatus.delivered,
        podPhotos: ['photo1.jpg', 'photo2.jpg'],
        signature: 'signed',
        receiverName: 'Carol White',
      ),
    ];

    state = state.copyWith(
      availableOffers: mockOffers,
      jobHistory: historyJobs,
    );
  }

  void acceptJob(JobOffer offer) {
    final job = offer
        .toJob('DRIVER_001')
        .copyWith(status: JobStatus.onWayToPickup, acceptedAt: DateTime.now());

    state = state.copyWith(
      activeJob: job,
      availableOffers:
          state.availableOffers.where((o) => o.id != offer.id).toList(),
    );
  }

  void rejectJob(JobOffer offer) {
    state = state.copyWith(
      availableOffers:
          state.availableOffers.where((o) => o.id != offer.id).toList(),
    );
  }

  void updateJobStatus(JobStatus newStatus) {
    if (state.activeJob != null) {
      DateTime? pickedUpAt = state.activeJob!.pickedUpAt;
      DateTime? deliveredAt = state.activeJob!.deliveredAt;
      int? durationMinutes = state.activeJob!.durationMinutes;
      int fareTotal = state.activeJob!.fareTotal;
      int commission = state.activeJob!.commission;

      // Start timer when cargo picked up
      if (newStatus == JobStatus.cargoPickedUp && pickedUpAt == null) {
        pickedUpAt = DateTime.now();
      }

      // Stop timer when delivered, calculate fare
      if (newStatus == JobStatus.delivered && deliveredAt == null) {
        deliveredAt = DateTime.now();
        if (pickedUpAt != null) {
          durationMinutes = deliveredAt.difference(pickedUpAt).inMinutes;
          fareTotal = Job.calculateFare(durationMinutes);
          commission = Job.calculateCommission(fareTotal);
        }
      }

      final updatedJob = state.activeJob!.copyWith(
        status: newStatus,
        pickedUpAt: pickedUpAt,
        deliveredAt: deliveredAt,
        durationMinutes: durationMinutes,
        fareTotal: fareTotal,
        commission: commission,
      );

      state = state.copyWith(activeJob: updatedJob);
    }
  }

  void completeJob({
    required List<String> photos,
    String? signature,
    String? receiverName,
  }) {
    if (state.activeJob != null) {
      final now = DateTime.now();
      final pickedUpAt = state.activeJob!.pickedUpAt ??
          now.subtract(const Duration(minutes: 20));
      final durationMinutes = now.difference(pickedUpAt).inMinutes;
      final fareTotal = Job.calculateFare(durationMinutes);
      final commission = Job.calculateCommission(fareTotal);

      final completedJob = state.activeJob!.copyWith(
        status: JobStatus.delivered,
        deliveredAt: now,
        pickedUpAt: pickedUpAt,
        durationMinutes: durationMinutes,
        fareTotal: fareTotal,
        commission: commission,
        podPhotos: photos,
        signature: signature,
        receiverName: receiverName,
      );

      state = state.copyWith(
        activeJob: null,
        jobHistory: [completedJob, ...state.jobHistory],
      );
    }
  }

  void cancelJob(String reason) {
    if (state.activeJob != null) {
      final cancelledJob = state.activeJob!.copyWith(
        status: JobStatus.cancelled,
        cancellationReason: reason,
      );
      state = state.copyWith(
        activeJob: null,
        jobHistory: [cancelledJob, ...state.jobHistory],
      );
    }
  }
}
