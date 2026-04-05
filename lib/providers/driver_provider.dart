// lib/providers/driver_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/enums/app_enums.dart';
import '../data/models/driver_model.dart';
import '../services/api_service.dart';
import '../core/constants/api_constants.dart';

final driverProvider =
    StateNotifierProvider<DriverNotifier, DriverState>((ref) {
  return DriverNotifier();
});

class DriverState {
  final DriverStatus status;
  final DriverProfile? profile;
  final List<Document> documents;
  final bool isOnline;
  final bool isLoading;

  DriverState({
    this.status = DriverStatus.offline,
    this.profile,
    this.documents = const [],
    this.isOnline = false,
    this.isLoading = false,
  });

  DriverState copyWith({
    DriverStatus? status,
    DriverProfile? profile,
    List<Document>? documents,
    bool? isOnline,
    bool? isLoading,
  }) {
    return DriverState(
      status: status ?? this.status,
      profile: profile ?? this.profile,
      documents: documents ?? this.documents,
      isOnline: isOnline ?? this.isOnline,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class DriverNotifier extends StateNotifier<DriverState> {
  DriverNotifier() : super(DriverState());

  // Load driver profile from API
  Future<void> loadProfile() async {
    state = state.copyWith(isLoading: true);

    try {
      final response = await ApiService.get(ApiConstants.driverProfile);
      final data = response['data'] ?? response;

      final driverData = data['driver'] ?? data;
      final vehicleData = driverData['vehicle'];
      final userData = data['user'] ?? driverData['user'];

      state = state.copyWith(
        isLoading: false,
        profile: DriverProfile(
          fullName: userData?['name'] ?? driverData['name'] ?? 'Conductor',
          phone: userData?['phone'] ?? driverData['phone'] ?? '',
          email: userData?['email'] ?? driverData['email'] ?? '',
          licenseNumber: driverData['license_number'] ?? '',
          vehicleType: vehicleData?['type'] ?? 'CAR',
          vehicleNumber:
              vehicleData?['plate'] ?? vehicleData?['plate_number'] ?? '',
          rating: (driverData['score'] ?? 5.0).toDouble(),
          totalTrips: driverData['total_trips'] ?? 0,
          photoUrl: userData?['profile_photo'] ?? 'https://i.pravatar.cc/300',
        ),
        isOnline: driverData['is_online'] ?? false,
        status: _parseStatus(driverData['status'] ?? 'offline'),
      );
    } catch (e) {
      state = state.copyWith(isLoading: false);
    }
  }

  // Load driver documents from API
  Future<void> loadDocuments() async {
    try {
      final response = await ApiService.get(ApiConstants.driverDocuments);
      final data = response['data'] ?? response;
      final docs = data['documents'] ?? data;

      if (docs is List) {
        final documents = docs
            .map((doc) => Document(
                  id: doc['id'].toString(),
                  type: doc['type'] ?? 'document',
                  name: _getDocumentName(doc['type']),
                  status: doc['status'] ?? 'pending',
                  expiryDate: doc['expiry_date'] != null
                      ? DateTime.tryParse(doc['expiry_date'])
                      : null,
                ))
            .toList();

        state = state.copyWith(documents: documents);
      }
    } catch (e) {
      // Silent fail
    }
  }

  // Set driver availability
  Future<bool> setAvailability(DriverStatus status) async {
    final bool goOnline = status == DriverStatus.online;

    try {
      final endpoint =
          goOnline ? ApiConstants.driverOnline : ApiConstants.driverOffline;

      final response = await ApiService.post(endpoint, {});

      if (response['success'] == true) {
        state = state.copyWith(
          status: status,
          isOnline: goOnline,
        );
        return true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  // Update location
  Future<void> updateLocation(double lat, double lng) async {
    try {
      await ApiService.post(ApiConstants.driverLocation, {
        'lat': lat,
        'lng': lng,
      });
    } catch (e) {
      // Silent fail
    }
  }

  // Refresh stats
  Future<void> refreshStats() async {
    try {
      await ApiService.get(ApiConstants.driverStats);
    } catch (e) {
      // Silent fail
    }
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

  // 🔥 FIXED: Backend → App mapping
  DriverStatus _parseStatus(String status) {
    switch (status) {
      case 'available':
        return DriverStatus.online;

      case 'busy':
        return DriverStatus.onDelivery;

      case 'offline':
      default:
        return DriverStatus.offline;
    }
  }

  String _getDocumentName(String? type) {
    final names = {
      'license_front': 'Licencia de Conducir - Frente',
      'license_back': 'Licencia de Conducir - Reverso',
      'vehicle_registration': 'Registro Vehicular',
      'insurance_certificate': 'Seguro Vehicular',
    };
    return names[type] ?? 'Documento';
  }
}
