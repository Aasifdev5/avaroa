import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/api_constants.dart';
import '../core/utils/dio_client.dart';
import '../core/utils/file_picker_helper.dart';

enum DocumentStatus { verified, pending, rejected }

class DriverDocument {
  final String id;
  final String type;
  final String name;
  final DocumentStatus status;
  final String? url;
  final DateTime? expiryDate;
  final String? rejectionReason;
  final DateTime? uploadedAt;
  final PickedFile? pendingFile;

  DriverDocument({
    required this.id,
    required this.type,
    required this.name,
    required this.status,
    this.url,
    this.expiryDate,
    this.rejectionReason,
    this.uploadedAt,
    this.pendingFile,
  });

  DriverDocument copyWith({
    String? id,
    String? type,
    String? name,
    DocumentStatus? status,
    String? url,
    DateTime? expiryDate,
    String? rejectionReason,
    DateTime? uploadedAt,
    PickedFile? pendingFile,
  }) {
    return DriverDocument(
      id: id ?? this.id,
      type: type ?? this.type,
      name: name ?? this.name,
      status: status ?? this.status,
      url: url ?? this.url,
      expiryDate: expiryDate ?? this.expiryDate,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      uploadedAt: uploadedAt ?? this.uploadedAt,
      pendingFile: pendingFile,
    );
  }

  bool get isVerified => status == DocumentStatus.verified;
  bool get isPending => status == DocumentStatus.pending;
  bool get isRejected => status == DocumentStatus.rejected;
  bool get hasPendingUpload => pendingFile != null;
}

class DocumentState {
  final List<DriverDocument> documents;
  final bool isLoading;
  final bool isUploading;
  final String? uploadingDocumentId;
  final String? error;
  final String? uploadProgress;

  DocumentState({
    this.documents = const [],
    this.isLoading = false,
    this.isUploading = false,
    this.uploadingDocumentId,
    this.error,
    this.uploadProgress,
  });

  DocumentState copyWith({
    List<DriverDocument>? documents,
    bool? isLoading,
    bool? isUploading,
    String? uploadingDocumentId,
    String? error,
    String? uploadProgress,
  }) {
    return DocumentState(
      documents: documents ?? this.documents,
      isLoading: isLoading ?? this.isLoading,
      isUploading: isUploading ?? this.isUploading,
      uploadingDocumentId: uploadingDocumentId,
      error: error,
      uploadProgress: uploadProgress,
    );
  }

  int get verifiedCount => documents.where((d) => d.isVerified).length;
  int get totalCount => documents.length;

  double get completionPercentage =>
      totalCount == 0 ? 0 : verifiedCount / totalCount;
}

class DocumentNotifier extends StateNotifier<DocumentState> {
  final Dio _dio = DioClient.instance;

  DocumentNotifier() : super(DocumentState());

  // 🔥 REQUIRED DOCUMENTS — adjust 'type' strings to match your backend exactly
  final List<Map<String, String>> _requiredDocuments = [
    {'type': 'id_card_front', 'name': 'Carnet de Identidad - Anverso'},
    {'type': 'id_card_back', 'name': 'Carnet de Identidad - Reverso'},
    {'type': 'license_front', 'name': 'Licencia de Conducir - Anverso'},
    {'type': 'license_back', 'name': 'Licencia de Conducir - Reverso'},
    {'type': 'ruat', 'name': 'RUAT'},
    {'type': 'soat', 'name': 'SOAT'},
    {'type': 'insurance', 'name': 'Seguro Vehicular'},
  ];

  DocumentStatus _mapStatus(String? status) {
    switch (status) {
      case 'verified':
        return DocumentStatus.verified;
      case 'rejected':
        return DocumentStatus.rejected;
      default:
        return DocumentStatus.pending;
    }
  }

  Future<void> fetchDocuments() async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final res = await _dio.get(ApiConstants.driverDocuments);

