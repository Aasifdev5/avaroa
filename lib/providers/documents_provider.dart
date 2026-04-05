import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants/api_constants.dart';
import '../services/api_service.dart';

enum DocumentStatus { verified, pending, rejected }

class DriverDocument {
  final String id;
  final String type;
  final String name;
  final String? existingUrl;
  final File? newFile;
  final DocumentStatus status;
  final DateTime? expiryDate;
  final String? rejectionReason;
  final DateTime? uploadedAt;

  DriverDocument({
    required this.id,
    required this.type,
    required this.name,
    this.existingUrl,
    this.newFile,
    required this.status,
    this.expiryDate,
    this.rejectionReason,
    this.uploadedAt,
  });

  DriverDocument copyWith({
    String? id,
    String? type,
    String? name,
    String? existingUrl,
    File? newFile,
    DocumentStatus? status,
    DateTime? expiryDate,
    String? rejectionReason,
    DateTime? uploadedAt,
  }) {
    return DriverDocument(
      id: id ?? this.id,
      type: type ?? this.type,
      name: name ?? this.name,
      existingUrl: existingUrl ?? this.existingUrl,
      newFile: newFile ?? this.newFile,
      status: status ?? this.status,
      expiryDate: expiryDate ?? this.expiryDate,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      uploadedAt: uploadedAt ?? this.uploadedAt,
    );
  }

  bool get hasPendingUpload => newFile != null;
  bool get isVerified => status == DocumentStatus.verified;
  bool get isRejected => status == DocumentStatus.rejected;
  bool get isPending => status == DocumentStatus.pending;
}

class DocumentsState {
  final List<DriverDocument> documents;
  final bool isLoading;
  final String? error;

  DocumentsState({
    this.documents = const [],
    this.isLoading = false,
    this.error,
  });

  DocumentsState copyWith({
    List<DriverDocument>? documents,
    bool? isLoading,
    String? error,
  }) {
    return DocumentsState(
      documents: documents ?? this.documents,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }

  int get verifiedCount => documents.where((d) => d.isVerified).length;
  int get totalCount => documents.length;
}

final documentsProvider =
    StateNotifierProvider<DocumentsNotifier, DocumentsState>((ref) {
  return DocumentsNotifier();
});

class DocumentsNotifier extends StateNotifier<DocumentsState> {
  DocumentsNotifier() : super(DocumentsState());

  // Fetch documents from API
  Future<void> fetchDocuments() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final response = await ApiService.get(ApiConstants.driverDocuments);
      final List<dynamic> data = response['data'] ?? [];

      final documents = data.map((doc) {
        DocumentStatus status;
        switch (doc['status']) {
          case 'verified':
            status = DocumentStatus.verified;
            break;
          case 'rejected':
            status = DocumentStatus.rejected;
            break;
          default:
            status = DocumentStatus.pending;
        }

        return DriverDocument(
          id: doc['id'].toString(),
          type: doc['type'],
          name: doc['name'],
          existingUrl: doc['url'],
          status: status,
          expiryDate: doc['expiryDate'] != null
              ? DateTime.parse(doc['expiryDate'])
              : null,
          rejectionReason: doc['rejectionReason'],
          uploadedAt: doc['uploadedAt'] != null
              ? DateTime.parse(doc['uploadedAt'])
              : null,
        );
      }).toList();

      state = state.copyWith(documents: documents, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  // Select file for upload (local only)
  void selectFile(String id, File file) {
    final newDocs = state.documents.map((doc) {
      if (doc.id == id) {
        return doc.copyWith(newFile: file, status: DocumentStatus.pending);
      }
      return doc;
    }).toList();
    state = state.copyWith(documents: newDocs);
  }

  // Remove selected file
  void removeNewFile(String id) {
    final newDocs = state.documents.map((doc) {
      if (doc.id == id) {
        return doc.copyWith(newFile: null);
      }
      return doc;
    }).toList();
    state = state.copyWith(documents: newDocs);
  }

  // Upload document to server using Dio
  Future<void> uploadDocument(String id) async {
    final doc = state.documents.firstWhere((d) => d.id == id);
    if (doc.newFile == null) return;

    state = state.copyWith(isLoading: true, error: null);

    try {
      final fields = <String, dynamic>{};
      fields['type'] = doc.type;
      if (doc.expiryDate != null) {
        fields['expiry_date'] = doc.expiryDate!.toIso8601String();
      }

      final response = await ApiService.uploadFile(
        ApiConstants.driverDocuments,
        filePath: doc.newFile!.path,
        fieldName: 'document',
        fields: fields,
      );

      // Update local state with server response
      final newDocs = state.documents.map((d) {
        if (d.id == id) {
          return d.copyWith(
            newFile: null,
            existingUrl: response['data']?['url'] ?? d.existingUrl,
            status: DocumentStatus.pending,
          );
        }
        return d;
      }).toList();

      state = state.copyWith(documents: newDocs, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      rethrow;
    }
  }

  // Delete document
  Future<void> deleteDocument(String id) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      await ApiService.delete(ApiConstants.driverDocumentDelete(id));

      final newDocs = state.documents.where((d) => d.id != id).toList();
      state = state.copyWith(documents: newDocs, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      rethrow;
    }
  }
}
