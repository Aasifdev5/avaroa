// lib/providers/wallet_provider.dart
import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/models/wallet_model.dart';
import '../data/models/job_model.dart'; // Changed from trip_model.dart
import '../core/constants/app_config.dart';
import '../core/enums/app_enums.dart';

final walletProvider = StateNotifierProvider<WalletNotifier, WalletState>((
  ref,
) {
  return WalletNotifier();
});

class WalletState {
  final Wallet? wallet;
  final List<WalletTransaction> transactions;
  final List<TopUpRequest> topUpRequests;
  final bool isLoading;
  final String? error;

  WalletState({
    this.wallet,
    this.transactions = const [],
    this.topUpRequests = const [],
    this.isLoading = false,
    this.error,
  });

  bool get canAcceptJobs =>
      wallet != null && !wallet!.isBlocked && wallet!.balance > 0;

  // Check if specific commission can be covered
  bool canCoverCommission(int commissionAmount) =>
      wallet != null &&
      !wallet!.isBlocked &&
      wallet!.balance >= commissionAmount;

  WalletState copyWith({
    Wallet? wallet,
    List<WalletTransaction>? transactions,
    List<TopUpRequest>? topUpRequests,
    bool? isLoading,
    String? error,
  }) => WalletState(
    wallet: wallet ?? this.wallet,
    transactions: transactions ?? this.transactions,
    topUpRequests: topUpRequests ?? this.topUpRequests,
    isLoading: isLoading ?? this.isLoading,
    error: error ?? this.error,
  );
}

class WalletNotifier extends StateNotifier<WalletState> {
  WalletNotifier() : super(WalletState()) {
    _initializeWallet();
  }

  void _initializeWallet() {
    // Mock data - replace with API initialization
    final now = DateTime.now();

    state = state.copyWith(
      wallet: Wallet(
        id: 'WALLET_001',
        driverId: 'DRIVER_001',
        balance: 120, // 120 Bs starting balance
        isBlocked: false,
        createdAt: now.subtract(const Duration(days: 30)),
        updatedAt: now,
      ),
      transactions: [
        // Approved top-up (oldest first in list, but we'll display newest first)
        WalletTransaction(
          id: 'TXN_001',
          walletId: 'WALLET_001',
          type: TransactionType.topup,
          amount: 150,
          direction: 'CREDIT',
          referenceType: 'TOPUP',
          referenceId: 'TOPUP_001',
          createdByAdminId: 'ADMIN_001',
          createdAt: now.subtract(const Duration(days: 5)),
        ),
        // Commission debit for completed job
        WalletTransaction(
          id: 'TXN_002',
          walletId: 'WALLET_001',
          type: TransactionType.commissionDebit,
          amount: 16, // 13% of 124 Bs fare (rounded up from 16.12)
          direction: 'DEBIT',
          referenceType: 'JOB',
          referenceId: 'JOB_001',
          createdAt: now.subtract(const Duration(days: 2)),
        ),
        // Another commission
        WalletTransaction(
          id: 'TXN_003',
          walletId: 'WALLET_001',
          type: TransactionType.commissionDebit,
          amount: 12, // 13% of 92 Bs fare
          direction: 'DEBIT',
          referenceType: 'JOB',
          referenceId: 'JOB_002',
          createdAt: now.subtract(const Duration(hours: 12)),
        ),
      ],
    );
  }

  // CRITICAL: Gating check before sending offer or allowing acceptance
  // Formula: wallet.balance >= commission_estimated AND !is_blocked AND online=true
  bool canAcceptJob(int estimatedMinutes) {
    final wallet = state.wallet;
    if (wallet == null) return false;
    if (wallet.isBlocked) return false;

    // Calculate estimated commission
    final estimatedFare = (estimatedMinutes * AppConfig.ratePerMinute).ceil();
    final estimatedCommission = (estimatedFare * AppConfig.commissionRate)
        .ceil();

    return wallet.balance >= estimatedCommission;
  }

  // Get estimated commission for display
  int getEstimatedCommission(int estimatedMinutes) {
    final estimatedFare = (estimatedMinutes * AppConfig.ratePerMinute).ceil();
    return (estimatedFare * AppConfig.commissionRate).ceil();
  }

  // CRITICAL: Deduct commission on job completion
  // Idempotency: Check wallet_debited_at is NULL before processing
  Future<JobCommissionResult> deductCommission(Job job) async {
    // Idempotency check - prevent double deduction
    if (job.walletDebitedAt != null) {
      return JobCommissionResult.alreadyProcessed;
    }

    final wallet = state.wallet;
    if (wallet == null) return JobCommissionResult.error;

    // Calculate final amounts based on ACTUAL duration
    final actualFare =
        job.fareTotal; // Should be calculated from actual minutes
    final commission = job.commission; // Should be 13% of fare, rounded up

    // Validate sufficient balance (gating)
    if (wallet.balance < commission) {
      // Auto-block driver
      await _blockWallet('INSUFFICIENT_BALANCE');
      return JobCommissionResult.insufficientBalance;
    }

    // Perform atomic deduction
    final newBalance = wallet.balance - commission;
    final now = DateTime.now();

    final updatedWallet = wallet.copyWith(
      balance: newBalance,
      isBlocked: newBalance <= 0, // Auto-block if zero or negative
      blockedReason: newBalance <= 0 ? 'LOW_BALANCE' : null,
      blockedAt: newBalance <= 0 ? now : null,
      updatedAt: now,
    );

    final transaction = WalletTransaction(
      id: 'TXN_${now.millisecondsSinceEpoch}',
      walletId: wallet.id,
      type: TransactionType.commissionDebit,
      amount: commission,
      direction: 'DEBIT',
      referenceType: 'JOB',
      referenceId: job.id,
      createdAt: now,
    );

    state = state.copyWith(
      wallet: updatedWallet,
      transactions: [transaction, ...state.transactions],
    );

    return JobCommissionResult.success;
  }

