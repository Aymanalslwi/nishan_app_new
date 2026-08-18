import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../providers/theme_provider.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../utils/app_theme.dart';
import '../l10n/app_translations.dart';
import '../utils/ad_helper.dart';
import '../utils/notifications.dart';

enum DialogType { win, loss, purchase }

class PointsSuccessDialog extends StatefulWidget {
  final String title;
  final int points;
  final String pointsLabel;
  final IconData icon;
  final Color? iconColor;
  final VoidCallback? onContinue;
  final Widget? bottomWidget;
  final String? gameName;
  final VoidCallback? onDoubleRewardAdWatched;
  final VoidCallback? onLossAdWatched;

  const PointsSuccessDialog({
    super.key,
    required this.title,
    required this.points,
    this.pointsLabel = '',
    this.icon = Icons.emoji_events_rounded,
    this.iconColor,
    this.onContinue,
    this.bottomWidget,
    this.gameName,
    this.onDoubleRewardAdWatched,
    this.onLossAdWatched,
  });

  static void show(
    BuildContext context, {
    required String title,
    required int points,
    String pointsLabel = '',
    IconData icon = Icons.emoji_events_rounded,
    Color? iconColor,
    VoidCallback? onContinue,
    Widget? bottomWidget,
    String? gameName,
    VoidCallback? onDoubleRewardAdWatched,
    VoidCallback? onLossAdWatched,
  }) {
    showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierLabel: 'Points Success',
      barrierColor: Colors.black.withValues(alpha: 0.8),
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (context, animation, secondaryAnimation) {
        return PointsSuccessDialog(
          title: title,
          points: points,
          pointsLabel: pointsLabel,
          icon: icon,
          iconColor: iconColor,
          onContinue: onContinue,
          bottomWidget: bottomWidget,
          gameName: gameName,
          onDoubleRewardAdWatched: onDoubleRewardAdWatched,
          onLossAdWatched: onLossAdWatched,
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        final scaleAnimation = Tween<double>(begin: 0.9, end: 1.0).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
        );
        final opacityAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOut),
        );
        return ScaleTransition(
          scale: scaleAnimation,
          child: FadeTransition(
            opacity: opacityAnimation,
            child: child,
          ),
        );
      },
    );
  }

  @override
  State<PointsSuccessDialog> createState() => _PointsSuccessDialogState();
}

