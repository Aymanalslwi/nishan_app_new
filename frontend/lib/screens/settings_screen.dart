import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../widgets/user_avatar.dart';
import '../services/storage_service.dart';
import '../services/api_service.dart';
import '../utils/app_theme.dart';
import '../utils/notifications.dart';
import '../providers/theme_provider.dart';
import '../providers/locale_provider.dart';
import '../utils/constants.dart';
import 'edit_profile_screen.dart';
import 'change_password_screen.dart';
import 'purchase_balance_screen.dart';
import 'support_list_screen.dart';
import '../l10n/app_translations.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final isDark = Provider.of<ThemeProvider>(context).isDark;

    final bgColor    = isDark ? AppColors.darkBg      : AppColors.lightBg;
    final primary    = isDark ? const Color(0xFF3B82F6) : AppColors.royalBlue;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(
          context.tr('settings_title'),
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            fontFamily: 'Outfit',
            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
          ),
        ),
        elevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
        centerTitle: true,
      ),
      body: Stack(
        children: [


          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildProfileCard(context, authProvider, isDark, primary),
                const SizedBox(height: 20),

                _SettingsGroup(
                  title: context.tr('general_settings'),
                  isDark: isDark,
                  primary: primary,
                  children: const [
                    _LanguageTile(),
                    _DividerLine(),
                    _ThemeTile(),
                    _DividerLine(),
                    _ChargeBalanceTile(),
                  ],
                ),
                const SizedBox(height: 14),

                if (!authProvider.isGuest && authProvider.user?.hasUsedPromoCode == false) ...[
                  _SettingsGroup(
                    title: 'المكافآت والهدايا', // Hardcoded for now since it's a new feature
                    isDark: isDark,
                    primary: primary,
                    children: const [
                      _PromoCodeTile(),
                    ],
                  ),
                  const SizedBox(height: 14),
                ],

                _SettingsGroup(
                  title: context.tr('account_security'),
                  isDark: isDark,
                  primary: primary,
                  children: [
                    if (!authProvider.isGuest && authProvider.user?.registrationSource != 'Google') ...[
                      const _ChangePasswordTile(),
                      const _DividerLine(),
                    ],
                    _buildSecurityStatusTile(context, authProvider, isDark, primary),
                  ],
                ),
                const SizedBox(height: 14),

                _SettingsGroup(
                  title: context.tr('support_info'),
                  isDark: isDark,
                  primary: primary,
                  children: [
                    const _AboutTile(),
                    const _DividerLine(),
                    const _SupportTile(),
                    const _DividerLine(),
                    const _WhatsAppSupportTile(),
                    const _DividerLine(),
                    _buildTermsTile(context, isDark, primary),
                    const _DividerLine(),
                    const _PrivacyPolicyTile(),
                    const _DividerLine(),
                    const _OpenSourceLicensesTile(),
                  ],
                ),
                const SizedBox(height: 24),

                _LogoutButton(authProvider: authProvider, isDark: isDark, primary: primary),
                if (!authProvider.isGuest) ...[
                  const SizedBox(height: 12),
                  _DeleteAccountButton(authProvider: authProvider, isDark: isDark, primary: primary),
                ],
                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileCard(BuildContext context, AuthProvider authProvider, bool isDark, Color primary) {
    final user = authProvider.user;
    final isGuest = authProvider.isGuest;

    final cardBg     = isDark ? AppColors.darkSurface  : AppColors.lightSurface;
    final textColor  = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final mutedColor = isDark ? AppColors.darkTextMuted   : AppColors.lightTextMuted;
    final borderColor = isDark 
        ? const Color(0xFFD4AF37).withOpacity(0.3)
        : AppColors.royalBlue.withOpacity(0.12);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: borderColor, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: (isDark ? const Color(0xFFD4AF37) : primary).withOpacity(isDark ? 0.06 : 0.04),
            blurRadius: 20,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              // Avatar with gradient ring
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: isDark 
                        ? [const Color(0xFF3B82F6), const Color(0xFF60A5FA)] 
                        : [AppColors.royalBlue, const Color(0xFF3B82F6)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: const UserAvatar(radius: 36),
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
                            isGuest ? context.tr('guest_user') : user?.username ?? context.tr('nishan_explorer'),
                            style: TextStyle(
                              color: textColor,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (!isGuest)
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: const Color(0xFFD4AF37).withOpacity(0.15),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: const Color(0xFFD4AF37).withOpacity(0.3),
                                width: 1,
                              ),
                            ),
                            child: IconButton(
                              icon: const Icon(Icons.edit_note_rounded, color: Color(0xFFD4AF37), size: 20),
                              padding: EdgeInsets.zero,
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (context) => const EditProfileScreen()),
                                ).then((value) {
                                  if (value == true) authProvider.init();
                                });
                              },
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isGuest
                            ? Colors.grey.withOpacity(0.12)
                            : const Color(0xFFD4AF37).withOpacity(0.12),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isGuest 
                              ? Colors.grey.withOpacity(0.2) 
                              : const Color(0xFFD4AF37).withOpacity(0.3),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isGuest ? Icons.hourglass_empty_rounded : Icons.verified_user_rounded,
                            color: isGuest ? Colors.grey : const Color(0xFFD4AF37),
                            size: 12,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isGuest ? context.tr('unregistered_guest') : context.tr('verified_account'),
                            style: TextStyle(
                              color: isGuest ? Colors.grey : const Color(0xFFD4AF37),
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!isGuest && user != null) ...[
                      const SizedBox(height: 6),
                    InkWell(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: user.nishanId));
                        AppNotifications.showSuccess(context, context.tr('id_copied_success'));
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF032661) : Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: const Color(0xFFD4AF37).withOpacity(0.25),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.copy_rounded, color: Color(0xFFD4AF37), size: 12),
                            const SizedBox(width: 4),
                            Text(
                              'ID: ${user.nishanId}',
                              style: const TextStyle(
                                color: Color(0xFFD4AF37),
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Divider(color: isDark ? AppColors.darkBorder : AppColors.lightBorder, height: 1),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0A3780).withValues(alpha: 0.2) : Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: const Color(0xFFD4AF37).withValues(alpha: isDark ? 0.35 : 0.5),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFD4AF37).withValues(alpha: isDark ? 0.05 : 0.02),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD4AF37).withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Image.asset('assets/images/nishan_coin.png', width: 26, height: 26),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr('points_balance'),
                            style: TextStyle(
                              color: isDark ? const Color(0xFF9CA3AF) : const Color(0xFF4B5563),
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            NumberFormat.decimalPattern('en').format(user?.points ?? 0),
                            style: const TextStyle(
                              color: Color(0xFFD4AF37),
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              fontFamily: 'Outfit',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (!isGuest && user?.email != null) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Divider(color: isDark ? Colors.white10 : Colors.black12, height: 1),
                  ),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD4AF37).withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.email_outlined, 
                          color: Color(0xFFD4AF37),
                          size: 16,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr('email'),
                              style: TextStyle(
                                color: isDark ? const Color(0xFF9CA3AF) : const Color(0xFF4B5563),
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              user?.email ?? '',
                              style: TextStyle(
                                color: isDark ? Colors.white : AppColors.royalBlue,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSecurityStatusTile(BuildContext context, AuthProvider authProvider, bool isDark, Color primary) {
    final isGuest = authProvider.isGuest;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    return ListTile(
      leading: _IconBox(icon: Icons.shield_outlined, color: Colors.green, isDark: isDark),
      title: Text(context.tr('security_status'), style: TextStyle(color: textColor, fontSize: 14)),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isGuest
              ? Colors.red.withValues(alpha: 0.1)
              : Colors.green.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          isGuest ? context.tr('unverified') : context.tr('otp_completed'),
          style: TextStyle(
            color: isGuest ? Colors.red : Colors.green,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildTermsTile(BuildContext context, bool isDark, Color primary) {
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    return ListTile(
      leading: _IconBox(icon: Icons.description_outlined, color: primary, isDark: isDark),
      title: Text(context.tr('terms_conditions'), style: TextStyle(color: textColor, fontSize: 14)),
      trailing: Icon(Icons.chevron_right_rounded, color: isDark ? Colors.white.withValues(alpha: 0.15) : Colors.black.withValues(alpha: 0.15)),
      onTap: () {
        showDialog(
          context: context,
          builder: (context) => _ThemedDialog(
            isDark: isDark,
            primary: primary,
            title: context.tr('terms_conditions'),
            content: context.tr('terms_intro') +
                context.tr('term_1') +
                context.tr('term_2') +
                context.tr('term_3') +
                context.tr('term_4') +
                context.tr('term_5'),
          ),
        );
      },
    );
  }
}

// ── Settings Group ────────────────────────────────────────────────────────
class _SettingsGroup extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final bool isDark;
  final Color primary;

  const _SettingsGroup({
    required this.title,
    required this.children,
    required this.isDark,
    required this.primary,
  });

  @override
  Widget build(BuildContext context) {
    final cardBg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border = isDark 
        ? const Color(0xFF3B82F6).withOpacity(0.15) 
        : AppColors.lightBorder;

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: (isDark ? const Color(0xFF3B82F6) : Colors.black).withOpacity(isDark ? 0.02 : 0.01),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 14,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD4AF37),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    color: Color(0xFFD4AF37),
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          ...children,
        ],
      ),
    );
  }
}

