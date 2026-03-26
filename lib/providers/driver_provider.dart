import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/enums/app_enums.dart';
import '../data/models/driver_model.dart';

final driverProvider =
    StateNotifierProvider<DriverNotifier, DriverState>((ref) {
  return DriverNotifier();
});

class DriverState {
  final AvailabilityStatus status;
  final DriverProfile? profile;
  final List<Document> documents;
  final bool isOnline;

  DriverState({
    this.status = AvailabilityStatus.offline,
    this.profile,
    this.documents = const [],
    this.isOnline = false,
  });

  DriverState copyWith({
    AvailabilityStatus? status,
    DriverProfile? profile,
    List<Document>? documents,
    bool? isOnline,
  }) {
    return DriverState(
      status: status ?? this.status,
      profile: profile ?? this.profile,
      documents: documents ?? this.documents,
      isOnline: isOnline ?? this.isOnline,
    );
  }
}

class DriverNotifier extends StateNotifier<DriverState> {
  DriverNotifier() : super(DriverState()) {
    _loadMockData();
  }

  void _loadMockData() {
    state = state.copyWith(
      profile: DriverProfile(
        fullName: 'John Doe',
        phone: '+1 234 567 890',
        email: 'john.doe@email.com',
        licenseNumber: 'DL123456789',
        vehicleType: 'Toyota Hilux Pickup',
        vehicleNumber: 'ABC-1234',
        rating: 4.9,
        totalTrips: 156,
        photoUrl: 'https://i.pravatar.cc/300?img=11',
      ),
      documents: [
        Document(
          id: '1',
          type: 'license',
          name: 'Driver\'s License',
          status: 'verified',
          expiryDate: DateTime.now().add(const Duration(days: 365)),
        ),
        Document(
          id: '2',
          type: 'vehicle',
          name: 'Vehicle Registration',
          status: 'verified',
          expiryDate: DateTime.now().add(const Duration(days: 180)),
        ),
        Document(
          id: '3',
          type: 'insurance',
          name: 'Insurance Certificate',
          status: 'pending',
          expiryDate: DateTime.now().add(const Duration(days: 90)),
        ),
      ],
    );
  }

  void setAvailability(AvailabilityStatus status) {
    state = state.copyWith(
      status: status,
      isOnline: status != AvailabilityStatus.offline,
    );
  }

  void updateProfile(DriverProfile profile) {
    state = state.copyWith(profile: profile);
  }

  void updateDocumentStatus(String docId, String status) {
    final updatedDocs = state.documents.map((doc) {
      if (doc.id == docId) {
        return doc.copyWith(status: status);
      }
      return doc;
    }).toList();
    state = state.copyWith(documents: updatedDocs);
  }
}
