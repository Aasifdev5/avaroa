// lib/screens/auth/verification_pending_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/registration_provider.dart';
import '../../services/api_service.dart';
import '../../core/constants/api_constants.dart';
import '../../widgets/common/custom_button.dart';
import 'login_screen.dart';

class VerificationPendingScreen extends ConsumerStatefulWidget {
  const VerificationPendingScreen({super.key});

  @override
  ConsumerState<VerificationPendingScreen> createState() =>
      _VerificationPendingScreenState();
}

class _VerificationPendingScreenState
    extends ConsumerState<VerificationPendingScreen> {
  bool _isCheckingStatus = false;
  String? _statusMessage;

  Future<void> _checkStatus() async {
    final driverId = ref.read(registrationProvider).driverId;
    if (driverId == null) return;

    setState(() => _isCheckingStatus = true);

    try {
      final response =
          await ApiService.get('${ApiConstants.registerStatus}/$driverId');
      final data = response['data'] ?? response;

      final approvalStatus = data['approval_status'] as String? ?? 'pending';
      final isVerified = data['is_verified'] as bool? ?? false;
      final canLogin = data['can_login'] as bool? ?? false;
      final message = data['message'] as String?;

      setState(() {
        _isCheckingStatus = false;
        _statusMessage = message;
      });

      // ✅ CORREGIDO: can_login ahora depende de approval_status + is_verified
      if (canLogin && isVerified && approvalStatus == 'approved' && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('¡Cuenta aprobada! Puedes iniciar sesión.'),
            backgroundColor: AppColors.success,
          ),
        );
        ref.read(registrationProvider.notifier).reset();
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen()),
        );
      } else if (approvalStatus == 'suspended') {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message ?? 'Cuenta suspendida. Contacta a soporte.'),
            backgroundColor: AppColors.danger,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message ?? 'Tu solicitud sigue en revisión.'),
            backgroundColor: AppColors.primary,
          ),
        );
      }
    } catch (e) {
      setState(() => _isCheckingStatus = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al verificar estado: ${e.toString()}'),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final driverId = ref.watch(registrationProvider).driverId;
    final size = MediaQuery.of(context).size;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.primary, AppColors.primaryDark],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: size.height -
                      MediaQuery.of(context).padding.vertical -
                      32,
                ),
                child: IntrinsicHeight(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Spacer(flex: 1),

                      // Icon
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: AppColors.white.withOpacity(0.2),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.hourglass_top,
                          size: 56,
                          color: AppColors.white,
                        ),
                      ).animate().scale(duration: 600.ms),

                      const SizedBox(height: 24),

                      // Title
                      Text(
                        'Verificación en Progreso',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          color: AppColors.white,
                        ),
                      ).animate().fadeIn(delay: 200.ms),

                      const SizedBox(height: 12),

                      // Subtitle
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          'Estamos revisando tus documentos. Esto generalmente toma 24-48 horas. Serás notificado una vez aprobado.',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            color: AppColors.white.withOpacity(0.8),
                            height: 1.4,
                          ),
                        ),
                      ).animate().fadeIn(delay: 400.ms),

                      if (_statusMessage != null) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.white.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.white.withOpacity(0.3),
                            ),
                          ),
                          child: Text(
                            _statusMessage!,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                              color: AppColors.white,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],

                      const SizedBox(height: 32),

                      // Status Card
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.white.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppColors.white.withOpacity(0.2),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _buildStatusItem('Documentos Enviados', true),
                            const SizedBox(height: 12),
                            _buildStatusItem('En Revisión', true),
                            const SizedBox(height: 12),
                            _buildStatusItem(
                                'Verificación de Antecedentes', false),
                            const SizedBox(height: 12),
                            _buildStatusItem('Aprobación', false),
                          ],
                        ),
                      ).animate().fadeIn(delay: 600.ms),

                      const SizedBox(height: 24),

                      // Buttons
                      CustomButton(
                        text: _isCheckingStatus
                            ? 'Verificando...'
                            : 'Verificar Estado',
                        onPressed: _isCheckingStatus || driverId == null
                            ? null
                            : _checkStatus,
                        isLoading: _isCheckingStatus,
                        color: AppColors.white,
                        textColor: AppColors.primary,
                      ).animate().fadeIn(delay: 800.ms),

                      const SizedBox(height: 12),

                      CustomButton(
                        text: 'Volver al Inicio de Sesión',
                        onPressed: () {
                          ref.read(registrationProvider.notifier).reset();
                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const LoginScreen(),
                            ),
                          );
                        },
                        color: Colors.transparent,
                        textColor: AppColors.white,
                      ),

                      const Spacer(flex: 1),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusItem(String text, bool completed) {
    return Row(
      children: [
        Icon(
          completed ? Icons.check_circle : Icons.radio_button_unchecked,
          color:
              completed ? AppColors.success : AppColors.white.withOpacity(0.5),
          size: 20,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.inter(
              color: AppColors.white,
              fontWeight: completed ? FontWeight.w600 : FontWeight.normal,
              fontSize: 14,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: completed
                ? AppColors.success
                : AppColors.white.withOpacity(0.2),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            completed ? 'Completado' : 'Pendiente',
            style: GoogleFonts.inter(
              color: AppColors.white,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
