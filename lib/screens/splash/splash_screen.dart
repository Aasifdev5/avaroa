// lib/screens/splash/splash_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/auth_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/api_service.dart';
import '../onboarding/onboarding_screen.dart';
import '../auth/login_screen.dart';
import '../main_screen.dart';
import '../debug/websocket_test_screen.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();

    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
    );

    _initializeApp();
  }

  Future<void> _initializeApp() async {
    // Show splash for minimum 2 seconds
    await Future.delayed(const Duration(seconds: 2));

    if (!mounted) return;

    final settings = ref.read(settingsProvider);

    // Check if user has seen onboarding
    if (!settings.hasSeenOnboarding) {
      _navigate(const OnboardingScreen());
      return;
    }

    // Check if user is authenticated
    final isAuthenticated = await ApiService.isAuthenticated();

    if (isAuthenticated) {
      // Validate the session
      final authNotifier = ref.read(authProvider.notifier);
      final isValid = await authNotifier.validateSession();

      if (!mounted) return;

      if (isValid) {
        _navigate(const MainScreen());
      } else {
        _navigate(const LoginScreen());
      }
    } else {
      _navigate(const LoginScreen());
    }
  }

  void _navigate(Widget screen) {
    if (!mounted) return;

    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => screen,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
        transitionDuration: const Duration(milliseconds: 600),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.brandDarkBlue,
      body: Stack(
        children: [
          /// Background Gradient
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppColors.brandBlue, AppColors.brandDarkBlue],
              ),
            ),
          ),

          SafeArea(
            child: SizedBox.expand(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Spacer(flex: 2),

                  /// Branding Section
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildLogo(),
                      _buildTagline(),
                      const SizedBox(height: 16),
                      _buildPricingPill(),
                    ],
                  ),

                  const Spacer(flex: 3),

                  /// Loading
                  Padding(
                    padding: const EdgeInsets.only(bottom: 40),
                    child: _buildLoadingIndicator(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLogo() {
    return Image.asset(
      'assets/icon-removebg.png',
      width: 280,
      fit: BoxFit.contain,
    )
        .animate()
        .scale(
          duration: 700.ms,
          curve: Curves.easeOutBack,
          begin: const Offset(0.85, 0.85),
          end: const Offset(1, 1),
        )
        .fadeIn(duration: 500.ms);
  }

  Widget _buildTagline() {
    return Text(
      'DELIVERY & LOGÍSTICA',
      style: GoogleFonts.inter(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: AppColors.white.withOpacity(0.9),
        letterSpacing: 5,
      ),
    ).animate().fadeIn(delay: 300.ms).slideY(begin: 0.1, end: 0);
  }

  Widget _buildPricingPill() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.brandYellow.withOpacity(0.12),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(
          color: AppColors.brandYellow.withOpacity(0.4),
          width: 1,
        ),
      ),
      child: Text(
        '1.20 Bs/min • 13% comisión',
        style: GoogleFonts.inter(
          fontSize: 13,
          color: AppColors.brandYellow,
          fontWeight: FontWeight.w700,
        ),
      ),
    ).animate().fadeIn(delay: 500.ms).scale(begin: const Offset(0.95, 0.95));
  }

  Widget _buildLoadingIndicator() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 160,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              minHeight: 3,
              backgroundColor: AppColors.white.withOpacity(0.1),
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppColors.brandYellow,
              ),
            ),
          ),
        ).animate(onPlay: (c) => c.repeat()).shimmer(duration: 2.seconds),
        const SizedBox(height: 16),
        Text(
          'CARGANDO',
          style: GoogleFonts.inter(
            color: AppColors.white.withOpacity(0.4),
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 2,
          ),
        ),
      ],
    );
  }
}
