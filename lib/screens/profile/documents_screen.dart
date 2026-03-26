// lib/screens/profile/documents_screen.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/file_picker_helper.dart';
import '../../widgets/common/bottom_sheet_picker.dart';
import '../../widgets/common/file_preview_widget.dart';

// Model for document with upload capability
class DriverDocument {
  final String id;
  final String name;
  final String? existingUrl;
  final PickedFile? newFile;
  final DocumentStatus status;
  final DateTime? expiryDate;
  final String? rejectionReason;

  DriverDocument({
    required this.id,
    required this.name,
    this.existingUrl,
    this.newFile,
    required this.status,
    this.expiryDate,
    this.rejectionReason,
  });

  DriverDocument copyWith({
    String? id,
    String? name,
    String? existingUrl,
    PickedFile? newFile,
    DocumentStatus? status,
    DateTime? expiryDate,
    String? rejectionReason,
  }) {
    return DriverDocument(
      id: id ?? this.id,
      name: name ?? this.name,
      existingUrl: existingUrl ?? this.existingUrl,
      newFile: newFile ?? this.newFile,
      status: status ?? this.status,
      expiryDate: expiryDate ?? this.expiryDate,
      rejectionReason: rejectionReason ?? this.rejectionReason,
    );
  }

  bool get hasPendingUpload => newFile != null;
  bool get isVerified => status == DocumentStatus.verified;
  bool get isRejected => status == DocumentStatus.rejected;
  bool get isPending => status == DocumentStatus.pending;
}

enum DocumentStatus { verified, pending, rejected }

// State management
final documentsProvider =
    StateNotifierProvider<DocumentsNotifier, List<DriverDocument>>((ref) {
  return DocumentsNotifier();
});

class DocumentsNotifier extends StateNotifier<List<DriverDocument>> {
  DocumentsNotifier()
      : super([
          DriverDocument(
            id: '1',
            name: 'Licencia de Conducir',
            existingUrl: 'https://example.com/license.pdf',
            status: DocumentStatus.verified,
            expiryDate: DateTime(2026, 12, 20),
          ),
          DriverDocument(
            id: '2',
            name: 'Seguro Vehicular (SOAT)',
            status: DocumentStatus.rejected,
            rejectionReason: 'Documento borroso, por favor subir nuevamente',
          ),
          DriverDocument(
            id: '3',
            name: 'Antecedentes Penales',
            status: DocumentStatus.pending,
          ),
        ]);

  void updateDocumentFile(String id, PickedFile file) {
    state = state.map((doc) {
      if (doc.id == id) {
        return doc.copyWith(newFile: file, status: DocumentStatus.pending);
      }
      return doc;
    }).toList();
  }

  void removeNewFile(String id) {
    state = state.map((doc) {
      if (doc.id == id) {
        return doc.copyWith(newFile: null);
      }
      return doc;
    }).toList();
  }

  Future<void> uploadDocument(String id) async {
    // Simulate API call
    await Future.delayed(const Duration(seconds: 2));
    state = state.map((doc) {
      if (doc.id == id) {
        return doc.copyWith(
          newFile: null,
          existingUrl: doc.newFile?.path,
          status: DocumentStatus.pending,
        );
      }
      return doc;
    }).toList();
  }
}

