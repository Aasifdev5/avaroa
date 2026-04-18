import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/job_provider.dart';
import '../../data/models/notification_model.dart';

class NotificationScreen extends ConsumerWidget {
  const NotificationScreen({super.key});

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final diff = now.difference(time);

    if (diff.inSeconds < 60) return 'Ahora mismo';
    if (diff.inMinutes < 60) return 'Hace ${diff.inMinutes} min';
    if (diff.inHours < 24) return 'Hace ${diff.inHours} h';
    if (diff.inDays == 1) return 'Ayer';
    return DateFormat('dd MMM, HH:mm').format(time);
  }

  Color _getIconColor(NotificationType type, bool isRead) {
    if (isRead) return Colors.grey;
    switch (type) {
      case NotificationType.newJob:
        return AppColors.cargoPrimary;
      case NotificationType.jobTaken:
        return Colors.orange;
      case NotificationType.jobExpired:
        return Colors.redAccent;
      case NotificationType.tripCompleted:
        return Colors.green;
      case NotificationType.tripCancelled:
        return AppColors.danger;
      case NotificationType.statusUpdate:
        return Colors.blue;
      default:
        return AppColors.surface;
    }
  }

  Color _getBgColor(NotificationType type, bool isRead) {
    if (isRead) return Colors.grey[100]!;
    switch (type) {
      case NotificationType.newJob:
        return AppColors.cargoPrimary.withOpacity(0.1);
      case NotificationType.jobTaken:
        return Colors.orange.withOpacity(0.1);
      case NotificationType.jobExpired:
        return Colors.red.withOpacity(0.05);
      case NotificationType.tripCompleted:
        return Colors.green.withOpacity(0.1);
      case NotificationType.tripCancelled:
        return AppColors.danger.withOpacity(0.1);
      default:
        return Colors.blue.withOpacity(0.05);
    }
  }

  String _getTypeLabel(NotificationType type) {
    switch (type) {
      case NotificationType.newJob:
        return 'Nuevo Trabajo';
      case NotificationType.jobTaken:
        return 'Trabajo Tomado';
      case NotificationType.jobExpired:
        return 'Expirado';
      case NotificationType.tripCompleted:
        return 'Completado';
      case NotificationType.tripCancelled:
        return 'Cancelado';
      case NotificationType.statusUpdate:
        return 'Actualización';
      default:
        return 'Sistema';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobState = ref.watch(jobProvider);
    final notifier = ref.read(jobProvider.notifier);
    final notifications = jobState.notifications;
    final unreadCount = notifications.where((n) => !n.isRead).length;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon:
              const Icon(Icons.arrow_back_ios, color: AppColors.dark, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Notificaciones',
              style: GoogleFonts.inter(
                color: AppColors.dark,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            if (unreadCount > 0) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.danger,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$unreadCount',
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          if (notifications.isNotEmpty)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert, color: AppColors.dark),
              onSelected: (value) {
                if (value == 'clear') {
                  _showClearAllDialog(context, notifier);
                } else if (value == 'read') {
                  notifier.markAllNotificationsAsRead();
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'read',
                  child: Row(
                    children: [
                      const Icon(Icons.done_all, size: 20),
                      const SizedBox(width: 8),
                      Text('Marcar todo leído', style: GoogleFonts.inter()),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'clear',
                  child: Row(
                    children: [
                      const Icon(Icons.delete_outline,
                          size: 20, color: AppColors.danger),
                      const SizedBox(width: 8),
                      Text('Borrar todo',
                          style: GoogleFonts.inter(color: AppColors.danger)),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
      body: notifications.isEmpty
          ? _buildEmptyState()
          : ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: notifications.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final item = notifications[index];
                return Dismissible(
                  key: Key(item.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    decoration: BoxDecoration(
                      color: AppColors.danger,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(Icons.delete, color: Colors.white),
                  ),
                  onDismissed: (_) => notifier.clearNotification(item.id),
                  child: _buildNotificationCard(
                    context: context,
                    item: item,
                    onTap: () {
                      if (!item.isRead) {
                        notifier.markNotificationAsRead(item.id);
                      }
                      if (item.tripId != null) {
                        // Navigator.pushNamed(context, '/trip-details', arguments: item.tripId);
                      }
                    },
                  ),
                );
              },
            ),
    );
  }

  Widget _buildNotificationCard({
    required BuildContext context,
    required AppNotification item,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            )
          ],
          border: !item.isRead
              ? Border.all(
                  color: _getIconColor(item.type, false).withOpacity(0.3),
                  width: 1)
              : null,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _getBgColor(item.type, item.isRead),
                shape: BoxShape.circle,
              ),
              child: Icon(
                item.icon,
                color: _getIconColor(item.type, item.isRead),
                size: 20,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          item.title,
                          style: GoogleFonts.inter(
                            fontWeight:
                                item.isRead ? FontWeight.w500 : FontWeight.bold,
                            fontSize: 14,
                            color: AppColors.dark,
                          ),
                        ),
                      ),
                      if (!item.isRead)
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppColors.danger,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.body,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: Colors.grey[600],
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _formatTime(item.time),
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: Colors.grey[400],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: _getBgColor(item.type, true),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          _getTypeLabel(item.type),
                          style: GoogleFonts.inter(
                            fontSize: 9,
                            color: _getIconColor(item.type, item.isRead),
                            fontWeight: FontWeight.w600,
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
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.notifications_off_outlined,
              size: 64, color: Colors.grey[300]),
          const SizedBox(height: 16),
          Text(
            'Sin notificaciones',
            style: GoogleFonts.inter(color: Colors.grey[500], fontSize: 16),
          ),
          const SizedBox(height: 8),
          Text(
            'Las nuevas solicitudes aparecerán aquí',
            style: GoogleFonts.inter(color: Colors.grey[400], fontSize: 13),
          ),
        ],
      ),
    );
  }

  void _showClearAllDialog(BuildContext context, JobNotifier notifier) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('¿Borrar todas las notificaciones?',
            style: GoogleFonts.inter(fontWeight: FontWeight.bold)),
        content: Text('Esta acción no se puede deshacer.',
            style: GoogleFonts.inter()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancelar', style: GoogleFonts.inter()),
          ),
          TextButton(
            onPressed: () {
              notifier.clearAllNotifications();
              Navigator.pop(context);
            },
            child: Text('Borrar',
                style: GoogleFonts.inter(color: AppColors.danger)),
          ),
        ],
      ),
    );
  }
}
