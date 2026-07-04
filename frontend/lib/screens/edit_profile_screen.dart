import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/storage_service.dart';
import '../services/api_service.dart';
import '../widgets/user_avatar.dart';
import '../utils/app_theme.dart';
import '../utils/notifications.dart';
import '../l10n/app_translations.dart';

class EditProfileScreen extends StatelessWidget {
  const EditProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _EditProfileForm();
  }
}

class _EditProfileForm extends StatefulWidget {
  const _EditProfileForm();

  @override
  State<_EditProfileForm> createState() => _EditProfileFormState();
}

class _EditProfileFormState extends State<_EditProfileForm> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();

  XFile? _pickedImage;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      if (auth.user != null) {
        setState(() {
          _nameController.text = auth.user!.username;
          _emailController.text = auth.user!.email ?? '';
        });
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    Navigator.pop(context); // close bottom sheet
    try {
      final picker = ImagePicker();
      final XFile? picked = await picker.pickImage(
        source: source,
        maxWidth: 600,
        imageQuality: 85,
      );
      if (picked != null) {
        setState(() {
          _pickedImage = picked;
        });
      }
    } catch (e) {
      if (mounted) {
        AppNotifications.showError(context, '${context.tr('error_picking_image')} $e');
      }
    }
  }

  void _showImagePickerSheet(Color primaryColor, bool isDark) {
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? const Color(0xFF032661) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: Icon(Icons.photo_library, color: primaryColor),
                title: Text(context.tr('choose_from_gallery'), style: TextStyle(color: isDark ? Colors.white : Colors.black)),
                onTap: () => _pickImage(ImageSource.gallery),
              ),
              ListTile(
                leading: Icon(Icons.camera_alt, color: primaryColor),
                title: Text(context.tr('take_camera_picture'), style: TextStyle(color: isDark ? Colors.white : Colors.black)),
                onTap: () => _pickImage(ImageSource.camera),
              ),
              if (_pickedImage != null)
                ListTile(
                  leading: const Icon(Icons.delete_outline, color: Colors.redAccent),
                  title: Text(context.tr('remove_current_picture'), style: TextStyle(color: isDark ? Colors.white : Colors.black)),
                  onTap: () {
                    setState(() {
                      _pickedImage = null;
                    });
                    Navigator.pop(context);
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      File? imageFile;
      if (_pickedImage != null) {
        imageFile = File(_pickedImage!.path);
      }

      final userId = await StorageService.getUserId();
      final result = await ApiService.updateProfile(
        _nameController.text.trim(),
        imageFile,
        email: _emailController.text.trim(),
        userId: userId,
      );

      final statusCode = result['statusCode'] ?? 0;
      final body = result['body'];

      if (statusCode == 200 || statusCode == 201) {
        final authProvider = Provider.of<AuthProvider>(context, listen: false);
        await authProvider.refreshProfile(); // sync updated data to auth provider
        
        if (mounted) {
          AppNotifications.showSuccess(context, context.tr('profile_updated_successfully'));
          Navigator.pop(context, true);
        }
      } else {
        if (mounted) {
          AppNotifications.showError(context, '${context.tr('update_failed_prefix')} ${body['message'] ?? context.tr('server_error')}');
        }
      }
    } catch (e) {
      if (mounted) {
        AppNotifications.showError(context, '${context.tr('unexpected_error_prefix')} $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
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
    final accentColor = const Color(0xFFD4AF37);
    final inputFill = isDark ? AppColors.darkElevated : AppColors.lightElevated;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: Text(
          context.tr('edit_profile'),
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
                // Avatar Header Edit
                Center(
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: accentColor,
                            width: 2.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: accentColor.withOpacity(0.1),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                        child: UserAvatar(
                          radius: 54,
                          localPath: _pickedImage?.path,
                        ),
                      ),
                      Positioned(
                        right: 2,
                        bottom: 2,
                        child: GestureDetector(
                          onTap: () => _showImagePickerSheet(primaryColor, isDark),
                          child: CircleAvatar(
                            radius: 20,
                            backgroundColor: primaryColor,
                            child: const Icon(
                              Icons.camera_alt,
                              size: 18,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      )
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Center(
                  child: Text(
                    context.tr('edit_profile_picture'),
                    style: TextStyle(
                      color: isDark ? Colors.white54 : Colors.black54,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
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
                         color: Colors.black.withOpacity(isDark ? 0.2 : 0.03),
                         blurRadius: 10,
                         offset: const Offset(0, 4),
                       ),
                     ],
                   ),
                  child: Column(
                    children: [
                      // Name field
                      TextFormField(
                        controller: _nameController,
                        style: TextStyle(color: textColor),
                        decoration: _inputDeco(
                          label: context.tr('username'),
                          icon: Icons.person_outline,
                          isDark: isDark,
                          fillColor: inputFill,
                          primaryColor: primaryColor,
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return context.tr('username_required');
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      // Email field (read-only)
                      TextFormField(
                        controller: _emailController,
                        style: TextStyle(color: isDark ? Colors.white38 : Colors.black38),
                        readOnly: true,
                        decoration: _inputDeco(
                          label: context.tr('email_uneditable'),
                          icon: Icons.email_outlined,
                          isDark: isDark,
                          fillColor: inputFill,
                          primaryColor: primaryColor,
                        ).copyWith(
                          suffixIcon: Icon(
                            Icons.lock_outline,
                            size: 16,
                            color: isDark ? Colors.white30 : Colors.black38,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                // Save button
                GestureDetector(
                  onTap: _isLoading ? null : _saveProfile,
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
                              context.tr('save_changes'),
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


