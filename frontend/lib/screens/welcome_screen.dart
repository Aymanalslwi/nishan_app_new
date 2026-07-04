import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../utils/app_theme.dart';
import '../l10n/app_translations.dart';
import '../widgets/glowing_background.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  late final AuthProvider _authProvider;

  @override
  void initState() {
    super.initState();
    // listener will be attached in didChangeDependencies where provider is available
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _authProvider = Provider.of<AuthProvider>(context);

    // If already authenticated or guest, go straight to home
    if (_authProvider.isAuthenticated || _authProvider.isGuest) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Navigator.pushReplacementNamed(context, '/home');
      });
      return;
    }

    // Otherwise, listen for changes (e.g., AuthProvider.init/refreshProfile)
    _authProvider.addListener(_authListener);
  }

  void _authListener() {
    if (_authProvider.isAuthenticated || _authProvider.isGuest) {
      // Stop listening and navigate
      _authProvider.removeListener(_authListener);
      if (mounted) {
        Navigator.pushReplacementNamed(context, '/home');
      }
    }
  }

  @override
  void dispose() {
    // remove listener if still attached
    try {
      _authProvider.removeListener(_authListener);
    } catch (_) {}
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkBg : AppColors.lightBg,
        ),
        child: Stack(
          children: [
            const GlowingBackground(),
            SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Spacer(),
                // App Icon/Logo with premium glows matching login page
                Container(
                  width: 240,
                  height: 240,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: context.dynamicPrimary.withValues(alpha: isDark ? 0.25 : 0.12),
                        blurRadius: 50,
                        spreadRadius: 10,
                      ),
                      BoxShadow(
                        color: AppColors.accent.withValues(alpha: isDark ? 0.2 : 0.08),
                        blurRadius: 30,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(120),
                    child: Image.asset(
                      'assets/images/logo.png',
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(height: 32),
                // App Name
                Text(
                  'Nishan',
                  style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                        color: isDark ? Colors.white : AppColors.lightTextPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 48,
                      ),
                ),
                const SizedBox(height: 16),
                // Subtitle
                Text(
                  context.tr('welcome_subtitle_2'),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: isDark ? Colors.white.withValues(alpha: 0.9) : AppColors.lightTextMuted,
                      ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                // Demo Badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.2) : Colors.black.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    context.tr('demo_version'),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: isDark ? Colors.white : AppColors.lightTextPrimary,
                        ),
                  ),
                ),
                const Spacer(),
                // Start Button with premium glowing gradient matching login
                GestureDetector(
                  onTap: () {
                    Navigator.pushReplacementNamed(context, '/auth');
                  },
                  child: Container(
                    width: double.infinity,
                    height: 54,
                    decoration: BoxDecoration(
                      gradient: context.dynamicPrimaryGradient,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: context.dynamicPrimary.withValues(alpha: 0.4),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Text(
                        context.tr('start_button'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
        ],
        ),
      ),
    );
  }
}
