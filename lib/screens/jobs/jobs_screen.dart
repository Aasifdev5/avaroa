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
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late TabController _tabController;
  bool _historyFetched = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tabController = TabController(length: 2, vsync: this);

    // CRITICAL FIX: Don't re-initialize WebSocket here!
    // It's already initialized in main.dart.
    // Just verify connection status and refresh data.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final driverId = ref.read(driverProvider.notifier).getDriverId();

      // Only initialize if not already done (edge case: direct navigation)
      final jobNotifier = ref.read(jobProvider.notifier);
      if (driverId != null && !jobNotifier.isWebSocketInitialized) {
        debugPrint('🔌 JobsScreen: WebSocket not initialized, initializing...');
        jobNotifier.initializeWebSocket(driverId);
      }

      // Always refresh data
      jobNotifier.getActiveDelivery();
      jobNotifier.fetchAvailableJobs();
    });

    _tabController.addListener(() {
      if (_tabController.index == 1 && mounted && !_historyFetched) {
        debugPrint('📜 Cargando historial');
        ref.read(jobProvider.notifier).fetchJobHistory();
        _historyFetched = true;
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabController.dispose();
    // CRITICAL FIX: Don't dispose the provider/WebSocket here!
    // The WebSocket should stay alive across screen navigation.
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      debugPrint('🔄 App reanudada - refrescando entrega activa');
      ref.read(jobProvider.notifier).getActiveDelivery();

      // Reconnect WebSocket if disconnected when app resumes
      final driverId = ref.read(driverProvider.notifier).getDriverId();
      if (driverId != null) {
        ref.read(jobProvider.notifier).ensureWebSocketConnection(driverId);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final jobState = ref.watch(jobProvider);
    final driverState = ref.watch(driverProvider);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.brandBlue,
        title: const Text('Entregas'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Disponibles'),
            Tab(text: 'Historial'),
          ],
          indicatorColor: AppColors.white,
          labelColor: AppColors.white,
          unselectedLabelColor: AppColors.white70,
        ),
        actions: [
          // Debug button - remove in production
          IconButton(
            icon: const Icon(Icons.bug_report),
            onPressed: () {
              final reverb = ReverbService();
              debugPrint('🔍 DIAGNOSTICS: ${reverb.getDiagnostics()}');
              debugPrint('🔍 isConnected: ${reverb.isConnected}');
              debugPrint('🔍 isConnecting: ${reverb.isConnecting}');

              // Force reconnect
              final driverId = ref.read(driverProvider.notifier).getDriverId();
              if (driverId != null) {
                ref
                    .read(jobProvider.notifier)
                    .forceReconnectWebSocket(driverId);
              }
            },
          ),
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
            child: _buildWebSocketIndicator(jobState),
          ),
        ],
      ),
    );
  }

  Widget _buildWebSocketIndicator(JobState jobState) {
    return GestureDetector(
      onTap: () {
        // Manual reconnect on tap
        final driverId = ref.read(driverProvider.notifier).getDriverId();
        if (driverId != null) {
          ref.read(jobProvider.notifier).forceReconnectWebSocket(driverId);
        }
      },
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
              jobState.isWebSocketConnected ? 'En Vivo' : 'Offline',
              style: GoogleFonts.inter(
                color: AppColors.white,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAvailableJobsTab(
    BuildContext context,
    WidgetRef ref,
    JobState jobState,
    DriverState driverState,
  ) {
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
          // Banner de entrega activa (si existe)
          if (jobState.activeJob != null) ...[
            _buildActiveJobBanner(context, ref, jobState.activeJob!),
            const SizedBox(height: 24),
            Text(
              'Nuevas Solicitudes',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.dark,
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Contenido principal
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

  Widget _buildActiveJobBanner(BuildContext context, WidgetRef ref, Job job) {
    Color statusColor;
    String statusText;
    IconData statusIcon;

    switch (job.status) {
      case JobStatus.onWayToPickup:
        statusColor = Colors.blue;
        statusText = 'En Camino al Recojo';
        statusIcon = Icons.navigation;
        break;
      case JobStatus.arrivedAtPickup:
        statusColor = Colors.orange;
        statusText = 'Llegado al Recojo';
        statusIcon = Icons.location_on;
        break;
      case JobStatus.cargoPickedUp:
        statusColor = Colors.purple;
        statusText = 'Carga Recogida';
        statusIcon = Icons.inventory_2;
        break;
      case JobStatus.enRouteToDelivery:
        statusColor = Colors.green;
        statusText = 'En Ruta a Entrega';
        statusIcon = Icons.local_shipping;
        break;
      default:
        statusColor = AppColors.brandBlue;
        statusText = 'Entrega Activa';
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
                            'ACTIVA AHORA',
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
                      'Continuar Entrega',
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
    if (driverState.status != DriverStatus.online) {
      return _buildOfflineState(context, ref);
    }

    if (jobState.isLoading && jobState.availableOffers.isEmpty) {
      return const SizedBox(
        height: 400,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (jobState.availableOffers.isEmpty) {
      return _buildEmptyRequests(context);
    }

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
              'Conéctate para Ver Trabajos',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.dark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Activa tu disponibilidad para recibir solicitudes de entrega',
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
                'Conectarse',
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
              'No Hay Trabajos Disponibles',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.dark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Desliza hacia abajo para actualizar',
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
                    'Sin Historial de Entregas',
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: AppColors.dark,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Desliza hacia abajo para actualizar',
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
                'Entrega #${job.id}',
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
                  isCompleted ? 'Completado' : 'Cancelado',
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
                DateFormat('dd MMM yyyy • HH:mm').format(job.createdAt),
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