// ── Icon Box ─────────────────────────────────────────────────────────────
class _IconBox extends StatelessWidget {
  final IconData icon;
  final Color color;
  final bool isDark;
  const _IconBox({required this.icon, required this.color, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, color: color, size: 18),
    );
  }
}

// ── Stat Badge ────────────────────────────────────────────────────────────
class _StatBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  const _StatBadge({required this.icon, required this.color, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final labelColor = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    final valueColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(color: labelColor, fontSize: 10)),
          const SizedBox(height: 2),
          Text(
            value,
            textAlign: TextAlign.center,
            style: TextStyle(color: valueColor, fontSize: 12, fontWeight: FontWeight.bold),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

// ── Divider ───────────────────────────────────────────────────────────────
class _DividerLine extends StatelessWidget {
  const _DividerLine();

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    return Divider(
      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
      height: 1,
      indent: 16,
      endIndent: 16,
    );
  }
}

// ── Language Tile ─────────────────────────────────────────────────────────
class _LanguageTile extends StatelessWidget {
  const _LanguageTile();

  @override
  Widget build(BuildContext context) {
    final localeProvider = Provider.of<LocaleProvider>(context);
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final primary = isDark ? const Color(0xFF3B82F6) : AppColors.royalBlue;

    return ListTile(
      leading: _IconBox(icon: Icons.language_rounded, color: primary, isDark: isDark),
      title: Text(context.tr('app_language'), style: TextStyle(color: textColor, fontSize: 14)),
      trailing: DropdownButton<String>(
        value: localeProvider.locale.languageCode,
        dropdownColor: isDark ? AppColors.darkSurface : Colors.white,
        underline: const SizedBox(),
        style: TextStyle(color: primary, fontSize: 13, fontWeight: FontWeight.bold),
        items: [
          DropdownMenuItem(
            value: 'ar',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildLangIcon('ع', primary),
                const SizedBox(width: 10),
                const Text('العربية', style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          DropdownMenuItem(
            value: 'en',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildLangIcon('EN', primary),
                const SizedBox(width: 10),
                const Text('English', style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ],
        onChanged: (value) {
          if (value != null) localeProvider.setLocale(value);
        },
      ),
    );
  }

  Widget _buildLangIcon(String text, Color primary) {
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [primary, primary.withValues(alpha: 0.6)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.3),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 13,
        ),
      ),
    );
  }
}

// ── Theme Tile ────────────────────────────────────────────────────────────
class _ThemeTile extends StatelessWidget {
  const _ThemeTile();

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final primary = isDark ? const Color(0xFF3B82F6) : AppColors.royalBlue;

    return Consumer<ThemeProvider>(
      builder: (context, themeProvider, _) {
        return ListTile(
          leading: _IconBox(
            icon: themeProvider.isDark ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
            color: primary,
            isDark: isDark,
          ),
          title: Text(context.tr('dark_mode'), style: TextStyle(color: textColor, fontSize: 14)),
          trailing: Switch.adaptive(
            value: themeProvider.isDark,
            activeColor: primary,
            onChanged: (v) => themeProvider.toggleTheme(),
          ),
        );
      },
    );
  }
}

// ── Promo Code Tile ───────────────────────────────────────────────────────
class _PromoCodeTile extends StatefulWidget {
  const _PromoCodeTile();

  @override
  State<_PromoCodeTile> createState() => _PromoCodeTileState();
}

class _PromoCodeTileState extends State<_PromoCodeTile> {
  bool _isLoading = false;

  void _showPromoCodeDialog(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context, listen: false).isDark;
    final primary = isDark ? const Color(0xFF3B82F6) : AppColors.royalBlue;
    final bgColor = isDark ? AppColors.darkSurface : Colors.white;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    
    final TextEditingController codeController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              backgroundColor: bgColor,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: Row(
                children: [
                  Icon(Icons.card_giftcard, color: primary),
                  const SizedBox(width: 10),
                  Text(
                    'كود الهدية / الإحالة',
                    style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'إذا كان لديك كود هدية أو إحالة، أدخله هنا للحصول على نقاط إضافية. (يُسمح بكود واحد لكل حساب)',
                    style: TextStyle(color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted, fontSize: 13, height: 1.5),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: codeController,
                    style: TextStyle(color: textColor),
                    decoration: InputDecoration(
                      hintText: 'أدخل الكود هنا...',
                      hintStyle: TextStyle(color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted),
                      filled: true,
                      fillColor: isDark ? AppColors.darkBg : AppColors.lightBg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(context.tr('cancel'), style: const TextStyle(color: Colors.grey)),
                ),
                ElevatedButton(
                  onPressed: _isLoading ? null : () async {
                    final code = codeController.text.trim();
                    if (code.isEmpty) return;

                    setStateDialog(() => _isLoading = true);

                    try {
                      final authProvider = Provider.of<AuthProvider>(context, listen: false);
                      final response = await ApiService.applyPromoCode(code, authProvider.token!);
                      
                      setStateDialog(() => _isLoading = false);
                      
                      if (response['status'] == 'success') {
                        Navigator.pop(ctx);
                        AppNotifications.showSuccess(context, response['message']);
                        authProvider.init(); // refresh points
                      } else {
                        AppNotifications.showError(context, response['message'] ?? 'حدث خطأ');
                      }
                    } catch (e) {
                      setStateDialog(() => _isLoading = false);
                      AppNotifications.showError(context, 'خطأ في الاتصال');
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: _isLoading 
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Text('تفعيل الكود', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ],
            );
          }
        );
      }
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    return ListTile(
      leading: _IconBox(
        icon: Icons.card_giftcard_rounded,
        color: const Color(0xFFEC4899),
        isDark: isDark,
      ),
      title: Text('كود الهدية / الإحالة', style: TextStyle(color: textColor, fontSize: 14)),
      trailing: const Icon(Icons.chevron_right_rounded, color: Colors.grey),
      onTap: () => _showPromoCodeDialog(context),
    );
  }
}

// ── Change Password Tile ──────────────────────────────────────────────────
class _ChangePasswordTile extends StatelessWidget {
  const _ChangePasswordTile();

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final primary = isDark ? const Color(0xFF3B82F6) : AppColors.royalBlue;

    return ListTile(
      leading: _IconBox(icon: Icons.lock_outline_rounded, color: primary, isDark: isDark),
      title: Text(context.tr('change_password'), style: TextStyle(color: textColor, fontSize: 14)),
      trailing: Icon(Icons.chevron_right_rounded, color: isDark ? Colors.white.withValues(alpha: 0.15) : Colors.black.withValues(alpha: 0.15)),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const ChangePasswordScreen()),
        );
      },
    );
  }
}

