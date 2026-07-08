import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';
import '../services/iap_service.dart';
import '../utils/app_theme.dart';
import '../utils/notifications.dart';
import '../widgets/points_success_dialog.dart';
import '../widgets/rocket_celebration.dart';
import '../l10n/app_translations.dart';
import '../widgets/glowing_background.dart';

class PurchaseBalanceScreen extends StatefulWidget {
  const PurchaseBalanceScreen({super.key});

  @override
  State<PurchaseBalanceScreen> createState() => _PurchaseBalanceScreenState();
}

class _PurchaseBalanceScreenState extends State<PurchaseBalanceScreen> {
  int? _processingPoints;
  final IAPService _iapService = IAPService();

  @override
  void initState() {
    super.initState();
    _iapService.initialize(
      context,
      onPurchaseSuccess: (points) {
        if (mounted) {
          setState(() => _processingPoints = null);
          AppNotifications.showSuccess(context, '🎉 ${context.tr('operation_completed_successfully') ?? 'تمت عملية الشراء بنجاح!'}');
          Navigator.of(context).pop(points);
        }
      },
      onPurchaseFailed: (error) {
        if (mounted) {
          setState(() => _processingPoints = null);
          AppNotifications.showError(context, error);
        }
      },
    );
  }

  @override
  void dispose() {
    _iapService.dispose();
    super.dispose();
  }

  Future<void> _purchasePoints(int points, double price) async {
    setState(() => _processingPoints = points);

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final token = authProvider.token;

    if (token == null) {
      setState(() => _processingPoints = null);
      AppNotifications.showInfo(context, context.tr('please_login_first'));
      return;
    }

    try {
      // 1. Fetch available Play Store products
      final products = await _iapService.getProducts();
      final String targetIdHyphen = 'nishan-points-$points';
      final String targetIdUnderscore = 'nishan_points_$points';
      
      final product = products.firstWhere(
        (p) => p.id == targetIdHyphen || p.id == targetIdUnderscore,
        orElse: () => throw Exception('Product not found on Play Store'),
      );
      
      // 2. Launch Google Play In-App Purchase Flow
      await _iapService.buyPoints(product);
    } catch (e) {
      // 3. Fallback to simulation/server transaction if not in Google Play environment or setup is pending
      final updatedUser = await ApiService.updateUser(
        token, 
        pointsDelta: points, 
        description: context.tr('buy_points_desc').replaceAll('{points}', points.toString()), 
        source: 'Purchase'
      );

      setState(() => _processingPoints = null);

      if (updatedUser != null) {
        await authProvider.refreshProfile();
        if (mounted) {
          AppNotifications.showInfo(context, 'تم محاكاة عملية الشراء بنجاح (وضع التجربة)');
          Navigator.of(context).pop(points);
        }
      } else {
        if (mounted) {
          AppNotifications.showError(context, context.tr('server_connection_failed'));
        }
      }
    }
  }

