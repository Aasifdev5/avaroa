// lib/screens/jobs/pod_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:signature/signature.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/job_provider.dart';
import '../../widgets/common/custom_button.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';

class PodScreen extends ConsumerStatefulWidget {
  final int tripId; // Required parameter

  const PodScreen({
    super.key,
    required this.tripId,
  });

  @override
  ConsumerState<PodScreen> createState() => _PodScreenState();
}

class _PodScreenState extends ConsumerState<PodScreen> {
  final _receiverNameController = TextEditingController();
  final List<XFile> _photos = [];
  final ImagePicker _imagePicker = ImagePicker();
  final SignatureController _signatureController = SignatureController(
    penStrokeWidth: 3,
    penColor: Colors.black,
    exportBackgroundColor: Colors.white,
  );

  bool _isLoading = false;
  String? _signatureImagePath;

  @override
  void dispose() {
    _receiverNameController.dispose();
    _signatureController.dispose();
    super.dispose();
  }

  Future<void> _checkCameraPermission() async {
    var status = await Permission.camera.status;
    if (!status.isGranted) {
      await Permission.camera.request();
    }
  }

  Future<void> _checkStoragePermission() async {
    if (Theme.of(context).platform == TargetPlatform.android) {
      var status = await Permission.storage.status;
      if (!status.isGranted) {
        await Permission.storage.request();
      }
    }
  }

