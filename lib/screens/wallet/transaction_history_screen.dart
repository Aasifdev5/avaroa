import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_colors.dart';
import '../../core/enums/app_enums.dart';
import '../../data/models/wallet_model.dart';
import '../../providers/wallet_provider.dart';
import '../../services/api_service.dart';

class TransactionHistoryScreen extends ConsumerStatefulWidget {
  const TransactionHistoryScreen({super.key});

  @override
  ConsumerState<TransactionHistoryScreen> createState() =>
      _TransactionHistoryScreenState();
}

class _TransactionHistoryScreenState
    extends ConsumerState<TransactionHistoryScreen> {
  final ScrollController _scrollController = ScrollController();
  int _currentPage = 1;
  bool _hasMorePages = true;
  bool _isLoadingMore = false;
  bool _isLoading = false;
  String? _errorMessage;
  List<WalletTransaction> _allTransactions = [];
  String? _selectedFilter;
  final List<String> _filterOptions = [
    'Todas',
    'Recargas',
    'Comisiones',
    'Ajustes'
  ];

  @override
  void initState() {
    super.initState();
    _initializeAndLoad();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  // CRITICAL FIX: Initialize API service first
  Future<void> _initializeAndLoad() async {
    try {
      await ApiService.initialize();
      await _loadTransactions();
    } catch (e) {
      debugPrint('❌ Init error in history: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString().replaceAll('Exception: ', '');
        });
      }
    }
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      _loadMoreTransactions();
    }
  }

  Future<void> _loadTransactions() async {
    if (_isLoading) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _currentPage = 1;
      _hasMorePages = true;
      _allTransactions = [];
    });

    try {
      final response = await ref
          .read(walletProvider.notifier)
          .fetchTransactionsPaginated(
            page: _currentPage,
            filter: _selectedFilter,
          )
          .timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw Exception('Tiempo de espera agotado. Intenta de nuevo.');
        },
      );

      if (mounted) {
        setState(() {
          _allTransactions = response.transactions;
          _hasMorePages = response.hasMorePages;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        final errorMsg = e.toString().replaceAll('Exception: ', '');
        setState(() {
          _isLoading = false;
          _errorMessage = errorMsg;
        });
        _showErrorSnackBar('Error al cargar transacciones: $errorMsg');
      }
    }
  }

  Future<void> _loadMoreTransactions() async {
    if (_isLoadingMore || !_hasMorePages || _isLoading) return;

    setState(() {
      _isLoadingMore = true;
    });

    try {
      final response = await ref
          .read(walletProvider.notifier)
          .fetchTransactionsPaginated(
            page: _currentPage + 1,
            filter: _selectedFilter,
          )
          .timeout(const Duration(seconds: 30));

      if (mounted) {
        setState(() {
          _currentPage++;
          _allTransactions.addAll(response.transactions);
          _hasMorePages = response.hasMorePages;
          _isLoadingMore = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingMore = false;
        });
        _showErrorSnackBar('Error al cargar más transacciones');
      }
    }
  }

  Future<void> _onRefresh() async {
    await _loadTransactions();
  }

  void _onFilterChanged(String? filter) {
    setState(() {
      _selectedFilter = filter == 'Todas' ? null : filter;
    });
    _loadTransactions();
  }

  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.danger,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        action: SnackBarAction(
          label: 'Reintentar',
          textColor: Colors.white,
          onPressed: _loadTransactions,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final walletState = ref.watch(walletProvider);
    final wallet = walletState.wallet;

    return Scaffold(
      backgroundColor: AppColors.light,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.dark),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Historial de Transacciones',
          style: GoogleFonts.inter(
            color: AppColors.dark,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list, color: AppColors.primary),
            onPressed: _showFilterBottomSheet,
          ),
        ],
      ),
      body: Column(
        children: [
          if (wallet != null) _buildSummaryCard(wallet),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _onRefresh,
              color: AppColors.primary,
              child: _buildTransactionsList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(Wallet wallet) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.primaryDark],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Balance Actual',
                    style: GoogleFonts.inter(
                      color: AppColors.white.withOpacity(0.8),
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${wallet.balance} Bs',
                    style: GoogleFonts.inter(
                      color: AppColors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Icon(
                      wallet.isBlocked ? Icons.block : Icons.check_circle,
                      color: AppColors.white,
                      size: 16,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      wallet.isBlocked ? 'Bloqueado' : 'Activo',
                      style: GoogleFonts.inter(
                        color: AppColors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_selectedFilter != null) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Icon(Icons.filter_alt,
                    color: AppColors.white.withOpacity(0.8), size: 16),
                const SizedBox(width: 8),
                Text(
                  'Filtro: $_selectedFilter',
                  style: GoogleFonts.inter(
                    color: AppColors.white.withOpacity(0.8),
                    fontSize: 13,
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: () => _onFilterChanged('Todas'),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Text(
                          'Limpiar',
                          style: GoogleFonts.inter(
                            color: AppColors.white,
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(Icons.close, color: AppColors.white, size: 14),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTransactionsList() {
    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(
              color: AppColors.primary,
              strokeWidth: 3,
            ),
            SizedBox(height: 16),
            Text(
              'Cargando transacciones...',
              style: TextStyle(
                color: AppColors.surface,
                fontSize: 14,
              ),
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null && _allTransactions.isEmpty) {
      // Check if it's an auth error
      final isAuthError = _errorMessage!.toLowerCase().contains('sesión') ||
          _errorMessage!.toLowerCase().contains('autenticado');

      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isAuthError ? Icons.lock_outline : Icons.error_outline,
                size: 64,
                color: isAuthError
                    ? AppColors.warning
                    : AppColors.danger.withOpacity(0.5),
              ),
              const SizedBox(height: 16),
              Text(
                isAuthError ? 'Sesión expirada' : 'Error al cargar',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.dark,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _errorMessage!,
                style: GoogleFonts.inter(
                  color: AppColors.surface,
                  fontSize: 14,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              if (isAuthError)
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pushReplacementNamed('/login');
                  },
                  icon: const Icon(Icons.login),
                  label: const Text('Iniciar sesión'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 24, vertical: 12),
                  ),
                )
              else
                ElevatedButton.icon(
                  onPressed: _loadTransactions,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reintentar'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 24, vertical: 12),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    if (_allTransactions.isEmpty && !_isLoadingMore) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 64,
              color: AppColors.surface.withOpacity(0.5),
            ),
            const SizedBox(height: 16),
            Text(
              'No hay transacciones',
              style: GoogleFonts.inter(
                fontSize: 16,
                color: AppColors.surface,
              ),
            ),
            if (_selectedFilter != null) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => _onFilterChanged('Todas'),
                child: Text(
                  'Limpiar filtro',
                  style: GoogleFonts.inter(color: AppColors.primary),
                ),
              ),
            ],
          ],
        ),
      );
    }

    return ListView.separated(
      controller: _scrollController,
      padding: const EdgeInsets.all(16),
      itemCount: _allTransactions.length + (_hasMorePages ? 1 : 0),
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        if (index == _allTransactions.length) {
          return _buildLoadingIndicator();
        }
        return _buildTransactionCard(_allTransactions[index]);
      },
    );
  }

  Widget _buildLoadingIndicator() {
    return Container(
      padding: const EdgeInsets.all(16),
      child: const Center(
        child: CircularProgressIndicator(
          color: AppColors.primary,
        ),
      ),
    );
  }

  Widget _buildTransactionCard(WalletTransaction txn) {
    final isCredit = txn.direction == 'CREDIT';
    final color = isCredit ? AppColors.success : AppColors.danger;
    final icon = _getTransactionIcon(txn.type);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _getTransactionTitle(txn),
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: AppColors.dark,
                            ),
                          ),
                        ),
                        Text(
                          '${isCredit ? '+' : '-'}${txn.amount} Bs',
                          style: GoogleFonts.inter(
                            color: color,
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _getTypeColor(txn.type).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            _getTransactionTypeLabel(txn.type),
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: _getTypeColor(txn.type),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.access_time,
                          size: 12,
                          color: AppColors.surface.withOpacity(0.6),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          DateFormat('dd/MM/yyyy HH:mm').format(txn.createdAt),
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: AppColors.surface,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (txn.referenceId != null) ...[
            const SizedBox(height: 12),
            Divider(color: AppColors.light.withOpacity(0.5)),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.link,
                  size: 14,
                  color: AppColors.surface.withOpacity(0.6),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Referencia: ${txn.referenceId}',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.surface,
                    ),
                  ),
                ),
                if (txn.createdByAdminId != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.accent.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.admin_panel_settings,
                          size: 12,
                          color: AppColors.accent,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Admin',
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            color: AppColors.accent,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    ).animate().fadeIn(delay: (50 * _allTransactions.indexOf(txn)).ms);
  }

  void _showFilterBottomSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.surface.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Filtrar por tipo',
                style: GoogleFonts.inter(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppColors.dark,
                ),
              ),
              const SizedBox(height: 16),
              ..._filterOptions.map((filter) => _buildFilterOption(filter)),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterOption(String filter) {
    final isSelected = _selectedFilter == filter ||
        (filter == 'Todas' && _selectedFilter == null);

    return ListTile(
      onTap: () {
        Navigator.pop(context);
        _onFilterChanged(filter);
      },
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary.withOpacity(0.1)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          _getFilterIcon(filter),
          color: isSelected ? AppColors.primary : AppColors.surface,
        ),
      ),
      title: Text(
        filter,
        style: GoogleFonts.inter(
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          color: isSelected ? AppColors.primary : AppColors.dark,
        ),
      ),
      trailing: isSelected
          ? Icon(Icons.check_circle, color: AppColors.primary, size: 20)
          : null,
    );
  }

  IconData _getFilterIcon(String filter) {
    switch (filter) {
      case 'Recargas':
        return Icons.add_circle_outline;
      case 'Comisiones':
        return Icons.percent;
      case 'Ajustes':
        return Icons.settings;
      default:
        return Icons.list;
    }
  }

  IconData _getTransactionIcon(TransactionType type) {
    switch (type) {
      case TransactionType.topup:
        return Icons.add_circle_outline;
      case TransactionType.commissionDebit:
        return Icons.remove_circle_outline;
      case TransactionType.adjustment:
        return Icons.settings_outlined;
      default:
        return Icons.swap_horiz;
    }
  }

  String _getTransactionTitle(WalletTransaction txn) {
    switch (txn.type) {
      case TransactionType.topup:
        return 'Recarga de Saldo';
      case TransactionType.commissionDebit:
        return 'Comisión de Viaje';
      case TransactionType.adjustment:
        return 'Ajuste Manual';
      default:
        return 'Transacción';
    }
  }

  String _getTransactionTypeLabel(TransactionType type) {
    switch (type) {
      case TransactionType.topup:
        return 'RECARGA';
      case TransactionType.commissionDebit:
        return 'COMISIÓN';
      case TransactionType.adjustment:
        return 'AJUSTE';
      default:
        return type.name.toUpperCase();
    }
  }

  Color _getTypeColor(TransactionType type) {
    switch (type) {
      case TransactionType.topup:
        return AppColors.success;
      case TransactionType.commissionDebit:
        return AppColors.danger;
      case TransactionType.adjustment:
        return AppColors.warning;
      default:
        return AppColors.surface;
    }
  }
}
