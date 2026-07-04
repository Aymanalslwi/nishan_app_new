import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/locale_provider.dart';
import '../services/api_service.dart';
import '../utils/app_colors.dart';
import '../utils/notification_translator.dart';
import '../l10n/app_translations.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'support_chat_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _isLoading = true;
  List<dynamic> _notifications = [];

  @override
  void initState() {
    super.initState();
    timeago.setLocaleMessages('ar', timeago.ArMessages());
    timeago.setLocaleMessages('en', timeago.EnMessages());
    _fetchNotifications();
  }

  Future<void> _fetchNotifications() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    if (authProvider.token == null) return;

    final response = await ApiService.getNotifications(authProvider.token!);
    if (mounted) {
      setState(() {
        _isLoading = false;
        if (response['status'] == 'success') {
          _notifications = response['notifications'] ?? [];
        }
      });
    }
  }

  Future<void> _markAsRead(int id, String type, int? relatedId) async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    if (authProvider.token == null) return;

    // Mark locally
    setState(() {
      final index = _notifications.indexWhere((n) => n['id'] == id);
      if (index != -1) {
        _notifications[index]['is_read'] = true;
      }
    });

    // Mark on server
    await ApiService.markNotificationRead(id, authProvider.token!);

    // Navigate if needed
    if (!mounted) return;
    if (type == 'support' && relatedId != null) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => SupportChatScreen(
            ticketId: relatedId,
            ticketSubject: context.tr('technical_support'),
          ),
        ),
      );
    }
  }

  Future<void> _deleteNotification(int id) async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    if (authProvider.token == null) return;

    // Remove locally
    setState(() {
      _notifications.removeWhere((n) => n['id'] == id);
    });

    // Remove on server
    await ApiService.deleteNotification(id, authProvider.token!);
  }

  void _showDeleteOptions(int id, bool isDark) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkBg : AppColors.lightBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: Text(
                  context.tr('delete'),
                  style: const TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _deleteNotification(id);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDark = themeProvider.isDark;
    final primary = context.dynamicPrimary;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBg : AppColors.lightBg,
      appBar: AppBar(
        title: Text(
          context.tr('notifications_title'),
          style: TextStyle(
            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(
          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
        ),
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: primary))
          : _notifications.isEmpty
              ? _buildEmptyState(isDark)
              : RefreshIndicator(
                  onRefresh: _fetchNotifications,
                  color: primary,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _notifications.length,
                    separatorBuilder: (context, index) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final notif = _notifications[index];
                      return _buildNotificationCard(notif, isDark, primary);
                    },
                  ),
                ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.notifications_off_rounded,
            size: 80,
            color: isDark ? AppColors.darkTextMuted.withOpacity(0.5) : Colors.grey.shade300,
          ),
          const SizedBox(height: 16),
          Text(
            context.tr('no_notifications_currently'),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationCard(dynamic notif, bool isDark, Color primary) {
    final isRead = notif['is_read'] == true;
    final type = notif['type'] ?? 'system';
    
    IconData icon;
    Color iconColor;
    
    switch(type) {
      case 'support':
        icon = Icons.headset_mic_rounded;
        iconColor = Colors.green;
        break;
      case 'offer':
        icon = Icons.card_giftcard_rounded;
        iconColor = Colors.orange;
        break;
      default:
        icon = Icons.notifications_rounded;
        iconColor = primary;
    }

    final locale = Localizations.localeOf(context).languageCode;
    final translated = NotificationTranslator.translate(
      notif['title'] ?? '',
      notif['body'] ?? '',
      locale,
    );

    final date = DateTime.tryParse(notif['created_at'])?.toLocal() ?? DateTime.now();
    final timeStr = timeago.format(date, locale: locale);

    return Dismissible(
      key: Key('notif_${notif['id']}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20.0),
        decoration: BoxDecoration(
          color: Colors.red,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.delete, color: Colors.white, size: 30),
      ),
      onDismissed: (direction) {
        _deleteNotification(notif['id']);
      },
      child: InkWell(
        onTap: () => _markAsRead(notif['id'], type, notif['related_id']),
        onLongPress: () => _showDeleteOptions(notif['id'], isDark),
        borderRadius: BorderRadius.circular(16),
        child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isRead 
              ? (isDark ? AppColors.darkBg : AppColors.lightBg)
              : iconColor.withOpacity(0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isRead 
                ? (isDark ? AppColors.darkBorder : AppColors.lightBorder)
                : iconColor.withOpacity(0.3),
            width: isRead ? 1 : 1.5,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isRead ? (isDark ? Colors.white10 : Colors.black12) : iconColor.withOpacity(0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: isRead ? Colors.grey : iconColor, size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          translated.title,
                          style: TextStyle(
                            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                            fontWeight: isRead ? FontWeight.normal : FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      Text(
                        timeStr,
                        style: TextStyle(
                          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    translated.body,
                    style: TextStyle(
                      color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
    );
  }
}
