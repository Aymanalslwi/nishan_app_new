import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import '../providers/theme_provider.dart';
import '../utils/app_theme.dart';
import '../utils/notifications.dart';
import '../l10n/app_translations.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _oldCtrl = TextEditingController();
  final TextEditingController _newCtrl = TextEditingController();
  final TextEditingController _confirmCtrl = TextEditingController();
  bool _isLoading = false;
  bool _obscureOld = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _oldCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final oldPwd = _oldCtrl.text.trim();
    final newPwd = _newCtrl.text.trim();
    final confirm = _confirmCtrl.text.trim();

    if (newPwd != confirm) {
      AppNotifications.showError(context, context.tr('new_passwords_do_not_match'));
      return;
    }

    setState(() => _isLoading = true);
    try {
      final resp = await ApiService.changePassword(oldPwd, newPwd);
      setState(() => _isLoading = false);

      if (resp is Map) {
        final statusCode = resp['statusCode'] as int? ?? 0;
        final body = resp['body'];
        if (statusCode == 200 ||
            statusCode == 201 ||
            (body is Map && (body['status'] == 'success' || body['success'] == true))) {
          if (!mounted) return;
          AppNotifications.showSuccess(context, context.tr('password_changed_successfully'));
          Navigator.pop(context, true);
          return;
        }

        // show server message if available
        String message = context.tr('password_change_failed');
        if (body is Map && body['message'] != null) {
          message = body['message'].toString();
        }
        if (!mounted) return;
        AppNotifications.showError(context, message);
        return;
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (!mounted) return;
      AppNotifications.showError(context, '${context.tr('error_prefix')} $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;

    // Unified App Theme Colors
    final bgColor = isDark ? AppColors.darkBg : AppColors.lightBg;
    final cardColor = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final primaryColor = isDark ? const Color(0xFF3B82F6) : AppColors.royalBlue;
    final inputFill = isDark ? AppColors.darkElevated : AppColors.lightElevated;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: Text(
          context.tr('change_password'),
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: textColor, fontFamily: 'Outfit'),
        ),
        elevation: 0,
        backgroundColor: bgColor,
        foregroundColor: textColor,
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFFD4AF37).withOpacity(0.12),
                      border: Border.all(
                        color: const Color(0xFFD4AF37).withOpacity(0.3),
                        width: 1.5,
                      ),
                    ),
                    child: const Icon(
                      Icons.lock_reset_outlined,
                      size: 64,
                      color: Color(0xFFD4AF37),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Center(
                  child: Text(
                    context.tr('update_password_desc'),
                    style: TextStyle(
                      color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(height: 32),

                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: isDark 
                          ? const Color(0xFF3B82F6).withOpacity(0.15) 
                          : AppColors.lightBorder,
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      // Old Password
                      TextFormField(
                        controller: _oldCtrl,
                        obscureText: _obscureOld,
                        style: TextStyle(color: textColor),
                        decoration: _inputDeco(
                          label: context.tr('current_password'),
                          icon: Icons.lock_outline,
                          isDark: isDark,
                          fillColor: inputFill,
                          primaryColor: primaryColor,
                        ).copyWith(
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscureOld ? Icons.visibility : Icons.visibility_off,
                              size: 20,
                              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                            ),
                            onPressed: () => setState(() => _obscureOld = !_obscureOld),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return context.tr('current_password_required');
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      // New Password
                      TextFormField(
                        controller: _newCtrl,
                        obscureText: _obscureNew,
                        style: TextStyle(color: textColor),
                        decoration: _inputDeco(
                          label: context.tr('new_password'),
                          icon: Icons.lock_open_outlined,
                          isDark: isDark,
                          fillColor: inputFill,
                          primaryColor: primaryColor,
                        ).copyWith(
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscureNew ? Icons.visibility : Icons.visibility_off,
                              size: 20,
                              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                            ),
                            onPressed: () => setState(() => _obscureNew = !_obscureNew),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return context.tr('new_password_required');
                          }
                          if (value.length < 6) {
                            return context.tr('password_min_length');
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      // Confirm Password
                      TextFormField(
                        controller: _confirmCtrl,
                        obscureText: _obscureConfirm,
                        style: TextStyle(color: textColor),
                        decoration: _inputDeco(
                          label: context.tr('confirm_new_password'),
                          icon: Icons.lock_outline,
                          isDark: isDark,
                          fillColor: inputFill,
                          primaryColor: primaryColor,
                        ).copyWith(
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscureConfirm ? Icons.visibility : Icons.visibility_off,
                              size: 20,
                              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                            ),
                            onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return context.tr('confirm_new_password_required');
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                // Submit Button
                GestureDetector(
                  onTap: _isLoading ? null : _submit,
                  child: Container(
                    height: 52,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: isDark 
                            ? [const Color(0xFF1E3A8A), const Color(0xFF3B82F6)] 
                            : [AppColors.royalBlue, const Color(0xFF3B82F6)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: (isDark ? const Color(0xFF3B82F6) : AppColors.royalBlue).withValues(alpha: 0.35),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Center(
                      child: _isLoading
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              context.tr('update_password_btn'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDeco({
    required String label,
    required IconData icon,
    required bool isDark,
    required Color fillColor,
    required Color primaryColor,
  }) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: isDark ? Colors.white38 : Colors.black38, fontSize: 13),
      prefixIcon: Icon(icon, color: isDark ? Colors.white54 : Colors.black54, size: 20),
      filled: true,
      fillColor: fillColor,
      contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.06)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: primaryColor, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
    );
  }
}
