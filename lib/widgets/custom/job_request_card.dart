// lib/widgets/custom/job_request_card.dart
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

class JobRequestCard extends ConsumerWidget {
  final JobOffer offer;

  const JobRequestCard({super.key, required this.offer});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timeLeft = offer.expiresAt.difference(DateTime.now()).inSeconds;
    final isExpired = timeLeft <= 0;

    final walletNotifier = ref.read(walletProvider.notifier);
    final canAccept = walletNotifier.canAcceptJob(offer.estimatedDuration);
    final estimatedCommission = walletNotifier.getEstimatedCommission(
      offer.estimatedDuration,
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.brandBlue.withOpacity(0.1), // UPDATED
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
                    : [AppColors.brandBlue, AppColors.brandDarkBlue], // UPDATED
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
                      isExpired ? 'Expired' : 'New Job Request',
                      style: GoogleFonts.inter(
                        color: AppColors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      isExpired
                          ? 'No longer available'
                          : 'Expires in ${timeLeft}s',
                      style: GoogleFonts.inter(
                        color: AppColors.white.withOpacity(0.8),
                        fontSize: 12,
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
                  // FIXED: Use formattedEstimatedFare getter
                  child: Text(
                    '${offer.formattedEstimatedFare} ${AppConfig.currency}',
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
                  'Pickup',
                  offer.pickupAddress,
                  AppColors.brandBlue, // UPDATED
                ),
                const SizedBox(height: 12),
                _buildLocationRow(
                  Icons.flag,
                  'Delivery',
                  offer.deliveryAddress,
                  AppColors.success,
                ),
                const Divider(height: 32),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildInfoItem(
                      Icons.local_shipping,
                      offer.vehicleType.name,
                      'Vehicle',
                    ),
                    _buildInfoItem(
                      Icons.scale,
                      '${offer.weight?.toStringAsFixed(1) ?? '--'}kg',
                      'Weight',
                    ),
                    _buildInfoItem(
                      Icons.access_time,
                      '${offer.estimatedDuration} min',
                      'Est. Time',
                    ),
                  ],
                ),
                if (!canAccept && !isExpired) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.danger.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.warning, color: AppColors.danger, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Necesitas ${estimatedCommission} ${AppConfig.currency} de comisión',
                            style: GoogleFonts.inter(
                              color: AppColors.danger,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: isExpired
                            ? null
                            : () {
                                ref.read(jobProvider.notifier).rejectJob(offer
                                    .id); // FIX: Changed from offer to offer.id
                              },
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          side: const BorderSide(color: AppColors.danger),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          'Decline',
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
                                ref.read(jobProvider.notifier).acceptJob(offer
                                    .id); // FIX: Changed from offer to offer.id
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const ActiveJobScreen(),
                                  ),
                                );
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.brandBlue, // UPDATED
                          foregroundColor: AppColors.white,
                          disabledBackgroundColor: AppColors.light,
                          disabledForegroundColor: AppColors.surface,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          canAccept ? 'Accept' : 'Insufficient Balance',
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
        Icon(icon, color: AppColors.brandBlue, size: 20), // UPDATED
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
