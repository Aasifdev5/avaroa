import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_config.dart';
import '../../data/models/job_model.dart';
import '../../providers/job_provider.dart';
import '../../core/enums/app_enums.dart';
import '../../screens/jobs/active_job_screen.dart';

class JobRequestCard extends ConsumerStatefulWidget {
  final JobOffer offer;

  const JobRequestCard({super.key, required this.offer});

  @override
  ConsumerState<JobRequestCard> createState() => _JobRequestCardState();
}

class _JobRequestCardState extends ConsumerState<JobRequestCard> {
  Timer? _timer; // ← FIX: nullable instead of late
  int timeLeftSeconds = 0;
  bool isExpired = false;
  bool _isAccepting = false;

  @override
  void initState() {
    super.initState();
    _calculateTimeLeft();

    // Only start the timer if the offer hasn't already expired
    if (!isExpired) {
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (mounted) {
          setState(() => _calculateTimeLeft());
        }
      });
    }
  }

  void _calculateTimeLeft() {
    final now = DateTime.now();
    final difference = widget.offer.expiresAt.difference(now);
    timeLeftSeconds = difference.inSeconds;

    if (timeLeftSeconds <= 0) {
      timeLeftSeconds = 0;
      isExpired = true;
      _timer?.cancel(); // ← FIX: null-aware cancel
      _timer = null;
    } else {
      isExpired = false;
    }
  }

  String _formatDuration(int seconds) {
    if (seconds <= 0) return 'Expirado';
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final secs = seconds % 60;
    if (hours > 0) {
      return '${hours}h ${minutes}m ${secs}s';
    } else if (minutes > 0) {
      return '${minutes}m ${secs}s';
    } else {
      return '${secs}s';
    }
  }

  @override
  void dispose() {
    _timer?.cancel(); // ← FIX: null-aware cancel
    super.dispose();
  }

  // ==================== MAP NAVIGATION METHODS ====================

  Future<void> _openNavigation(
      double lat, double lng, String address, String type) async {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Abrir Navegación - $type',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              address,
              style: GoogleFonts.inter(
                color: AppColors.surface,
                fontSize: 14,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            Divider(color: Colors.grey.shade200),

            // Google Maps Option
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.map, color: Colors.blue, size: 24),
              ),
              title: Text(
                'Google Maps',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                'Abrir en Google Maps',
                style:
                    GoogleFonts.inter(fontSize: 12, color: AppColors.surface),
              ),
              onTap: () {
                Navigator.pop(context);
                _openGoogleMaps(lat, lng);
              },
            ),

            // Waze Option
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.blue.shade700.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.navigation,
                    color: Colors.blue.shade700, size: 24),
              ),
              title: Text(
                'Waze',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                'Abrir en Waze',
                style:
                    GoogleFonts.inter(fontSize: 12, color: AppColors.surface),
              ),
              onTap: () {
                Navigator.pop(context);
                _openWaze(lat, lng);
              },
            ),

            // Apple Maps (iOS only)
            if (Theme.of(context).platform == TargetPlatform.iOS)
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.grey.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.map, color: Colors.grey, size: 24),
                ),
                title: Text(
                  'Apple Maps',
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  'Abrir en Apple Maps',
                  style:
                      GoogleFonts.inter(fontSize: 12, color: AppColors.surface),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _openAppleMaps(lat, lng);
                },
              ),

            const SizedBox(height: 10),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Cancelar',
                style: GoogleFonts.inter(color: AppColors.surface),
              ),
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

  Future<void> _openAppleMaps(double lat, double lng) async {
    final url = 'https://maps.apple.com/?daddr=$lat,$lng&dirflg=d';
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      _showMapError('Apple Maps');
    }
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

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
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
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isExpired
                    ? [AppColors.surface, AppColors.surface.withOpacity(0.8)]
                    : [AppColors.brandBlue, AppColors.brandDarkBlue],
              ),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(20),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isExpired ? 'Expirado' : 'Nueva Solicitud de Entrega',
                        style: GoogleFonts.inter(
                          color: AppColors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        child: Text(
                          isExpired
                              ? 'Ya no disponible'
                              : _formatDuration(timeLeftSeconds),
                          key: ValueKey(timeLeftSeconds),
                          style: GoogleFonts.inter(
                            color: AppColors.white.withOpacity(0.9),
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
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
                    '${widget.offer.formattedEstimatedFare} ${AppConfig.currency}',
                    style: GoogleFonts.inter(
                      color: AppColors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                // Pickup Location with Map Button
                _buildLocationRowWithMap(
                  Icons.location_on,
                  'Recojo',
                  widget.offer.pickupAddress,
                  AppColors.brandBlue,
                  widget.offer.pickupLat,
                  widget.offer.pickupLng,
                ),
                const SizedBox(height: 12),

                // Delivery Location with Map Button
                _buildLocationRowWithMap(
                  Icons.flag,
                  'Entrega',
                  widget.offer.deliveryAddress,
                  AppColors.success,
                  widget.offer.deliveryLat,
                  widget.offer.deliveryLng,
                ),

                // Fare breakdown section
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.success.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(12),
                    border:
                        Border.all(color: AppColors.success.withOpacity(0.2)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Tarifa Estimada:',
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w600,
                          color: AppColors.dark,
                        ),
                      ),
                      Text(
                        '${widget.offer.formattedEstimatedFare} ${AppConfig.currency}',
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                          color: AppColors.success,
                        ),
                      ),
                    ],
                  ),
                ),

                // Distance info if available
                if (widget.offer.distance != null &&
                    widget.offer.distance! > 0) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.light,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.route,
                                color: AppColors.brandBlue, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              'Distancia:',
                              style: GoogleFonts.inter(
                                fontWeight: FontWeight.w600,
                                color: AppColors.dark,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          widget.offer.formattedDistance,
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.w500,
                            color: AppColors.brandBlue,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // Customer Note Section
                if (widget.offer.customerNote != null &&
                    widget.offer.customerNote!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.light,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: AppColors.brandBlue.withOpacity(0.2)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.message_outlined,
                            color: AppColors.brandBlue, size: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Nota del Cliente',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.brandBlue,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                widget.offer.customerNote!,
                                style: GoogleFonts.inter(fontSize: 14),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const Divider(height: 32),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildInfoItem(
                      Icons.local_shipping,
                      widget.offer.vehicleType.name,
                      'Vehículo',
                    ),
                    _buildInfoItem(
                      Icons.scale,
                      '${widget.offer.weight?.toStringAsFixed(1) ?? '--'}kg',
                      'Peso',
                    ),
                    _buildInfoItem(
                      Icons.access_time,
                      '${widget.offer.estimatedDuration} min',
                      'Tiempo Est.',
                    ),
                    if (widget.offer.serviceType == ServiceType.taxi &&
                        widget.offer.numPassengers != null)
                      _buildInfoItem(
                        Icons.people,
                        widget.offer.passengerCountDisplay,
                        'Pasajeros',
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: (isExpired || _isAccepting)
                            ? null
                            : () => _rejectJob(),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          side: const BorderSide(color: AppColors.danger),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          'Rechazar',
                          style: GoogleFonts.inter(
                            color: (isExpired || _isAccepting)
                                ? AppColors.surface
                                : AppColors.danger,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: (isExpired || _isAccepting)
                            ? null
                            : () => _acceptJob(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.brandBlue,
                          foregroundColor: AppColors.white,
                          disabledBackgroundColor: AppColors.light,
                          disabledForegroundColor: AppColors.surface,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: _isAccepting
                            ? SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                      AppColors.white),
                                ),
                              )
                            : Text(
                                'Aceptar',
                                style: GoogleFonts.inter(
                                    fontWeight: FontWeight.w600),
                              ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn().slideX();
  }

  Widget _buildLocationRowWithMap(
    IconData icon,
    String label,
    String address,
    Color color,
    double lat,
    double lng,
  ) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: AppColors.surface,
                ),
              ),
              Text(
                address,
                style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        // Map Button
        if (lat != 0 && lng != 0)
          GestureDetector(
            onTap: () => _openNavigation(lat, lng, address, label),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.map_outlined,
                color: color,
                size: 20,
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _acceptJob() async {
    if (_isAccepting) return;

    setState(() => _isAccepting = true);

    try {
      await ref.read(jobProvider.notifier).acceptJob(widget.offer.id);
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const ActiveJobScreen(),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al aceptar: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isAccepting = false);
      }
    }
  }

  Future<void> _rejectJob() async {
    if (_isAccepting) return;

    try {
      await ref.read(jobProvider.notifier).rejectJob(widget.offer.id);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al rechazar: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  Widget _buildInfoItem(IconData icon, String value, String label) {
    return Column(
      children: [
        Icon(icon, color: AppColors.brandBlue, size: 20),
        const SizedBox(height: 4),
        Text(
          value,
          style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 14),
        ),
        Text(
          label,
          style: GoogleFonts.inter(fontSize: 12, color: AppColors.surface),
        ),
      ],
    );
  }
}
