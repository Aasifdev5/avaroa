import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_config.dart';
import '../../core/enums/app_enums.dart';
import '../../data/models/job_model.dart';
import '../../providers/job_provider.dart';
import '../../widgets/common/custom_button.dart';
import 'pod_screen.dart';

class ActiveJobScreen extends ConsumerStatefulWidget {
  const ActiveJobScreen({super.key});

  @override
  ConsumerState<ActiveJobScreen> createState() => _ActiveJobScreenState();
}

class _ActiveJobScreenState extends ConsumerState<ActiveJobScreen> {
  bool _isLoading = false;

  // Delivery / Cargo / Package / Errand steps
  final List<Map<String, dynamic>> _deliverySteps = [
    {
      'title': 'En camino al recojo',
      'subtitle': 'Navega al punto de recojo',
      'icon': Icons.navigation,
      'action': 'Llegué al Recojo',
      'status': JobStatus.onWayToPickup,
      'nextStatus': JobStatus.arrivedAtPickup,
      'color': Colors.blue,
    },
    {
      'title': 'Llegado al recojo',
      'subtitle': 'Confirma cuando llegues',
      'icon': Icons.location_on,
      'action': 'Confirmar Recojo',
      'status': JobStatus.arrivedAtPickup,
      'nextStatus': JobStatus.cargoPickedUp,
      'color': Colors.orange,
    },
    {
      'title': 'Carga recogida',
      'subtitle': 'Dirígete a la entrega',
      'icon': Icons.inventory_2,
      'action': 'Iniciar Entrega',
      'status': JobStatus.cargoPickedUp,
      'nextStatus': JobStatus.enRouteToDelivery,
      'color': Colors.purple,
    },
    {
      'title': 'En ruta a entrega',
      'subtitle': 'Navega al destino',
      'icon': Icons.local_shipping,
      'action': 'Completar Entrega',
      'status': JobStatus.enRouteToDelivery,
      'nextStatus': JobStatus.delivered,
      'color': Colors.green,
    },
  ];

  // Taxi / Passenger / People steps (NO POD)
  final List<Map<String, dynamic>> _taxiSteps = [
    {
      'title': 'En camino al recojo',
      'subtitle': 'Navega al punto de recojo',
      'icon': Icons.navigation,
      'action': 'Llegué al Recojo',
      'status': JobStatus.onWayToPickup,
      'nextStatus': JobStatus.arrivedAtPickup,
      'color': Colors.blue,
    },
    {
      'title': 'Llegado al recojo',
      'subtitle': 'Confirma cuando llegues',
      'icon': Icons.location_on,
      'action': 'Iniciar Viaje',
      'status': JobStatus.arrivedAtPickup,
      'nextStatus': JobStatus.cargoPickedUp,
      'color': Colors.orange,
    },
    {
      'title': 'Pasajero a bordo',
      'subtitle': 'Dirígete al destino',
      'icon': Icons.person,
      'action': 'En Ruta',
      'status': JobStatus.cargoPickedUp,
      'nextStatus': JobStatus.enRouteToDelivery,
      'color': Colors.purple,
    },
    {
      'title': 'En ruta al destino',
      'subtitle': 'Navega al destino final',
      'icon': Icons.local_taxi,
      'action': 'Finalizar Viaje',
      'status': JobStatus.enRouteToDelivery,
      'nextStatus': JobStatus.delivered,
      'color': Colors.green,
    },
  ];

