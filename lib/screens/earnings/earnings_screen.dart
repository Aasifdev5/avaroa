// lib/screens/earnings/earnings_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import '../wallet/wallet_screen.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/api_constants.dart';
import '../../providers/earnings_provider.dart';
import '../../providers/wallet_provider.dart';
import '../../data/models/earnings_model.dart';

class EarningsScreen extends ConsumerStatefulWidget {
  const EarningsScreen({super.key});

  @override
  ConsumerState<EarningsScreen> createState() => _EarningsScreenState();
}

class _EarningsScreenState extends ConsumerState<EarningsScreen> {
  @override
  void initState() {
    super.initState();
    // CRITICAL FIX: Initialize data when screen opens
    _initializeData();
  }

  Future<void> _initializeData() async {
    // Small delay to ensure widget is mounted
    await Future.delayed(Duration.zero);

    // Ensure both providers are loaded
    final earningsNotifier = ref.read(earningsProvider.notifier);
    final walletNotifier = ref.read(walletProvider.notifier);

    // Load both in parallel
    await Future.wait([
      earningsNotifier.loadEarnings(),
      walletNotifier.fetchWallet(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final earningsState = ref.watch(earningsProvider);
    final walletState = ref.watch(walletProvider);
    final primaryColor = AppColors.brandBlue;

    return Scaffold(
      backgroundColor: AppColors.light,
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(earningsProvider.notifier).refreshEarnings();
          await ref.read(walletProvider.notifier).fetchWallet();
        },
        child: CustomScrollView(
          slivers: [
            if (earningsState.isLoading && earningsState.dailyBreakdown.isEmpty)
              const SliverFillRemaining(
                child: Center(child: CircularProgressIndicator()),
              )
            else if (earningsState.error != null &&
                earningsState.dailyBreakdown.isEmpty)
              SliverFillRemaining(
                child: _buildErrorState(context, earningsState.error!, ref),
              )
            else ...[
              // CRITICAL FIX: Always show wallet header, even if loading
              SliverToBoxAdapter(
                  child: _buildWalletHeader(context, walletState)),
              SliverToBoxAdapter(
                child: _buildEarningsSummary(earningsState, primaryColor),
              ),
              SliverToBoxAdapter(
                child: _buildEarningsChart(earningsState, primaryColor),
              ),
              SliverToBoxAdapter(
                child: _buildTransactionsList(earningsState.transactions),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(BuildContext context, String error, WidgetRef ref) {
    // Check if it's an auth error
    final isAuthError = error.toLowerCase().contains('sesión') ||
        error.toLowerCase().contains('autenticado') ||
        error.toLowerCase().contains('401');

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(isAuthError ? Icons.lock_outline : Icons.error_outline,
                size: 64,
                color: isAuthError ? AppColors.warning : AppColors.danger),
            const SizedBox(height: 16),
            Text(
              isAuthError ? 'Sesión expirada' : 'Error al cargar ganancias',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.dark,
              ),
              textAlign: TextAlign.center,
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
                  Navigator.of(context).pushReplacementNamed('/login');
                },
                icon: const Icon(Icons.login),
                label: const Text('Iniciar sesión'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
              )
            else
              ElevatedButton.icon(
                onPressed: () =>
                    ref.read(earningsProvider.notifier).refreshEarnings(),
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildWalletHeader(BuildContext context, dynamic walletState) {
    final wallet = walletState.wallet;

    // CRITICAL FIX: Show loading state when wallet is null/loading initially
    if (wallet == null) {
      return Container(
        margin: const EdgeInsets.all(20),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.brandBlue, AppColors.brandDarkBlue],
          ),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Saldo en Billetera',
                  style: GoogleFonts.inter(
                    color: AppColors.white.withOpacity(0.8),
                    fontSize: 16,
                  ),
                ),
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    color: AppColors.white,
                    strokeWidth: 2,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              width: 100,
              height: 24,
              decoration: BoxDecoration(
                color: AppColors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ],
        ),
      );
    }

    // Safe conversion for balance
    final balance = wallet.balance ?? 0;
    final isBlocked = wallet.isBlocked ?? false;

    return Container(
      margin: const EdgeInsets.all(20),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isBlocked
              ? [AppColors.danger, AppColors.danger.withOpacity(0.8)]
              : [AppColors.brandBlue, AppColors.brandDarkBlue],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: (isBlocked ? AppColors.danger : AppColors.brandBlue)
                .withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Saldo en Billetera',
                style: GoogleFonts.inter(
                  color: AppColors.white.withOpacity(0.8),
                  fontSize: 16,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  isBlocked ? 'BLOQUEADO' : 'ACTIVO',
                  style: GoogleFonts.inter(
                    color: AppColors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '$balance Bs',
            style: GoogleFonts.inter(
              color: AppColors.white,
              fontSize: 42,
              fontWeight: FontWeight.bold,
            ),
          ).animate().scale(duration: 600.ms, curve: Curves.easeOutBack),
          if (isBlocked) ...[
            const SizedBox(height: 12),
            Text(
              'Recarga para continuar recibiendo jobs',
              style: GoogleFonts.inter(
                color: AppColors.white.withOpacity(0.9),
                fontSize: 14,
              ),
            ),
          ],
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const WalletScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.add),
              label: const Text('Recargar Saldo'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.white,
                foregroundColor:
                    isBlocked ? AppColors.danger : AppColors.brandBlue,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEarningsSummary(EarningsState state, Color primaryColor) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Resumen de Ganancias',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.dark,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _buildEarningStat(
                  'Hoy',
                  state.todayEarnings,
                  primaryColor,
                ),
              ),
              Expanded(
                child: _buildEarningStat(
                  'Semana',
                  state.weeklyEarnings,
                  primaryColor,
                ),
              ),
              Expanded(
                child: _buildEarningStat(
                  'Mes',
                  state.monthlyEarnings,
                  primaryColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.brandLightBlue,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, color: AppColors.brandBlue),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Tarifa: ${state.ratePerMinute.toStringAsFixed(2)} Bs/min • Comisión: ${(state.commissionRate * 100).toInt()}% por job completado',
                    style: GoogleFonts.inter(
                      color: AppColors.dark,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEarningStat(String label, double amount, Color color) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.attach_money, color: color, size: 24),
        ),
        const SizedBox(height: 8),
        Text(
          '${amount.toStringAsFixed(0)} Bs',
          style: GoogleFonts.inter(
            color: AppColors.dark,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: GoogleFonts.inter(color: AppColors.surface, fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildEarningsChart(EarningsState state, Color primaryColor) {
    final dailyData = state.dailyBreakdown;

    // Calculate max Y dynamically
    double maxAmount = 0;
    if (dailyData.isNotEmpty) {
      maxAmount =
          dailyData.map((e) => e.amount).reduce((a, b) => a > b ? a : b);
    }
    final maxY = maxAmount > 0 ? (maxAmount * 1.2).ceilToDouble() : 100.0;

    return Container(
      margin: const EdgeInsets.all(20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ganancias Semanales',
            style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          const SizedBox(height: 8),
          Text(
            'Bs acumulado por día',
            style: GoogleFonts.inter(color: AppColors.surface, fontSize: 14),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 200,
            child: dailyData.isEmpty
                ? Center(
                    child: Text(
                      'Sin datos disponibles',
                      style: GoogleFonts.inter(color: AppColors.surface),
                    ),
                  )
                : BarChart(
                    BarChartData(
                      alignment: BarChartAlignment.spaceAround,
                      maxY: maxY,
                      barTouchData: BarTouchData(enabled: true),
                      titlesData: FlTitlesData(
                        show: true,
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (value, meta) {
                              final index = value.toInt();
                              if (index < 0 || index >= dailyData.length) {
                                return const SizedBox.shrink();
                              }
                              return Text(
                                dailyData[index].day,
                                style: GoogleFonts.inter(
                                  color: AppColors.surface,
                                  fontSize: 12,
                                ),
                              );
                            },
                          ),
                        ),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        topTitles: AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                      ),
                      gridData: FlGridData(show: false),
                      borderData: FlBorderData(show: false),
                      barGroups: dailyData
                          .asMap()
                          .entries
                          .map<BarChartGroupData>((entry) {
                        return BarChartGroupData(
                          x: entry.key,
                          barRods: [
                            BarChartRodData(
                              toY: entry.value.amount,
                              color: primaryColor,
                              width: 20,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionsList(List<Transaction> transactions) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Transacciones Recientes',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              TextButton(
                onPressed: () {},
                child: Text(
                  'Ver Todo',
                  style: GoogleFonts.inter(
                    color: AppColors.brandBlue,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (transactions.isEmpty)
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
              itemCount: transactions.take(5).length,
              separatorBuilder: (context, index) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final transaction = transactions[index];
                final isPositive = transaction.amount > 0;
                final isCommission = transaction.status == 'commission' ||
                    transaction.type == 'commission_debit';

                return Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isCommission
                            ? AppColors.danger.withOpacity(0.1)
                            : isPositive
                                ? AppColors.success.withOpacity(0.1)
                                : AppColors.danger.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        isCommission
                            ? Icons.percent
                            : isPositive
                                ? Icons.arrow_downward
                                : Icons.arrow_upward,
                        color: isCommission
                            ? AppColors.danger
                            : isPositive
                                ? AppColors.success
                                : AppColors.danger,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      transaction.description,
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    subtitle: Text(
                      DateFormat('dd MMM, HH:mm').format(transaction.date),
                      style: GoogleFonts.inter(
                        color: AppColors.surface,
                        fontSize: 12,
                      ),
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${isPositive ? '+' : ''}${transaction.amount.toStringAsFixed(0)} Bs',
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.bold,
                            color: isCommission
                                ? AppColors.danger
                                : isPositive
                                    ? AppColors.success
                                    : AppColors.danger,
                            fontSize: 16,
                          ),
                        ),
                        if (isCommission)
                          Text(
                            'Comisión 13%',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: AppColors.surface,
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
