import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_config.dart';
import '../../core/constants/app_colors.dart';
import '../../core/enums/app_enums.dart';
import '../../data/models/job_model.dart';
import '../../providers/driver_provider.dart';
import '../../providers/job_provider.dart';
import '../../services/reverb_service.dart';
import '../../widgets/custom/job_request_card.dart';
import 'active_job_screen.dart';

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

    // Check for active job on init
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(jobProvider.notifier).getActiveDelivery();
    });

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
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              ref.read(jobProvider.notifier).getActiveDelivery();
              ref.read(jobProvider.notifier).fetchAvailableJobs();
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          TabBarView(
            controller: _tabController,
            children: [
              _buildAvailableJobsTab(context, ref, jobState, driverState),
              _buildJobHistory(context, ref, jobState),
            ],
          ),
          // WebSocket Status Indicator
          Positioned(
            top: 8,
            right: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: jobState.isWebSocketConnected
                    ? AppColors.success
                    : AppColors.danger,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 4,
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    jobState.isWebSocketConnected ? Icons.wifi : Icons.wifi_off,
                    color: AppColors.white,
                    size: 14,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    jobState.isWebSocketConnected ? 'Live' : 'Offline',
                    style: GoogleFonts.inter(
                      color: AppColors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showWebSocketDebugDialog(context, ref),
        icon: const Icon(Icons.wifi),
        label: const Text('WS Status'),
        backgroundColor: AppColors.brandBlue,
      ),
    );
  }

  Future<void> _showWebSocketDebugDialog(
      BuildContext context, WidgetRef ref) async {
    final jobNotifier = ref.read(jobProvider.notifier);
    final reverb = ReverbService();

    // Get fresh diagnostics
    final diagnostics = reverb.getDiagnostics();
    final jobState = ref.read(jobProvider);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(
              reverb.isConnected ? Icons.wifi : Icons.wifi_off,
              color: reverb.isConnected ? AppColors.success : AppColors.danger,
            ),
            const SizedBox(width: 8),
            Text('WebSocket Status'),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDebugInfoTile(
                'Connection Status',
                reverb.isConnected ? 'Connected' : 'Disconnected',
                reverb.isConnected ? AppColors.success : AppColors.danger,
              ),
              const SizedBox(height: 8),
              _buildDebugInfoTile(
                'Socket ID',
                reverb.socketId ?? 'Not assigned',
                null,
              ),
              const SizedBox(height: 8),
              _buildDebugInfoTile(
                'Status',
                diagnostics['status'].toString(),
                null,
              ),
              const SizedBox(height: 8),
              _buildDebugInfoTile(
                'Reconnect Attempts',
                diagnostics['reconnectAttempts'].toString(),
                null,
              ),
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 8),
              Text(
                'Subscribed Channels:',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: (diagnostics['subscribedChannels'] as List)
                      .map((channel) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Text(
                              '• $channel',
                              style: GoogleFonts.inter(fontSize: 12),
                            ),
                          ))
                      .toList(),
                ),
              ),
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 8),
              Text(
                'App State:',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 4),
              _buildDebugInfoTile(
                'Active Job',
                jobState.activeJob != null
                    ? 'Yes (ID: ${jobState.activeJob!.id})'
                    : 'No',
                null,
              ),
              const SizedBox(height: 4),
              _buildDebugInfoTile(
                'Available Offers',
                jobState.availableOffers.length.toString(),
                null,
              ),
              const SizedBox(height: 4),
              _buildDebugInfoTile(
                'History Items',
                jobState.jobHistory.length.toString(),
                null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              // Force reconnect
              final driverId = ref.read(driverProvider.notifier).getDriverId();
              if (driverId != null) {
                jobNotifier.initializeWebSocket(driverId);
              }
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Attempting to reconnect WebSocket...'),
                  backgroundColor: AppColors.brandBlue,
                ),
              );
            },
            child: const Text('Reconnect'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildDebugInfoTile(String label, String value, Color? valueColor) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 12,
              color: AppColors.surface,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: valueColor ?? AppColors.dark,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAvailableJobsTab(
    BuildContext context,
    WidgetRef ref,
    JobState jobState,
    DriverState driverState,
  ) {
    // Show loading while checking for active job
    if (jobState.isLoading && !jobState.hasActiveJobCheck) {
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      onRefresh: () async {
        await ref.read(jobProvider.notifier).getActiveDelivery();
        await ref.read(jobProvider.notifier).fetchAvailableJobs();
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Active Job Banner (if exists)
          if (jobState.activeJob != null) ...[
            _buildActiveJobBanner(context, ref, jobState.activeJob!),
            const SizedBox(height: 24),
            Text(
              'New Requests',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.dark,
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Available offers or offline state
          if (jobState.activeJob == null)
            _buildMainContent(context, ref, jobState, driverState)
          else if (jobState.availableOffers.isEmpty)
            _buildEmptyRequests(context)
          else
            ...jobState.availableOffers
                .map((offer) => JobRequestCard(offer: offer)),
        ],
      ),
    );
  }

  // FIXED: Better banner with proper status colors
  Widget _buildActiveJobBanner(BuildContext context, WidgetRef ref, Job job) {
    // Determine color based on status
    Color statusColor;
    String statusText;
    IconData statusIcon;

    switch (job.status) {
      case JobStatus.onWayToPickup:
        statusColor = Colors.blue;
        statusText = 'En Route to Pickup';
        statusIcon = Icons.navigation;
        break;
      case JobStatus.arrivedAtPickup:
        statusColor = Colors.orange;
        statusText = 'Arrived at Pickup';
        statusIcon = Icons.location_on;
        break;
      case JobStatus.cargoPickedUp:
        statusColor = Colors.purple;
        statusText = 'Cargo Picked Up';
        statusIcon = Icons.inventory_2;
        break;
      case JobStatus.enRouteToDelivery:
        statusColor = Colors.green;
        statusText = 'En Route to Delivery';
        statusIcon = Icons.local_shipping;
        break;
      default:
        statusColor = AppColors.brandBlue;
        statusText = 'Active Delivery';
        statusIcon = Icons.local_shipping;
    }

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [statusColor, statusColor.withOpacity(0.8)],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: statusColor.withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const ActiveJobScreen(),
              ),
            );
          },
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            statusIcon,
                            color: AppColors.white,
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'ACTIVE NOW',
                            style: GoogleFonts.inter(
                              color: AppColors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.white.withOpacity(0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.arrow_forward,
                        color: AppColors.white,
                        size: 20,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  statusText,
                  style: GoogleFonts.inter(
                    color: AppColors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${job.pickupAddress} → ${job.deliveryAddress}',
                  style: GoogleFonts.inter(
                    color: AppColors.white.withOpacity(0.9),
                    fontSize: 14,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Icon(Icons.person,
                        color: AppColors.white.withOpacity(0.8), size: 16),
                    const SizedBox(width: 8),
                    Text(
                      job.customerName,
                      style: GoogleFonts.inter(
                        color: AppColors.white.withOpacity(0.9),
                        fontSize: 14,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${job.formattedFare} ${AppConfig.currency}',
                      style: GoogleFonts.inter(
                        color: AppColors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const ActiveJobScreen(),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.white,
                      foregroundColor: statusColor,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      'Continue Delivery',
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMainContent(
    BuildContext context,
    WidgetRef ref,
    JobState jobState,
    DriverState driverState,
  ) {
    // Check if driver is online
    if (driverState.status != DriverStatus.online) {
      return _buildOfflineState(context, ref);
    }

    // Show loading
    if (jobState.isLoading && jobState.availableOffers.isEmpty) {
      return const SizedBox(
        height: 400,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    // Show empty state
    if (jobState.availableOffers.isEmpty) {
      return _buildEmptyRequests(context);
    }

    // Show list
    return Column(
      children: jobState.availableOffers
          .map((offer) => JobRequestCard(offer: offer))
          .toList(),
    );
  }

  Widget _buildOfflineState(BuildContext context, WidgetRef ref) {
    return SizedBox(
      height: 500,
      child: Center(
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
      ),
    );
  }

  Widget _buildEmptyRequests(BuildContext context) {
    return SizedBox(
      height: 300,
      child: Center(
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
          ],
        ),
      ),
    );
  }

  Widget _buildJobHistory(
      BuildContext context, WidgetRef ref, JobState jobState) {
    if (jobState.isLoading && jobState.jobHistory.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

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
