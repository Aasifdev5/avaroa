// lib/screens/jobs/active_job_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_config.dart';
import '../../data/models/job_model.dart';
import '../../providers/job_provider.dart';
import '../../core/enums/app_enums.dart';
import '../../widgets/common/custom_button.dart';
import '../jobs/pod_screen.dart';

class ActiveJobScreen extends ConsumerStatefulWidget {
  const ActiveJobScreen({super.key});

  @override
  ConsumerState<ActiveJobScreen> createState() => _ActiveJobScreenState();
}

class _ActiveJobScreenState extends ConsumerState<ActiveJobScreen> {
  int _currentStep = 0;

  final List<Map<String, dynamic>> _steps = [
    {
      'title': 'On the way to pickup',
      'icon': Icons.navigation,
      'action': 'Navigate to Pickup',
      'status': JobStatus.onWayToPickup,
    },
    {
      'title': 'Arrived at pickup',
      'icon': Icons.location_on,
      'action': 'Confirm Arrival',
      'status': JobStatus.arrivedAtPickup,
    },
    {
      'title': 'Cargo picked up',
      'icon': Icons.inventory_2,
      'action': 'Confirm Pickup',
      'status': JobStatus.cargoPickedUp,
    },
    {
      'title': 'En route to delivery',
      'icon': Icons.local_shipping,
      'action': 'Navigate to Delivery',
      'status': JobStatus.enRouteToDelivery,
    },
    {
      'title': 'Delivered',
      'icon': Icons.check_circle,
      'action': 'Complete Delivery',
      'status': JobStatus.delivered,
    },
  ];

  void _nextStep() {
    if (_currentStep < _steps.length - 1) {
      setState(() {
        _currentStep++;
      });
      ref
          .read(jobProvider.notifier)
          .updateJobStatus(_steps[_currentStep]['status']);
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
      builder: (context) => PodScreen(
          tripId: int.parse(job.id)), // FIX: Added required tripId parameter
    );
  }

