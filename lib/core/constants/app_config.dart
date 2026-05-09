// lib/core/constants/app_config.dart
import 'package:flutter/material.dart';

/// Application Configuration
///
/// Based on PDF Specification:
/// - Time-based pricing: 1.20 Bs per minute
/// - Commission: 13% per completed trip
/// - No decimals, always round up
class AppConfig {
  // Pricing Configuration
  static const double ratePerMinute = 1.20; // Bs per minute (all vehicle types)
  static const double commissionRate = 0.13; // 13% fixed commission
  static const String currency = 'Bs'; // Bolivianos

  // Rounding Configuration
  static const bool roundUpFare = true; // ceil(fare_raw)
  static const bool roundUpCommission = true; // ceil(commission)

  // Vehicle Types Configuration (7 types, currently same rate)
  static const List<Map<String, dynamic>> vehicleTypes = [
    {'code': 'MOTORCYCLE', 'name': 'Moto', 'icon': '🏍️', 'rate': 1.20},
    {'code': 'MOTOTAXI', 'name': 'Torito', 'icon': '🛺', 'rate': 1.20},
    {'code': 'CAR', 'name': 'Automóvil', 'icon': '🚗', 'rate': 1.20},
    {'code': 'SUV', 'name': 'Vagoneta', 'icon': '🚙', 'rate': 1.20},
    {'code': 'MINIVAN', 'name': 'Minivan', 'icon': '🚐', 'rate': 1.20},
    {'code': 'PICKUP', 'name': 'Camioneta', 'icon': '🛻', 'rate': 1.20},
    {'code': 'BICYCLE', 'name': 'Bicicleta', 'icon': '🚲', 'rate': 1.20},
  ];

  // Wallet Configuration
  static const int minBalanceForOperation = 0; // Must be > 0 to go online
  static const String blockReasonLowBalance = 'LOW_BALANCE';
  static const String blockReasonInsufficient = 'INSUFFICIENT_BALANCE';

  // WhatsApp Support Configuration
  static const String whatsappNumber = '+59172966196'; // Replace with actual
  static const String supportMessage =
      'Hola, solicito recarga de saldo para mi cuenta de conductor.';

  // Trip Offer Configuration
  static const int offerTimeoutSeconds = 20; // 10-20 seconds as per PDF
  static const int offerTimerWarningThreshold = 5; // Show red when < 5s

  // UI Configuration
  static const int maxTransactionsDisplay = 20; // Last 20 in wallet screen
  static const int itemsPerPage = 20; // For pagination

  // API Configuration (placeholder)
  static const String apiBaseUrl = 'https://api.example.com';
  static const String apiVersion = 'v1';
}
