import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_colors.dart';
import '../../widgets/notification_badge.dart';
import '../notifications/notification_screen.dart';
import '../../core/constants/app_config.dart';
import '../../providers/driver_provider.dart';
import '../../providers/earnings_provider.dart';
import '../../providers/job_provider.dart';
import '../../widgets/custom/availability_toggle.dart';
import '../jobs/active_job_screen.dart';
import '../../core/enums/app_enums.dart';
import '../profile/profile_screen.dart';
import '../../data/models/job_model.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadInitialData();
    });
  }

  void _loadInitialData() {
    final jobNotifier = ref.read(jobProvider.notifier);

    ref.read(driverProvider.notifier).fetchProfile();
    ref.read(earningsProvider.notifier).loadEarnings();
    jobNotifier.getActiveDelivery();
    jobNotifier.fetchJobHistory();
    ref.read(driverProvider.notifier).fetchStats();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      debugPrint('🔄 HomeScreen: App resumed - refreshing data');
      _refreshAllData();
    }
  }

  Future<void> _refreshAllData() async {
    debugPrint('🔄 Refreshing all home screen data...');
    await Future.wait([
      ref.read(driverProvider.notifier).fetchProfile(),
      ref.read(earningsProvider.notifier).refreshEarnings(),
      ref.read(jobProvider.notifier).getActiveDelivery(),
      ref.read(jobProvider.notifier).fetchJobHistory(),
      ref.read(driverProvider.notifier).fetchStats(),
      ref.read(jobProvider.notifier).fetchAvailableJobs(),
    ]);
    debugPrint('✅ All home screen data refreshed');
  }

  Future<void> _onRefresh() async {
    await _refreshAllData();
  }

  @override
  Widget build(BuildContext context) {
    final driverState = ref.watch(driverProvider);
    final earningsState = ref.watch(earningsProvider);
    final jobState = ref.watch(jobProvider);

    // Listen for real-time updates
    ref.listen(jobProvider, (previous, next) {
      if (previous?.activeJob?.id != next.activeJob?.id) {
        debugPrint(
            '🔄 Active job changed in real-time: ${next.activeJob?.id ?? 'null'}');
        // Refresh stats when active job changes
        if (mounted) {
          ref.read(driverProvider.notifier).fetchStats();
          ref.read(earningsProvider.notifier).refreshEarnings();
        }
      }

      if (previous?.jobHistory.length != next.jobHistory.length) {
        debugPrint('🔄 Job history updated in real-time');
      }
    });

    return Scaffold(
      backgroundColor: AppColors.light,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _onRefresh,
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(child: _buildHeader(context, driverState)),
              SliverToBoxAdapter(child: const AvailabilityToggle()),
              if (jobState.activeJob != null)
                SliverToBoxAdapter(
                  child: _buildActiveJobCard(context, jobState.activeJob!),
                ),
              SliverToBoxAdapter(
                child: _buildQuickStats(
                  earningsState: earningsState,
                  driverState: driverState,
                ),
              ),
              SliverToBoxAdapter(
                child: _buildRecentActivity(jobState.jobHistory),
              ),
              const SliverPadding(padding: EdgeInsets.only(bottom: 32)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, DriverState state) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const ProfileScreen()),
            ),
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.brandBlue, width: 2),
                image: DecorationImage(
                  image: CachedNetworkImageProvider(
                    state.profile?.photoUrl ?? 'https://i.pravatar.cc/300',
                  ),
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.brandBlue.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.local_shipping,
                          size: 12, color: AppColors.brandBlue),
                      const SizedBox(width: 4),
                      Text(
                        'CARGO',
                        style: GoogleFonts.inter(
                          color: AppColors.brandBlue,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Bienvenido de vuelta,',
                  style: GoogleFonts.inter(
                    color: Colors.grey[600],
                    fontSize: 13,
                  ),
                ),
                Text(
                  state.profile?.fullName ?? 'Conductor',
                  style: GoogleFonts.inter(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppColors.dark,
                  ),
                ),
              ],
            ),
          ),
          NotificationBadge(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (context) => const NotificationScreen()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickStats({
    required EarningsState earningsState,
    required DriverState driverState,
  }) {
    final earnings = earningsState.todayEarnings;
    final trips = driverState.stats?.todayTrips ?? 0;
    final onlineMinutes = driverState.stats?.onlineMinutes ?? 0;
    final timeDisplay = _formatMinutes(onlineMinutes);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Resumen de Hoy',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.dark,
            ),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              return Row(
                children: [
                  Expanded(
                    child: _buildStatCard(
                        'Ganancias',
                        'Bs${earnings.toStringAsFixed(2)}',
                        Icons.account_balance_wallet,
                        AppColors.brandBlue),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildStatCard('Viajes', trips.toString(),
                        Icons.local_shipping, AppColors.brandBlue),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildStatCard('En Línea', timeDisplay,
                        Icons.access_time, AppColors.brandYellow),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  String _formatMinutes(int totalMinutes) {
    if (totalMinutes <= 0) return '0m';
    final h = totalMinutes ~/ 60;
    final m = totalMinutes % 60;
    if (h > 0 && m > 0) {
      return '${h}h ${m}m';
    } else if (h > 0) {
      return '${h}h';
    } else {
      return '${m}m';
    }
  }

  Widget _buildStatCard(
      String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.08),
            blurRadius: 15,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.dark,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: GoogleFonts.inter(
                fontSize: 11,
                color: Colors.grey[500],
                fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentActivity(List<Job> history) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Actividad Reciente',
                style: GoogleFonts.inter(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.dark),
              ),
              TextButton(
                onPressed: () {
                  // Navigate to full history
                },
                child: Text(
                  'Ver Todo',
                  style: GoogleFonts.inter(
                      color: AppColors.brandBlue, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (history.isEmpty)
            _buildEmptyState()
          else
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                key: ValueKey(history.length),
                itemCount: history.take(3).length,
                separatorBuilder: (context, index) =>
                    const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final job = history[index];
                  return _buildActivityItem(job);
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildActivityItem(Job job) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 10,
              offset: const Offset(0, 4))
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: job.status == JobStatus.delivered
                  ? AppColors.success.withOpacity(0.1)
                  : AppColors.brandBlue.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              job.status == JobStatus.delivered
                  ? Icons.check_circle_outline
                  : Icons.local_shipping,
              color: job.status == JobStatus.delivered
                  ? AppColors.success
                  : AppColors.brandBlue,
              size: 20,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Envío #${job.id}',
                  style: GoogleFonts.inter(
                      fontWeight: FontWeight.bold,
                      color: AppColors.dark,
                      fontSize: 15),
                ),
                Text(
                  DateFormat('dd MMM, HH:mm').format(job.createdAt),
                  style:
                      GoogleFonts.inter(fontSize: 12, color: Colors.grey[500]),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${job.formattedFare} ${AppConfig.currency}',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w800,
                  color: AppColors.brandBlue,
                  fontSize: 15,
                ),
              ),
              Text(
                job.status == JobStatus.delivered ? 'Completado' : 'Cancelado',
                style: GoogleFonts.inter(
                    fontSize: 10,
                    color: job.status == JobStatus.delivered
                        ? AppColors.success.withOpacity(0.7)
                        : AppColors.danger.withOpacity(0.7)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
          color: AppColors.white, borderRadius: BorderRadius.circular(20)),
      child: Column(
        children: [
          Icon(Icons.history, size: 48, color: Colors.grey[300]),
          const SizedBox(height: 12),
          Text('Sin actividad reciente',
              style: GoogleFonts.inter(color: Colors.grey[500])),
        ],
      ),
    );
  }

  Widget _buildActiveJobCard(BuildContext context, Job job) {
    String statusText;
    Color statusColor;

    if (job.status == JobStatus.onWayToPickup) {
      statusText = 'En Camino al Retiro';
      statusColor = Colors.blue;
    } else if (job.status == JobStatus.arrivedAtPickup) {
      statusText = 'Llegado al Retiro';
      statusColor = Colors.orange;
    } else if (job.status == JobStatus.cargoPickedUp) {
      statusText = 'Carga Recogida';
      statusColor = Colors.purple;
    } else if (job.status == JobStatus.enRouteToDelivery) {
      statusText = 'En Camino a Entrega';
      statusColor = Colors.green;
    } else if (job.status == JobStatus.delivered) {
      statusText = 'Entregado';
      statusColor = AppColors.success;
    } else if (job.status == JobStatus.cancelled) {
      statusText = 'Cancelado';
      statusColor = AppColors.danger;
    } else {
      statusText = 'Envío Activo';
      statusColor = AppColors.brandBlue;
    }

    return GestureDetector(
      onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (context) => const ActiveJobScreen()))
          .then((_) {
        // Refresh data when returning from ActiveJobScreen
        _refreshAllData();
      }),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
                color: statusColor.withOpacity(0.15),
                blurRadius: 25,
                offset: const Offset(0, 10)),
          ],
          border: Border.all(color: statusColor.withOpacity(0.3), width: 1),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    CircleAvatar(radius: 4, backgroundColor: statusColor),
                    const SizedBox(width: 8),
                    Text(
                      statusText.toUpperCase(),
                      style: GoogleFonts.inter(
                          color: statusColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 11),
                    ),
                  ],
                ),
                const Icon(Icons.arrow_forward_ios,
                    size: 14, color: Colors.grey),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Envío #${job.id}',
                        style: GoogleFonts.inter(
                            fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${job.pickupAddress} → ${job.deliveryAddress}',
                        style: GoogleFonts.inter(
                            color: Colors.grey[600], fontSize: 12),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                FittedBox(
                  child: Text(
                    '${job.formattedFare} ${AppConfig.currency}',
                    style: GoogleFonts.inter(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 400.ms).slideY(begin: 0.1, end: 0);
  }
}
