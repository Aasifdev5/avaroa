// lib/screens/profile/edit_profile_screen.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/file_picker_helper.dart';
import '../../widgets/common/bottom_sheet_picker.dart';
import '../../widgets/common/file_preview_widget.dart';

final profileEditProvider =
    StateNotifierProvider<ProfileEditNotifier, ProfileEditState>((ref) {
  return ProfileEditNotifier();
});

class ProfileEditState {
  final String name;
  final String phone;
  final String email;
  final String? currentPhotoUrl;
  final PickedFile? newPhoto;
  final bool isLoading;
  final bool hasChanges;

  ProfileEditState({
    this.name = 'John Doe',
    this.phone = '+591 70000000',
    this.email = 'john@example.com',
    this.currentPhotoUrl = 'https://i.pravatar.cc/300',
    this.newPhoto,
    this.isLoading = false,
    this.hasChanges = false,
  });

  ProfileEditState copyWith({
    String? name,
    String? phone,
    String? email,
    String? currentPhotoUrl,
    PickedFile? newPhoto,
    bool? isLoading,
    bool? hasChanges,
  }) {
    return ProfileEditState(
      name: name ?? this.name,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      currentPhotoUrl: currentPhotoUrl ?? this.currentPhotoUrl,
      newPhoto: newPhoto ?? this.newPhoto,
      isLoading: isLoading ?? this.isLoading,
      hasChanges: hasChanges ?? this.hasChanges,
    );
  }
}

class ProfileEditNotifier extends StateNotifier<ProfileEditState> {
  ProfileEditNotifier() : super(ProfileEditState());

  void updateName(String value) =>
      state = state.copyWith(name: value, hasChanges: true);
  void updatePhone(String value) =>
      state = state.copyWith(phone: value, hasChanges: true);
  void setNewPhoto(PickedFile file) =>
      state = state.copyWith(newPhoto: file, hasChanges: true);
  void removeNewPhoto() =>
      state = state.copyWith(newPhoto: null, hasChanges: true);

  Future<void> saveProfile() async {
    state = state.copyWith(isLoading: true);
    // Simulate API call
    await Future.delayed(const Duration(seconds: 2));
    state = state.copyWith(
      isLoading: false,
      hasChanges: false,
      currentPhotoUrl: state.newPhoto?.path ?? state.currentPhotoUrl,
      newPhoto: null,
    );
  }
}