      if (res.data['success'] == true) {
        final List data = res.data['data'] ?? [];

        // Parse backend documents
        final backendDocs = data.map((json) {
          return DriverDocument(
            id: json['id'].toString(),
            type: json['type'] ?? '',
            name: json['name'] ?? 'Documento',
            status: _mapStatus(json['status']),
            url: json['url'],
            expiryDate: json['expiryDate'] != null
                ? DateTime.tryParse(json['expiryDate'])
                : null,
            rejectionReason: json['rejectionReason'],
            uploadedAt: json['uploadedAt'] != null
                ? DateTime.tryParse(json['uploadedAt'])
                : null,
          );
        }).toList();

        // 🔥 MERGE: Use backend doc if present, otherwise create placeholder
        final Map<String, DriverDocument> backendMap = {
          for (var d in backendDocs) d.type: d
        };

        final List<DriverDocument> mergedDocs = _requiredDocuments.map((req) {
          final type = req['type']!;
          final name = req['name']!;
          return backendMap[type] ??
              DriverDocument(
                id: 'placeholder_$type',
                type: type,
                name: name,
                status: DocumentStatus.pending,
              );
        }).toList();

        // Append any extra documents returned by backend that aren't in required list
        for (final d in backendDocs) {
          if (!_requiredDocuments.any((r) => r['type'] == d.type)) {
            mergedDocs.add(d);
          }
        }

        state = state.copyWith(
          documents: mergedDocs,
          isLoading: false,
        );
      } else {
        state = state.copyWith(
          isLoading: false,
          error: res.data['message'] ?? 'Error loading documents',
        );
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.toString(),
      );
    }
  }

  void setPendingFile(String id, PickedFile file) {
    state = state.copyWith(
      documents: state.documents.map((d) {
        return d.id == id ? d.copyWith(pendingFile: file) : d;
      }).toList(),
    );
  }

  void removePendingFile(String id) {
    state = state.copyWith(
      documents: state.documents.map((d) {
        return d.id == id ? d.copyWith(pendingFile: null) : d;
      }).toList(),
    );
  }

  Future<bool> uploadDocument(
    String id, {
    DateTime? expiryDate,
  }) async {
    final doc = state.documents.firstWhere((e) => e.id == id);

    if (doc.pendingFile == null) return false;

    state = state.copyWith(
      isUploading: true,
      uploadingDocumentId: id,
      uploadProgress: '0%',
      error: null,
    );

    try {
      final formData = FormData.fromMap({
        'type': doc.type,
        'document': await MultipartFile.fromFile(doc.pendingFile!.path),
        if (expiryDate != null)
          'expiry_date': expiryDate.toIso8601String().split('T')[0],
      });

      final res = await _dio.post(
        ApiConstants.driverDocumentsUpload,
        data: formData,
        onSendProgress: (sent, total) {
          final p = total > 0 ? ((sent / total) * 100).toStringAsFixed(0) : '0';
          state = state.copyWith(uploadProgress: '$p%');
        },
      );

      if (res.data == null || res.data['success'] != true) {
        throw Exception(res.data?['message'] ?? 'Upload failed');
      }

      final data = res.data['data'] ?? {};

      // Backend returns real ID — replace placeholder ID if present
      state = state.copyWith(
        isUploading: false,
        uploadingDocumentId: null,
        uploadProgress: null,
        documents: state.documents.map((d) {
          if (d.id == id) {
            return d.copyWith(
              id: data['id']?.toString() ?? d.id,
              status: _mapStatus(data['status']),
              url: data['url'],
              pendingFile: null,
            );
          }
          return d;
        }).toList(),
      );

      return true;
    } catch (e) {
      state = state.copyWith(
        isUploading: false,
        uploadingDocumentId: null,
        uploadProgress: null,
        error: e.toString(),
      );
      return false;
    }
  }
}

final documentProvider = StateNotifierProvider<DocumentNotifier, DocumentState>(
  (ref) => DocumentNotifier(),
);
