import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';
import '../data/models/wallet_model.dart';
import '../core/enums/app_enums.dart';
import '../core/constants/api_constants.dart';
import '../services/api_service.dart';

final walletProvider =
    StateNotifierProvider<WalletNotifier, WalletState>((ref) {
  return WalletNotifier();
});

class WalletState {
  final Wallet? wallet;
  final List<WalletTransaction> transactions;
  final bool isLoading;
  final bool isLoadingMore;
  final String? error;
  final TopUpRequest? lastTopUpRequest;
  final PaginationInfo? pagination;

  WalletState({
    this.wallet,
    this.transactions = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
    this.lastTopUpRequest,
    this.pagination,
  });

  WalletState copyWith({
    Wallet? wallet,
    List<WalletTransaction>? transactions,
    bool? isLoading,
    bool? isLoadingMore,
    String? error,
    TopUpRequest? lastTopUpRequest,
    PaginationInfo? pagination,
    bool clearError = false,
  }) {
    return WalletState(
      wallet: wallet ?? this.wallet,
      transactions: transactions ?? this.transactions,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      error: clearError ? null : (error ?? this.error),
      lastTopUpRequest: lastTopUpRequest ?? this.lastTopUpRequest,
      pagination: pagination ?? this.pagination,
    );
  }
}

class PaginationInfo {
  final int currentPage;
  final int lastPage;
  final int total;
  final int perPage;

  PaginationInfo({
    required this.currentPage,
    required this.lastPage,
    required this.total,
    required this.perPage,
  });

  bool get hasMorePages => currentPage < lastPage;
}

class PaginatedTransactionsResponse {
  final List<WalletTransaction> transactions;
  final bool hasMorePages;
  final int currentPage;
  final int totalPages;
  final int totalItems;

