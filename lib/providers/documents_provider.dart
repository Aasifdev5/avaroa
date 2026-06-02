import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/api_constants.dart';
import '../core/utils/dio_client.dart';
import '../core/utils/file_picker_helper.dart';
import '../data/models/document.dart';

class DocumentState {
  final List<Document> documents;
  final bool isLoading;
  final bool isUploading;
  final String? uploadingDocumentId;
  final String? error;
  final String? uploadError;
  final String? uploadProgress;

  DocumentState({
    this.documents = const [],
    this.isLoading = false,
    this.isUploading = false,
    this.uploadingDocumentId,
    this.error,
    this.uploadError,
    this.uploadProgress,
  });

  DocumentState copyWith({
    List<Document>? documents,
    bool? isLoading,
    bool? isUploading,
    String? uploadingDocumentId,
    String? error,
    String? uploadError,
    String? uploadProgress,
  }) {
    return DocumentState(
      documents: documents ?? this.documents,
      isLoading: isLoading ?? this.isLoading,
      isUploading: isUploading ?? this.isUploading,
      uploadingDocumentId: uploadingDocumentId,
      error: error,
      uploadError: uploadError,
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

  final List<Map<String, String>> _requiredDocuments = [
    {'type': 'id_card_front', 'name': 'Carnet de Identidad - Anverso'},
    {'type': 'id_card_back', 'name': 'Carnet de Identidad - Reverso'},
    {'type': 'license_front', 'name': 'Licencia de Conducir - Anverso'},
    {'type': 'license_back', 'name': 'Licencia de Conducir - Reverso'},
    {'type': 'ruat', 'name': 'RUAT'},
    {'type': 'soat', 'name': 'SOAT'},
    {'type': 'insurance_certificate', 'name': 'Seguro Vehicular'},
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
        final List<dynamic> data = res.data['data'] ?? [];

        final backendDocs = data.map((json) {
          final String statusStr = json['status'] ?? 'pending';
          return Document(
            id: json['id'].toString(),
            type: json['type'] ?? '',
            name: json['name'] ?? 'Documento',
            status: statusStr,
            documentStatus: _mapStatus(statusStr),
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

        final Map<String, Document> backendMap = {
          for (var d in backendDocs) d.type: d
        };

        final List<Document> mergedDocs = _requiredDocuments.map((req) {
          final type = req['type']!;
          final name = req['name']!;
          return backendMap[type] ??
              Document(
                id: 'placeholder_$type',
                type: type,
                name: name,
                status: 'pending',
                documentStatus: DocumentStatus.pending,
              );
        }).toList();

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

  void clearUploadError() {
    state = state.copyWith(uploadError: null);
  }

  void setPendingFile(String id, PickedFile file) async {
    final validationError = await _validateFile(file);

    state = state.copyWith(
      uploadError: null,
      documents: state.documents.map((d) {
        if (d.id == id) {
          return d.copyWith(
            pendingFile: file,
            validationError: validationError,
          );
        }
        return d;
      }).toList(),
    );
  }

  void removePendingFile(String id) {
    state = state.copyWith(
      documents: state.documents.map((d) {
        return d.id == id
            ? d.copyWith(pendingFile: null, validationError: null)
            : d;
      }).toList(),
    );
  }

  Future<String?> _validateFile(PickedFile pickedFile) async {
    try {
      final file = File(pickedFile.path);

      if (!await file.exists()) {
        return 'No se pudo acceder al archivo. Inténtalo de nuevo.';
      }

      final ext = pickedFile.path.toLowerCase().split('.').last;
      const allowed = ['jpg', 'jpeg', 'png', 'pdf'];
      if (!allowed.contains(ext)) {
        return 'Formato .$ext no compatible. Convierte tu archivo a JPG, JPEG, PNG o PDF e inténtalo de nuevo.';
      }

      final bytes = await file.length();
      const maxBytes = 10 * 1024 * 1024;
      if (bytes > maxBytes) {
        final mb = (bytes / (1024 * 1024)).toStringAsFixed(1);
        return 'El archivo pesa $mb MB y supera el máximo de 10 MB. Comprime la imagen o elige un archivo más pequeño.';
      }
    } catch (e) {
      return 'Error al leer el archivo: $e';
    }
    return null;
  }

  Future<bool> uploadDocument(
    String id, {
    DateTime? expiryDate,
  }) async {
    final doc = state.documents.firstWhere((e) => e.id == id);

    if (doc.pendingFile == null) return false;

    if (doc.validationError != null) {
      state = state.copyWith(uploadError: doc.validationError);
      return false;
    }

    state = state.copyWith(
      isUploading: true,
      uploadingDocumentId: id,
      uploadProgress: '0%',
      uploadError: null,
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

      state = state.copyWith(
        isUploading: false,
        uploadingDocumentId: null,
        uploadProgress: null,
        uploadError: null,
        documents: state.documents.map((d) {
          if (d.id == id) {
            return d.copyWith(
              id: data['id']?.toString() ?? d.id,
              status: data['status'] ?? d.status,
              documentStatus: _mapStatus(data['status']),
              url: data['url'],
              pendingFile: null,
              validationError: null,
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
        uploadError: 'Error al subir: $e',
      );
      return false;
    }
  }
}

final documentProvider = StateNotifierProvider<DocumentNotifier, DocumentState>(
  (ref) => DocumentNotifier(),
);
