// lib/screens/earnings/earnings_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import '../wallet/wallet_screen.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_config.dart';
import '../../providers/earnings_provider.dart';
import '../../providers/wallet_provider.dart';
import '../../data/models/earnings_model.dart';

class EarningsScreen extends ConsumerWidget {
  const EarningsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final earningsState = ref.watch(earningsProvider);
    final walletState = ref.watch(walletProvider);

    // Single theme color - brand blue (no taxi/cargo split)
    final primaryColor = AppColors.brandBlue; // UPDATED

    return Scaffold(
      backgroundColor: AppColors.light,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _buildWalletHeader(context, walletState)),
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
      ),
    );
  }

  Widget _buildWalletHeader(BuildContext context, dynamic walletState) {
    final wallet = walletState.wallet;
    final balance = wallet?.balance ?? 0;
    final isBlocked = wallet?.isBlocked ?? false;

    return Container(
      margin: const EdgeInsets.all(20),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isBlocked
              ? [AppColors.danger, AppColors.danger.withOpacity(0.8)]
              : [AppColors.brandBlue, AppColors.brandDarkBlue], // UPDATED
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color:
                (isBlocked ? AppColors.danger : AppColors.brandBlue) // UPDATED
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
            '$balance ${AppConfig.currency}',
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
                foregroundColor: isBlocked
                    ? AppColors.danger
                    : AppColors.brandBlue, // UPDATED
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
              color: AppColors.brandLightBlue, // UPDATED
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, color: AppColors.brandBlue), // UPDATED
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Tarifa: 1.20 Bs/min • Comisión: 13% por job completado',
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
          '${amount.toStringAsFixed(0)} ${AppConfig.currency}',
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
            'Bs/min acumulado por día',
            style: GoogleFonts.inter(color: AppColors.surface, fontSize: 14),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 200,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: 250,
                barTouchData: BarTouchData(enabled: false),
                titlesData: FlTitlesData(
                  show: true,
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        final days = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
                        final index = value.toInt();
                        if (index < 0 || index >= days.length) {
                          return const SizedBox.shrink();
                        }
                        return Text(
                          days[index],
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
                barGroups: state.dailyBreakdown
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
                    color: AppColors.brandBlue, // UPDATED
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
                final isCommission = transaction.type == 'commission';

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
                          '${isPositive ? '+' : ''}${transaction.amount.toStringAsFixed(0)} ${AppConfig.currency}',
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

  void _showRechargeOptions(BuildContext context) {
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
                'Contacta a soporte vía WhatsApp para recargar',
                style: GoogleFonts.inter(color: AppColors.surface),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