  // Request top-up via WhatsApp (opens WhatsApp with pre-filled message)
  Future<void> requestTopUp(int amount) async {
    final wallet = state.wallet;
    if (wallet == null) return;

    // Create pending top-up record
    final now = DateTime.now();
    final request = TopUpRequest(
      id: 'TOPUP_${now.millisecondsSinceEpoch}',
      driverId: wallet.driverId,
      amount: amount,
      method: 'WHATSAPP',
      status: TopUpStatus.pending,
      createdAt: now,
      updatedAt: now,
    );

    state = state.copyWith(topUpRequests: [request, ...state.topUpRequests]);

    // Return the request details for WhatsApp integration
    return;
  }

  // Admin approves top-up (creates exactly one ledger record)
  Future<void> approveTopUp(String topUpId, String adminId) async {
    final requestIndex = state.topUpRequests.indexWhere((r) => r.id == topUpId);
    if (requestIndex == -1) return;

    final request = state.topUpRequests[requestIndex];
    final wallet = state.wallet!;
    final now = DateTime.now();

    // Update balance
    final newBalance = wallet.balance + request.amount;

    // Create ledger transaction (exactly one as per requirements)
    final transaction = WalletTransaction(
      id: 'TXN_${now.millisecondsSinceEpoch}',
      walletId: wallet.id,
      type: TransactionType.topup,
      amount: request.amount,
      direction: 'CREDIT',
      referenceType: 'TOPUP',
      referenceId: request.id,
      createdByAdminId: adminId,
      createdAt: now,
    );

    // Update wallet - unblock if was blocked
    final wasBlocked = wallet.isBlocked;
    final updatedWallet = wallet.copyWith(
      balance: newBalance,
      isBlocked: false, // Unblock on successful top-up
      blockedReason: null,
      blockedAt: null,
      updatedAt: now,
    );

    // Update state
    final updatedRequests = [...state.topUpRequests];
    updatedRequests[requestIndex] = TopUpRequest(
      id: request.id,
      driverId: request.driverId,
      amount: request.amount,
      method: request.method,
      proofFileUrl: request.proofFileUrl,
      status: TopUpStatus.approved,
      reviewedByAdminId: adminId,
      reviewNote: request.reviewNote,
      createdAt: request.createdAt,
      updatedAt: now,
    );

    state = state.copyWith(
      wallet: updatedWallet,
      transactions: [transaction, ...state.transactions],
      topUpRequests: updatedRequests,
    );
  }

  // Manual adjustment by admin
  Future<void> adjustBalance(int amount, String reason, String adminId) async {
    final wallet = state.wallet;
    if (wallet == null) return;

    final now = DateTime.now();
    final isCredit = amount > 0;
    final absAmount = amount.abs();

    final newBalance = wallet.balance + amount;

    final updatedWallet = wallet.copyWith(
      balance: newBalance,
      isBlocked: newBalance <= 0, // Block if negative
      blockedReason: newBalance <= 0 ? 'NEGATIVE_BALANCE' : null,
      blockedAt: newBalance <= 0 ? now : null,
      updatedAt: now,
    );

    final transaction = WalletTransaction(
      id: 'TXN_${now.millisecondsSinceEpoch}',
      walletId: wallet.id,
      type: TransactionType.adjustment,
      amount: absAmount,
      direction: isCredit ? 'CREDIT' : 'DEBIT',
      referenceType: 'ADJUSTMENT',
      referenceId: reason,
      createdByAdminId: adminId,
      createdAt: now,
    );

    state = state.copyWith(
      wallet: updatedWallet,
      transactions: [transaction, ...state.transactions],
    );
  }

  Future<void> _blockWallet(String reason) async {
    final wallet = state.wallet;
    if (wallet == null) return;

    final now = DateTime.now();
    state = state.copyWith(
      wallet: wallet.copyWith(
        isBlocked: true,
        blockedReason: reason,
        blockedAt: now,
        updatedAt: now,
      ),
    );
  }

  // Manual unblock (only if balance > 0)
  bool unblockWallet() {
    final wallet = state.wallet;
    if (wallet == null || wallet.balance <= 0) return false;

    state = state.copyWith(
      wallet: wallet.copyWith(
        isBlocked: false,
        blockedReason: null,
        blockedAt: null,
        updatedAt: DateTime.now(),
      ),
    );
    return true;
  }

  // Get transaction by reference (for idempotency checks)
  WalletTransaction? getTransactionByReference(String type, String id) {
    try {
      return state.transactions.firstWhere(
        (t) => t.referenceType == type && t.referenceId == id,
      );
    } catch (e) {
      return null;
    }
  }
}

enum JobCommissionResult {
  success,
  alreadyProcessed, // Idempotency: already debited
  insufficientBalance, // Auto-blocked
  error,
}