  PaginatedTransactionsResponse({
    required this.transactions,
    required this.hasMorePages,
    required this.currentPage,
    required this.totalPages,
    required this.totalItems,
  });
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
    return state.wallet!.balance >= (requiredCommission.ceil() + 1);
  }

  Future<void> fetchWallet() async {
    // Check auth first
    final isAuth = await ApiService.isAuthenticated();
    if (!isAuth) {
      state = state.copyWith(
        isLoading: false,
        error: 'No autenticado - Por favor inicia sesión',
      );
      return;
    }

    state = state.copyWith(isLoading: true, clearError: true);

    try {
      debugPrint('🔄 Fetching wallet...');
      final response = await ApiService.get(ApiConstants.driverWallet).timeout(
        const Duration(seconds: 15),
        onTimeout: () => throw Exception('Tiempo de espera agotado'),
      );

      if (response['success'] == true) {
        final walletData = response['wallet'];

        final wallet = Wallet(
          id: walletData['id'].toString(),
          driverId: walletData['driverId']?.toString() ?? '',
          balance: (walletData['balance'] as num?)?.toInt() ?? 0,
          currency: walletData['currency'] ?? 'Bs',
          isBlocked: walletData['isBlocked'] ?? false,
          blockedReason: walletData['blockedReason'],
          blockedAt: walletData['blockedAt'] != null
              ? DateTime.parse(walletData['blockedAt'])
              : null,
          createdAt: walletData['createdAt'] != null
              ? DateTime.parse(walletData['createdAt'])
              : DateTime.now(),
          updatedAt: walletData['updatedAt'] != null
              ? DateTime.parse(walletData['updatedAt'])
              : DateTime.now(),
        );

        final transactionsData =
            response['transactions'] as List<dynamic>? ?? [];
        final transactions =
            transactionsData.map((txn) => _parseTransaction(txn)).toList();

        state = state.copyWith(
          wallet: wallet,
          transactions: transactions,
          isLoading: false,
        );
        debugPrint('✅ Wallet loaded: ${wallet.balance} Bs');
      } else {
        throw Exception(response['message'] ?? 'Failed to fetch wallet');
      }
    } catch (e) {
      debugPrint('❌ Error fetching wallet: $e');
      state = state.copyWith(
        isLoading: false,
        error: e.toString().replaceAll('Exception: ', ''),
      );
    }
  }

  Future<PaginatedTransactionsResponse> fetchTransactionsPaginated({
    int page = 1,
    int perPage = 20,
    String? filter,
  }) async {
    try {
      final queryParams = <String, dynamic>{
        'page': page,
        'per_page': perPage,
      };

      if (filter != null && filter.isNotEmpty) {
        final filterMap = {
          'Recargas': 'topup',
          'Comisiones': 'commission_debit',
          'Ajustes': 'adjustment',
        };
        queryParams['filter'] = filterMap[filter] ?? filter.toLowerCase();
      }

      debugPrint('📱 Fetching transactions: page=$page, filter=$filter');

      final response = await ApiService.get(
        ApiConstants.driverWalletTransactions,
        queryParameters: queryParams,
      ).timeout(
        const Duration(seconds: 15),
        onTimeout: () =>
            throw Exception('Request timeout - check your connection'),
      );

      if (response['success'] == true) {
        final data = response['data'] as List<dynamic>? ?? [];
        final transactions = data.map((txn) => _parseTransaction(txn)).toList();

        final pagination =
            response['pagination'] as Map<String, dynamic>? ?? {};

        final paginationInfo = PaginationInfo(
          currentPage: pagination['current_page'] ?? page,
          lastPage: pagination['last_page'] ?? page,
          total: pagination['total'] ?? transactions.length,
          perPage: pagination['per_page'] ?? perPage,
        );

        state = state.copyWith(pagination: paginationInfo);

        debugPrint('✅ Loaded ${transactions.length} transactions');

        return PaginatedTransactionsResponse(
          transactions: transactions,
          hasMorePages: paginationInfo.hasMorePages,
          currentPage: paginationInfo.currentPage,
          totalPages: paginationInfo.lastPage,
          totalItems: paginationInfo.total,
        );
      } else {
        throw Exception(response['message'] ?? 'Failed to fetch transactions');
      }
    } catch (e, stackTrace) {
      debugPrint('❌ Error fetching paginated transactions: $e');
      debugPrint(stackTrace.toString());
      rethrow;
    }
  }

  Future<void> fetchTransactions({int page = 1}) async {
    try {
      final response =
          await fetchTransactionsPaginated(page: page, perPage: 20);
      state = state.copyWith(transactions: response.transactions);
    } catch (e) {
      debugPrint('Error fetching transactions: $e');
    }
  }

  Future<void> loadMoreTransactions({String? filter}) async {
    if (state.isLoadingMore) return;
    if (state.pagination != null && !state.pagination!.hasMorePages) return;

    final nextPage = (state.pagination?.currentPage ?? 1) + 1;

    state = state.copyWith(isLoadingMore: true);

    try {
      final queryParams = <String, dynamic>{
        'page': nextPage,
        'per_page': 20,
      };

      if (filter != null && filter.isNotEmpty) {
        queryParams['filter'] = filter;
      }

      final response = await ApiService.get(
        ApiConstants.driverWalletTransactions,
        queryParameters: queryParams,
      );

      if (response['success'] == true) {
        final data = response['data'] as List<dynamic>? ?? [];
        final newTransactions =
            data.map((txn) => _parseTransaction(txn)).toList();

        final pagination =
            response['pagination'] as Map<String, dynamic>? ?? {};

        final paginationInfo = PaginationInfo(
          currentPage: pagination['currentPage'] ?? nextPage,
          lastPage: pagination['lastPage'] ?? 1,
          total: pagination['total'] ?? state.transactions.length,
          perPage: pagination['perPage'] ?? 20,
        );

        final allTransactions = [...state.transactions, ...newTransactions];

        state = state.copyWith(
          transactions: allTransactions,
          pagination: paginationInfo,
          isLoadingMore: false,
        );
      } else {
        throw Exception(
            response['message'] ?? 'Failed to load more transactions');
      }
    } catch (e) {
      debugPrint('Error loading more transactions: $e');
      state = state.copyWith(isLoadingMore: false);
    }
  }

  Future<TopUpRequest?> requestTopUp(int amount, String method) async {
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final response = await ApiService.post(
        ApiConstants.driverWalletTopup,
        {
          'amount': amount,
          'method': method,
        },
      ).timeout(const Duration(seconds: 15));

      if (response['success'] == true) {
        final topUpData = response['data'];

        final topUpRequest = TopUpRequest(
          id: topUpData['id'].toString(),
          driverId: topUpData['driverId']?.toString() ?? '',
          amount: (topUpData['amount'] as num).toInt(),
          method: topUpData['method'] ?? method,
          status: TopUpStatus.pending,
          createdAt: topUpData['createdAt'] != null
              ? DateTime.parse(topUpData['createdAt'])
              : DateTime.now(),
          updatedAt: DateTime.now(),
        );

        state = state.copyWith(
          isLoading: false,
          lastTopUpRequest: topUpRequest,
        );

        return topUpRequest;
      } else {
        throw Exception(
            response['message'] ?? 'Failed to create top-up request');
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.toString().replaceAll('Exception: ', ''),
      );
      rethrow;
    }
  }

  void clearTransactions() {
    state = state.copyWith(
      transactions: [],
      pagination: null,
    );
  }

  WalletTransaction _parseTransaction(dynamic txn) {
    try {
      return WalletTransaction(
        id: txn['id']?.toString() ?? '',
        walletId: txn['walletId']?.toString() ?? '',
        type: _parseTransactionType(txn['type']),
        amount: (txn['amount'] as num?)?.toInt() ?? 0,
        direction: txn['direction'] ?? 'DEBIT',
        referenceType: txn['referenceType'],
        referenceId: txn['referenceId']?.toString(),
        createdByAdminId: txn['createdByAdminId']?.toString(),
        createdAt: txn['createdAt'] != null
            ? DateTime.parse(txn['createdAt'])
            : DateTime.now(),
      );
    } catch (e) {
      debugPrint('❌ Error parsing transaction: $txn');
      debugPrint('Error: $e');
      rethrow;
    }
  }

  TransactionType _parseTransactionType(String? type) {
    switch (type?.toLowerCase()) {
      case 'topup':
      case 'top_up':
        return TransactionType.topup;
      case 'commission_debit':
      case 'commission':
        return TransactionType.commissionDebit;
      case 'adjustment':
        return TransactionType.adjustment;
      default:
        return TransactionType.adjustment;
    }
  }

  void refresh() {
    fetchWallet();
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }
}