// ── About Tile ────────────────────────────────────────────────────────────
class _AboutTile extends StatelessWidget {
  const _AboutTile();

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final primary = isDark ? const Color(0xFF3B82F6) : AppColors.royalBlue;

    return ListTile(
      leading: _IconBox(icon: Icons.info_outline_rounded, color: primary, isDark: isDark),
      title: Text(context.tr('about_app'), style: TextStyle(color: textColor, fontSize: 14)),
      trailing: Icon(Icons.chevron_right_rounded, color: isDark ? Colors.white.withValues(alpha: 0.15) : Colors.black.withValues(alpha: 0.15)),
      onTap: () {
        showDialog(
          context: context,
          builder: (context) => _ThemedDialog(
            isDark: isDark,
            primary: primary,
            title: context.tr('about_app'),
            content: '${context.tr('app_name')} (${context.tr('version_label')} ${AppConstants.appVersion})\n\n'
                '${context.tr('all_rights_reserved')}',
          ),
        );
      },
    );
  }
}

// ── Support Tile ──────────────────────────────────────────────────────────
class _SupportTile extends StatelessWidget {
  const _SupportTile();

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final primary = isDark ? const Color(0xFF3B82F6) : AppColors.royalBlue;

    return ListTile(
      leading: _IconBox(icon: Icons.support_agent_rounded, color: primary, isDark: isDark),
      title: Text(context.tr('technical_support'), style: TextStyle(color: textColor, fontSize: 14)),
      trailing: Icon(Icons.chevron_right_rounded, color: isDark ? Colors.white.withValues(alpha: 0.15) : Colors.black.withValues(alpha: 0.15)),
      onTap: () {
        Navigator.push(context, MaterialPageRoute(builder: (_) => const SupportListScreen()));
      },
    );
  }
}

