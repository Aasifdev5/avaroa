import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:signature/signature.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/job_provider.dart';
import '../../widgets/common/custom_button.dart';

class PodScreen extends ConsumerStatefulWidget {
  final int tripId;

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
  Position? _currentPosition;
  bool _locationLoading = false;

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
  }

  @override
  void dispose() {
    _receiverNameController.dispose();
    _signatureController.dispose();
    super.dispose();
  }

  Future<void> _getCurrentLocation() async {
    setState(() => _locationLoading = true);
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        debugPrint('⚠️ Los servicios de ubicación están desactivados');
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          debugPrint('⚠️ Permisos de ubicación denegados');
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        debugPrint('⚠️ Location permissions are permanently denied');
        return;
      }

      _currentPosition = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.best,
      );
      debugPrint(
          '📍 Ubicación obtenida: ${_currentPosition?.latitude}, ${_currentPosition?.longitude}');
    } catch (e) {
      debugPrint('❌ Error getting location: $e');
    } finally {
      setState(() => _locationLoading = false);
    }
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
      if (photo != null && _photos.length < 5) {
        setState(() => _photos.add(photo));
      }
    } catch (e) {
      _showError('Error al tomar la foto: $e');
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
      if (image != null && _photos.length < 5) {
        setState(() => _photos.add(image));
      }
    } catch (e) {
      _showError('Error picking image: $e');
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
              title: const Text('Tomar Foto'),
              onTap: () {
                Navigator.pop(context);
                _takePhoto();
              },
            ),
            ListTile(
              leading: Icon(Icons.photo_library, color: AppColors.brandBlue),
              title: const Text('Elegir de la Galería'),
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
    setState(() => _photos.removeAt(index));
  }

  Future<void> _saveSignature() async {
    if (_signatureController.isNotEmpty) {
      try {
        final signatureImage = await _signatureController.toPngBytes();
        if (signatureImage != null) {
          final tempDir = await getTemporaryDirectory();
          final signaturePath =
              '${tempDir.path}/signature_${DateTime.now().millisecondsSinceEpoch}.png';
          final file = File(signaturePath);
          await file.writeAsBytes(signatureImage);
          setState(() => _signatureImagePath = signaturePath);
        }
      } catch (e) {
        _showError('Error saving signature: $e');
      }
    }
  }

  void _clearSignature() {
    _signatureController.clear();
    setState(() => _signatureImagePath = null);
  }

  void _showSignatureDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Agregar firma'),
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
            child: const Text('Limpiar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () async {
              await _saveSignature();
              Navigator.pop(context);
            },
            style:
                ElevatedButton.styleFrom(backgroundColor: AppColors.brandBlue),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  void _validateAndSubmit() {
    if (_receiverNameController.text.trim().isEmpty) {
      _showError('Por favor, ingrese el nombre del receptor');
      return;
    }
    if (_photos.isEmpty) {
      _showError('Por favor, tome al menos una foto');
      return;
    }
    if (_signatureImagePath == null && _signatureController.isEmpty) {
      _showError('Por favor, agregue una firma');
      return;
    }

    if (_signatureImagePath == null && _signatureController.isNotEmpty) {
      _saveSignature().then((_) => _submitCompletion());
    } else {
      _submitCompletion();
    }
  }

  Future<void> _submitCompletion() async {
    final photoPaths = _photos.map((photo) => photo.path).toList();

    setState(() => _isLoading = true);

    // Refresh location before submitting
    await _getCurrentLocation();

    try {
      await ref.read(jobProvider.notifier).completeJob(
            tripId: widget.tripId,
            photos: photoPaths,
            signature: _signatureImagePath,
            receiverName: _receiverNameController.text.trim(),
            lat: _currentPosition?.latitude,
            lng: _currentPosition?.longitude,
          );

      if (mounted) {
        // Force refresh of active delivery status
        await ref.read(jobProvider.notifier).getActiveDelivery();

        // Close all dialogs and screens
        Navigator.pop(context); // Close POD
        Navigator.pop(context); // Close ActiveJob

        _showSuccessDialog();
      }
    } catch (e) {
      _showError('Error completing delivery: $e');
      setState(() => _isLoading = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.danger,
      ),
    );
  }

  void _showSuccessDialog() {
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
              '¡Entrega Completada!',
              style: GoogleFonts.inter(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '¡Excelente trabajo! Ya estás listo para la próxima entrega.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(color: AppColors.surface),
            ),
          ],
        ),
        actions: [
          CustomButton(
            text: 'Continuar',
            onPressed: () {
              Navigator.pop(context); // Close dialog
              // Navigate back to jobs screen
              Navigator.pushNamedAndRemoveUntil(
                  context, '/jobs', (route) => false);
            },
          ),
        ],
      ),
    );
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
              'Prueba de Entrega (POD)',
              style: GoogleFonts.inter(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Complete la confirmación de la entrega',
              style: GoogleFonts.inter(color: AppColors.surface),
            ),
            const SizedBox(height: 24),
            if (_locationLoading)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.light,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.brandBlue,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Obteniendo ubicación...',
                      style: GoogleFonts.inter(color: AppColors.surface),
                    ),
                  ],
                ),
              )
            else if (_currentPosition != null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.green.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.location_on,
                        color: Colors.green, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Ubicación capturada: ${_currentPosition!.latitude.toStringAsFixed(4)}, ${_currentPosition!.longitude.toStringAsFixed(4)}',
                        style: GoogleFonts.inter(
                          color: Colors.green.shade700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.orange.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.location_off,
                        color: Colors.orange, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Ubicación no disponible. Por favor, active el GPS.',
                        style: GoogleFonts.inter(
                          color: Colors.orange.shade700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _getCurrentLocation,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Fotos (${_photos.length}/5)',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
                if (_photos.isNotEmpty)
                  TextButton(
                    onPressed: () => setState(() => _photos.clear()),
                    child: Text(
                      'Borrar todas',
                      style: GoogleFonts.inter(color: AppColors.danger),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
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
                          ? 'Agregar Foto (${_photos.length}/5)'
                          : 'Máximo de fotos alcanzado',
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
            Text(
              'Nombre del Receptor',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _receiverNameController,
              decoration: InputDecoration(
                hintText: 'Ingrese el nombre completo',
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
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Firma',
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
                      'Limpiar',
                      style: GoogleFonts.inter(color: AppColors.danger),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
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
                                  'Toque para agregar firma',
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
            Consumer(builder: (context, ref, child) {
              final isSubmitting = ref.watch(jobProvider).isLoading;
              return CustomButton(
                text: 'Confirmar Entrega',
                onPressed: isSubmitting ? null : _validateAndSubmit,
                color: AppColors.brandBlue,
                isLoading: isSubmitting || _isLoading,
              );
            }),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
