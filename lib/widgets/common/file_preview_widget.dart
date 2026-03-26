// lib/widgets/common/file_preview_widget.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/utils/file_picker_helper.dart';

class FilePreviewWidget extends StatelessWidget {
  final PickedFile? file;
  final String? networkUrl;
  final VoidCallback? onRemove;
  final VoidCallback? onView;
  final double height;
  final bool showRemoveButton;

  const FilePreviewWidget({
    super.key,
    this.file,
    this.networkUrl,
    this.onRemove,
    this.onView,
    this.height = 200,
    this.showRemoveButton = true,
  }) : assert(file != null || networkUrl != null,
            'Must provide either file or networkUrl');

  @override
  Widget build(BuildContext context) {
    final isLocalFile = file != null;
    final isImage = file?.isImage ?? _isImageUrl(networkUrl!);
    final isPdf = file?.isPdf ?? _isPdfUrl(networkUrl!);

    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[300]!),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Content
            if (isImage)
              _buildImagePreview(isLocalFile)
            else if (isPdf)
              _buildPdfPreview()
            else
              _buildGenericPreview(),

            // Gradient overlay for buttons
            if (showRemoveButton || onView != null)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  height: 60,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withOpacity(0.4),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),

            // Action buttons - FIXED null safety issues
            if (showRemoveButton || onView != null)
              Positioned(
                top: 8,
                right: 8,
                child: Row(
                  children: [
                    if (onView != null)
                      _buildActionButton(
                        icon: Icons.fullscreen,
                        onTap: () => onView!(), // FIXED: Added null check
                        color: Colors.white,
                      ),
                    if (showRemoveButton && onRemove != null) ...[
                      // FIXED: Check onRemove != null
                      const SizedBox(width: 8),
                      _buildActionButton(
                        icon: Icons.close,
                        onTap: () => onRemove!(), // FIXED: Added null check
                        color: Colors.red[400]!,
                      ),
                    ],
                  ],
                ),
              ),

            // File info overlay
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      Colors.black.withOpacity(0.7),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isLocalFile ? file!.name : _getFileName(networkUrl!),
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (isLocalFile)
                      Text(
                        file!.displaySize,
                        style: GoogleFonts.inter(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImagePreview(bool isLocal) {
    if (isLocal) {
      return Image.file(
        File(file!.path),
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => _buildErrorWidget(),
      );
    } else {
      return Image.network(
        networkUrl!,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Center(
            child: CircularProgressIndicator(
              value: loadingProgress.expectedTotalBytes != null
                  ? loadingProgress.cumulativeBytesLoaded /
                      loadingProgress.expectedTotalBytes!
                  : null,
            ),
          );
        },
        errorBuilder: (context, error, stackTrace) => _buildErrorWidget(),
      );
    }
  }

  Widget _buildPdfPreview() {
    return Container(
      color: Colors.red[50],
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.red[100],
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.picture_as_pdf,
              size: 48,
              color: Colors.red[700],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Documento PDF',
            style: GoogleFonts.inter(
              color: Colors.red[700],
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGenericPreview() {
    return Container(
      color: Colors.blue[50],
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.blue[100],
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.insert_drive_file,
              size: 48,
              color: Colors.blue[700],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Documento',
            style: GoogleFonts.inter(
              color: Colors.blue[700],
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required VoidCallback onTap,
    required Color color,
  }) {
    return Material(
      color: Colors.black26,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.all(6),
          child: Icon(icon, color: color, size: 20),
        ),
      ),
    );
  }

  Widget _buildErrorWidget() {
    return Container(
      color: Colors.grey[200],
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.broken_image, size: 48, color: Colors.grey[400]),
          const SizedBox(height: 8),
          Text(
            'Error al cargar',
            style: GoogleFonts.inter(color: Colors.grey[600]),
          ),
        ],
      ),
    );
  }

  bool _isImageUrl(String url) {
    final ext = url.toLowerCase();
    return ext.endsWith('.jpg') ||
        ext.endsWith('.jpeg') ||
        ext.endsWith('.png') ||
        ext.endsWith('.webp');
  }

  bool _isPdfUrl(String url) {
    return url.toLowerCase().endsWith('.pdf');
  }

  String _getFileName(String url) {
    return url.split('/').last.split('?').first;
  }
}
