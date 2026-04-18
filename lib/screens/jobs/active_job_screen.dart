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

  final List<Map<String, dynamic>> _steps = [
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
      final index = _steps.indexWhere((s) => s['status'] == job.status);
      if (index != -1) {
        debugPrint('📍 Sincronizado paso $index para estado ${job.status}');
      }
    }
  }

  int _getCurrentStepIndex(JobStatus status) {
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

    final currentStep = _getCurrentStepIndex(job.status);
    final isLastStep = currentStep >= _steps.length - 1;

    return WillPopScope(
      onWillPop: _onWillPop,
      child: Scaffold(
        body: CustomScrollView(
          slivers: [
            SliverAppBar(
              expandedHeight: 180,
              floating: false,
              pinned: true,
              backgroundColor: AppColors.brandBlue,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => _showExitDialog(),
              ),
              flexibleSpace: FlexibleSpaceBar(
                title: Text(
                  'Entrega Activa',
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
                        const Icon(Icons.local_shipping,
                            size: 48, color: AppColors.white),
                        const SizedBox(height: 8),
                        Text(
                          '#${job.id}',
                          style: GoogleFonts.inter(
                            color: AppColors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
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
                    _buildProgressSteps(job, currentStep),
                    const SizedBox(height: 24),
                    _buildCustomerCard(job),
                    const SizedBox(height: 24),
                    _buildLocationCard(
                      'Punto de Recojo',
                      job.pickupAddress,
                      Icons.location_on,
                      AppColors.brandBlue,
                      job.pickupLat,
                      job.pickupLng,
                    ),
                    const SizedBox(height: 16),
                    _buildLocationCard(
                      'Punto de Entrega',
                      job.deliveryAddress,
                      Icons.flag,
                      AppColors.success,
                      job.deliveryLat,
                      job.deliveryLng,
                    ),
                    const SizedBox(height: 24),
                    _buildCargoDetails(job),
                    const SizedBox(height: 100),
                  ],
                ),
              ),
            ),
          ],
        ),
        bottomSheet: _buildBottomActionSheet(job, currentStep, isLastStep),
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
        title: Text('¿Abandonar Entrega?',
            style: GoogleFonts.inter(fontWeight: FontWeight.bold)),
        content: Text(
          'Tienes una entrega en progreso. Puedes volver a la pantalla de entregas.',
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

  Widget _buildProgressSteps(Job job, int currentStep) {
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
              _steps.length,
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
                  color: (currentStep < _steps.length
                          ? _steps[currentStep]['color']
                          : AppColors.brandBlue)
                      .withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  currentStep < _steps.length
                      ? _steps[currentStep]['icon']
                      : Icons.check_circle,
                  color: currentStep < _steps.length
                      ? _steps[currentStep]['color']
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
                      currentStep < _steps.length
                          ? _steps[currentStep]['title']
                          : 'Entrega Completada',
                      style: GoogleFonts.inter(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.dark),
                    ),
                    Text(
                      currentStep < _steps.length
                          ? _steps[currentStep]['subtitle']
                          : 'Listo para la siguiente entrega',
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

  Widget _buildBottomActionSheet(Job job, int currentStep, bool isLastStep) {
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
            CustomButton(
              text: isLastStep
                  ? 'Completar Entrega'
                  : _steps[currentStep]['action'],
              onPressed: _isLoading ? null : () => _handleNextStep(currentStep),
              color: isLastStep ? AppColors.success : AppColors.brandBlue,
              isLoading: _isLoading,
            ),
            const SizedBox(height: 12),
            if (currentStep < 2)
              CustomButton(
                text: 'Cancelar Entrega',
                onPressed: _showCancelDialog,
                isOutlined: true,
                color: AppColors.danger,
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleNextStep(int currentStep) async {
    if (currentStep < _steps.length - 1) {
      final nextStatus = _steps[currentStep]['nextStatus'] as JobStatus;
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
      _showCompletionDialog();
    }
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
          '¿Cancelar Entrega?',
          style: GoogleFonts.inter(fontWeight: FontWeight.bold),
        ),
        content: Text(
          '¿Estás seguro de cancelar esta entrega? Esto puede afectar tu tasa de completado.',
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
                    content: Text('Entrega cancelada correctamente'),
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
