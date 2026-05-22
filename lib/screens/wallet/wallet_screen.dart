import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/api_constants.dart';
import '../../core/enums/app_enums.dart';
import '../../data/models/wallet_model.dart';
import '../../providers/wallet_provider.dart';
import '../../services/api_service.dart';
import '../../screens/wallet/transaction_history_screen.dart';

class WalletScreen extends ConsumerStatefulWidget {
  const WalletScreen({super.key});

  @override
  ConsumerState<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends ConsumerState<WalletScreen> {
  bool _isRefreshing = false;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeAndLoad();
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  // CRITICAL: Initialize API service before loading data
  Future<void> _initializeAndLoad() async {
    try {
      // Ensure ApiService is initialized (loads token from storage)
      await ApiService.initialize();
      await _loadData();
    } catch (e) {
      debugPrint('❌ Initialization error: $e');
      if (mounted) {
        setState(() {});
      }
    }
  }

  Future<void> _loadData() async {
    if (!mounted) return;

    try {
      final notifier = ref.read(walletProvider.notifier);
      await notifier.fetchWallet();
      await notifier.fetchTransactions();
    } catch (e) {
      debugPrint('Error loading wallet: $e');
    }
  }

  Future<void> _onRefresh() async {
    setState(() => _isRefreshing = true);
    try {
      await ref.read(walletProvider.notifier).fetchWallet();
      await ref.read(walletProvider.notifier).fetchTransactions();
    } catch (e) {
      debugPrint('Error refreshing: $e');
    } finally {
      setState(() => _isRefreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final walletState = ref.watch(walletProvider);
    final wallet = walletState.wallet;

    return Scaffold(
      backgroundColor: AppColors.light,
      body: RefreshIndicator(
        onRefresh: _onRefresh,
        color: AppColors.primary,
        backgroundColor: AppColors.white,
        child: CustomScrollView(
          controller: _scrollController,
          slivers: [
            if (walletState.isLoading && wallet == null)
              const SliverFillRemaining(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(
                        color: AppColors.primary,
                      ),
                      SizedBox(height: 16),
                      Text(
                        'Cargando...',
                        style: TextStyle(color: AppColors.surface),
                      ),
                    ],
                  ),
                ),
              )
            else if (walletState.error != null && wallet == null)
              SliverFillRemaining(
                child: _buildErrorState(walletState.error!),
              )
            else if (wallet == null)
              const SliverFillRemaining(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.account_balance_wallet_outlined,
                        size: 64,
                        color: AppColors.surface,
                      ),
                      SizedBox(height: 16),
                      Text(
                        'No wallet data',
                        style: TextStyle(color: AppColors.surface),
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              SliverToBoxAdapter(child: _buildBalanceHeader(wallet)),
              SliverToBoxAdapter(child: _buildStatusCard(wallet)),
              SliverToBoxAdapter(child: _buildQuickActions(context, wallet)),
              SliverToBoxAdapter(
                child: _buildTransactionsList(
                  walletState.transactions,
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 20)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(String error) {
    // Check if it's an auth error
    final isAuthError = error.toLowerCase().contains('sesión') ||
        error.toLowerCase().contains('autenticado') ||
        error.toLowerCase().contains('401');

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(isAuthError ? Icons.lock_outline : Icons.error_outline,
                size: 64,
                color: isAuthError ? AppColors.warning : AppColors.danger),
            const SizedBox(height: 16),
            Text(
              isAuthError ? 'Sesión expirada' : 'Error al cargar',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.dark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              error,
              style: GoogleFonts.inter(color: AppColors.surface),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            if (isAuthError)
              ElevatedButton.icon(
                onPressed: () {
                  // Navigate to login
                  Navigator.of(context).pushReplacementNamed('/login');
                },
                icon: const Icon(Icons.login),
                label: const Text('Iniciar sesión'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                ),
              )
            else
              ElevatedButton.icon(
                onPressed: _initializeAndLoad,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                ),
              ),
          ],
        ),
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
          Text(
            'Saldo Disponible',
            style: GoogleFonts.inter(
              color: AppColors.white.withOpacity(0.8),
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${wallet.balance} Bs',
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
                  onPressed: () => _showFullHistory(context),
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

    switch (txn.type) {
      case TransactionType.topup:
        title = 'Recarga Aprobada';
        subtitle = txn.referenceId != null
            ? 'Ref: ${txn.referenceId}'
            : 'Aprobado por admin';
        break;
      case TransactionType.commissionDebit:
        title = 'Comisión Viaje';
        subtitle = txn.referenceId != null
            ? 'Viaje #${_formatReferenceId(txn.referenceId!)}'
            : 'Comisión 13%';
        break;
      case TransactionType.adjustment:
        title = 'Ajuste Manual';
        subtitle =
            txn.createdByAdminId != null ? 'Por admin' : 'Ajuste de saldo';
        break;
      default:
        title = 'Transacción';
        subtitle = txn.type.name;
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
                '${isCredit ? '+' : '-'}${txn.amount} Bs',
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
                  _getTransactionTypeText(txn.type),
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

  String _formatReferenceId(String referenceId) {
    if (referenceId.length > 8) {
      return '${referenceId.substring(0, 4)}...${referenceId.substring(referenceId.length - 4)}';
    }
    return referenceId;
  }

  String _getTransactionTypeText(TransactionType type) {
    switch (type) {
      case TransactionType.topup:
        return 'RECARGA';
      case TransactionType.commissionDebit:
        return 'COMISIÓN';
      case TransactionType.adjustment:
        return 'AJUSTE';
      default:
        return type.name.toUpperCase();
    }
  }

  void _showRechargeDialog(BuildContext context) {
    // ✅ UPDATED: Added 200 to the amounts list (now 10 buttons)
    final amounts = [10, 20, 30, 40, 50, 85, 100, 125, 160, 200];
    final walletState = ref.read(walletProvider);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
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
              Row(
                children: [
                  Icon(Icons.account_balance_wallet, color: AppColors.primary),
                  const SizedBox(width: 12),
                  Text(
                    'Recargar Saldo',
                    style: GoogleFonts.inter(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: AppColors.dark,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Selecciona el monto y envía el comprobante por WhatsApp',
                style: GoogleFonts.inter(color: AppColors.surface),
              ),
              const SizedBox(height: 24),
              Text(
                'Montos sugeridos:',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w600,
                  color: AppColors.dark,
                ),
              ),
              const SizedBox(height: 12),
              // ✅ UPDATED: Wrap with better spacing for 10 chips
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.start,
                children: amounts
                    .map((amount) => _buildAmountChip(amount, context))
                    .toList(),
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
                        'El admin validará tu pago y aprobará la recarga. Recibirás una notificación cuando se complete.',
                        style: GoogleFonts.inter(
                          color: AppColors.accent.withOpacity(0.8),
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (walletState.isLoading)
                const Center(
                  child: CircularProgressIndicator(
                    color: AppColors.primary,
                  ),
                )
              else ...[
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      _openWhatsApp(context);
                    },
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
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  // ✅ UPDATED: More compact chip design to fit 10 amounts nicely
  Widget _buildAmountChip(int amount, BuildContext context) {
    return ActionChip(
      avatar: Icon(Icons.attach_money, size: 16, color: AppColors.primary),
      label: Text(
        '$amount Bs',
        style: GoogleFonts.inter(
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
      backgroundColor: AppColors.primary.withOpacity(0.08),
      side: BorderSide(color: AppColors.primary.withOpacity(0.2)),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      onPressed: () {
        Navigator.pop(context);
        _openWhatsAppWithAmount(amount);
      },
    );
  }

  Future<void> _openWhatsApp(BuildContext context) async {
    final wallet = ref.read(walletProvider).wallet;
    final driverId = wallet?.driverId ?? '';

    final message = Uri.encodeComponent(
      'Hola, soy conductor de la app.\n'
      'Solicito recarga de saldo.\n'
      'ID Conductor: $driverId\n'
      'Fecha: ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())}',
    );

    final url = 'https://wa.me/59172966196?text=$message';

    try {
      if (await canLaunchUrl(Uri.parse(url))) {
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      } else {
        _showSnackBar('No se pudo abrir WhatsApp');
      }
    } catch (e) {
      _showSnackBar('Error al abrir WhatsApp');
    }
  }

  Future<void> _openWhatsAppWithAmount(int amount) async {
    final wallet = ref.read(walletProvider).wallet;
    final driverId = wallet?.driverId ?? '';

    try {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Creando solicitud de recarga...',
                style: GoogleFonts.inter(),
              ),
            ],
          ),
          duration: const Duration(seconds: 2),
          backgroundColor: AppColors.primary,
        ),
      );

      final topUpRequest = await ref.read(walletProvider.notifier).requestTopUp(
            amount,
            'WHATSAPP',
          );

      if (!mounted) return;

      ScaffoldMessenger.of(context).clearSnackBars();

      if (topUpRequest != null) {
        final message = Uri.encodeComponent(
          'Hola, soy conductor de la app.\n'
          'Solicitud de recarga #${topUpRequest.id}\n'
          'Monto solicitado: $amount Bs\n'
          'ID Conductor: $driverId\n'
          'Adjunto comprobante de pago...',
        );

        final url = 'https://wa.me/59172966196?text=$message';

        if (await canLaunchUrl(Uri.parse(url))) {
          await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

          _showSnackBar(
            '✅ Solicitud #${topUpRequest.id} creada. Envía el comprobante por WhatsApp',
            isError: false,
          );

          Future.delayed(const Duration(seconds: 1), () {
            if (mounted) {
              ref.read(walletProvider.notifier).fetchWallet();
            }
          });
        } else {
          _showSnackBar('No se pudo abrir WhatsApp');
        }
      } else {
        _showSnackBar('Error al crear la solicitud de recarga');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).clearSnackBars();
      _showSnackBar('Error: ${e.toString()}');
    }
  }

  void _showSnackBar(String message, {bool isError = true}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: GoogleFonts.inter(color: Colors.white),
        ),
        backgroundColor: isError ? AppColors.danger : AppColors.success,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  void _showFullHistory(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => const TransactionHistoryScreen(),
      ),
    );
  }

  String _getBlockedReasonText(String reason) {
    switch (reason.toUpperCase()) {
      case 'LOW_BALANCE':
        return 'Saldo insuficiente';
      case 'INSUFFICIENT_BALANCE':
        return 'Balance insuficiente para comisión';
      case 'MANUAL_BLOCK':
        return 'Bloqueo manual por administrador';
      case 'PAYMENT_PENDING':
        return 'Pago pendiente de verificación';
      case 'SUSPENDED':
        return 'Cuenta suspendida';
      default:
        return reason;
    }
  }
}
