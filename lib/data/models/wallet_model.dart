// lib/data/models/wallet_model.dart
import '../../core/enums/app_enums.dart';

class Wallet {
  final String id;
  final String driverId;
  final int balance; // Integer only, no decimals (Bs)
  final String currency; // 'Bs'
  final bool isBlocked;
  final String? blockedReason; // LOW_BALANCE, INSUFFICIENT_BALANCE, etc.
  final DateTime? blockedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  Wallet({
    required this.id,
    required this.driverId,
    this.balance = 0,
    this.currency = 'Bs',
    this.isBlocked = false,
    this.blockedReason,
    this.blockedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  Wallet copyWith({
    int? balance,
    bool? isBlocked,
    String? blockedReason,
    DateTime? blockedAt,
    DateTime? updatedAt,
  }) => Wallet(
    id: id,
    driverId: driverId,
    balance: balance ?? this.balance,
    currency: currency,
    isBlocked: isBlocked ?? this.isBlocked,
    blockedReason: blockedReason ?? this.blockedReason,
    blockedAt: blockedAt ?? this.blockedAt,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}

class WalletTransaction {
  final String id;
  final String walletId;
  final TransactionType type; // TOPUP, COMMISSION_DEBIT, ADJUSTMENT
  final int amount; // Integer, no decimals
  final String direction; // 'CREDIT' or 'DEBIT'
  final String? referenceType; // 'TOPUP', 'TRIP', 'ADJUSTMENT'
  final String? referenceId; // Trip ID or Top-up ID
  final String? createdByAdminId;
  final DateTime createdAt;

  WalletTransaction({
    required this.id,
    required this.walletId,
    required this.type,
    required this.amount,
    required this.direction,
    this.referenceType,
    this.referenceId,
    this.createdByAdminId,
    required this.createdAt,
  });
}

class TopUpRequest {
  final String id;
  final String driverId;
  final int amount; // Requested amount
  final String method; // 'WHATSAPP'
  final String? proofFileUrl; // Payment receipt image
  final TopUpStatus status; // PENDING, APPROVED, REJECTED
  final String? reviewedByAdminId;
  final String? reviewNote;
  final DateTime createdAt;
  final DateTime updatedAt;

  TopUpRequest({
    required this.id,
    required this.driverId,
    required this.amount,
    required this.method,
    this.proofFileUrl,
    this.status = TopUpStatus.pending,
    this.reviewedByAdminId,
    this.reviewNote,
    required this.createdAt,
    required this.updatedAt,
  });

  TopUpRequest copyWith({
    TopUpStatus? status,
    String? reviewedByAdminId,
    String? reviewNote,
    DateTime? updatedAt,
  }) => TopUpRequest(
    id: id,
    driverId: driverId,
    amount: amount,
    method: method,
    proofFileUrl: proofFileUrl,
    status: status ?? this.status,
    reviewedByAdminId: reviewedByAdminId ?? this.reviewedByAdminId,
    reviewNote: reviewNote ?? this.reviewNote,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}