// ── WhatsApp Support Tile ────────────────────────────────────────────────
class _WhatsAppSupportTile extends StatelessWidget {
  const _WhatsAppSupportTile();

  Future<void> _contactSupportWhatsApp(BuildContext context) async {
    final number = await ApiService.getWhatsAppNumber();
    if (number == null || number.trim().isEmpty) {
      if (context.mounted) {
        AppNotifications.showError(
          context,
          Localizations.localeOf(context).languageCode == 'ar'
              ? 'لم يتم تحديد رقم واتساب للدعم في الإعدادات بعد.'
              : 'WhatsApp support number is not configured in settings.',
        );
      }
      return;
    }
    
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
      if (context.mounted) {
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
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    return ListTile(
      leading: _IconBox(icon: Icons.chat_bubble_outline_rounded, color: const Color(0xFF25D366), isDark: isDark),
      title: Text(
        Localizations.localeOf(context).languageCode == 'ar' ? 'تواصل مع الدعم عبر واتساب' : 'Contact Support via WhatsApp',
        style: TextStyle(color: textColor, fontSize: 14)
      ),
      trailing: Icon(Icons.chevron_right_rounded, color: isDark ? Colors.white.withValues(alpha: 0.15) : Colors.black.withValues(alpha: 0.15)),
      onTap: () => _contactSupportWhatsApp(context),
    );
  }
}

// ── Themed Dialog ──────────────────────────────────────────────────────────
class _ThemedDialog extends StatelessWidget {
  final bool isDark;
  final Color primary;
  final String title;
  final String content;
  const _ThemedDialog({required this.isDark, required this.primary, required this.title, required this.content});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        title,
        style: TextStyle(
          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
          fontWeight: FontWeight.bold,
        ),
      ),
      content: Text(
        content,
        style: TextStyle(
          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
          fontSize: 13,
          height: 1.5,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.tr('ok_button'), style: TextStyle(color: primary, fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }
}

// ── Logout Button ─────────────────────────────────────────────────────────
class _LogoutButton extends StatelessWidget {
  final AuthProvider authProvider;
  final bool isDark;
  final Color primary;
  const _LogoutButton({required this.authProvider, required this.isDark, required this.primary});

  @override
  Widget build(BuildContext context) {
    final isGuest = authProvider.isGuest;
    final activeColor = isGuest ? primary : Colors.redAccent;

    return SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton.icon(
        icon: Icon(isGuest ? Icons.login_rounded : Icons.logout_rounded, size: 18),
        label: Text(
          isGuest ? context.tr('login_button') : context.tr('logout'),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: activeColor,
          side: BorderSide(color: activeColor, width: 1.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        onPressed: () async {
          if (isGuest) {
            Navigator.pushReplacementNamed(context, '/auth');
            return;
          }

          final confirm = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: Text(
                context.tr('logout'),
                style: TextStyle(
                  color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: Text(
                context.tr('logout_confirmation'),
                style: TextStyle(
                  color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                  fontSize: 13,
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text(
                    context.tr('cancel'),
                    style: TextStyle(
                      color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(
                    context.tr('logout'),
                    style: const TextStyle(
                      color: Colors.redAccent,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          );

          if (confirm == true) {
            await authProvider.logout();
            if (context.mounted) {
              Navigator.pushReplacementNamed(context, '/auth');
            }
          }

        },
      ),
    );
  }
}

// ── Charge Balance Tile ──────────────────────────────────────────────────
class _ChargeBalanceTile extends StatelessWidget {
  const _ChargeBalanceTile();

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final primary = isDark ? const Color(0xFF3B82F6) : AppColors.royalBlue;

    return ListTile(
      leading: _IconBox(icon: Icons.account_balance_wallet_rounded, color: primary, isDark: isDark),
      title: Text(context.tr('buy_tickets'), style: TextStyle(color: textColor, fontSize: 14)),
      trailing: Icon(Icons.chevron_right_rounded, color: isDark ? Colors.white.withValues(alpha: 0.15) : Colors.black.withValues(alpha: 0.15)),
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const PurchaseBalanceScreen()),
        );
      },
    );
  }
}

// ── Privacy Policy Tile ───────────────────────────────────────────────────
class _PrivacyPolicyTile extends StatelessWidget {
  const _PrivacyPolicyTile();

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final primary = isDark ? const Color(0xFF3B82F6) : AppColors.royalBlue;

    return ListTile(
      leading: _IconBox(icon: Icons.privacy_tip_outlined, color: primary, isDark: isDark),
      title: Text(context.tr('privacy_policy'), style: TextStyle(color: textColor, fontSize: 14)),
      trailing: Icon(Icons.chevron_right_rounded, color: isDark ? Colors.white.withValues(alpha: 0.15) : Colors.black.withValues(alpha: 0.15)),
      onTap: () {
        showDialog(
          context: context,
          builder: (context) => _ThemedDialog(
            isDark: isDark,
            primary: primary,
            title: context.tr('privacy_policy'),
            content: context.tr('app_name') + ' Privacy Policy\n\n'
                '1. Data Collection: We collect your email and username for authentication.\n'
                '2. Usage: Your data is used exclusively to maintain your account and game progress.\n'
                '3. Third Parties: We do not share your personal data with third parties.\n'
                '4. Security: Your information is encrypted and securely stored.\n'
                '5. Data Deletion: You may request account deletion at any time via the "Delete Account" button, which permanently removes all your data from our servers.',
          ),
        );
      },
    );
  }
}

class _OpenSourceLicensesTile extends StatelessWidget {
  const _OpenSourceLicensesTile();

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final primary = isDark ? const Color(0xFF3B82F6) : AppColors.royalBlue;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';

    return ListTile(
      leading: _IconBox(icon: Icons.description_outlined, color: primary, isDark: isDark),
      title: Text(
        isAr ? 'تراخيص الألعاب والمصادر المفتوحة' : 'Open Source & Game Licenses',
        style: TextStyle(color: textColor, fontSize: 14),
      ),
      trailing: Icon(Icons.chevron_right_rounded, color: isDark ? Colors.white.withValues(alpha: 0.15) : Colors.black.withValues(alpha: 0.15)),
      onTap: () {
        showDialog(
          context: context,
          builder: (context) => _ThemedDialog(
            isDark: isDark,
            primary: primary,
            title: isAr ? 'التراخيص المفتوحة (MIT)' : 'Open Source Licenses (MIT)',
            content:
                'Nishan Instant Mini-Games (2048 Rush, Brick Breaker, Turbo Dodge, Memory Flip) '
                'are self-contained original implementations distributed under the MIT License.\n\n'
                'Permission is granted, free of charge, to use, copy, modify, and distribute '
                'without restriction, provided the copyright notice and permission notice remain intact.\n\n'
                'Third-party Flutter packages are used in compliance with their respective MIT / BSD / Apache-2.0 licenses.',
          ),
        );
      },
    );
  }
}

// ── Delete Account Button ────────────────────────────────────────────────
class _DeleteAccountButton extends StatefulWidget {
  final AuthProvider authProvider;
  final bool isDark;
  final Color primary;
  const _DeleteAccountButton({required this.authProvider, required this.isDark, required this.primary});

  @override
  State<_DeleteAccountButton> createState() => _DeleteAccountButtonState();
}

class _DeleteAccountButtonState extends State<_DeleteAccountButton> {
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton.icon(
        icon: _isLoading 
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.redAccent))
            : const Icon(Icons.delete_forever_rounded, size: 18),
        label: Text(
          context.tr('delete_account'),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.redAccent,
          side: const BorderSide(color: Colors.redAccent, width: 1.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        onPressed: _isLoading ? null : () async {
          final confirm = await showDialog<bool>(
            context: context,
            builder: (context) {
              final isArabic = Localizations.localeOf(context).languageCode == 'ar';
              final requiredWord = isArabic ? 'حذف' : 'delete';
              String typedWord = '';
              return StatefulBuilder(
                builder: (context, setStateDialog) {
                  return AlertDialog(
                    backgroundColor: widget.isDark ? AppColors.darkSurface : Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    title: Text(
                      context.tr('delete_account_confirm_title'),
                      style: TextStyle(
                        color: widget.isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          context.tr('delete_account_confirm_msg'),
                          style: TextStyle(
                            color: widget.isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          context.tr('type_to_confirm').replaceAll('{word}', requiredWord),
                          style: TextStyle(
                            color: widget.isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          onChanged: (val) {
                            setStateDialog(() {
                              typedWord = val.trim().toLowerCase();
                            });
                          },
                          style: TextStyle(color: widget.isDark ? Colors.white : Colors.black),
                          decoration: InputDecoration(
                            hintText: requiredWord,
                            hintStyle: TextStyle(color: widget.isDark ? Colors.white38 : Colors.black38),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: widget.isDark ? Colors.white24 : Colors.black26),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Colors.redAccent),
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          ),
                        ),
                      ],
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: Text(
                          context.tr('cancel'),
                          style: TextStyle(
                            color: widget.isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: typedWord == requiredWord ? () => Navigator.pop(context, true) : null,
                        child: Text(
                          context.tr('delete_account'),
                          style: TextStyle(
                            color: typedWord == requiredWord ? Colors.redAccent : Colors.grey,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          );

          if (confirm == true) {
            setState(() => _isLoading = true);
            final response = await ApiService.deleteAccount();
            
            if (!mounted) return;
            setState(() => _isLoading = false);

            if (response['statusCode'] == 200 || response['statusCode'] == 204) {
              AppNotifications.showSuccess(context, context.tr('account_deleted_success'));
              await widget.authProvider.logout();
              if (mounted) {
                Navigator.pushReplacementNamed(context, '/auth');
              }
            } else {
               AppNotifications.showError(context, response['body']?['message'] ?? context.tr('general_error'));
            }
          }
        },
      ),
    );
  }
}
