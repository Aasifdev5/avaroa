// lib/widgets/custom/job_request_card.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_config.dart';
import '../../data/models/job_model.dart';
import '../../providers/job_provider.dart';
import '../../providers/wallet_provider.dart';
import '../../screens/jobs/active_job_screen.dart';

class JobRequestCard extends ConsumerStatefulWidget {
  final JobOffer offer;

  const JobRequestCard({super.key, required this.offer});

  @override
  ConsumerState<JobRequestCard> createState() => _JobRequestCardState();
}

class _JobRequestCardState extends ConsumerState<JobRequestCard> {
  late Timer _timer;
  int timeLeftSeconds = 0;
  bool isExpired = false;

  @override
  void initState() {
    super.initState();
    _calculateTimeLeft();
    // Update every second for real-time countdown
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _calculateTimeLeft();
        });
      }
    });
  }

  void _calculateTimeLeft() {
    final now = DateTime.now();
    final difference = widget.offer.expiresAt.difference(now);
    timeLeftSeconds = difference.inSeconds;
    isExpired = timeLeftSeconds <= 0;

    // Stop timer when expired to save resources
    if (isExpired && _timer.isActive) {
      _timer.cancel();
    }
  }

  String _formatDuration(int seconds) {
    if (seconds <= 0) return 'Expirado';

    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final secs = seconds % 60;

    if (hours > 0) {
      return 'Expira en ${hours}h ${minutes}m ${secs}s';
    } else if (minutes > 0) {
      return 'Expira en ${minutes}m ${secs}s';
    } else {
      return 'Expira en ${secs}s';
    }
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // COMMENTED OUT: Wallet balance check for testing
    final canAccept = true;
    final estimatedCommission = 0;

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
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isExpired ? 'Expirado' : 'Nueva Solicitud de Envío',
                      style: GoogleFonts.inter(
                        color: AppColors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    // REAL-TIME COUNTDOWN
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child: Text(
                        isExpired
                            ? 'Ya no disponible'
                            : _formatDuration(timeLeftSeconds),
                        key: ValueKey(
                            timeLeftSeconds), // Forces animation on change
                        style: GoogleFonts.inter(
                          color: AppColors.white.withOpacity(0.9),
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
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
                    '${widget.offer.formattedEstimatedFare ?? '0.00'} ${AppConfig.currency}',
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
                _buildLocationRow(
                  Icons.location_on,
                  'Recogida',
                  widget.offer.pickupAddress,
                  AppColors.brandBlue,
                ),
                const SizedBox(height: 12),
                _buildLocationRow(
                  Icons.flag,
                  'Entrega',
                  widget.offer.deliveryAddress,
                  AppColors.success,
                ),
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
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: isExpired
                            ? null
                            : () {
                                ref
                                    .read(jobProvider.notifier)
                                    .rejectJob(widget.offer.id);
                              },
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
                            color: isExpired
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
                        onPressed: (isExpired || !canAccept)
                            ? null
                            : () {
                                ref
                                    .read(jobProvider.notifier)
                                    .acceptJob(widget.offer.id);
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const ActiveJobScreen(),
                                  ),
                                );
                              },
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
                        child: Text(
                          'Aceptar',
                          style: GoogleFonts.inter(fontWeight: FontWeight.w600),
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

  Widget _buildLocationRow(
    IconData icon,
    String label,
    String address,
    Color color,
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
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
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
