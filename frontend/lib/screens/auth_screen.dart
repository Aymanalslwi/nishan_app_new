import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/locale_provider.dart';
import '../utils/app_theme.dart';
import '../utils/constants.dart';
import '../utils/notifications.dart';
import '../l10n/app_translations.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../widgets/glowing_background.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> with TickerProviderStateMixin {
  bool _isLogin = true;
  bool _obscurePwd = true;
  bool _obscureConfirm = true;
  final _formKey = GlobalKey<FormState>();

  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _otpController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _otpSent = false;
  int _countdown = 0;
  Timer? _timer;
  bool _sendingOtp = false;

  late AnimationController _bgController;
  late Animation<double> _bgRotation;

  @override
  void initState() {
    super.initState();
    _bgController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 30),
    )..repeat();
    _bgRotation = Tween<double>(begin: 0, end: 2 * math.pi).animate(_bgController);
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _otpController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _timer?.cancel();
    _bgController.dispose();
    super.dispose();
  }

  void _startCountdown() {
    setState(() => _countdown = 60);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_countdown > 0) {
        setState(() => _countdown--);
      } else {
        _timer?.cancel();
      }
    });
  }

  Future<void> _sendVerificationCode() async {
    if (_emailController.text.trim().isEmpty || !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}').hasMatch(_emailController.text.trim())) {
      AppNotifications.showError(context, context.tr('enter_valid_email_first'));
      return;
    }

    setState(() => _sendingOtp = true);

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    
    final result = await authProvider.sendOtp(_emailController.text.trim());

    setState(() => _sendingOtp = false);

    if (result['status'] == 'success') {
      setState(() => _otpSent = true);
      _startCountdown();

      String devInfo = '';
      // Hide dev_code in release mode for production security
      // if (result['dev_code'] != null) {
      //   devInfo = ' ${context.tr('dev_code_prefix')} ${result['dev_code']}';
      // }

      if (mounted) {
        AppNotifications.showSuccess(context, '${context.tr('otp_sent_success')}$devInfo');
      }
    } else {
      if (mounted) {
        AppNotifications.showError(context, result['message'] ?? context.tr('otp_send_failed'));
      }
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    if (_isLogin) {
      final success = await authProvider.login(
        _usernameController.text.trim(),
        _passwordController.text,
      );

      if (!mounted) return;

      if (success) {
        Navigator.pushReplacementNamed(context, '/home');
      } else {
        AppNotifications.showError(context, authProvider.error ?? context.tr('login_failed'));
      }
    } else {
      if (_passwordController.text != _confirmPasswordController.text) {
        AppNotifications.showError(context, context.tr('passwords_do_not_match'));
        return;
      }

      if (!_otpSent) {
        AppNotifications.showInfo(context, context.tr('please_send_otp_first'));
        return;
      }

      final success = await authProvider.register(
        _usernameController.text.trim(),
        _passwordController.text,
        email: _emailController.text.trim(),
        otpCode: _otpController.text.trim(),
      );

      if (!mounted) return;

      if (success) {
        Navigator.pushReplacementNamed(context, '/home');
      } else {
        AppNotifications.showError(context, authProvider.error ?? context.tr('register_failed'));
      }
    }
  }

  Future<void> _handleGoogleSignIn() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    
    final success = await authProvider.googleSignIn();

    if (!mounted) return;

    if (success) {
      Navigator.pushReplacementNamed(context, '/home');
    } else {
      AppNotifications.showError(context, authProvider.error ?? context.tr('google_sign_in_failed'));
    }
  }

  Future<void> _continueAsGuest() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    await authProvider.guestMode();
    if (mounted) {
      Navigator.pushReplacementNamed(context, '/home');
    }
  }

  Future<void> _contactSupportWhatsApp() async {
    final number = await ApiService.getWhatsAppNumber();
    if (number == null || number.trim().isEmpty) {
      if (mounted) {
        AppNotifications.showError(
          context,
          Localizations.localeOf(context).languageCode == 'ar'
              ? 'لم يتم تحديد رقم واتساب للدعم في الإعدادات بعد.'
              : 'WhatsApp support number is not configured in settings.',
        );
      }
      return;
    }
    
    // Clean number (remove non-digits, keeping plus if present)
    final cleanNum = number.replaceAll(RegExp(r'[^\d+]'), '');
    final url = 'https://wa.me/$cleanNum';
    final uri = Uri.parse(url);
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        throw 'Could not launch URL';
      }
    } catch (_) {
      if (mounted) {
        AppNotifications.showError(
          context,
          Localizations.localeOf(context).languageCode == 'ar'
              ? 'عذراً، فشل فتح تطبيق واتساب. تأكد من تثبيته.'
              : 'Failed to open WhatsApp. Please ensure it is installed.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = Provider.of<AuthProvider>(context).isLoading;
    final isGoogleLoading = Provider.of<AuthProvider>(context).isGoogleLoading;
    final isDark = Provider.of<ThemeProvider>(context).isDark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBg : AppColors.lightBg,
      body: Stack(
        children: [
          // ── Animated background glows ──────────────────────────────────
          AnimatedBuilder(
            animation: _bgRotation,
            builder: (context, child) {
              return Stack(
                children: [
                  const GlowingBackground(),
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _DotGridPainter(
                        color: isDark ? Colors.white.withValues(alpha: 0.025) : Colors.black.withValues(alpha: 0.025),
                        angle: _bgRotation.value * 0.05,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),

          // ── Content ────────────────────────────────────────────────────
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Brand Logo
                      Center(
                        child: Container(
                          width: 90,
                          height: 90,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFD4AF37).withValues(alpha: isDark ? 0.4 : 0.2),
                                blurRadius: 24,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(45),
                            child: Image.asset(
                              'assets/images/logo.png',
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Brand Name
                      Center(
                        child: Text(
                          'NISHAN',
                          style: TextStyle(
                            color: isDark ? Colors.white : AppColors.lightTextPrimary,
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 4.0,
                            fontFamily: 'Outfit',
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Center(
                        child: Text(
                          _isLogin ? context.tr('welcome_to_nishan') : context.tr('create_account_start_now'),
                          style: TextStyle(
                            color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      const SizedBox(height: 32),

                      // ── Form Card ──────────────────────────────────────
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkSurface.withValues(alpha: 0.9) : AppColors.lightSurface.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: isDark ? const Color(0xFF3B82F6).withValues(alpha: 0.18) : AppColors.royalBlue.withValues(alpha: 0.12),
                            width: 1.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: isDark ? Colors.black.withValues(alpha: 0.4) : Colors.grey.withValues(alpha: 0.1),
                              blurRadius: 30,
                              offset: const Offset(0, 12),
                            ),
                            BoxShadow(
                              color: context.dynamicPrimary.withValues(alpha: isDark ? 0.05 : 0.02),
                              blurRadius: 20,
                              spreadRadius: -5,
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Username or Email
                            _buildDarkField(
                              controller: _usernameController,
                              label: _isLogin ? context.tr('username_or_email') : context.tr('username'),
                              icon: Icons.person_outline_rounded,
                              validator: (v) => v == null || v.isEmpty ? context.tr('field_required') : null,
                            ),

                            if (!_isLogin) ...[
                              const SizedBox(height: 14),
                              // Email
                              _buildDarkField(
                                controller: _emailController,
                                label: context.tr('email'),
                                icon: Icons.email_outlined,
                                keyboardType: TextInputType.emailAddress,
                                validator: (v) {
                                  if (v == null || v.isEmpty) return context.tr('email_required');
                                  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}').hasMatch(v)) {
                                    return context.tr('enter_valid_email');
                                  }
                                  return null;
                                },
                              ),
                              
                              const SizedBox(height: 14),
                              // OTP + Resend Button
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: _buildDarkField(
                                      controller: _otpController,
                                      label: context.tr('otp_code_label'),
                                      icon: Icons.security_outlined,
                                      keyboardType: TextInputType.number,
                                      validator: (v) {
                                        if (!_isLogin && (v == null || v.isEmpty)) {
                                          return context.tr('required');
                                        }
                                        return null;
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  SizedBox(
                                    height: 52, // Match the height of the TextFormField
                                    child: ElevatedButton(
                                      onPressed: (_countdown > 0 || _sendingOtp) ? null : _sendVerificationCode,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: _otpSent
                                            ? const Color(0xFFD4AF37).withValues(alpha: 0.2)
                                            : const Color(0xFFD4AF37),
                                        foregroundColor: _otpSent ? const Color(0xFFD4AF37) : Colors.white,
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                        padding: const EdgeInsets.symmetric(horizontal: 16),
                                        elevation: 0,
                                      ),
                                      child: _sendingOtp
                                          ? const SizedBox(
                                              width: 18,
                                              height: 18,
                                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                                            )
                                          : Text(
                                              _countdown > 0 ? '$_countdown ${context.tr('seconds_short')}' : (_otpSent ? context.tr('resend') : context.tr('send')),
                                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                                            ),
                                    ),
                                  ),
                                ],
                              ),
                            ],

                            const SizedBox(height: 14),
                            // Password
                            _buildDarkField(
                              controller: _passwordController,
                              label: context.tr('password'),
                              icon: Icons.lock_outline_rounded,
                              obscureText: _obscurePwd,
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePwd ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                  color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                                  size: 20,
                                ),
                                onPressed: () => setState(() => _obscurePwd = !_obscurePwd),
                              ),
                              validator: (v) => v == null || v.isEmpty ? context.tr('password_required') : null,
                            ),

                            if (!_isLogin) ...[
                              const SizedBox(height: 14),
                              _buildDarkField(
                                controller: _confirmPasswordController,
                                label: context.tr('confirm_password'),
                                icon: Icons.lock_clock_outlined,
                                obscureText: _obscureConfirm,
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscureConfirm ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                    color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                                    size: 20,
                                  ),
                                  onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                                ),
                                validator: (v) => v == null || v.isEmpty ? context.tr('confirm_password_required') : null,
                              ),
                            ],

                            const SizedBox(height: 24),

                            // Submit Button
                            _GradientButton(
                              onTap: (isLoading || _sendingOtp) ? null : _submit,
                              isLoading: isLoading,
                              label: _isLogin ? context.tr('login_button') : context.tr('register_button'),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Google Sign In Divider
                      Row(
                        children: [
                          Expanded(child: Divider(color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.08))),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Text(
                              context.tr('or_continue_with'),
                              style: TextStyle(
                                color: isDark ? Colors.white.withValues(alpha: 0.3) : AppColors.lightTextMuted,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          Expanded(child: Divider(color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.08))),
                        ],
                      ),

                      const SizedBox(height: 20),

                      // Google Button
                      GestureDetector(
                        onTap: (isLoading || isGoogleLoading) ? null : _handleGoogleSignIn,
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isDark ? Colors.white.withValues(alpha: 0.08) : AppColors.lightBorder,
                            ),
                            boxShadow: isDark ? [] : [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.03),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (isGoogleLoading)
                                SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: isDark ? Colors.white : context.dynamicPrimary,
                                  ),
                                )
                              else
                                SvgPicture.asset(
                                  'assets/images/google.svg',
                                  width: 24,
                                  height: 24,
                                ),
                              const SizedBox(width: 8),
                              Text(
                                'Google',
                                style: TextStyle(
                                  color: isDark ? Colors.white : AppColors.lightTextPrimary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Toggle Login/Register
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _isLogin = !_isLogin;
                            _formKey.currentState?.reset();
                          });
                        },
                        child: Text(
                          _isLogin ? context.tr('no_account_register') : context.tr('have_account_login'),
                          style: TextStyle(
                            color: isDark ? const Color(0xFFD4AF37) : AppColors.royalBlue,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),

                      const SizedBox(height: 8),

                      // Guest Button
                      TextButton(
                        onPressed: _continueAsGuest,
                        child: Text(
                          context.tr('continue_as_guest'),
                          style: TextStyle(
                            color: isDark ? Colors.white.withValues(alpha: 0.5) : AppColors.lightTextMuted,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),

                      // WhatsApp Support Link
                      const SizedBox(height: 12),
                      GestureDetector(
                        onTap: _contactSupportWhatsApp,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF25D366).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: const Color(0xFF25D366).withValues(alpha: 0.2)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.chat_bubble_outline_rounded,
                                size: 14,
                                color: Color(0xFF25D366),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                Localizations.localeOf(context).languageCode == 'ar' ? 'تواصل مع الدعم عبر واتساب' : 'Contact Support via WhatsApp',
                                style: const TextStyle(
                                  color: Color(0xFF25D366),
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // ── Settings Buttons (Language & Theme) ───────────────────────────
          PositionedDirectional(
            top: 10,
            end: 16,
            child: SafeArea(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _SettingsIconButton(
                    icon: Icons.language_rounded,
                    onPressed: () {
                      Provider.of<LocaleProvider>(context, listen: false).toggleLocale();
                    },
                    isDark: isDark,
                  ),
                  const SizedBox(width: 12),
                  _SettingsIconButton(
                    icon: isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                    onPressed: () {
                      Provider.of<ThemeProvider>(context, listen: false).toggleTheme();
                    },
                    isDark: isDark,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDarkField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool obscureText = false,
    TextInputType? keyboardType,
    Widget? suffixIcon,
    String? Function(String?)? validator,
  }) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      style: TextStyle(color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted, fontSize: 13),
        prefixIcon: Icon(icon, color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted, size: 20),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: isDark ? AppColors.darkElevated : AppColors.lightElevated,
        contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: isDark ? Colors.white.withValues(alpha: 0.07) : AppColors.lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: isDark ? const Color(0xFF3B82F6) : AppColors.royalBlue, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFFF5252)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFFF5252), width: 1.5),
        ),
      ),
      validator: validator,
    );
  }
}

// ── Gradient CTA Button ───────────────────────────────────────────────────
class _GradientButton extends StatefulWidget {
  final VoidCallback? onTap;
  final bool isLoading;
  final String label;

  const _GradientButton({required this.onTap, required this.isLoading, required this.label});

  @override
  State<_GradientButton> createState() => _GradientButtonState();
}

class _GradientButtonState extends State<_GradientButton> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 120));
    _scale = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? const Color(0xFF3B82F6) : AppColors.royalBlue;
    final goldColor = const Color(0xFFD4AF37);
    return GestureDetector(
      onTapDown: (_) => _ctrl.forward(),
      onTapUp: (_) {
        _ctrl.reverse();
        widget.onTap?.call();
      },
      onTapCancel: () => _ctrl.reverse(),
      child: AnimatedBuilder(
        animation: _scale,
        builder: (context, child) => Transform.scale(
          scale: _scale.value,
          child: child,
        ),
        child: Container(
          height: 52,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [primaryColor, goldColor],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: primaryColor.withValues(alpha: 0.4),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Center(
            child: widget.isLoading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                  )
                : Text(
                    widget.label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

// ── Dot Grid Background Painter ───────────────────────────────────────────
class _DotGridPainter extends CustomPainter {
  final Color color;
  final double angle;
  _DotGridPainter({required this.color, required this.angle});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    const spacing = 30.0;
    const dotRadius = 1.5;

    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(angle);
    canvas.translate(-size.width / 2, -size.height / 2);

    for (double x = -spacing; x < size.width + spacing; x += spacing) {
      for (double y = -spacing; y < size.height + spacing; y += spacing) {
        canvas.drawCircle(Offset(x, y), dotRadius, paint);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DotGridPainter oldDelegate) => oldDelegate.angle != angle;
}

// ── Settings Icon Button Widget ──────────────────────────────────────────
class _SettingsIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onPressed;
  final bool isDark;

  const _SettingsIconButton({
    required this.icon,
    required this.onPressed,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = isDark 
        ? Colors.white.withValues(alpha: 0.05) 
        : Colors.black.withValues(alpha: 0.05);
    final iconColor = isDark ? const Color(0xFFD4AF37) : AppColors.royalBlue;

    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        shape: BoxShape.circle,
        border: Border.all(
          color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
          width: 1,
        ),
      ),
      child: IconButton(
        icon: Icon(icon, color: iconColor, size: 20),
        onPressed: onPressed,
        constraints: const BoxConstraints(
          minWidth: 40,
          minHeight: 40,
        ),
        padding: EdgeInsets.zero,
        splashRadius: 20,
      ),
    );
  }
}