  List<Map<String, dynamic>> _getSteps(Job job) {
    final notifier = ref.read(jobProvider.notifier);
    final needsPod = notifier.requiresPod(job);
    return needsPod ? _deliverySteps : _taxiSteps;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncStepWithStatus();
    });
  }

  void _syncStepWithStatus() {
    final job = ref.read(jobProvider).activeJob;
    if (job != null) {
      final steps = _getSteps(job);
      final index = steps.indexWhere((s) => s['status'] == job.status);
      if (index != -1) {
        debugPrint('📍 Sincronizado paso $index para estado ${job.status}');
      }
    }
  }

  int _getCurrentStepIndex(JobStatus status, List<Map<String, dynamic>> steps) {
    switch (status) {
      case JobStatus.onWayToPickup:
        return 0;
      case JobStatus.arrivedAtPickup:
        return 1;
      case JobStatus.cargoPickedUp:
        return 2;
      case JobStatus.enRouteToDelivery:
        return 3;
      case JobStatus.delivered:
        return 4;
      default:
        return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final jobState = ref.watch(jobProvider);
    final job = jobState.activeJob;

    if (jobState.isLoading && job == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (job == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Entrega Activa'),
          backgroundColor: AppColors.brandBlue,
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline,
                  size: 64, color: AppColors.surface),
              const SizedBox(height: 16),
              Text('No tienes entregas activas',
                  style: GoogleFonts.inter(fontSize: 18)),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.brandBlue),
                child: const Text('Volver a Trabajos'),
              ),
            ],
          ),
        ),
      );
    }

    final steps = _getSteps(job);
    final currentStep = _getCurrentStepIndex(job.status, steps);
    final isLastStep = currentStep >= steps.length - 1;
    final needsPod = ref.read(jobProvider.notifier).requiresPod(job);

    return WillPopScope(
      onWillPop: _onWillPop,
      child: Scaffold(
        body: CustomScrollView(
          slivers: [
            SliverAppBar(
              expandedHeight: 200,
              floating: false,
              pinned: true,
              backgroundColor: AppColors.brandBlue,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => _showExitDialog(),
              ),
              flexibleSpace: FlexibleSpaceBar(
                title: Text(
                  needsPod ? 'Entrega Activa' : 'Viaje Activo',
                  style: GoogleFonts.inter(
                      fontWeight: FontWeight.bold, fontSize: 18),
                ),
                background: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [AppColors.brandBlue, AppColors.brandDarkBlue],
                    ),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(height: 40),
                        Icon(
                          needsPod ? Icons.local_shipping : Icons.local_taxi,
                          size: 48,
                          color: AppColors.white,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '#${job.id}',
                          style: GoogleFonts.inter(
                            color: AppColors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        _buildServiceTypeChip(job),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildProgressSteps(job, currentStep, steps),
                    const SizedBox(height: 24),
                    _buildCustomerCard(job),
                    const SizedBox(height: 24),
                    _buildLocationCard(
                      needsPod ? 'Punto de Recojo' : 'Punto de Recojo',
                      job.pickupAddress,
                      Icons.location_on,
                      AppColors.brandBlue,
                      job.pickupLat,
                      job.pickupLng,
                    ),
                    const SizedBox(height: 16),
                    _buildLocationCard(
                      needsPod ? 'Punto de Entrega' : 'Destino',
                      job.deliveryAddress,
                      Icons.flag,
                      AppColors.success,
                      job.deliveryLat,
                      job.deliveryLng,
                    ),
                    const SizedBox(height: 24),
                    if (needsPod)
                      _buildCargoDetails(job)
                    else
                      _buildTripDetails(job),
                    const SizedBox(height: 100),
                  ],
                ),
              ),
            ),
          ],
        ),
        bottomSheet: _buildBottomActionSheet(
            job, currentStep, isLastStep, needsPod, steps),
      ),
    );
  }

  Widget _buildServiceTypeChip(Job job) {
    final serviceType = job.serviceType ?? 'Desconocido';
    final isTaxi = !ref.read(jobProvider.notifier).requiresPod(job);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.white.withOpacity(0.2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '${job.vehicleType.displayName} • ${job.serviceTypeDisplayName}',
        style: GoogleFonts.inter(
          color: AppColors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Future<bool> _onWillPop() async {
    final shouldPop = await _showExitDialog();
    return shouldPop ?? false;
  }

  Future<bool?> _showExitDialog() {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('¿Abandonar?',
            style: GoogleFonts.inter(fontWeight: FontWeight.bold)),
        content: Text(
          'Tienes un viaje en progreso. Puedes volver a la pantalla de trabajos.',
          style: GoogleFonts.inter(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Salir',
                style: GoogleFonts.inter(color: AppColors.surface)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, false),
            style:
                ElevatedButton.styleFrom(backgroundColor: AppColors.brandBlue),
            child: Text('Quedarme',
                style: GoogleFonts.inter(color: AppColors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressSteps(
      Job job, int currentStep, List<Map<String, dynamic>> steps) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.brandBlue.withOpacity(0.1),
            blurRadius: 20,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: List.generate(
              steps.length,
              (index) => Expanded(
                child: Container(
                  height: 4,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: index <= currentStep
                        ? AppColors.brandBlue
                        : AppColors.light,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: (currentStep < steps.length
                          ? steps[currentStep]['color']
                          : AppColors.brandBlue)
                      .withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  currentStep < steps.length
                      ? steps[currentStep]['icon']
                      : Icons.check_circle,
                  color: currentStep < steps.length
                      ? steps[currentStep]['color']
                      : AppColors.success,
                  size: 32,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Estado Actual',
                      style: GoogleFonts.inter(
                          color: AppColors.surface, fontSize: 12),
                    ),
                    Text(
                      currentStep < steps.length
                          ? steps[currentStep]['title']
                          : (ref.read(jobProvider.notifier).requiresPod(job)
                              ? 'Entrega Completada'
                              : 'Viaje Completado'),
                      style: GoogleFonts.inter(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.dark),
                    ),
                    Text(
                      currentStep < steps.length
                          ? steps[currentStep]['subtitle']
                          : 'Listo para el siguiente',
                      style: GoogleFonts.inter(
                          color: AppColors.surface, fontSize: 14),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCustomerCard(Job job) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Datos del Cliente',
              style:
                  GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 16)),
          const SizedBox(height: 16),
          Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: AppColors.brandBlue.withOpacity(0.1),
                child: Text(
                  job.customerName.isNotEmpty ? job.customerName[0] : 'C',
                  style: GoogleFonts.inter(
                      color: AppColors.brandBlue,
                      fontWeight: FontWeight.bold,
                      fontSize: 20),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(job.customerName,
                        style: GoogleFonts.inter(
                            fontWeight: FontWeight.w600, fontSize: 16)),
                    Text(job.customerPhone,
                        style: GoogleFonts.inter(color: AppColors.surface)),
                  ],
                ),
              ),
              Row(
                children: [
                  _buildActionButton(Icons.phone, AppColors.success,
                      () => _makePhoneCall(job.customerPhone)),
                  const SizedBox(width: 8),
                  _buildActionButton(Icons.message, AppColors.brandBlue,
                      () => _openWhatsApp(job.customerPhone)),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton(IconData icon, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: color, size: 20),
      ),
    );
  }

  Widget _buildLocationCard(
    String title,
    String address,
    IconData icon,
    Color color,
    double lat,
    double lng,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color),
              const SizedBox(width: 8),
              Text(title,
                  style: GoogleFonts.inter(
                      fontWeight: FontWeight.w600, color: color)),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            address,
            style: GoogleFonts.inter(
                fontSize: 16, color: AppColors.dark, height: 1.4),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _openNavigation(lat, lng, address),
              icon: const Icon(Icons.navigation_outlined, size: 18),
              label: const Text('Abrir en Mapas'),
              style: OutlinedButton.styleFrom(
                foregroundColor: color,
                side: BorderSide(color: color),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCargoDetails(Job job) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Detalles de la Carga',
              style:
                  GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 16)),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildDetailItem(Icons.scale,
                  '${job.weight?.toStringAsFixed(1) ?? '--'} kg', 'Peso'),
              _buildDetailItem(Icons.local_shipping,
                  job.vehicleType.displayName, 'Vehículo'),
              _buildDetailItem(
                  Icons.attach_money,
                  '${job.fareTotal?.toStringAsFixed(2) ?? '--'} ${AppConfig.currency}',
                  'Tarifa Est.'),
            ],
          ),
          if (job.cargoType != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: AppColors.light,
                  borderRadius: BorderRadius.circular(12)),
              child: Row(
                children: [
                  Icon(Icons.inventory_2_outlined,
                      color: AppColors.brandBlue, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Text(job.cargoType!,
                          style: GoogleFonts.inter(
                              color: AppColors.dark, fontSize: 14))),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTripDetails(Job job) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Detalles del Viaje',
              style:
                  GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 16)),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildDetailItem(
                  Icons.local_taxi, job.vehicleType.displayName, 'Vehículo'),
              _buildDetailItem(
                  Icons.person, job.serviceType.name, 'Servicio'), // FIXED HERE
              _buildDetailItem(
                  Icons.attach_money,
                  '${job.fareTotal?.toStringAsFixed(2) ?? '--'} ${AppConfig.currency}',
                  'Tarifa'),
            ],
          ),
          if (job.distance != null && job.distance! > 0) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: AppColors.light,
                  borderRadius: BorderRadius.circular(12)),
              child: Row(
                children: [
                  Icon(Icons.route, color: AppColors.brandBlue, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Text(
                          'Distancia: ${job.distance?.toStringAsFixed(1)} km',
                          style: GoogleFonts.inter(
                              color: AppColors.dark, fontSize: 14))),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDetailItem(IconData icon, String value, String label) {
    return Column(
      children: [
        Icon(icon, color: AppColors.brandBlue, size: 24),
        const SizedBox(height: 8),
        Text(value,
            style:
                GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 16)),
        Text(label,
            style: GoogleFonts.inter(color: AppColors.surface, fontSize: 12)),
      ],
    );
  }

  Widget _buildBottomActionSheet(
    Job job,
    int currentStep,
    bool isLastStep,
    bool needsPod,
    List<Map<String, dynamic>> steps,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 20,
              offset: const Offset(0, -5))
        ],
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isLastStep && !needsPod)
              CustomButton(
                text: 'Finalizar Viaje',
                onPressed: _isLoading ? null : () => _handleSimpleCompletion(),
                color: AppColors.success,
                isLoading: _isLoading,
              )
            else
              CustomButton(
                text: isLastStep
                    ? (needsPod ? 'Completar Entrega' : 'Finalizar Viaje')
                    : steps[currentStep]['action'],
                onPressed: _isLoading
                    ? null
                    : () => _handleNextStep(currentStep, steps),
                color: isLastStep ? AppColors.success : AppColors.brandBlue,
                isLoading: _isLoading,
              ),
            const SizedBox(height: 12),
            if (currentStep < 2)
              CustomButton(
                text: needsPod ? 'Cancelar Entrega' : 'Cancelar Viaje',
                onPressed: _showCancelDialog,
                isOutlined: true,
                color: AppColors.danger,
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleNextStep(
      int currentStep, List<Map<String, dynamic>> steps) async {
    if (currentStep < steps.length - 1) {
      final nextStatus = steps[currentStep]['nextStatus'] as JobStatus;
      setState(() => _isLoading = true);
      try {
        await ref.read(jobProvider.notifier).updateJobStatus(nextStatus);
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Error: $e'), backgroundColor: AppColors.danger),
        );
      } finally {
        setState(() => _isLoading = false);
      }
    } else {
      final job = ref.read(jobProvider).activeJob;
      if (job == null) return;
      final needsPod = ref.read(jobProvider.notifier).requiresPod(job);
      if (needsPod) {
        _showCompletionDialog();
      } else {
        _handleSimpleCompletion();
      }
    }
  }

  Future<void> _handleSimpleCompletion() async {
    setState(() => _isLoading = true);
    try {
      final job = ref.read(jobProvider).activeJob;
      if (job == null) return;

      await ref.read(jobProvider.notifier).completeTripSimple(
            tripId: int.parse(job.id),
          );

      if (mounted) {
        _showSimpleCompletionSuccess();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al finalizar: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showSimpleCompletionSuccess() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle, color: AppColors.success, size: 64),
            const SizedBox(height: 16),
            Text(
              '¡Viaje Completado!',
              style:
                  GoogleFonts.inter(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'El viaje ha finalizado exitosamente.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(color: AppColors.surface),
            ),
          ],
        ),
        actions: [
          CustomButton(
            text: 'Continuar',
            onPressed: () {
              Navigator.pop(context);
              Navigator.pushNamedAndRemoveUntil(
                  context, '/jobs', (route) => false);
            },
          ),
        ],
      ),
    );
  }

  void _showCompletionDialog() {
    final job = ref.read(jobProvider).activeJob;
    if (job == null) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: false,
      enableDrag: false,
      builder: (context) => PodScreen(tripId: int.parse(job.id)),
    );
  }

  void _showCancelDialog() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          '¿Cancelar?',
          style: GoogleFonts.inter(fontWeight: FontWeight.bold),
        ),
        content: Text(
          '¿Estás seguro de cancelar? Esto puede afectar tu tasa de completado.',
          style: GoogleFonts.inter(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              'No, Mantener',
              style: GoogleFonts.inter(color: AppColors.brandBlue),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(dialogContext);

              if (!mounted) return;

              final messenger = ScaffoldMessenger.of(context);

              setState(() => _isLoading = true);

              try {
                await ref
                    .read(jobProvider.notifier)
                    .cancelJob('Conductor canceló');

                if (!mounted) return;

                messenger.showSnackBar(
                  const SnackBar(
                    content: Text('Cancelado correctamente'),
                    backgroundColor: AppColors.success,
                  ),
                );

                Navigator.pop(context);
              } catch (e) {
                if (!mounted) return;

                setState(() => _isLoading = false);

                messenger.showSnackBar(
                  SnackBar(
                    content: Text('Error al cancelar: $e'),
                    backgroundColor: AppColors.danger,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
            ),
            child: Text(
              'Sí, Cancelar',
              style: GoogleFonts.inter(color: AppColors.white),
            ),
          ),
        ],
      ),
    );
  }

  void _openNavigation(double lat, double lng, String address) {
    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Abrir Navegación',
              style:
                  GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            ListTile(
              leading: const Icon(Icons.map, color: Colors.blue),
              title: Text('Google Maps',
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
              subtitle:
                  Text(address, maxLines: 1, overflow: TextOverflow.ellipsis),
              onTap: () {
                Navigator.pop(context);
                _openGoogleMaps(lat, lng);
              },
            ),
            const Divider(),
            ListTile(
              leading: Icon(Icons.navigation, color: Colors.blue.shade700),
              title: Text('Waze',
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
              subtitle:
                  Text(address, maxLines: 1, overflow: TextOverflow.ellipsis),
              onTap: () {
                Navigator.pop(context);
                _openWaze(lat, lng);
              },
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cerrar',
                  style: GoogleFonts.inter(color: AppColors.surface)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openGoogleMaps(double lat, double lng) async {
    final urls = [
      'google.navigation:q=$lat,$lng',
      'comgooglemaps://?daddr=$lat,$lng&directionsmode=driving',
      'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=driving',
    ];

    for (final url in urls) {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        final result =
            await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (result) return;
      }
    }
    _showMapError('Google Maps');
  }

  Future<void> _openWaze(double lat, double lng) async {
    final urls = [
      'waze://?ll=$lat,$lng&navigate=yes',
      'https://waze.com/ul?ll=$lat,$lng&navigate=yes',
    ];

    for (final url in urls) {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        final result =
            await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (result) return;
      }
    }
    _showMapError('Waze');
  }

  Future<void> _makePhoneCall(String phoneNumber) async {
    if (phoneNumber.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No hay número telefónico disponible')),
      );
      return;
    }

    final uri = Uri(scheme: 'tel', path: phoneNumber);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo abrir el marcador')),
      );
    }
  }

  Future<void> _openWhatsApp(String phoneNumber) async {
    if (phoneNumber.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No hay número telefónico disponible')),
      );
      return;
    }

    final cleanNumber = phoneNumber.replaceAll(RegExp(r'[^\d]'), '');

    final urls = [
      'whatsapp://send?phone=$cleanNumber',
      'https://wa.me/$cleanNumber',
    ];

    for (final url in urls) {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        final result =
            await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (result) return;
      }
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('No se pudo abrir WhatsApp. ¿Está instalado?')),
    );
  }

  void _showMapError(String appName) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('No se pudo abrir $appName. ¿Está instalado?'),
        backgroundColor: AppColors.danger,
        action: SnackBarAction(
          label: 'Instalar',
          textColor: AppColors.white,
          onPressed: () {
            launchUrl(
                Uri.parse('market://details?id=com.google.android.apps.maps'));
          },
        ),
      ),
    );
  }
}
