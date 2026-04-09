// lib/providers/earnings_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/models/earnings_model.dart';
import '../core/constants/api_constants.dart';
import '../../services/api_service.dart';

final earningsProvider =
    StateNotifierProvider<EarningsNotifier, EarningsState>((ref) {
  return EarningsNotifier();
});

class EarningsState {
  final double todayEarnings;
  final double weeklyEarnings;
  final double monthlyEarnings;
  final List<DailyEarning> dailyBreakdown;
  final List<Transaction> transactions;
  final bool isLoading;
  final String? error;
  final double ratePerMinute;
  final double commissionRate;

  EarningsState({
    this.todayEarnings = 0.0,
    this.weeklyEarnings = 0.0,
    this.monthlyEarnings = 0.0,
    this.dailyBreakdown = const [],
    this.transactions = const [],
    this.isLoading = false,
    this.error,
    this.ratePerMinute = 1.20,
    this.commissionRate = 0.13,
  });

  EarningsState copyWith({
    double? todayEarnings,
    double? weeklyEarnings,
    double? monthlyEarnings,
    List<DailyEarning>? dailyBreakdown,
    List<Transaction>? transactions,
    bool? isLoading,
    String? error,
    double? ratePerMinute,
    double? commissionRate,
    bool clearError = false,
  }) {
    return EarningsState(
      todayEarnings: todayEarnings ?? this.todayEarnings,
      weeklyEarnings: weeklyEarnings ?? this.weeklyEarnings,
      monthlyEarnings: monthlyEarnings ?? this.monthlyEarnings,
      dailyBreakdown: dailyBreakdown ?? this.dailyBreakdown,
      transactions: transactions ?? this.transactions,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      ratePerMinute: ratePerMinute ?? this.ratePerMinute,
      commissionRate: commissionRate ?? this.commissionRate,
    );
  }
}

class EarningsNotifier extends StateNotifier<EarningsState> {
  EarningsNotifier() : super(EarningsState()) {
    loadEarnings();
  }

  Future<void> loadEarnings() async {
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      // Fetch all data in parallel
      final results = await Future.wait([
        _fetchSummary(),
        _fetchDailyBreakdown(),
        _fetchTransactions(),
      ]);

      final summary = results[0] as Map<String, dynamic>?;
      final dailyBreakdown = results[1] as List<DailyEarning>;
      final transactions = results[2] as List<Transaction>;

      state = state.copyWith(
        todayEarnings: _toDouble(summary?['todayEarnings']),
        weeklyEarnings: _toDouble(summary?['weeklyEarnings']),
        monthlyEarnings: _toDouble(summary?['monthlyEarnings']),
        ratePerMinute: _toDouble(summary?['ratePerMinute'], defaultValue: 1.20),
        commissionRate:
            _toDouble(summary?['commissionRate'], defaultValue: 0.13),
        dailyBreakdown: dailyBreakdown,
        transactions: transactions,
        isLoading: false,
      );
    } catch (e, stackTrace) {
      print('❌ Earnings load error: $e');
      print(stackTrace);
      state = state.copyWith(
        isLoading: false,
        error: e.toString(),
      );
    }
  }

  /// Safely converts any numeric value to double
  double _toDouble(dynamic value, {double defaultValue = 0.0}) {
    if (value == null) return defaultValue;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) {
      return double.tryParse(value) ?? defaultValue;
    }
    return defaultValue;
  }

  Future<Map<String, dynamic>?> _fetchSummary() async {
    final response = await ApiService.get(ApiConstants.driverEarnings);

    if (response['success'] == true) {
      return response['data'] as Map<String, dynamic>?;
    }
    return null;
  }

  Future<List<DailyEarning>> _fetchDailyBreakdown() async {
    final response = await ApiService.get(ApiConstants.driverEarningsDaily);

    if (response['success'] == true) {
      final data = response['data'] as List<dynamic>? ?? [];
      return data.map((item) {
        // Safely convert amount to double
        final amount = item['amount'];
        return DailyEarning(
          day: item['day']?.toString() ?? '',
          amount:
              amount is int ? amount.toDouble() : (amount as double? ?? 0.0),
          trips: 0,
        );
      }).toList();
    }
    return [];
  }

  Future<List<Transaction>> _fetchTransactions() async {
    final response =
        await ApiService.get(ApiConstants.driverEarningsTransactions);

    // Handle both {data: []} and {success: true, data: []} formats
    final data = response['data'] as List<dynamic>? ?? [];
    return data.map((item) {
      final amount = item['amount'];
      return Transaction(
        id: item['id']?.toString() ?? '',
        amount: amount is int ? amount.toDouble() : (amount as double? ?? 0.0),
        type: item['type']?.toString() ?? '',
        description: item['description']?.toString() ?? '',
        date:
            DateTime.tryParse(item['date']?.toString() ?? '') ?? DateTime.now(),
        status: item['status']?.toString() ?? 'completed',
      );
    }).toList();
  }

  Future<void> refreshEarnings() async {
    await loadEarnings();
  }
}