class DocumentsScreen extends ConsumerWidget {
  const DocumentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final documents = ref.watch(documentsProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.grey[800],
        title: Text(
          'Mis Documentos',
          style: GoogleFonts.inter(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: Colors.grey[800],
          ),
        ),
        centerTitle: true,
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.success.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.verified, size: 16, color: AppColors.success),
                const SizedBox(width: 4),
                Text(
                  '${documents.where((d) => d.isVerified).length}/${documents.length}',
                  style: GoogleFonts.inter(
                    color: AppColors.success,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(20),
        itemCount: documents.length,
        itemBuilder: (context, index) {
          final doc = documents[index];
          return _buildDocumentCard(context, ref, doc, index);
        },
      ),
    );
  }

  Widget _buildDocumentCard(
    BuildContext context,
    WidgetRef ref,
    DriverDocument doc,
    int index,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with status
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _getStatusColor(doc.status).withOpacity(0.05),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _getStatusColor(doc.status).withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    _getStatusIcon(doc.status),
                    color: _getStatusColor(doc.status),
                    size: 24,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        doc.name,
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: Colors.grey[800],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: _getStatusColor(doc.status),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _getStatusText(doc.status),
                            style: GoogleFonts.inter(
                              color: _getStatusColor(doc.status),
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Content area
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Existing document preview
                if (doc.existingUrl != null && !doc.hasPendingUpload) ...[
                  Text(
                    'Documento Actual',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[500],
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilePreviewWidget(
                    networkUrl: doc.existingUrl,
                    height: 180,
                    showRemoveButton: false,
                    onView: () => _showFullScreenPreview(context, doc),
                  ),
                  const SizedBox(height: 16),
                ],

                // New file preview (pending upload)
                if (doc.hasPendingUpload) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.brandYellow.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.brandYellow.withOpacity(0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.upload_file, color: AppColors.brandYellow),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Nuevo archivo listo',
                                style: GoogleFonts.inter(
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.brandYellow,
                                ),
                              ),
                              Text(
                                doc.newFile!.displaySize,
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            ref
                                .read(documentsProvider.notifier)
                                .removeNewFile(doc.id);
                          },
                          child: Text(
                            'Quitar',
                            style: GoogleFonts.inter(color: Colors.red),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilePreviewWidget(
                    file: doc.newFile,
                    height: 200,
                    showRemoveButton: false,
                  ),
                  const SizedBox(height: 16),
                ],

                // Rejection reason
                if (doc.isRejected && doc.rejectionReason != null) ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.red[50],
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.red[200]!),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline,
                            color: Colors.red[400], size: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Motivo del rechazo',
                                style: GoogleFonts.inter(
                                  fontWeight: FontWeight.w600,
                                  color: Colors.red[700],
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                doc.rejectionReason!,
                                style: GoogleFonts.inter(
                                  color: Colors.red[600],
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Expiry date
                if (doc.expiryDate != null) ...[
                  Row(
                    children: [
                      Icon(
                        Icons.event_outlined,
                        size: 16,
                        color: Colors.grey[400],
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Vence: ${_formatDate(doc.expiryDate!)}',
                        style: GoogleFonts.inter(
                          color: Colors.grey[600],
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],

                // Action buttons
                if (doc.hasPendingUpload)
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        await ref
                            .read(documentsProvider.notifier)
                            .uploadDocument(doc.id);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Documento subido exitosamente',
                                style: GoogleFonts.inter(),
                              ),
                              backgroundColor: AppColors.success,
                              behavior: SnackBarBehavior.floating,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.cloud_upload_outlined),
                      label: Text(
                        'Subir Documento',
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.brandBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  )
                else if (!doc.isVerified)
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _showFilePicker(context, ref, doc),
                      icon: Icon(
                        doc.existingUrl != null
                            ? Icons.refresh
                            : Icons.upload_file,
                        size: 20,
                      ),
                      label: Text(
                        doc.existingUrl != null
                            ? 'Actualizar Documento'
                            : 'Subir Documento',
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.brandBlue,
                        side: BorderSide(color: AppColors.brandBlue),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn(delay: (100 * index).ms).slideY(begin: 0.2);
  }

  void _showFilePicker(
      BuildContext context, WidgetRef ref, DriverDocument doc) {
    BottomSheetPicker.show(
      context: context,
      title: 'Seleccionar archivo',
      options: [
        PickerOption(
          icon: Icons.camera_alt_outlined,
          label: 'Cámara',
          subtitle: 'Tomar una foto nueva',
          color: Colors.blue,
          onTap: () async {
            final file = await FilePickerHelper.pickFile(
              source: FileSource.camera,
            );
            if (file != null) {
              ref
                  .read(documentsProvider.notifier)
                  .updateDocumentFile(doc.id, file);
            }
          },
        ),
        PickerOption(
          icon: Icons.photo_library_outlined,
          label: 'Galería',
          subtitle: 'Seleccionar de la galería',
          color: Colors.purple,
          onTap: () async {
            final file = await FilePickerHelper.pickFile(
              source: FileSource.gallery,
            );
            if (file != null) {
              ref
                  .read(documentsProvider.notifier)
                  .updateDocumentFile(doc.id, file);
            }
          },
        ),
        PickerOption(
          icon: Icons.folder_outlined,
          label: 'Archivos',
          subtitle: 'PDF o imágenes del dispositivo',
          color: Colors.orange,
          onTap: () async {
            final file = await FilePickerHelper.pickFile(
              source: FileSource.files,
            );
            if (file != null) {
              ref
                  .read(documentsProvider.notifier)
                  .updateDocumentFile(doc.id, file);
            }
          },
        ),
      ],
    );
  }

  void _showFullScreenPreview(BuildContext context, DriverDocument doc) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.8,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey[50],
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        doc.name,
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              // Preview
              Flexible(
                child: FilePreviewWidget(
                  networkUrl: doc.existingUrl,
                  height: MediaQuery.of(context).size.height * 0.6,
                  showRemoveButton: false,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _getStatusColor(DocumentStatus status) {
    switch (status) {
      case DocumentStatus.verified:
        return const Color(0xFF10B981);
      case DocumentStatus.pending:
        return const Color(0xFFF59E0B);
      case DocumentStatus.rejected:
        return const Color(0xFFEF4444);
    }
  }

  IconData _getStatusIcon(DocumentStatus status) {
    switch (status) {
      case DocumentStatus.verified:
        return Icons.verified_rounded;
      case DocumentStatus.pending:
        return Icons.hourglass_top_rounded;
      case DocumentStatus.rejected:
        return Icons.cancel_rounded;
    }
  }

  String _getStatusText(DocumentStatus status) {
    switch (status) {
      case DocumentStatus.verified:
        return 'Verificado';
      case DocumentStatus.pending:
        return 'En revisión';
      case DocumentStatus.rejected:
        return 'Rechazado';
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day} ${_getMonth(date.month)} ${date.year}';
  }

  String _getMonth(int month) {
    const months = [
      'Ene',
      'Feb',
      'Mar',
      'Abr',
      'May',
      'Jun',
      'Jul',
      'Ago',
      'Sep',
      'Oct',
      'Nov',
      'Dic'
    ];
    return months[month - 1];
  }
}
