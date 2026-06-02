import '../../core/utils/file_picker_helper.dart';

/// Document status enum for UI logic
enum DocumentStatus { verified, pending, rejected }

class Document {
  final String id;
  final String type;
  final String name;
  final String status; // String status from API
  final DocumentStatus documentStatus; // Enum status for UI
  final String? url;
  final DateTime? expiryDate;
  final String? rejectionReason;
  final DateTime? uploadedAt;

  // UI-only fields for upload flow
  final PickedFile? pendingFile;
  final String? validationError;

  Document({
    required this.id,
    required this.type,
    required this.name,
    required this.status,
    this.documentStatus = DocumentStatus.pending,
    this.url,
    this.expiryDate,
    this.rejectionReason,
    this.uploadedAt,
    this.pendingFile,
    this.validationError,
  });

  Document copyWith({
    String? id,
    String? type,
    String? name,
    String? status,
    DocumentStatus? documentStatus,
    String? url,
    DateTime? expiryDate,
    String? rejectionReason,
    DateTime? uploadedAt,
    PickedFile? pendingFile,
    String? validationError,
  }) {
    return Document(
      id: id ?? this.id,
      type: type ?? this.type,
      name: name ?? this.name,
      status: status ?? this.status,
      documentStatus: documentStatus ?? this.documentStatus,
      url: url ?? this.url,
      expiryDate: expiryDate ?? this.expiryDate,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      uploadedAt: uploadedAt ?? this.uploadedAt,
      pendingFile: pendingFile,
      validationError: validationError,
    );
  }

  /// Helper getters for status checks
  bool get isVerified => documentStatus == DocumentStatus.verified;
  bool get isPending => documentStatus == DocumentStatus.pending;
  bool get isRejected => documentStatus == DocumentStatus.rejected;
  bool get hasPendingUpload => pendingFile != null;

  /// Create from API response
  factory Document.fromJson(Map<String, dynamic> json) {
    final String statusStr = json['status'] ?? 'pending';

    DocumentStatus docStatus = DocumentStatus.pending;
    switch (statusStr) {
      case 'verified':
        docStatus = DocumentStatus.verified;
        break;
      case 'rejected':
        docStatus = DocumentStatus.rejected;
        break;
      case 'pending':
      default:
        docStatus = DocumentStatus.pending;
    }

    return Document(
      id: json['id'].toString(),
      type: json['type'] ?? '',
      name: json['name'] ?? 'Documento',
      status: statusStr,
      documentStatus: docStatus,
      url: json['url'],
      expiryDate: json['expiryDate'] != null
          ? DateTime.tryParse(json['expiryDate'])
          : null,
      rejectionReason: json['rejectionReason'],
      uploadedAt: json['uploadedAt'] != null
          ? DateTime.tryParse(json['uploadedAt'])
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type,
      'name': name,
      'status': status,
      'url': url,
      'expiryDate': expiryDate?.toIso8601String(),
      'rejectionReason': rejectionReason,
      'uploadedAt': uploadedAt?.toIso8601String(),
    };
  }
}
