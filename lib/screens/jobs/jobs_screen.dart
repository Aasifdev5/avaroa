// lib/screens/jobs/jobs_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_config.dart';
import '../../providers/wallet_provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/enums/app_enums.dart';
import '../../data/models/job_model.dart';
import '../../providers/driver_provider.dart';
import '../../providers/job_provider.dart';
import '../../widgets/custom/job_request_card.dart';

class JobsScreen extends ConsumerWidget {
  const JobsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobState = ref.watch(jobProvider);
    final driverState = ref.watch(driverProvider);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: AppColors.brandBlue,
          title: const Text('Jobs'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Available'),
              Tab(text: 'History'),
            ],
            indicatorColor: AppColors.white,
            labelColor: AppColors.white,
            unselectedLabelColor: AppColors.white70,
          ),
        ),
        body: TabBarView(
          children: [
            _buildAvailableJobs(context, ref, jobState, driverState),
            _buildJobHistory(context, jobState.jobHistory),
          ],
        ),
      ),
    );
  }

  Widget _buildAvailableJobs(
    BuildContext context,
    WidgetRef ref,
    JobState jobState,
    DriverState driverState,
  ) {
    // DEBUG PRINTS
    debugPrint('🔍 _buildAvailableJobs called');
    debugPrint('   driverState.status: ${driverState.status}');
    debugPrint(
        '   isOnline check: ${driverState.status == DriverStatus.online}');

    // FIX: Use DriverStatus.online instead of AvailabilityStatus.online
    if (driverState.status != DriverStatus.online) {
      debugPrint(
          '   ❌ Showing "Go Online" screen - status is ${driverState.status}');
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.radio_button_unchecked,
              size: 64,
              color: AppColors.surface.withOpacity(0.5),
            ),
            const SizedBox(height: 16),
            Text(
              'Go Online to See Jobs',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.dark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Toggle your availability status to start receiving job requests',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(color: AppColors.surface),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () {
                // FIX: Use goOnline() instead of setAvailability()
                ref.read(driverProvider.notifier).goOnline();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.brandBlue,
                foregroundColor: AppColors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 16,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                'Go Online',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
    }

    debugPrint('   ✅ Driver is online');

    // DEBUG: Check wallet state
    final walletState = ref.read(walletProvider);
    debugPrint('💰 Wallet state: ${walletState.wallet}');
    debugPrint('💰 Wallet balance: ${walletState.wallet?.balance}');
    debugPrint('💰 Wallet isBlocked: ${walletState.wallet?.isBlocked}');

    final walletNotifier = ref.read(walletProvider.notifier);

    // DEBUG: Check canAccept for each offer
    for (final offer in jobState.availableOffers) {
      final canAccept = walletNotifier.canAcceptJob(offer.estimatedDuration);
      final commission =
          walletNotifier.getEstimatedCommission(offer.estimatedDuration);
      debugPrint(
          '📝 Job ${offer.id}: duration=${offer.estimatedDuration}, canAccept=$canAccept, commission=$commission');
    }

    // COMMENTED OUT: Wallet balance check - allowing all jobs for testing
    /*
    final canAcceptAny = jobState.availableOffers.any(
      (offer) => walletNotifier.canAcceptJob(offer.estimatedDuration),
    );

    if (!canAcceptAny && jobState.availableOffers.isNotEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.account_balance_wallet,
              size: 64,
              color: AppColors.danger.withOpacity(0.5),
            ),
            const SizedBox(height: 16),
            Text(
              'Saldo Insuficiente',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.danger,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Recarga tu billetera para aceptar jobs',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(color: AppColors.surface),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => _showRechargeDialog(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.danger,
                foregroundColor: AppColors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 16,
                ),
              ),
              child: Text(
                'Recargar Ahora',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
    }
    */
    debugPrint('💰 Wallet check SKIPPED (commented out for testing)');

    if (jobState.availableOffers.isEmpty) {
      debugPrint(
          '   📭 jobState.availableOffers is EMPTY - calling fetchAvailableJobs()');

      // Trigger fetch when empty
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(jobProvider.notifier).fetchAvailableJobs();
      });

      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.inbox_outlined,
              size: 64,
              color: AppColors.surface.withOpacity(0.5),
            ),
            const SizedBox(height: 16),
            Text(
              'No Available Jobs',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.dark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Fetching jobs from server...',
              style: GoogleFonts.inter(color: AppColors.surface),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () {
                ref.read(jobProvider.notifier).fetchAvailableJobs();
              },
              icon: const Icon(Icons.refresh),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.surface,
                foregroundColor: AppColors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 16,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              label: Text(
                'Refresh',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
    }

    debugPrint('   🎉 Showing ${jobState.availableOffers.length} jobs!');
    // Jobs available - show list only (no offline button here)
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: jobState.availableOffers.length,
      itemBuilder: (context, index) {
        final offer = jobState.availableOffers[index];
        return JobRequestCard(offer: offer);
      },
    );
  }

  void _showRechargeDialog(BuildContext context) {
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
            children: [
              Text(
                'Recargar Saldo',
                style: GoogleFonts.inter(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Contacta a soporte vía WhatsApp',
                style: GoogleFonts.inter(color: AppColors.surface),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildJobHistory(BuildContext context, List<Job> history) {
    if (history.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.history,
              size: 64,
              color: AppColors.surface.withOpacity(0.5),
            ),
            const SizedBox(height: 16),
            Text(
              'No Job History',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.dark,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: history.length,
      itemBuilder: (context, index) {
        final job = history[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 4,
                offset: const Offset(0, 2),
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
                    job.id,
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: job.status == JobStatus.delivered
                          ? AppColors.success.withOpacity(0.1)
                          : AppColors.danger.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      job.status == JobStatus.delivered
                          ? 'Completed'
                          : 'Cancelled',
                      style: GoogleFonts.inter(
                        color: job.status == JobStatus.delivered
                            ? AppColors.success
                            : AppColors.danger,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(
                    Icons.location_on,
                    size: 16,
                    color: AppColors.surface,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${job.pickupAddress} → ${job.deliveryAddress}',
                      style: GoogleFonts.inter(
                        color: AppColors.surface,
                        fontSize: 14,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    DateFormat('MMM dd, yyyy').format(job.createdAt),
                    style: GoogleFonts.inter(
                      color: AppColors.surface,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    '${job.formattedFare} ${AppConfig.currency}',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w600,
                      color: AppColors.success,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
              if (job.commissionAmount > 0) ...[
                const SizedBox(height: 4),
                Text(
                  '-${job.commissionAmount.toStringAsFixed(2)} ${AppConfig.currency} comisión',
                  style: GoogleFonts.inter(
                    color: AppColors.surface,
                    fontSize: 11,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
