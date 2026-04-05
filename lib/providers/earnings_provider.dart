// lib/providers/earnings_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/models/earnings_model.dart';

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

  EarningsState({
    this.todayEarnings = 0.0,
    this.weeklyEarnings = 0.0,
    this.monthlyEarnings = 0.0,
    this.dailyBreakdown = const [],
    this.transactions = const [],
    this.isLoading = false,
    this.error,
  });

  EarningsState copyWith({
    double? todayEarnings,
    double? weeklyEarnings,
    double? monthlyEarnings,
    List<DailyEarning>? dailyBreakdown,
    List<Transaction>? transactions,
    bool? isLoading,
    String? error,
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
      // Simulate API call - replace with actual implementation
      await Future.delayed(const Duration(milliseconds: 800));

      // Mock data - replace with actual API data
      final dailyBreakdown = [
        DailyEarning(day: 'Lun', amount: 120.0, trips: 5),
        DailyEarning(day: 'Mar', amount: 150.0, trips: 7),
        DailyEarning(day: 'Mie', amount: 80.0, trips: 3),
        DailyEarning(day: 'Jue', amount: 200.0, trips: 8),
        DailyEarning(day: 'Vie', amount: 180.0, trips: 6),
        DailyEarning(day: 'Sab', amount: 220.0, trips: 9),
        DailyEarning(day: 'Dom', amount: 100.0, trips: 4),
      ];

      final transactions = [
        Transaction(
          id: 'TXN_001',
          amount: 150.0,
          type: 'earning',
          description: 'Viaje completado #1234',
          date: DateTime.now().subtract(const Duration(hours: 2)),
          status: 'completed',
        ),
        Transaction(
          id: 'TXN_002',
          amount: -19.5,
          type: 'commission',
          description: 'Comisión 13% - Viaje #1234',
          date: DateTime.now().subtract(const Duration(hours: 2)),
          status: 'deducted',
        ),
        Transaction(
          id: 'TXN_003',
          amount: 200.0,
          type: 'earning',
          description: 'Viaje completado #1235',
          date: DateTime.now().subtract(const Duration(hours: 5)),
          status: 'completed',
        ),
      ];

      state = state.copyWith(
        todayEarnings: 350.0,
        weeklyEarnings: 1050.0,
        monthlyEarnings: 4200.0,
        dailyBreakdown: dailyBreakdown,
        transactions: transactions,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.toString(),
      );
    }
  }

  Future<void> refreshEarnings() async {
    await loadEarnings();
  }
}
