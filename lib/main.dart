import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'core/constants/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'providers/auth_provider.dart';
import 'providers/wallet_provider.dart';
import 'providers/earnings_provider.dart';
import 'providers/job_provider.dart';
import 'providers/driver_provider.dart';
import 'providers/settings_provider.dart';
import 'screens/splash/splash_screen.dart';
import 'services/api_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await ApiService.initialize();
    debugPrint('ApiService initialized');
  } catch (e) {
    debugPrint('Failed to initialize ApiService: $e');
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

class _MyAppState extends ConsumerState<MyApp> with WidgetsBindingObserver {
  bool _isInitializing = true;
  String? _initError;

  // CRITICAL FIX: Track app lifecycle to handle resume
  AppLifecycleState? _lastLifecycleState;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeApp();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // CRITICAL FIX: Handle app lifecycle changes
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    debugPrint('App lifecycle changed: $state (last: $_lastLifecycleState)');

    // When app resumes from background
    if (_lastLifecycleState == AppLifecycleState.paused &&
        (state == AppLifecycleState.resumed ||
            state == AppLifecycleState.inactive)) {
      debugPrint('App resumed from background - refreshing jobs...');

      // CRITICAL FIX: Re-fetch available jobs when app resumes
      // WebSocket jobs are ephemeral and get lost when connection drops
      final driverState = ref.read(driverProvider);
      final driverId = driverState.profile?.id;

      if (driverId != null) {
        // Use microtask to avoid blocking UI
        Future.microtask(() async {
          final jobNotifier = ref.read(jobProvider.notifier);

          // This method handles:
          // 1. Re-fetching available jobs from REST API
          // 2. Re-checking active delivery
          // 3. Ensuring WebSocket reconnection
          await jobNotifier.onAppResumed();
        });
      }
    }

    _lastLifecycleState = state;
  }

  Future<void> _initializeApp() async {
    try {
      final isAuth = await ApiService.isAuthenticated();
      if (!isAuth) {
        debugPrint('No auth token found');
        setState(() => _isInitializing = false);
        return;
      }

      debugPrint('Auth token exists - Pre-loading data...');

      // CRITICAL: Load profile FIRST before any other operations
      await ref.read(driverProvider.notifier).fetchProfile();

      final driverState = ref.read(driverProvider);
      final driverId = driverState.profile?.id;

      // Load other data in parallel
      await Future.wait<void>([
        ref.read(jobProvider.notifier).fetchJobHistory(),
        ref.read(jobProvider.notifier).getActiveDelivery(),
        ref.read(jobProvider.notifier).fetchAvailableJobs(),
        ref.read(earningsProvider.notifier).loadEarnings(),
        ref.read(walletProvider.notifier).fetchWallet(),
      ]);

      // CRITICAL FIX: Initialize WebSocket AFTER all data is loaded
      // and use addPostFrameCallback to ensure UI is built
      if (driverId != null) {
        debugPrint('Scheduling WebSocket init for driver: $driverId');
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            ref.read(jobProvider.notifier).initializeWebSocket(driverId);
          }
        });
      } else {
        debugPrint('No driver ID found, skipping WebSocket init');
      }

      debugPrint('App initialized successfully');

      if (mounted) {
        setState(() => _isInitializing = false);
      }
    } catch (e) {
      debugPrint('Error in _initializeApp: $e');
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
                    style: TextStyle(color: AppColors.white, fontSize: 14),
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
                    const Icon(Icons.error_outline,
                        color: AppColors.white, size: 64),
                    const SizedBox(height: 16),
                    Text(
                      'Error de inicializacion',
                      style: GoogleFonts.inter(
                        color: AppColors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _initError!,
                      style:
                          const TextStyle(color: AppColors.white, fontSize: 14),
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
