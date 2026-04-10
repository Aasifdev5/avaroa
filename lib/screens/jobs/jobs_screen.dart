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

class JobsScreen extends ConsumerStatefulWidget {
  const JobsScreen({super.key});

  @override
  ConsumerState<JobsScreen> createState() => _JobsScreenState();
}

class _JobsScreenState extends ConsumerState<JobsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _historyFetched = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);

    // Fetch history when switching to history tab
    _tabController.addListener(() {
      if (_tabController.index == 1 && mounted && !_historyFetched) {
        debugPrint('📜 History tab selected - fetching history');
        ref.read(jobProvider.notifier).fetchJobHistory();
        _historyFetched = true;
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final jobState = ref.watch(jobProvider);
    final driverState = ref.watch(driverProvider);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.brandBlue,
        title: const Text('Jobs'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Available'),
            Tab(text: 'History'),
          ],
          indicatorColor: AppColors.white,
          labelColor: AppColors.white,
          unselectedLabelColor: AppColors.white70,
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildAvailableJobs(context, ref, jobState, driverState),
          _buildJobHistory(context, ref, jobState),
        ],
      ),
    );
  }

  Widget _buildAvailableJobs(
    BuildContext context,
    WidgetRef ref,
    JobState jobState,
    DriverState driverState,
  ) {
    // Check if driver is online
    if (driverState.status != DriverStatus.online) {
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

    // Show loading state
    if (jobState.isLoading && jobState.availableOffers.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    // Show empty state with auto-refresh (only once)
    if (jobState.availableOffers.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => ref.read(jobProvider.notifier).fetchAvailableJobs(),
        child: ListView(
          children: [
            SizedBox(height: MediaQuery.of(context).size.height * 0.3),
            Center(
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
                    'Pull down to refresh',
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
            ),
          ],
        ),
      );
    }

    // Jobs available - show list
    return RefreshIndicator(
      onRefresh: () => ref.read(jobProvider.notifier).fetchAvailableJobs(),
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: jobState.availableOffers.length,
        itemBuilder: (context, index) {
          final offer = jobState.availableOffers[index];
          return JobRequestCard(offer: offer);
        },
      ),
    );
  }

  Widget _buildJobHistory(
      BuildContext context, WidgetRef ref, JobState jobState) {
    // Show loading state
    if (jobState.isLoading && jobState.jobHistory.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    // Show empty state with pull-to-refresh
    if (jobState.jobHistory.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => ref.read(jobProvider.notifier).fetchJobHistory(),
        child: ListView(
          children: [
            SizedBox(height: MediaQuery.of(context).size.height * 0.3),
            Center(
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
                  const SizedBox(height: 8),
                  Text(
                    'Pull down to refresh',
                    style: GoogleFonts.inter(color: AppColors.surface),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // Show job history list
    return RefreshIndicator(
      onRefresh: () => ref.read(jobProvider.notifier).fetchJobHistory(),
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: jobState.jobHistory.length,
        itemBuilder: (context, index) {
          final job = jobState.jobHistory[index];
          return _buildHistoryCard(context, job);
        },
      ),
    );
  }

  Widget _buildHistoryCard(BuildContext context, Job job) {
    final bool isCompleted = job.status == JobStatus.delivered;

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
                'Delivery #${job.id}',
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
                  color: isCompleted
                      ? AppColors.success.withOpacity(0.1)
                      : AppColors.danger.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  isCompleted ? 'Completed' : 'Cancelled',
                  style: GoogleFonts.inter(
                    color: isCompleted ? AppColors.success : AppColors.danger,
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
                DateFormat('MMM dd, yyyy • HH:mm').format(job.createdAt),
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
              'Comisión: -${job.commissionAmount.toStringAsFixed(2)} ${AppConfig.currency}',
              style: GoogleFonts.inter(
                color: AppColors.surface,
                fontSize: 11,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
