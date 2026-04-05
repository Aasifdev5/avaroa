import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/models/wallet_model.dart';
import '../core/enums/app_enums.dart';

final walletProvider =
    StateNotifierProvider<WalletNotifier, WalletState>((ref) {
  return WalletNotifier();
});

class WalletState {
  final Wallet? wallet;
  final List<dynamic> transactions;
  final bool isLoading;
  final String? error;

  WalletState({
    this.wallet,
    this.transactions = const [],
    this.isLoading = false,
    this.error,
  });

  WalletState copyWith({
    Wallet? wallet,
    List<dynamic>? transactions,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return WalletState(
      wallet: wallet ?? this.wallet,
      transactions: transactions ?? this.transactions,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class WalletNotifier extends StateNotifier<WalletState> {
  WalletNotifier() : super(WalletState());

  double getEstimatedCommission(int estimatedDurationMinutes) {
    const ratePerMinute = 1.20;
    const commissionRate = 0.13;
    final estimatedFare = estimatedDurationMinutes * ratePerMinute;
    return estimatedFare * commissionRate;
  }

  bool canAcceptJob(int estimatedDurationMinutes) {
    if (state.wallet == null) return false;
    final requiredCommission = getEstimatedCommission(estimatedDurationMinutes);
    return state.wallet!.balance >= (requiredCommission + 1);
  }

  Future<void> fetchWallet() async {
    if (state.wallet != null) return; // Don't reload if already loaded

    state = state.copyWith(isLoading: true);
    try {
      await Future.delayed(const Duration(milliseconds: 500));

      final wallet = Wallet(
        id: 'WALLET_001',
        driverId: 'DRIVER_001',
        balance: 150,
        isBlocked: false,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      state = state.copyWith(wallet: wallet, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> fetchTransactions() async {
    try {
      await Future.delayed(const Duration(milliseconds: 300));

      final transactions = <WalletTransaction>[
        WalletTransaction(
          id: 'TXN_001',
          walletId: 'WALLET_001',
          type: TransactionType.topup,
          amount: 100,
          direction: 'CREDIT',
          createdAt: DateTime.now().subtract(const Duration(days: 1)),
        ),
        WalletTransaction(
          id: 'TXN_002',
          walletId: 'WALLET_001',
          type: TransactionType.commissionDebit,
          amount: 15,
          direction: 'DEBIT',
          referenceId: 'TRIP_001',
          createdAt: DateTime.now().subtract(const Duration(hours: 5)),
        ),
      ];

      state = state.copyWith(transactions: transactions);
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }
}
