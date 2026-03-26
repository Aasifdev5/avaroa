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

  EarningsState({
    this.todayEarnings = 0,
    this.weeklyEarnings = 0,
    this.monthlyEarnings = 0,
    this.dailyBreakdown = const [],
    this.transactions = const [],
  });

  EarningsState copyWith({
    double? todayEarnings,
    double? weeklyEarnings,
    double? monthlyEarnings,
    List<DailyEarning>? dailyBreakdown,
    List<Transaction>? transactions,
  }) {
    return EarningsState(
      todayEarnings: todayEarnings ?? this.todayEarnings,
      weeklyEarnings: weeklyEarnings ?? this.weeklyEarnings,
      monthlyEarnings: monthlyEarnings ?? this.monthlyEarnings,
      dailyBreakdown: dailyBreakdown ?? this.dailyBreakdown,
      transactions: transactions ?? this.transactions,
    );
  }
}

class EarningsNotifier extends StateNotifier<EarningsState> {
  EarningsNotifier() : super(EarningsState()) {
    _loadMockData();
  }

  void _loadMockData() {
    state = state.copyWith(
      todayEarnings: 145.50,
      weeklyEarnings: 892.75,
      monthlyEarnings: 3450.00,
      dailyBreakdown: [
        DailyEarning(day: 'Mon', amount: 120, trips: 5),
        DailyEarning(day: 'Tue', amount: 145, trips: 6),
        DailyEarning(day: 'Wed', amount: 90, trips: 4),
        DailyEarning(day: 'Thu', amount: 180, trips: 8),
        DailyEarning(day: 'Fri', amount: 200, trips: 9),
        DailyEarning(day: 'Sat', amount: 157, trips: 7),
        DailyEarning(day: 'Sun', amount: 0, trips: 0),
      ],
      transactions: [
        Transaction(
          id: 'TXN001',
          amount: 25.0,
          type: 'delivery',
          description: 'Job #JOB001 - Alice Smith',
          date: DateTime.now().subtract(const Duration(hours: 2)),
          status: 'completed',
        ),
        Transaction(
          id: 'TXN002',
          amount: 45.0,
          type: 'delivery',
          description: 'Job #JOB002 - Bob Johnson',
          date: DateTime.now().subtract(const Duration(hours: 4)),
          status: 'completed',
        ),
        Transaction(
          id: 'TXN003',
          amount: -10.0,
          type: 'withdrawal',
          description: 'Instant Withdrawal',
          date: DateTime.now().subtract(const Duration(days: 1)),
          status: 'completed',
        ),
      ],
    );
  }

  void addEarnings(double amount) {
    state = state.copyWith(
      todayEarnings: state.todayEarnings + amount,
      weeklyEarnings: state.weeklyEarnings + amount,
      monthlyEarnings: state.monthlyEarnings + amount,
    );
  }

  void withdraw(double amount) {
    final newTransaction = Transaction(
      id: 'TXN${DateTime.now().millisecondsSinceEpoch}',
      amount: -amount,
      type: 'withdrawal',
      description: 'Withdrawal to Bank',
      date: DateTime.now(),
      status: 'pending',
    );

    state = state.copyWith(
      todayEarnings: state.todayEarnings - amount,
      transactions: [newTransaction, ...state.transactions],
    );
  }
}