class EditProfileScreen extends ConsumerWidget {
  const EditProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(profileEditProvider);
    final notifier = ref.read(profileEditProvider.notifier);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.grey[800],
        title: Text(
          'Editar Perfil',
          style: GoogleFonts.inter(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: Colors.grey[800],
          ),
        ),
        centerTitle: true,
        actions: [
          if (state.hasChanges)
            TextButton(
              onPressed: state.isLoading
                  ? null
                  : () async {
                      await notifier.saveProfile();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Perfil actualizado exitosamente',
                              style: GoogleFonts.inter(),
                            ),
                            backgroundColor: AppColors.success,
                            behavior: SnackBarBehavior.floating,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        );
                        Navigator.pop(context);
                      }
                    },
              child: state.isLoading
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.brandBlue,
                      ),
                    )
                  : Text(
                      'Guardar',
                      style: GoogleFonts.inter(
                        color: AppColors.brandBlue,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
        ],
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            _buildPhotoSection(context, ref, state),
            const SizedBox(height: 32),
            _buildFormSection(context, ref, state),
          ].animate().fadeIn().slideY(begin: 0.2),
        ),
      ),
    );
  }

  Widget _buildPhotoSection(
      BuildContext context, WidgetRef ref, ProfileEditState state) {
    final hasNewPhoto = state.newPhoto != null;
    final displayUrl =
        hasNewPhoto ? state.newPhoto!.path : state.currentPhotoUrl;

    return Center(
      child: Column(
        children: [
          Stack(
            children: [
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.brandBlue.withOpacity(0.2),
                    width: 4,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ClipOval(
                  child: hasNewPhoto
                      ? Image.file(
                          File(displayUrl!),
                          fit: BoxFit.cover,
                          width: 120,
                          height: 120,
                        )
                      : Image.network(
                          displayUrl!,
                          fit: BoxFit.cover,
                          width: 120,
                          height: 120,
                          loadingBuilder: (context, child, loadingProgress) {
                            if (loadingProgress == null) return child;
                            return Center(
                              child: CircularProgressIndicator(
                                value: loadingProgress.expectedTotalBytes !=
                                        null
                                    ? loadingProgress.cumulativeBytesLoaded /
                                        loadingProgress.expectedTotalBytes!
                                    : null,
                                strokeWidth: 2,
                              ),
                            );
                          },
                          errorBuilder: (context, error, stackTrace) =>
                              Container(
                            color: Colors.grey[200],
                            child: Icon(Icons.person,
                                size: 60, color: Colors.grey[400]),
                          ),
                        ),
                ),
              ),
              Positioned(
                bottom: 0,
                right: 0,
                child: Material(
                  color: AppColors.brandBlue,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    onTap: () => _showPhotoPicker(context, ref),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.white, width: 3),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.camera_alt,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ),
              ),
              if (hasNewPhoto)
                Positioned(
                  top: 0,
                  right: 0,
                  child: GestureDetector(
                    onTap: () =>
                        ref.read(profileEditProvider.notifier).removeNewPhoto(),
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.red[400],
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: const Icon(
                        Icons.close,
                        color: Colors.white,
                        size: 16,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Cambiar foto de perfil',
            style: GoogleFonts.inter(
              color: Colors.grey[600],
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormSection(
      BuildContext context, WidgetRef ref, ProfileEditState state) {
    return Container(
      padding: const EdgeInsets.all(24),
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
          Text(
            'Información Personal',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.grey[800],
            ),
          ),
          const SizedBox(height: 24),
          _buildTextField(
            label: 'Nombre Completo',
            value: state.name,
            icon: Icons.person_outline_rounded,
            onChanged: ref.read(profileEditProvider.notifier).updateName,
          ),
          const SizedBox(height: 20),
          _buildTextField(
            label: 'Teléfono',
            value: state.phone,
            icon: Icons.phone_android_outlined,
            keyboardType: TextInputType.phone,
            onChanged: ref.read(profileEditProvider.notifier).updatePhone,
          ),
          const SizedBox(height: 20),
          _buildTextField(
            label: 'Correo Electrónico',
            value: state.email,
            icon: Icons.email_outlined,
            isEnabled: false,
            helperText: 'El correo no puede ser modificado',
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required String label,
    required String value,
    required IconData icon,
    bool isEnabled = true,
    TextInputType? keyboardType,
    String? helperText,
    Function(String)? onChanged,
  }) {
    return TextFormField(
      initialValue: value,
      enabled: isEnabled,
      keyboardType: keyboardType,
      onChanged: onChanged,
      style: GoogleFonts.inter(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        color: isEnabled ? Colors.grey[800] : Colors.grey[500],
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.inter(
          color: Colors.grey[600],
          fontSize: 14,
        ),
        helperText: helperText,
        helperStyle: GoogleFonts.inter(
          fontSize: 12,
          color: Colors.grey[500],
        ),
        prefixIcon: Container(
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: isEnabled
                ? AppColors.brandBlue.withOpacity(0.1)
                : Colors.grey[100],
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            size: 20,
            color: isEnabled ? AppColors.brandBlue : Colors.grey[400],
          ),
        ),
        filled: true,
        fillColor: isEnabled ? Colors.grey[50] : Colors.grey[100],
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.grey[200]!),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: AppColors.brandBlue, width: 2),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 16,
        ),
      ),
    );
  }

  void _showPhotoPicker(BuildContext context, WidgetRef ref) {
    BottomSheetPicker.show(
      context: context,
      title: 'Cambiar foto de perfil',
      options: [
        PickerOption(
          icon: Icons.camera_alt_outlined,
          label: 'Cámara',
          subtitle: 'Tomar una foto nueva',
          color: Colors.blue,
          onTap: () async {
            final file =
                await FilePickerHelper.pickFile(source: FileSource.camera);
            if (file != null && file.isImage) {
              ref.read(profileEditProvider.notifier).setNewPhoto(file);
            }
          },
        ),
        PickerOption(
          icon: Icons.photo_library_outlined,
          label: 'Galería',
          subtitle: 'Seleccionar de la galería',
          color: Colors.purple,
          onTap: () async {
            final file =
                await FilePickerHelper.pickFile(source: FileSource.gallery);
            if (file != null && file.isImage) {
              ref.read(profileEditProvider.notifier).setNewPhoto(file);
            }
          },
        ),
        if (ref.read(profileEditProvider).newPhoto != null)
          PickerOption(
            icon: Icons.delete_outline,
            label: 'Eliminar foto',
            subtitle: 'Quitar foto seleccionada',
            color: Colors.red,
            onTap: () {
              ref.read(profileEditProvider.notifier).removeNewPhoto();
            },
          ),
      ],
    );
  }
}