  List<Map<String, dynamic>> get _packages => [
    {
      'points': 1000,
      'price': 1.00,
      'title': context.tr('package_title').replaceAll('{points}', '1000'),
      'subtitle': context.tr('package_subtitle'),
      'image': 'assets/images/nishan_coin.png',
      'isPopular': true,
      'gradientColors': [context.dynamicPrimary, AppColors.secondary],
    },
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.user;
    final currentPoints = user?.points ?? 0;

    // Theme Colors configuration
    final bgColor = isDark ? AppColors.darkBg : AppColors.lightBg;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final mutedTextColor = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    final cardColor = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final borderCol = isDark ? AppColors.darkBorder.withValues(alpha: 0.15) : AppColors.lightBorder;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        color: bgColor,
        child: Stack(
          children: [
            const GlowingBackground(),
            Scaffold(
              backgroundColor: Colors.transparent,
              appBar: AppBar(
          title: Text(
            context.tr('buy_points_title'),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 18,
              color: textColor,
              fontFamily: 'Outfit',
            ),
          ),
          elevation: 0,
          backgroundColor: Colors.transparent,
          foregroundColor: textColor,
          centerTitle: true,
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Balance Header Card ─────────────────────────────────────
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: const Color(0xFFD4AF37).withValues(alpha: isDark ? 0.35 : 0.5),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFD4AF37).withValues(alpha: isDark ? 0.08 : 0.04),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.gold.withValues(alpha: 0.12),
                            ),
                            child: Image.asset(
                              'assets/images/nishan_coin.png',
                              width: 60,
                              height: 60,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            context.tr('current_points_balance'),
                            style: TextStyle(
                              color: mutedTextColor,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        NumberFormat.decimalPattern('en').format(currentPoints),
                        style: const TextStyle(
                          color: AppColors.gold,
                          fontSize: 38,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        context.tr('purchase_description_test'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: mutedTextColor,
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Section Label
                Text(
                  context.tr('available_packages'),
                  style: TextStyle(
                    color: textColor,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),

                // ── Package List ────────────────────────────────────────────
                ..._packages.map((pkg) {
                  final int points = pkg['points'];
                  final double price = pkg['price'];
                  final String title = pkg['title'];
                  final String subtitle = pkg['subtitle'];
                  final String imagePath = pkg['image'] ?? 'assets/images/nishan_coin.png';
                  final bool isPopular = pkg['isPopular'];
                  final List<Color> gradientColors = pkg['gradientColors'];
                  final bool isThisProcessing = _processingPoints == points;
                  final bool anyProcessing = _processingPoints != null;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isPopular
                            ? AppColors.accent.withValues(alpha: 0.8)
                            : borderCol,
                        width: isPopular ? 2.0 : 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: isPopular
                              ? AppColors.accent.withValues(alpha: isDark ? 0.08 : 0.03)
                              : Colors.black.withValues(alpha: isDark ? 0.2 : 0.02),
                          blurRadius: 15,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      children: [
                        // Popular label ribbon
                        if (isPopular)
                          Positioned(
                            left: 0,
                            top: 0,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                              decoration: const BoxDecoration(
                                color: AppColors.accent,
                                borderRadius: const BorderRadius.only(
                                  bottomRight: Radius.circular(12),
                                ),
                              ),
                              child: Text(
                                context.tr('most_popular_badge'),
                                style: TextStyle(
                                  color: Colors.black,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.all(18.0),
                          child: Row(
                            children: [
                              // Pack Icon
                              Container(
                                width: 80,
                                height: 80,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    colors: [
                                      gradientColors[0].withValues(alpha: 0.15),
                                      gradientColors[1].withValues(alpha: 0.05),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  border: Border.all(
                                    color: gradientColors[0].withValues(alpha: 0.2),
                                    width: 1.5,
                                  ),
                                ),
                                child: Center(
                                  child: Image.asset(
                                    imagePath,
                                    width: 64,
                                    height: 64,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 16),

                              // Pack Details
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      title,
                                      style: TextStyle(
                                        color: textColor,
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${NumberFormat.decimalPattern('en').format(points)} ${context.tr('point_suffix')}',
                                      style: TextStyle(
                                        color: gradientColors[0],
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      subtitle,
                                      style: TextStyle(
                                        color: mutedTextColor,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // Purchase Button
                              GestureDetector(
                                onTap: (anyProcessing || isThisProcessing)
                                    ? null
                                    : () => _purchasePoints(points, price),
                                child: Container(
                                  height: 44,
                                  padding: const EdgeInsets.symmetric(horizontal: 18),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: gradientColors,
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                    borderRadius: BorderRadius.circular(14),
                                    boxShadow: [
                                      BoxShadow(
                                        color: gradientColors[0].withValues(alpha: 0.35),
                                        blurRadius: 10,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Center(
                                    child: isThisProcessing
                                        ? const SizedBox(
                                            height: 18,
                                            width: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                            ),
                                          )
                                        : Text(
                                            '\$${price.toStringAsFixed(2)}',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),

                const SizedBox(height: 16),

                // Cancel Button
                TextButton(
                  onPressed: _processingPoints != null ? null : () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: Text(
                    context.tr('cancel'),
                    style: TextStyle(
                      color: mutedTextColor,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
      ],
      ),
      ),
    );
  }
}
