// lib/screens/auth/forgot_password_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pinput/pinput.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/forgot_password_provider.dart';
import '../../widgets/common/custom_button.dart';

class ForgotPasswordScreen extends ConsumerWidget {
  const ForgotPasswordScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(forgotPasswordProvider);
    final notifier = ref.read(forgotPasswordProvider.notifier);

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.primary, AppColors.primaryDark, AppColors.dark],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 10),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
                ),
                const SizedBox(height: 20),
                _buildProgressIndicator(state.step),
                const SizedBox(height: 40),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 400),
                  child: _buildStepContent(context, state, notifier),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepContent(BuildContext context, ForgotPasswordState state,
      ForgotPasswordNotifier notifier) {
    switch (state.step) {
      case ForgotPasswordStep.email:
        return _buildEmailStep(state, notifier);
      case ForgotPasswordStep.otp:
        return _buildOtpStep(state, notifier);
      case ForgotPasswordStep.newPassword:
        return _buildNewPasswordStep(state, notifier);
      case ForgotPasswordStep.success:
        return _buildSuccessStep(context);
    }
  }

  // --- Step 1: Email ---
  Widget _buildEmailStep(
      ForgotPasswordState state, ForgotPasswordNotifier notifier) {
    return Column(
      key: const ValueKey('email'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('¿Olvidaste tu contraseña?',
            style: GoogleFonts.inter(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: Colors.white)),
        const SizedBox(height: 12),
        Text('Ingresa tu correo para recibir el código de recuperación.',
            style: TextStyle(color: Colors.white70, fontSize: 15)),
        const SizedBox(height: 32),
        _buildGlassCard(
          child: Column(
            children: [
              _buildTextField(
                  hint: 'Correo electrónico',
                  icon: Icons.email_outlined,
                  onChanged: notifier.setEmail,
                  errorText: state.error),
              const SizedBox(height: 24),
              CustomButton(
                  text: 'Enviar código',
                  onPressed: state.isLoading ? null : notifier.sendResetEmail,
                  isLoading: state.isLoading,
                  color: AppColors.accent),
            ],
          ),
        ),
      ],
    );
  }

  // --- Step 2: OTP (Dual Channel UI) ---
  Widget _buildOtpStep(
      ForgotPasswordState state, ForgotPasswordNotifier notifier) {
    final defaultPinTheme = PinTheme(
      width: 44,
      height: 52,
      textStyle: GoogleFonts.inter(
          fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white24),
      ),
    );

    // Build channel indicator
    Widget channelIndicator = const SizedBox.shrink();
    if (state.channels.isNotEmpty) {
      final isDual = state.channels.length > 1;
      channelIndicator = Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isDual
              ? Colors.green.withOpacity(0.2)
              : Colors.white.withOpacity(0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isDual ? Colors.green : Colors.white24,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isDual ? Icons.check_circle : Icons.send,
              color: isDual ? Colors.green : Colors.white70,
              size: 16,
            ),
            const SizedBox(width: 8),
            Text(
              isDual
                  ? 'Enviado a WhatsApp y Email'
                  : 'Enviado a ${state.channels.first == 'whatsapp' ? 'WhatsApp' : 'Email'}',
              style: TextStyle(
                color: isDual ? Colors.green : Colors.white70,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      key: const ValueKey('otp'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Verificar código',
            style: GoogleFonts.inter(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: Colors.white)),
        const SizedBox(height: 8),
        Text('Enviamos un código a ${state.maskedEmail ?? state.email}',
            style: TextStyle(color: Colors.white70)),
        const SizedBox(height: 16),
        Center(child: channelIndicator),
        _buildGlassCard(
          child: Column(
            children: [
              Pinput(
                length: 6,
                onChanged: notifier.setOtp,
                defaultPinTheme: defaultPinTheme,
                focusedPinTheme: defaultPinTheme.copyWith(
                  decoration: defaultPinTheme.decoration!.copyWith(
                      border: Border.all(color: AppColors.accent, width: 2)),
                ),
                keyboardType: TextInputType.number,
              ),
              if (state.error != null)
                Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(state.error!,
                        style: TextStyle(color: Colors.redAccent))),
              const SizedBox(height: 32),
              CustomButton(
                  text: 'Verificar código',
                  onPressed: state.isLoading ? null : notifier.verifyOtp,
                  isLoading: state.isLoading,
                  color: AppColors.accent),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                children: [
                  Text('¿No recibiste el código? ',
                      style: TextStyle(color: Colors.white60, fontSize: 13)),
                  GestureDetector(
                    onTap: state.canResendOtp ? notifier.resendOtp : null,
                    child: Text(
                      state.canResendOtp
                          ? 'Reenviar'
                          : 'Reenviar en ${state.countdown}s',
                      style: TextStyle(
                          color: state.canResendOtp
                              ? AppColors.accent
                              : Colors.white24,
                          fontWeight: FontWeight.bold,
                          fontSize: 13),
                    ),
                  ),
                ],
              ),
              if (state.channels.length > 1)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    'Reenviará a ambos canales',
                    style: TextStyle(
                      color: Colors.white38,
                      fontSize: 11,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  // --- Step 3: New Password ---
  Widget _buildNewPasswordStep(
      ForgotPasswordState state, ForgotPasswordNotifier notifier) {
    return Column(
      key: const ValueKey('pass'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Nueva contraseña',
            style: GoogleFonts.inter(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: Colors.white)),
        const SizedBox(height: 32),
        _buildGlassCard(
          child: Column(
            children: [
              _buildTextField(
                  hint: 'Contraseña',
                  icon: Icons.lock_outline,
                  onChanged: notifier.setNewPassword,
                  isPassword: true),
              const SizedBox(height: 16),
              _buildTextField(
                  hint: 'Confirmar contraseña',
                  icon: Icons.lock_reset,
                  onChanged: notifier.setConfirmPassword,
                  isPassword: true),
              if (state.error != null)
                Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(state.error!,
                        style: TextStyle(color: Colors.redAccent))),
              const SizedBox(height: 24),
              CustomButton(
                  text: 'Restablecer contraseña',
                  onPressed: state.isLoading ? null : notifier.resetPassword,
                  isLoading: state.isLoading,
                  color: AppColors.accent),
            ],
          ),
        ),
      ],
    );
  }

  // --- Step 4: Success ---
  Widget _buildSuccessStep(BuildContext context) {
    return Center(
      child: Column(
        children: [
          const Icon(Icons.check_circle_outline,
                  size: 80, color: AppColors.success)
              .animate()
              .scale(),
          const SizedBox(height: 24),
          Text('¡Éxito!',
              style: GoogleFonts.inter(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.white)),
          const SizedBox(height: 12),
          const Text(
              'Contraseña actualizada correctamente.\nNotificación enviada a WhatsApp y Email.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 40),
          CustomButton(
              text: 'Volver al inicio de sesión',
              onPressed: () => Navigator.pop(context),
              color: AppColors.accent),
        ],
      ),
    );
  }

  // --- Helpers ---
  Widget _buildProgressIndicator(ForgotPasswordStep currentStep) {
    final steps = ['Email', 'Código', 'Nueva', 'Listo'];
    final currentIndex = ForgotPasswordStep.values.indexOf(currentStep);
    return Row(
      children: List.generate(steps.length, (index) {
        final isActive = index <= currentIndex;
        return Expanded(
          child: Column(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: isActive ? AppColors.accent : Colors.white10,
                child: Text('${index + 1}',
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 4),
              Text(steps[index],
                  style: TextStyle(
                      color: isActive ? Colors.white : Colors.white30,
                      fontSize: 10)),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildGlassCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: child,
    );
  }

  Widget _buildTextField(
      {required String hint,
      required IconData icon,
      required Function(String) onChanged,
      String? errorText,
      bool isPassword = false}) {
    return TextField(
      onChanged: onChanged,
      obscureText: isPassword,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: Colors.white38),
        prefixIcon: Icon(icon, color: Colors.white70),
        filled: true,
        fillColor: Colors.white.withOpacity(0.05),
        errorText: errorText,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.accent)),
      ),
    );
  }
}