  Future<void> _takePhoto() async {
    setState(() => _isLoading = true);

    try {
      await _checkCameraPermission();

      final XFile? photo = await _imagePicker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1080,
        maxHeight: 1920,
        imageQuality: 85,
      );

      if (photo != null) {
        setState(() {
          _photos.add(photo);
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error taking photo: $e'),
          backgroundColor: AppColors.danger,
        ),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _pickFromGallery() async {
    setState(() => _isLoading = true);

    try {
      await _checkStoragePermission();

      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1080,
        maxHeight: 1920,
        imageQuality: 85,
      );

      if (image != null) {
        setState(() {
          _photos.add(image);
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error picking image: $e'),
          backgroundColor: AppColors.danger,
        ),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _showImageSourceDialog() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.camera_alt, color: AppColors.brandBlue),
              title: const Text('Take Photo'),
              onTap: () {
                Navigator.pop(context);
                _takePhoto();
              },
            ),
            ListTile(
              leading: Icon(Icons.photo_library, color: AppColors.brandBlue),
              title: const Text('Choose from Gallery'),
              onTap: () {
                Navigator.pop(context);
                _pickFromGallery();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _removePhoto(int index) {
    setState(() {
      _photos.removeAt(index);
    });
  }

  Future<void> _saveSignature() async {
    if (_signatureController.isNotEmpty) {
      setState(() => _isLoading = true);

      try {
        final signatureImage = await _signatureController.toPngBytes();
        if (signatureImage != null) {
          final tempDir = await getTemporaryDirectory();
          final signaturePath =
              '${tempDir.path}/signature_${DateTime.now().millisecondsSinceEpoch}.png';
          final file = File(signaturePath);
          await file.writeAsBytes(signatureImage);

          setState(() {
            _signatureImagePath = signaturePath;
          });
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving signature: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      } finally {
        setState(() => _isLoading = false);
      }
    }
  }

  void _clearSignature() {
    _signatureController.clear();
    setState(() {
      _signatureImagePath = null;
    });
  }

  void _showSignatureDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Signature'),
        content: SizedBox(
          width: MediaQuery.of(context).size.width * 0.8,
          height: 200,
          child: Signature(
            controller: _signatureController,
            height: 200,
            backgroundColor: Colors.white,
          ),
        ),
        actions: [
          TextButton(
            onPressed: _clearSignature,
            child: const Text('Clear'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              _saveSignature();
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.brandBlue,
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _validateAndConfirm() {
    if (_receiverNameController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter receiver name'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    if (_photos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please take at least one photo'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    if (_signatureImagePath == null && _signatureController.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please add signature'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    // Ensure signature is saved first
    if (_signatureImagePath == null && _signatureController.isNotEmpty) {
      _saveSignature().then((_) => _submitCompletion());
    } else {
      _submitCompletion();
    }
  }

  void _submitCompletion() async {
    final photoPaths = _photos.map((photo) => photo.path).toList();

    try {
      await ref.read(jobProvider.notifier).completeJob(
            tripId: widget.tripId, // Use the passed tripId
            photos: photoPaths,
            signature: _signatureImagePath,
            receiverName: _receiverNameController.text,
          );

      if (mounted) {
        Navigator.pop(context);
        Navigator.pop(context);
        _showSuccessDialog(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error completing delivery: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.surface.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Proof of Delivery',
              style: GoogleFonts.inter(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Complete the delivery confirmation',
              style: GoogleFonts.inter(
                color: AppColors.surface,
              ),
            ),
            const SizedBox(height: 24),

            // Photos section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Photos (${_photos.length}/5)',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
                if (_photos.isNotEmpty)
                  TextButton(
                    onPressed: () => setState(() => _photos.clear()),
                    child: Text(
                      'Clear All',
                      style: GoogleFonts.inter(color: AppColors.danger),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),

            // Photo grid
            if (_photos.isNotEmpty)
              SizedBox(
                height: 100,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _photos.length,
                  itemBuilder: (context, index) {
                    return Stack(
                      children: [
                        Container(
                          width: 100,
                          height: 100,
                          margin: const EdgeInsets.only(right: 8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color: AppColors.surface.withOpacity(0.2)),
                            image: DecorationImage(
                              image: FileImage(File(_photos[index].path)),
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        Positioned(
                          top: 4,
                          right: 12,
                          child: GestureDetector(
                            onTap: () => _removePhoto(index),
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(
                                color: AppColors.danger,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close,
                                color: AppColors.white,
                                size: 16,
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),

            const SizedBox(height: 12),

            // Add photo button
            GestureDetector(
              onTap: _photos.length < 5 ? _showImageSourceDialog : null,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  color: _photos.length < 5
                      ? AppColors.brandBlue.withOpacity(0.1)
                      : AppColors.surface.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _photos.length < 5
                        ? AppColors.brandBlue
                        : AppColors.surface,
                    style: BorderStyle.solid,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.camera_alt,
                      color: _photos.length < 5
                          ? AppColors.brandBlue
                          : AppColors.surface,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _photos.length < 5
                          ? 'Add Photo (${_photos.length}/5)'
                          : 'Maximum photos reached',
                      style: GoogleFonts.inter(
                        color: _photos.length < 5
                            ? AppColors.brandBlue
                            : AppColors.surface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Receiver Name
            Text(
              'Receiver Name',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _receiverNameController,
              decoration: InputDecoration(
                hintText: 'Enter receiver full name',
                filled: true,
                fillColor: AppColors.light,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                prefixIcon: const Icon(Icons.person_outline),
              ),
            ),

            const SizedBox(height: 24),

            // Signature section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Signature',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
                if (_signatureImagePath != null ||
                    _signatureController.isNotEmpty)
                  TextButton(
                    onPressed: _clearSignature,
                    child: Text(
                      'Clear',
                      style: GoogleFonts.inter(color: AppColors.danger),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),

            // Signature display
            GestureDetector(
              onTap: _showSignatureDialog,
              child: Container(
                height: 150,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppColors.light,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.surface.withOpacity(0.2)),
                ),
                child: _signatureImagePath != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.file(
                          File(_signatureImagePath!),
                          fit: BoxFit.contain,
                        ),
                      )
                    : _signatureController.isNotEmpty
                        ? Signature(
                            controller: _signatureController,
                            height: 150,
                            backgroundColor: Colors.white,
                          )
                        : Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.draw,
                                  size: 40,
                                  color: AppColors.brandBlue.withOpacity(0.5),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Tap to add signature',
                                  style: GoogleFonts.inter(
                                    color: AppColors.brandBlue,
                                  ),
                                ),
                              ],
                            ),
                          ),
              ),
            ),

            const SizedBox(height: 24),

            // Confirm button
            Consumer(builder: (context, ref, child) {
              final jobState = ref.watch(jobProvider);
              final isLoading = jobState.isLoading;

              return isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : CustomButton(
                      text: 'Confirm Delivery',
                      onPressed: _validateAndConfirm,
                      color: AppColors.brandBlue,
                    );
            }),
          ],
        ),
      ),
    );
  }

  void _showSuccessDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.check_circle,
              color: AppColors.success,
              size: 64,
            ),
            const SizedBox(height: 16),
            Text(
              'Delivery Completed!',
              style: GoogleFonts.inter(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Great job! You have successfully completed the delivery.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                color: AppColors.surface,
              ),
            ),
          ],
        ),
        actions: [
          CustomButton(
            text: 'Continue',
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }
}