class _PointsSuccessDialogState extends State<PointsSuccessDialog>
    with TickerProviderStateMixin {
  late DialogType _type;
  late AnimationController _animController;
  late AnimationController _confettiController;
  final List<Particle> _particles = [];
  final Random _random = Random();
  bool _isLoadingAd = false;
  
  late List<Offset> _pyramidPositions;
  bool _isInit = false;

  @override
  void initState() {
    super.initState();
    _pyramidPositions = _getPyramidPositions();

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..forward();

    _confettiController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..forward();

    _confettiController.addListener(() {
      _updateParticles();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isInit) {
      if (widget.title.contains(context.tr('successful_operation')) || widget.title.contains(context.tr('buy_action')) || widget.title.contains(context.tr('buy_shield_desc')) || widget.title.contains('عملية ناجحة') || widget.title.contains('شراء')) {
        _type = DialogType.purchase;
      } else if (widget.points <= 0) {
        _type = DialogType.loss;
      } else {
        _type = DialogType.win;
      }
      _generateParticles();
      _isInit = true;
    }
  }

  List<Offset> _getPyramidPositions() {
    List<Offset> pos = [];
    int levels = 6;
    double hSpacing = 30.0;
    double vSpacing = 16.0;
    for (int i = 0; i < levels; i++) {
      int coinsInLevel = levels - i;
      double startX = -(coinsInLevel - 1) * (hSpacing / 2);
      for (int j = 0; j < coinsInLevel; j++) {
        pos.add(Offset(startX + j * hSpacing, -(i * vSpacing)));
      }
    }
    return pos;
  }

  void _generateParticles() {
    final colors = _type == DialogType.loss 
        ? [Colors.grey.shade600, Colors.grey.shade800, Colors.redAccent.withValues(alpha: 0.5)]
        : [Color(0xFFD4AF37), Colors.amberAccent, Color(0xFF021B4A), Color(0xFF032661), Colors.white];
    
    for (int i = 0; i < 30; i++) {
      final angle = _random.nextDouble() * pi * 2;
      final speed = _random.nextDouble() * (_type == DialogType.loss ? 3 : 10) + 2;
      _particles.add(Particle(
        x: 0,
        y: -50,
        vx: cos(angle) * speed,
        vy: sin(angle) * speed,
        color: colors[_random.nextInt(colors.length)],
        size: _random.nextDouble() * 6 + 3,
        isCircle: _random.nextBool(),
        rotation: _random.nextDouble() * pi,
        spin: _random.nextDouble() * 0.2 - 0.1,
        life: 1.0,
      ));
    }
  }

  void _updateParticles() {
    setState(() {
      for (int i = _particles.length - 1; i >= 0; i--) {
        var p = _particles[i];
        p.x += p.vx;
        p.y += p.vy;
        p.vy += 0.3;
        p.vx *= 0.96;
        p.rotation += p.spin;
        p.life -= 0.015;
        if (p.life <= 0 || p.y > 600) {
          _particles.removeAt(i);
        }
      }
    });
  }

  @override
  void dispose() {
    _animController.dispose();
    _confettiController.dispose();
    super.dispose();
  }

  void _watchAd() async {
    setState(() => _isLoadingAd = true);
    
    AdHelper.showRewardedAd(
      () async { // onRewardEarned
        final authProvider = Provider.of<AuthProvider>(context, listen: false);
        final token = authProvider.token;
        
        if (token != null) {
          if (_type == DialogType.win || _type == DialogType.loss) {
            int delta = _type == DialogType.win ? widget.points : 1;
            String desc = _type == DialogType.win ? '${context.tr('double_reward_prefix')} ${widget.gameName ?? context.tr('the_game')}' : '${context.tr('compensation_reward_prefix')} ${widget.gameName ?? context.tr('the_game')}';
            
            await ApiService.updateUser(token, pointsDelta: delta, description: desc, source: 'Ad');
            await authProvider.refreshProfile();
            
            if (mounted) {
              setState(() => _isLoadingAd = false);
              Navigator.of(context).pop();
              PointsSuccessDialog.show(
                context,
                title: _type == DialogType.win ? context.tr('doubled_success') : context.tr('compensation_reward'),
                points: _type == DialogType.win ? widget.points * 2 : 1,
                gameName: widget.gameName,
              );
            }
            return;
            } else if (_type == DialogType.purchase) {
              final res = await ApiService.claimBonusTickets(token);
              if (res['success'] == true || res['status'] == 'success') {
                await authProvider.refreshProfile();
                if (mounted) {
                  AppNotifications.showSuccess(
                    context, 
                    '🎉 ${context.tr('got_10_tickets_success')}'
                  );
                }
              }
            }
        }
        
        if (mounted) {
          setState(() => _isLoadingAd = false);
          Navigator.of(context).pop();
          if (widget.onContinue != null) widget.onContinue!();
        }
      },
      () { // onAdFailedOrClosed
        if (mounted) setState(() => _isLoadingAd = false);
      },
      onAdNotReady: () {
        if (mounted) {
          setState(() => _isLoadingAd = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.tr('ad_not_ready') ?? 'الإعلان غير جاهز حالياً، جرب مرة أخرى بعد قليل.')),
          );
        }
      },
      onVpnDetected: () {
        if (mounted) {
          setState(() => _isLoadingAd = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.tr('please_disable_vpn') ?? 'يرجى إيقاف الـ VPN لمشاهدة الإعلانات واستلام المكافآت.')),
          );
        }
      },
      onExcessiveFails: () {
        if (mounted) {
          setState(() => _isLoadingAd = false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('يمكنك تجربة العروض والمهام للحصول على نقاط وتذاكر بدلاً من الإعلانات التي قد لا تتوفر دائماً.')),
          );
        }
      }
    );
  }

  void _maybeShowRewardedInterstitialAd(BuildContext context) {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final token = authProvider.token;
      if (authProvider.user?.isAdmin == true) return;

      // Capture ScaffoldMessenger state before dialog pops so we can safely show SnackBar
      final messenger = ScaffoldMessenger.of(context);
      final String desc = 'حصلت على نقطة من مشاهدة إعلان';

      // 15% probability (shows at varying intervals, very rare)
      final random = Random();
      if (random.nextDouble() < 0.15) {
        AdHelper.showRewardedAd(
          () async { // onRewardEarned
            if (token != null) {
              final updatedUser = await ApiService.updateUser(
                token,
                pointsDelta: 1,
                description: desc,
                source: 'Ad'
              );
              if (updatedUser != null) {
                await authProvider.refreshProfile();
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text('🎉 ربحت نقطة واحدة مقابل مشاهدة الإعلان!'),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            }
          },
          () { // onAdFailedOrClosed
            // Handled silently
          }
        );
      }
    } catch (_) {}
  }

  Widget _getGameIcon() {
    if (widget.gameName == null) {
      return Icon(
        widget.icon,
        size: 70,
        color: widget.iconColor ?? AppColors.gold,
        shadows: const [Shadow(color: Colors.black26, blurRadius: 10, offset: Offset(0, 4))],
      );
    }
    
    String svgPath = '';
    if (widget.gameName!.contains('عجلة') || widget.gameName!.contains('Wheel')) svgPath = 'assets/images/lucky_wheel.svg';
    else if (widget.gameName!.contains('الخدش') || widget.gameName!.contains('Scratch')) svgPath = 'assets/images/scratch_card.svg';
    else if (widget.gameName!.contains('إكس أو') || widget.gameName!.contains('Tic') || widget.gameName!.contains('X vs O') || widget.gameName!.contains('X') || widget.gameName!.contains('O')) svgPath = 'assets/images/tic_tac_toe.svg';
    else if (widget.gameName!.contains('تحدي') || widget.gameName!.contains('Challenge') || widget.gameName!.contains('Soccer')) svgPath = 'assets/images/head_soccer.svg';
    
    if (svgPath.isNotEmpty) {
      return SvgPicture.asset(
        svgPath,
        width: 120,
        height: 120,
        fit: BoxFit.contain,
      );
    }
    
    return const Text('🏆', style: TextStyle(fontSize: 80));
  }

  // ─────────────────────────────────────────────────────────────────────────
  // PURCHASE FULLSCREEN DIALOG (Only for buying points)
  // ─────────────────────────────────────────────────────────────────────────
  Widget _buildPurchaseFullScreen(BuildContext context, bool isDark, int currentBalance) {
    final bgDark = isDark ? AppColors.darkBg : AppColors.lightBg; 
    final bgCenter = isDark ? AppColors.darkSurface : AppColors.lightElevated; 
    final receiveBtnColor = context.dynamicPrimary; 

    return Dialog.fullscreen(
      backgroundColor: Colors.transparent, 
      child: Container(
        decoration: BoxDecoration(
          color: bgDark,
          gradient: RadialGradient(
            colors: [bgCenter, bgDark],
            radius: 1.0,
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ─── TOP AREA: USER BALANCE ───
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const SizedBox(width: 48), // Spacer
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.black.withValues(alpha: 0.3) : Colors.black.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: isDark ? Colors.white12 : Colors.black12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$currentBalance',
                            style: TextStyle(
                              color: isDark ? Colors.white : AppColors.royalBlue,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Image.asset('assets/images/nishan_coin.png', width: 48, height: 48),
                        ],
                      ),
                    ),
                  ],
                ),
                
                const SizedBox(height: 20),
                
                // ─── POINTS TEXT (Elegant App Style) ───
                Text(
                  widget.title.replaceAll(RegExp(r'[^\w\s\u0600-\u06FF!]'), '').trim(),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: isDark ? Colors.white : AppColors.royalBlue,
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 12),
                
                Text(
                  context.tr('points_added').replaceAll('{points}', widget.points.toString()).replaceAll('{label}', widget.pointsLabel.isEmpty ? context.tr('point_suffix') : widget.pointsLabel),
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(
                    color: AppColors.gold, 
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    shadows: [
                      Shadow(color: Colors.black45, offset: Offset(0, 2), blurRadius: 4), 
                    ],
                  ),
                ),
                
                const SizedBox(height: 20),

                // ─── MIDDLE AREA: PYRAMID ANIMATION ───
                Expanded(
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Elegant Glow Background
                      Container(
                        width: 300,
                        height: 300,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.gold.withValues(alpha: 0.15),
                              blurRadius: 100,
                              spreadRadius: 20,
                            )
                          ]
                        ),
                      ),
                      
                      // Falling Confetti
                      CustomPaint(
                        size: const Size(double.infinity, double.infinity),
                        painter: ParticlePainter(_particles),
                      ),
                      
                      // Elegant Native Coin Pyramid
                      AnimatedBuilder(
                        animation: _animController,
                        builder: (context, child) {
                          double t = _animController.value;
                          return SizedBox(
                            width: 260,
                            height: 300,
                            child: Stack(
                              alignment: Alignment.bottomCenter,
                              clipBehavior: Clip.none,
                              children: List.generate(_pyramidPositions.length, (index) {
                                double delay = index * 0.03; 
                                double duration = 0.4;
                                double dropProgress = ((t - delay) / duration).clamp(0.0, 1.0);
                                double curvedDrop = Curves.bounceOut.transform(dropProgress);
                                
                                Offset targetPos = _pyramidPositions[index];
                                double startY = -400.0;
                                double currentY = startY + (targetPos.dy - startY) * curvedDrop;
                                
                                return Positioned(
                                  bottom: 120 - currentY, 
                                  left: 130 - 24 + targetPos.dx, 
                                  child: Transform.scale(
                                    scale: dropProgress > 0 ? 1.0 : 0.0,
                                    child: Image.asset(
                                      'assets/images/nishan_coin.png',
                                      width: 48,
                                      height: 48,
                                    ),
                                  ),
                                );
                              }),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),

                // ─── BOTTOM AREA: BUTTONS ───
                const SizedBox(height: 20),
                Row(
                  textDirection: TextDirection.rtl, 
                  children: [
                    // Main "Receive" Button
                    Expanded(
                      child: Container(
                        height: 56,
                        decoration: BoxDecoration(
                          color: receiveBtnColor,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black45,
                              offset: const Offset(0, 5), 
                            )
                          ],
                        ),
                        child: ElevatedButton(
                          onPressed: () {
                            _maybeShowRewardedInterstitialAd(context);
                            Navigator.of(context).pop();
                            if (widget.onContinue != null) widget.onContinue!();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: Text(
                            context.tr('receive_btn'),
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ),
                      ),
                    ),
                    
                    const SizedBox(width: 16),

                    // Ad Button
                    InkWell(
                      onTap: _isLoadingAd ? null : _watchAd,
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        height: 56,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B), 
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0xFFB45309), 
                              offset: Offset(0, 5),
                            )
                          ],
                        ),
                        child: _isLoadingAd 
                          ? const Center(child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.play_arrow_rounded,
                                  color: Colors.white,
                                  size: 24,
                                ),
                                const SizedBox(width: 4),
                                const Text(
                                  '+10 ',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                Icon(
                                  Icons.local_activity_rounded,
                                  color: Colors.white.withValues(alpha: 0.9),
                                  size: 16,
                                ),
                              ],
                            ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // GAME REWARD DIALOG (Small, elegant dialog for mini-games)
  // ─────────────────────────────────────────────────────────────────────────
  Widget _buildGameRewardDialog(BuildContext context, bool isDark) {
    final bgDark = AppColors.darkSurface;
    final borderColor = isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05);
    final mainColor = _type == DialogType.loss ? Colors.grey.shade500 : context.dynamicPrimary;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      child: Container(
        padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
        decoration: BoxDecoration(
          color: isDark ? bgDark : Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: borderColor, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: isDark ? Colors.black.withValues(alpha: 0.3) : AppColors.royalBlue.withValues(alpha: 0.08),
              blurRadius: 30,
              offset: const Offset(0, 15),
            ),
          ],
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Icon Animation Area
              SizedBox(
                height: 120,
                child: Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.none,
                  children: [
                    CustomPaint(
                      size: const Size(150, 150),
                      painter: ParticlePainter(_particles),
                    ),
                    AnimatedBuilder(
                      animation: _animController,
                      builder: (context, child) {
                        double t = _animController.value;
                        if (_type == DialogType.loss) {
                          double shake = sin(t * pi * 8) * (1.0 - t.clamp(0.0, 1.0)) * 6;
                          return Transform.translate(
                            offset: Offset(shake, 0),
                            child: Icon(Icons.sentiment_dissatisfied_rounded, size: 64, color: Colors.grey.shade400),
                          );
                        } else {
                          double scale = Curves.elasticOut.transform(t);
                          return Transform.scale(
                            scale: scale,
                            child: Container(
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [AppColors.gold.withValues(alpha: 0.3), Colors.transparent],
                                ),
                              ),
                              child: _getGameIcon(),
                            ),
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Title
              Text(
                widget.title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isDark ? Colors.white : Colors.black87,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),

              // Points
              if (_type != DialogType.loss)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '+',
                      style: TextStyle(color: mainColor, fontSize: 24, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      widget.points.toString(),
                      style: TextStyle(color: mainColor, fontSize: 42, fontWeight: FontWeight.w900, height: 1.0),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      widget.pointsLabel.isEmpty ? context.tr('point_suffix') : widget.pointsLabel,
                      style: TextStyle(color: mainColor, fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              
              const SizedBox(height: 24),

              // Buttons
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 52,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: _type == DialogType.loss ? Colors.grey.shade700 : mainColor,
                      ),
                      child: ElevatedButton(
                        onPressed: () {
                          _maybeShowRewardedInterstitialAd(context);
                          Navigator.of(context).pop();
                          if (widget.onContinue != null) widget.onContinue!();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        child: Text(context.tr('done_btn'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                      ),
                    ),
                  ),
                ],
              ),
              
              if (_type == DialogType.win && widget.onDoubleRewardAdWatched != null) ...[
                const SizedBox(height: 12),
                SizedBox(
                  height: 52,
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _isLoadingAd ? null : _watchAd,
                    icon: _isLoadingAd ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.play_circle_fill_rounded, color: Colors.white),
                    label: Text(context.tr('watch_ad_double_reward'), style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orangeAccent,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
              ],
              
              if (_type == DialogType.loss && widget.onLossAdWatched != null) ...[
                const SizedBox(height: 12),
                SizedBox(
                  height: 52,
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _isLoadingAd ? null : _watchAd,
                    icon: _isLoadingAd ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.play_circle_fill_rounded, color: Colors.white),
                    label: Text(context.tr('watch_ad_win_point'), style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orangeAccent,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final currentBalance = Provider.of<AuthProvider>(context).user?.points ?? 0;

    if (_type == DialogType.purchase) {
      return _buildPurchaseFullScreen(context, isDark, currentBalance);
    } else {
      return _buildGameRewardDialog(context, isDark);
    }
  }
}

class Particle {
  double x, y, vx, vy, size, rotation, spin, life;
  Color color;
  bool isCircle;
  Particle({
    required this.x, required this.y, required this.vx, required this.vy,
    required this.color, required this.size, required this.isCircle,
    required this.rotation, required this.spin, required this.life,
  });
}

class ParticlePainter extends CustomPainter {
  final List<Particle> particles;
  ParticlePainter(this.particles);

  @override
  void paint(Canvas canvas, Size size) {
    if (particles.isEmpty) return;

    final cx = size.width / 2;
    final cy = size.height / 2;
    final paint = Paint();
    
    for (var p in particles) {
      if (p.life <= 0) continue;
      paint.color = p.color.withValues(alpha: p.life.clamp(0.0, 1.0));
      canvas.save();
      canvas.translate(cx + p.x, cy + p.y);
      canvas.rotate(p.rotation);
      if (p.isCircle) {
        canvas.drawCircle(Offset.zero, p.size / 2, paint);
      } else {
        canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 1.5), paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(ParticlePainter oldDelegate) => true;
}
