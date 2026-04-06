// lib/providers/document_provider.dart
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
      pendingFile: pendingFile ?? this.pendingFile,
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
  final String? error;
  final String? uploadProgress;

  DocumentState({
    this.documents = const [],
    this.isLoading = false,
    this.isUploading = false,
    this.error,
    this.uploadProgress,
  });

  DocumentState copyWith({
    List<DriverDocument>? documents,
    bool? isLoading,
    bool? isUploading,
    String? error,
    String? uploadProgress,
  }) {
    return DocumentState(
      documents: documents ?? this.documents,
      isLoading: isLoading ?? this.isLoading,
      isUploading: isUploading ?? this.isUploading,
      error: error,
      uploadProgress: uploadProgress ?? this.uploadProgress,
    );
  }

  int get verifiedCount => documents.where((d) => d.isVerified).length;
  int get totalCount => documents.length;
  double get completionPercentage =>
      totalCount > 0 ? verifiedCount / totalCount : 0.0;
}

class DocumentNotifier extends StateNotifier<DocumentState> {
  final Dio _dio = DioClient.instance;

  DocumentNotifier() : super(DocumentState());

  DocumentStatus _mapStatus(String? status) {
    switch (status) {
      case 'verified':
        return DocumentStatus.verified;
      case 'rejected':
        return DocumentStatus.rejected;
      case 'pending':
      default:
        return DocumentStatus.pending;
    }
  }

  Future<void> fetchDocuments() async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final response = await _dio.get(ApiConstants.driverDocuments);

      if (response.data['success'] == true) {
        final List<dynamic> data = response.data['data'] ?? [];
        final documents = data
            .map((json) => DriverDocument(
                  id: json['id'].toString(),
                  type: json['type'] ?? '',
                  name: json['name'] ?? 'Documento',
                  status: _mapStatus(json['status']),
                  url: json['url'],
                  expiryDate: json['expiryDate'] != null
                      ? DateTime.parse(json['expiryDate'])
                      : null,
                  rejectionReason: json['rejectionReason'],
                  uploadedAt: json['uploadedAt'] != null
                      ? DateTime.parse(json['uploadedAt'])
                      : null,
                ))
            .toList();

        state = state.copyWith(
          documents: documents,
          isLoading: false,
        );
      } else {
        state = state.copyWith(
          isLoading: false,
          error: response.data['message'] ?? 'Error al cargar documentos',
        );
      }
    } on DioException catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: _parseError(e),
      );
    }
  }

  void setPendingFile(String documentId, PickedFile file) {
    state = state.copyWith(
      documents: state.documents.map((doc) {
        if (doc.id == documentId) {
          return doc.copyWith(pendingFile: file);
        }
        return doc;
      }).toList(),
    );
  }

  void removePendingFile(String documentId) {
    state = state.copyWith(
      documents: state.documents.map((doc) {
        if (doc.id == documentId) {
          return doc.copyWith(pendingFile: null);
        }
        return doc;
      }).toList(),
    );
  }

  Future<bool> uploadDocument(String documentId, {DateTime? expiryDate}) async {
    final doc = state.documents.firstWhere((d) => d.id == documentId);
    if (doc.pendingFile == null) return false;

    state = state.copyWith(isUploading: true, uploadProgress: 'Preparando...');

    try {
      final formData = FormData.fromMap({
        'type': doc.type,
        'document': await MultipartFile.fromFile(
          doc.pendingFile!.path,
          filename: doc.pendingFile!.name,
          contentType: DioMediaType.parse(
            doc.pendingFile!.mimeType ?? 'application/octet-stream',
          ),
        ),
        if (expiryDate != null)
          'expiry_date': expiryDate.toIso8601String().split('T')[0],
      });

      final response = await _dio.post(
        ApiConstants.driverDocumentsUpload,
        data: formData,
        onSendProgress: (sent, total) {
          final progress = (sent / total * 100).toStringAsFixed(0);
          state = state.copyWith(uploadProgress: 'Subiendo $progress%');
        },
      );

      if (response.data['success'] == true) {
        final data = response.data['data'];

        state = state.copyWith(
          isUploading: false,
          uploadProgress: null,
          documents: state.documents.map((d) {
            if (d.id == documentId) {
              return d.copyWith(
                id: data['id'].toString(),
                status: _mapStatus(data['status']),
                url: data['url'],
                pendingFile: null,
              );
            }
            return d;
          }).toList(),
        );
        return true;
      } else {
        state = state.copyWith(
          isUploading: false,
          uploadProgress: null,
          error: response.data['message'] ?? 'Error al subir documento',
        );
        return false;
      }
    } on DioException catch (e) {
      state = state.copyWith(
        isUploading: false,
        uploadProgress: null,
        error: _parseError(e),
      );
      return false;
    }
  }

  Future<bool> deleteDocument(String documentId) async {
    try {
      final response = await _dio.delete(
        ApiConstants.driverDocumentDelete(documentId),
      );

      if (response.data['success'] == true) {
        state = state.copyWith(
          documents: state.documents.where((d) => d.id != documentId).toList(),
        );
        return true;
      }
      return false;
    } on DioException catch (e) {
      state = state.copyWith(error: _parseError(e));
      return false;
    }
  }

  String _parseError(DioException e) {
    if (e.response?.data != null && e.response!.data is Map) {
      final data = e.response!.data as Map;
      return data['message'] ?? data['error'] ?? 'Error de conexión';
    }
    return 'Error de conexión: ${e.message}';
  }
}

final documentProvider = StateNotifierProvider<DocumentNotifier, DocumentState>(
  (ref) => DocumentNotifier(),
);
