// lib/screens/wallet/wallet_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_config.dart';
import '../../core/enums/app_enums.dart';
import '../../data/models/wallet_model.dart';
import '../../providers/wallet_provider.dart';

class WalletScreen extends ConsumerWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final walletState = ref.watch(walletProvider);
    final wallet = walletState.wallet;

    if (wallet == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: AppColors.light,
      body: CustomScrollView(
        slivers: [
          // Large Balance Display Header
          SliverToBoxAdapter(child: _buildBalanceHeader(wallet)),

          // Status Card (Enabled/Blocked)
          SliverToBoxAdapter(child: _buildStatusCard(wallet)),

          // Quick Actions
          SliverToBoxAdapter(child: _buildQuickActions(context, wallet)),

          // Last 20 Transactions
          SliverToBoxAdapter(
            child: _buildTransactionsList(walletState.transactions),
          ),
        ],
      ),
    );
  }

  Widget _buildBalanceHeader(Wallet wallet) {
    final isBlocked = wallet.isBlocked;

    return Container(
      padding: const EdgeInsets.fromLTRB(24, 60, 24, 40),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isBlocked
              ? [AppColors.danger, AppColors.danger.withOpacity(0.8)]
              : [AppColors.primary, AppColors.primaryDark],
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
        boxShadow: [
          BoxShadow(
            color: (isBlocked ? AppColors.danger : AppColors.primary)
                .withOpacity(0.3),
            blurRadius: 30,
            offset: const Offset(0, 15),
          ),
        ],
      ),
      child: Column(
        children: [
          // Status Badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isBlocked ? Icons.block : Icons.check_circle,
                  color: AppColors.white,
                  size: 16,
                ),
                const SizedBox(width: 8),
                Text(
                  isBlocked ? 'BLOQUEADO' : 'ACTIVO',
                  style: GoogleFonts.inter(
                    color: AppColors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    letterSpacing: 1,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Balance Label
          Text(
            'Saldo Disponible',
            style: GoogleFonts.inter(
              color: AppColors.white.withOpacity(0.8),
              fontSize: 16,
            ),
          ),

          const SizedBox(height: 8),

          // Large Balance Display (Integer only, no decimals)
          Text(
            '${wallet.balance} ${AppConfig.currency}',
            style: GoogleFonts.inter(
              color: AppColors.white,
              fontSize: 56,
              fontWeight: FontWeight.bold,
              letterSpacing: -1,
            ),
          ).animate().scale(duration: 600.ms, curve: Curves.easeOutBack),

          if (isBlocked) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.white.withOpacity(0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    color: AppColors.white,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Recarga requerida para operar',
                    style: GoogleFonts.inter(
                      color: AppColors.white,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusCard(Wallet wallet) {
    return Container(
      margin: const EdgeInsets.all(20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 20,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Estado de Cuenta',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.dark,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildStatusItem(
                  'Estado',
                  wallet.isBlocked ? 'Bloqueado' : 'Habilitado',
                  wallet.isBlocked ? Icons.block : Icons.verified_user,
                  wallet.isBlocked ? AppColors.danger : AppColors.success,
                ),
              ),
              Expanded(
                child: _buildStatusItem(
                  'Comisión',
                  '13% por viaje',
                  Icons.percent,
                  AppColors.accent,
                ),
              ),
            ],
          ),
          if (wallet.isBlocked && wallet.blockedReason != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.danger.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.danger.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: AppColors.danger, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Motivo: ${_getBlockedReasonText(wallet.blockedReason!)}',
                      style: GoogleFonts.inter(
                        color: AppColors.danger,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.2);
  }

  Widget _buildStatusItem(
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: GoogleFonts.inter(color: AppColors.surface, fontSize: 12),
            ),
            Text(
              value,
              style: GoogleFonts.inter(
                color: AppColors.dark,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildQuickActions(BuildContext context, Wallet wallet) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Acciones Rápidas',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.dark,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildActionButton(
                  'Recargar Saldo',
                  Icons.add_circle_outline,
                  AppColors.success,
                  () => _showRechargeDialog(context),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildActionButton(
                  'Historial',
                  Icons.receipt_long,
                  AppColors.primary,
                  () => _showFullHistory(context),
                ),
              ),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(delay: 400.ms);
  }

  Widget _buildActionButton(
    String label,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 20),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(height: 8),
            Text(
              label,
              style: GoogleFonts.inter(
                color: color,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransactionsList(List<WalletTransaction> transactions) {
    // Show only last 20 as per requirements
    final recentTransactions = transactions.take(20).toList();

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Últimas Transacciones',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.dark,
                ),
              ),
              if (transactions.length > 20)
                TextButton(
                  onPressed: () {},
                  child: Text(
                    'Ver todas',
                    style: GoogleFonts.inter(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (recentTransactions.isEmpty)
            Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Center(
                child: Column(
                  children: [
                    Icon(
                      Icons.receipt_long_outlined,
                      size: 48,
                      color: AppColors.surface.withOpacity(0.5),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Sin transacciones',
                      style: GoogleFonts.inter(color: AppColors.surface),
                    ),
                  ],
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: recentTransactions.length,
              separatorBuilder: (context, index) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final txn = recentTransactions[index];
                return _buildTransactionItem(txn);
              },
            ),
        ],
      ),
    ).animate().fadeIn(delay: 600.ms);
  }

  Widget _buildTransactionItem(WalletTransaction txn) {
    final isCredit = txn.direction == 'CREDIT';
    final color = isCredit ? AppColors.success : AppColors.danger;
    final icon = isCredit ? Icons.arrow_downward : Icons.arrow_upward;

    String title;
    String subtitle;
    IconData typeIcon;

    switch (txn.type) {
      case TransactionType.topup:
        title = 'Recarga Aprobada';
        subtitle = 'Aprobado por admin';
        typeIcon = Icons.account_balance;
        break;
      case TransactionType.commissionDebit:
        title = 'Comisión Viaje #${txn.referenceId?.substring(5) ?? ''}';
        subtitle = 'Comisión 13%';
        typeIcon = Icons.local_taxi;
        break;
      case TransactionType.adjustment:
        title = 'Ajuste Manual';
        subtitle = 'Ajuste por admin';
        typeIcon = Icons.build;
        break;
      default:
        title = 'Transacción';
        subtitle = '';
        typeIcon = Icons.receipt;
    }

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: GoogleFonts.inter(
                    color: AppColors.surface,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  DateFormat('dd MMM, HH:mm').format(txn.createdAt),
                  style: GoogleFonts.inter(
                    color: AppColors.surface.withOpacity(0.7),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${isCredit ? '+' : '-'}${txn.amount} ${AppConfig.currency}',
                style: GoogleFonts.inter(
                  color: color,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.light,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  txn.type.name.toUpperCase(),
                  style: GoogleFonts.inter(
                    fontSize: 9,
                    color: AppColors.surface,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showRechargeDialog(BuildContext context) {
    final amounts = [50, 100, 200, 500];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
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
                'Selecciona el monto y envía el comprobante por WhatsApp',
                style: GoogleFonts.inter(color: AppColors.surface),
              ),
              const SizedBox(height: 24),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children:
                    amounts.map((amount) => _buildAmountChip(amount)).toList(),
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.accent.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: AppColors.accent),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'El admin validará tu pago y aprobará la recarga',
                        style: GoogleFonts.inter(
                          color: AppColors.accent,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _openWhatsApp(context),
                  icon: const Icon(Icons.chat),
                  label: const Text('Abrir WhatsApp Soporte'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    side: const BorderSide(color: AppColors.success),
                    foregroundColor: AppColors.success,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAmountChip(int amount) {
    return ActionChip(
      avatar: Icon(Icons.attach_money, size: 18, color: AppColors.primary),
      label: Text(
        '$amount ${AppConfig.currency}',
        style: GoogleFonts.inter(fontWeight: FontWeight.w600),
      ),
      backgroundColor: AppColors.primary.withOpacity(0.1),
      side: BorderSide.none,
      onPressed: () => _openWhatsAppWithAmount(amount),
    );
  }

  Future<void> _openWhatsApp(BuildContext context) async {
    final message = Uri.encodeComponent(
      '${AppConfig.supportMessage}\n'
      'Solicito recarga de saldo.\n'
      'ID Conductor: DRIVER_001\n'
      'Fecha: ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())}',
    );

    final url = 'https://wa.me/${AppConfig.whatsappNumber}?text=$message';

    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo abrir WhatsApp'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  Future<void> _openWhatsAppWithAmount(int amount) async {
    final message = Uri.encodeComponent(
      '${AppConfig.supportMessage}\n'
      'Monto solicitado: $amount ${AppConfig.currency}\n'
      'ID Conductor: DRIVER_001\n'
      'Adjunto comprobante de pago...',
    );

    final url = 'https://wa.me/${AppConfig.whatsappNumber}?text=$message';
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  void _showFullHistory(BuildContext context) {
    // Navigate to full transaction history
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const WalletHistoryScreen()),
    );
  }

  String _getBlockedReasonText(String reason) {
    switch (reason) {
      case 'LOW_BALANCE':
        return 'Saldo insuficiente';
      case 'INSUFFICIENT_BALANCE':
        return 'Balance insuficiente para comisión';
      case 'MANUAL_BLOCK':
        return 'Bloqueo manual por administrador';
      default:
        return reason;
    }
  }
}

// Additional screen for full history
class WalletHistoryScreen extends ConsumerWidget {
  const WalletHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final walletState = ref.watch(walletProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Historial Completo'),
        backgroundColor: AppColors.primary,
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: walletState.transactions.length,
        itemBuilder: (context, index) {
          final txn = walletState.transactions[index];
          // Reuse the same item builder from main screen
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            child: _buildFullHistoryItem(txn),
          );
        },
      ),
    );
  }

  Widget _buildFullHistoryItem(WalletTransaction txn) {
    final isCredit = txn.direction == 'CREDIT';
    final color = isCredit ? AppColors.success : AppColors.danger;

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: color.withOpacity(0.1),
        child: Icon(
          isCredit ? Icons.arrow_downward : Icons.arrow_upward,
          color: color,
        ),
      ),
      title: Text(
        txn.type == TransactionType.topup
            ? 'Recarga Aprobada'
            : 'Comisión Viaje',
        style: GoogleFonts.inter(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        DateFormat('dd MMM yyyy, HH:mm').format(txn.createdAt),
        style: GoogleFonts.inter(color: AppColors.surface, fontSize: 12),
      ),
      trailing: Text(
        '${isCredit ? '+' : '-'}${txn.amount} ${AppConfig.currency}',
        style: GoogleFonts.inter(color: color, fontWeight: FontWeight.bold),
      ),
    );
  }
}
