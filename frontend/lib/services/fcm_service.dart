import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'local_notification_service.dart';
import 'api_service.dart';
import 'storage_service.dart';
import '../models/user.dart';
import '../utils/notification_translator.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  print("Handling a background message: ${message.messageId}");
  await _processDataPayload(message.data, message.hashCode);
}

Future<void> _processDataPayload(Map<String, dynamic> data, int hashId) async {
  if (data.isEmpty) return;
  
  final targetUserId = data['target_user_id'];
  bool shouldShow = true;
  
  if (targetUserId != null) {
    final prefs = await SharedPreferences.getInstance();
    final currentUserId = prefs.getInt('user_id')?.toString();
    if (currentUserId != targetUserId) {
      shouldShow = false;
      print('Ignoring notification because targetUserId $targetUserId != currentUserId $currentUserId');
    }
  }

  if (shouldShow) {
    final originalTitle = data['title'] ?? 'إشعار جديد';
    final originalBody = data['body'] ?? '';
    
    final locale = await StorageService.getLocale() ?? 'ar';
    final translated = NotificationTranslator.translate(originalTitle, originalBody, locale);
    
    if (translated.title.isNotEmpty || translated.body.isNotEmpty) {
      LocalNotificationService.showNotification(
        id: hashId,
        title: translated.title,
        body: translated.body,
      );
    }
  }
}

class FCMService {
  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  static Future<void> initialize() async {
    // 1. Request permission
    NotificationSettings settings = await _messaging.requestPermission(
      alert: true,
      announcement: false,
      badge: true,
      carPlay: false,
      criticalAlert: false,
      provisional: false,
      sound: true,
    );

    print('User granted permission: ${settings.authorizationStatus}');

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      // 2. Get the token
      String? token = await _messaging.getToken();
      print("FCM Token: $token");
      
      if (token != null) {
        await _saveTokenToServer(token);
      }

      // Listen to token refresh
      _messaging.onTokenRefresh.listen((newToken) {
        _saveTokenToServer(newToken);
      });

      // 3. Handle messages when app is in foreground
      FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
        print('Got a message whilst in the foreground!');
        
        final locale = await StorageService.getLocale() ?? 'ar';
        
        // Handle notification payload (if any remain)
        if (message.notification != null) {
          final translated = NotificationTranslator.translate(
            message.notification?.title ?? 'إشعار جديد',
            message.notification?.body ?? '',
            locale,
          );
          LocalNotificationService.showNotification(
            id: message.hashCode,
            title: translated.title,
            body: translated.body,
          );
        } else {
          // Handle data payload
          await _processDataPayload(message.data, message.hashCode);
        }
      });

      // 4. Handle background messages
      FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
    }
  }

  static Future<void> _saveTokenToServer(String fcmToken) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token != null && User.current != null) {
        await ApiService.updateFcmToken(fcmToken, token);
      }
    } catch (e) {
      print("Error saving FCM token: $e");
    }
  }

  static Future<void> sendCurrentToken() async {
    try {
      String? token = await _messaging.getToken();
      if (token != null) {
        await _saveTokenToServer(token);
      }
    } catch (e) {
      print("Error sending current token: $e");
    }
  }
}
