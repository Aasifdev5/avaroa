import 'package:flutter/material.dart';

enum NotificationType {
  newJob, // nuevoTrabajo
  jobTaken, // trabajoTomado
  jobExpired, // trabajoExpirado
  tripCompleted, // viajeCompletado
  tripCancelled, // viajeCancelado
  statusUpdate, // actualizacionEstado
  payment, // pago
  system, // sistema
}

class AppNotification {
  final String id;
  final String title;
  final String body;
  final DateTime time;
  final bool isRead;
  final NotificationType type;
  final String? tripId;
  final IconData icon;

  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.time,
    this.isRead = false,
    required this.type,
    this.tripId,
    this.icon = Icons.notifications,
  });

  AppNotification copyWith({
    String? id,
    String? title,
    String? body,
    DateTime? time,
    bool? isRead,
    NotificationType? type,
    String? tripId,
    IconData? icon,
  }) {
    return AppNotification(
      id: id ?? this.id,
      title: title ?? this.title,
      body: body ?? this.body,
      time: time ?? this.time,
      isRead: isRead ?? this.isRead,
      type: type ?? this.type,
      tripId: tripId ?? this.tripId,
      icon: icon ?? this.icon,
    );
  }
}
