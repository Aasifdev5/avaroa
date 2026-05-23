// lib/widgets/custom/availability_toggle.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_config.dart';
import '../../core/enums/app_enums.dart';
import '../../providers/driver_provider.dart';
import '../../providers/wallet_provider.dart';

class AvailabilityToggle extends ConsumerWidget {
  const AvailabilityToggle({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final driverState = ref.watch(driverProvider);
    final walletState = ref.watch(walletProvider);

    final wallet = walletState.wallet;
    final isBlocked = wallet?.isBlocked ?? false;
    final hasInsufficientBalance = (wallet?.balance ?? 0) <= 0;

    DriverStatus effectiveStatus;
    bool isOnline;

    if (isBlocked || hasInsufficientBalance) {
      effectiveStatus = DriverStatus.offline;
      isOnline = false;
    } else {
      effectiveStatus = driverState.status;
      isOnline = driverState.status == DriverStatus.online;
    }

    Color statusColor;
    String statusText;
    IconData statusIcon;
    bool canToggle;
    bool isBlockedState = isBlocked || hasInsufficientBalance;

    if (isBlockedState) {
      statusColor = AppColors.brandBlue;
      statusText = 'Cuenta Bloqueada';
      statusIcon = Icons.block;
      canToggle = false;
    } else if (isOnline) {
      statusColor = AppColors.success;
      statusText = 'En Línea';
      statusIcon = Icons.radio_button_checked;
      canToggle = true;
    } else {
      statusColor = AppColors.surface;
      statusText = 'Desconectado';
      statusIcon = Icons.radio_button_unchecked;
      canToggle = true;
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [statusColor, statusColor.withOpacity(0.8)],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: statusColor.withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.white.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(statusIcon, color: AppColors.white),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      statusText,
                      style: GoogleFonts.inter(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppColors.white,
                      ),
                    ),
                    Text(
                      _getStatusMessage(
                        isBlockedState,
                        isOnline,
                        wallet?.balance,
                      ),
                      style: GoogleFonts.inter(
                        color: AppColors.white.withOpacity(0.8),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (isBlockedState) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.white.withOpacity(0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.account_balance_wallet,
                    color: AppColors.white,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Saldo: ${wallet?.balance ?? 0} ${AppConfig.currency}',
                      style: GoogleFonts.inter(
                        color: AppColors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (isBlocked)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.brandBlue,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'BLOQUEADO',
                        style: GoogleFonts.inter(
                          color: AppColors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: _buildStatusButton(
                  'Desconectar',
                  Icons.power_settings_new,
                  !isOnline && !isBlockedState,
                  AppColors.dark,
                  canToggle && isOnline
                      ? () => ref.read(driverProvider.notifier).goOffline()
                      : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStatusButton(
                  'Conectar',
                  Icons.bolt,
                  isOnline && !isBlockedState,
                  AppColors.success,
                  canToggle && !isOnline
                      ? () => _attemptGoOnline(context, ref)
                      : null,
                ),
              ),
            ],
          ),
          if (isBlockedState) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _showRechargeBottomSheet(context),
                icon: const Icon(Icons.add),
                label: const Text('Recargar Saldo'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.white,
                  foregroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _getStatusMessage(bool isBlocked, bool isOnline, int? balance) {
    if (isBlocked) {
      return balance != null && balance <= 0
          ? 'Saldo insuficiente. Recarga para continuar.'
          : 'Cuenta bloqueada. Contacta soporte.';
    } else if (isOnline) {
      return 'Listo para recibir solicitudes de jobs';
    } else {
      return 'Activa para comenzar a recibir jobs';
    }
  }

  void _attemptGoOnline(BuildContext context, WidgetRef ref) async {
    final wallet = ref.read(walletProvider).wallet;

    if (wallet == null || wallet.balance <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Saldo insuficiente. Necesitas recargar para conectarte.',
            style: GoogleFonts.inter(),
          ),
          backgroundColor: AppColors.brandBlue,
          action: SnackBarAction(
            label: 'RECARGAR',
            textColor: AppColors.white,
            onPressed: () => _showRechargeBottomSheet(context),
          ),
        ),
      );
      return;
    }

    // Show loading indicator
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: CircularProgressIndicator(),
      ),
    );

    // Go online with automatic location capture
    final success = await ref.read(driverProvider.notifier).goOnline();

    // Hide loading
    Navigator.of(context).pop();

    if (success) {
      // Start periodic location tracking
      ref.read(driverProvider.notifier).startLocationTracking();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Conectado exitosamente',
            style: GoogleFonts.inter(),
          ),
          backgroundColor: AppColors.success,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Error al conectar. Intenta de nuevo.',
            style: GoogleFonts.inter(),
          ),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  Widget _buildStatusButton(
    String label,
    IconData icon,
    bool isSelected,
    Color activeColor,
    VoidCallback? onTap,
  ) {
    final isDisabled = onTap == null;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: isSelected
                  ? AppColors.white
                  : isDisabled
                      ? AppColors.white.withOpacity(0.1)
                      : AppColors.white.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isSelected ? AppColors.white : Colors.transparent,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: isSelected
                      ? activeColor
                      : isDisabled
                          ? AppColors.white.withOpacity(0.4)
                          : AppColors.white,
                ),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.bold,
                    color: isSelected
                        ? activeColor
                        : isDisabled
                            ? AppColors.white.withOpacity(0.4)
                            : AppColors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showRechargeBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const RechargeBottomSheet(),
    );
  }
}

class RechargeBottomSheet extends StatelessWidget {
  const RechargeBottomSheet({super.key});

  @override
  Widget build(BuildContext context) {
    // ✅ UPDATED: Same amounts as WalletScreen (10 buttons)
    final amounts = [10, 20, 30, 40, 50, 85, 100, 125, 160, 200];

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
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
              'Recargar Saldo',
              style: GoogleFonts.inter(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Selecciona monto y envía comprobante por WhatsApp',
              style: GoogleFonts.inter(color: AppColors.surface),
            ),
            const SizedBox(height: 24),
            // ✅ UPDATED: Compact Wrap layout matching WalletScreen
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.start,
              children: amounts.map((amount) {
                return ActionChip(
                  avatar: Icon(
                    Icons.attach_money,
                    size: 16,
                    color: AppColors.brandBlue,
                  ),
                  label: Text(
                    '$amount Bs',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  backgroundColor: AppColors.brandBlue.withOpacity(0.08),
                  side: BorderSide(color: AppColors.brandBlue.withOpacity(0.2)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  onPressed: () => _openWhatsApp(amount),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.brandBlue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: AppColors.brandBlue),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'El administrador validará tu pago y aprobará la recarga en breve',
                      style: GoogleFonts.inter(
                        color: AppColors.brandBlue,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openWhatsApp(int amount) async {
    final message = Uri.encodeComponent(
      'Hola, solicito recarga de saldo para mi cuenta de conductor.\n'
      'Monto: $amount Bs\n'
      'Adjunto comprobante de pago...',
    );

    final url = 'https://wa.me/+59172966196?text=$message';

    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      debugPrint('Could not launch WhatsApp');
    }
  }
}
