// lib/main.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/constants/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'providers/auth_provider.dart';
import 'providers/wallet_provider.dart';
import 'providers/earnings_provider.dart';
import 'providers/job_provider.dart';
import 'providers/driver_provider.dart'; // ADD THIS - was missing
import 'providers/settings_provider.dart';
import 'screens/splash/splash_screen.dart';
import 'services/api_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // CRITICAL FIX: Initialize ApiService first to preload auth token
  try {
    await ApiService.initialize();
    debugPrint('✅ ApiService initialized in main.dart');
  } catch (e) {
    debugPrint('❌ Failed to initialize ApiService: $e');
  }

  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );

  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends ConsumerStatefulWidget {
  const MyApp({super.key});

  @override
  ConsumerState<MyApp> createState() => _MyAppState();
}

class _MyAppState extends ConsumerState<MyApp> {
  bool _isInitializing = true;
  String? _initError;

  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  /// DIRECT LOAD: Initialize auth and pre-fetch all critical data including job history
  Future<void> _initializeApp() async {
    try {
      // Step 1: Check auth
      final isAuth = await ApiService.isAuthenticated();
      if (!isAuth) {
        debugPrint('🔐 No auth token found');
        setState(() => _isInitializing = false);
        return;
      }

      debugPrint('🔐 Auth token exists - Pre-loading critical data...');

      // Step 2: PRE-FETCH ALL CRITICAL DATA in parallel
      // This ensures data is loaded BEFORE HomeScreen builds
      await Future.wait<void>([
        ref.read(jobProvider.notifier).fetchJobHistory(),
        ref.read(jobProvider.notifier).getActiveDelivery(),
        ref.read(jobProvider.notifier).fetchAvailableJobs(),
        ref.read(driverProvider.notifier).fetchProfile(),
        ref.read(earningsProvider.notifier).loadEarnings(),
        ref
            .read(walletProvider.notifier)
            .fetchWallet(), // FIXED: was loadWallet()
      ]);

      debugPrint(
          '✅ All critical data pre-loaded (jobs, history, active, available)');

      if (mounted) {
        setState(() => _isInitializing = false);
      }
    } catch (e) {
      debugPrint('❌ Error in _initializeApp: $e');
      if (mounted) {
        setState(() {
          _isInitializing = false;
          _initError = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Show initialization loading (covers data pre-fetching)
    if (_isInitializing) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.primary, AppColors.primaryDark],
              ),
            ),
            child: const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: AppColors.white),
                  SizedBox(height: 16),
                  Text(
                    'Loading your data...',
                    style: TextStyle(
                      color: AppColors.white,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (_initError != null) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.primary, AppColors.primaryDark],
              ),
            ),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: AppColors.white,
                      size: 64,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Error de inicialización',
                      style: TextStyle(
                        color: AppColors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _initError!,
                      style: const TextStyle(
                        color: AppColors.white,
                        fontSize: 14,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: () {
                        setState(() {
                          _isInitializing = true;
                          _initError = null;
                        });
                        _initializeApp();
                      },
                      icon: const Icon(Icons.refresh),
                      label: const Text('Reintentar'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.white,
                        foregroundColor: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final settings = ref.watch(settingsProvider);

    if (settings.isLoading) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.primary, AppColors.primaryDark],
              ),
            ),
            child: const Center(
              child: CircularProgressIndicator(color: AppColors.white),
            ),
          ),
        ),
      );
    }

    return MaterialApp(
      title: 'Avaroa Delivery',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const SplashScreen(),
    );
  }
}