  @override
  Widget build(BuildContext context) {
    final jobState = ref.watch(jobProvider);
    final job = jobState.activeJob;

    if (job == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 200,
            floating: false,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              title: Text(
                'Active Delivery',
                style: GoogleFonts.inter(fontWeight: FontWeight.bold),
              ),
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      AppColors.brandBlue,
                      AppColors.brandDarkBlue
                    ], // UPDATED
                  ),
                ),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.local_shipping,
                        size: 64,
                        color: AppColors.white,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        job.id,
                        style: GoogleFonts.inter(
                          color: AppColors.white,
                          fontSize: 24,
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
                  _buildProgressSteps(),
                  const SizedBox(height: 24),
                  _buildCustomerCard(job),
                  const SizedBox(height: 24),
                  _buildLocationCard(
                    'Pickup Location',
                    job.pickupAddress,
                    Icons.location_on,
                    AppColors.brandBlue, // UPDATED
                    () => _openNavigation(job.pickupAddress),
                  ),
                  const SizedBox(height: 16),
                  _buildLocationCard(
                    'Delivery Location',
                    job.deliveryAddress,
                    Icons.flag,
                    AppColors.success,
                    () => _openNavigation(job.deliveryAddress),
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
      bottomSheet: _buildBottomActionSheet(),
    );
  }

  Widget _buildProgressSteps() {
    return Container(
      padding: const EdgeInsets.all(20),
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
          Row(
            children: List.generate(
              _steps.length,
              (index) => Expanded(
                child: Container(
                  height: 4,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: index <= _currentStep
                        ? AppColors.brandBlue // UPDATED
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
                  color: AppColors.brandBlue.withOpacity(0.1), // UPDATED
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _steps[_currentStep]['icon'],
                  color: AppColors.brandBlue, // UPDATED
                  size: 32,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Current Status',
                      style: GoogleFonts.inter(
                        color: AppColors.surface,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      _steps[_currentStep]['title'],
                      style: GoogleFonts.inter(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.dark,
                      ),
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
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Customer Details',
            style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 16),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor:
                    AppColors.brandBlue.withOpacity(0.1), // UPDATED
                child: Text(
                  job.customerName[0],
                  style: GoogleFonts.inter(
                    color: AppColors.brandBlue, // UPDATED
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      job.customerName,
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      job.customerPhone,
                      style: GoogleFonts.inter(color: AppColors.surface),
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  _buildActionButton(Icons.phone, AppColors.success, () {}),
                  const SizedBox(width: 8),
                  _buildActionButton(
                    Icons.message,
                    AppColors.brandBlue, // UPDATED
                    () {},
                  ),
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
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: color, size: 20),
      ),
    );
  }

  Widget _buildLocationCard(
    String title,
    String address,
    IconData icon,
    Color color,
    VoidCallback onNavigate,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color),
              const SizedBox(width: 8),
              Text(
                title,
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            address,
            style: GoogleFonts.inter(fontSize: 16, color: AppColors.dark),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onNavigate,
              icon: const Icon(Icons.navigation_outlined),
              label: const Text('Open in Maps'),
              style: OutlinedButton.styleFrom(
                foregroundColor: color,
                side: BorderSide(color: color),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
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
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Cargo Details',
            style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 16),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildDetailItem(
                'Weight',
                '${job.weight?.toStringAsFixed(1) ?? '--'} kg',
                Icons.scale,
              ),
              _buildDetailItem(
                'Vehicle',
                job.vehicleType.name,
                Icons.local_shipping,
              ),
              _buildDetailItem(
                'Est. Fare',
                '${job.fareTotal > 0 ? job.fareTotal : '--'} ${AppConfig.currency}',
                Icons.attach_money,
              ),
            ],
          ),
          if (job.cargoType != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.light,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.inventory_2_outlined,
                    color: AppColors.brandBlue, // UPDATED
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      job.cargoType!,
                      style: GoogleFonts.inter(
                        color: AppColors.dark,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDetailItem(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: AppColors.brandBlue), // UPDATED
        const SizedBox(height: 8),
        Text(
          value,
          style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        Text(
          label,
          style: GoogleFonts.inter(color: AppColors.surface, fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildBottomActionSheet() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 20,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomButton(
              text: _steps[_currentStep]['action'],
              onPressed: _nextStep,
              color: AppColors.brandBlue, // UPDATED
            ),
            const SizedBox(height: 12),
            CustomButton(
              text: 'Cancel Job',
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: Text(
                      'Cancel Job?',
                      style: GoogleFonts.inter(fontWeight: FontWeight.bold),
                    ),
                    content: Text(
                      'Are you sure you want to cancel this job? This may affect your completion rate.',
                      style: GoogleFonts.inter(),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(
                          'No, Keep Job',
                          style: GoogleFonts.inter(
                            color: AppColors.brandBlue, // UPDATED
                          ),
                        ),
                      ),
                      ElevatedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          ref
                              .read(jobProvider.notifier)
                              .cancelJob('Driver cancelled');
                          Navigator.pop(context);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.danger,
                        ),
                        child: Text(
                          'Yes, Cancel',
                          style: GoogleFonts.inter(color: AppColors.white),
                        ),
                      ),
                    ],
                  ),
                );
              },
              isOutlined: true,
              color: AppColors.danger,
            ),
          ],
        ),
      ),
    );
  }

  void _openNavigation(String address) {
    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Open Navigation',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 20),
            ListTile(
              leading: Icon(Icons.map, color: AppColors.brandBlue), // UPDATED
              title: Text('Google Maps', style: GoogleFonts.inter()),
              onTap: () => Navigator.pop(context),
            ),
            ListTile(
              leading: Icon(Icons.navigation, color: AppColors.success),
              title: Text('Waze', style: GoogleFonts.inter()),
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}
