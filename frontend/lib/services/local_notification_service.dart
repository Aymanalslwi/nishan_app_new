import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:flutter_timezone/flutter_timezone.dart';

class LocalNotificationService {
  static final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  static Future<void> initialize() async {
    tz.initializeTimeZones();
    try {
      final timeZoneInfo = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timeZoneInfo.identifier));
    } catch (e) {
      print("Could not get local timezone: $e");
    }

    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@drawable/ic_notification');

    const DarwinInitializationSettings initializationSettingsDarwin =
        DarwinInitializationSettings(
      requestSoundPermission: true,
      requestBadgePermission: true,
      requestAlertPermission: true,
    );

    const InitializationSettings initializationSettings =
        InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsDarwin,
    );

    await _notificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (NotificationResponse details) {
        print('Notification tapped: ${details.payload}');
      },
    );
  }

  static Future<void> showNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
      'nishan_app_notifications', // channel ID
      'إشعارات نيشان', // channel Name
      channelDescription: 'قناة إشعارات تطبيق نيشان',
      importance: Importance.max,
      priority: Priority.high,
      showWhen: true,
      color: const Color(0xFF030A1A),
    );

    DarwinNotificationDetails darwinPlatformChannelSpecifics =
        DarwinNotificationDetails(
      attachments: [], // iOS attachments can be added here if needed
    );

    NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
      iOS: darwinPlatformChannelSpecifics,
    );

    await _notificationsPlugin.show(
      id,
      title,
      body,
      platformChannelSpecifics,
      payload: payload,
    );
  }

  static Future<void> scheduleStreakReminders({bool startingTomorrow = false}) async {
    await _scheduleDaily(
      id: 101, 
      title: 'لا تنسى الاستريك! 🔥', 
      body: 'ادخل الآن لجمع نقاط الاستريك اليومية قبل أن تفقد السلسلة الخاصة بك.', 
      hour: 12, 
      minute: 0,
      startingTomorrow: startingTomorrow,
    );
    
    await _scheduleDaily(
      id: 102, 
      title: 'تحذير أخير للاستريك! ⚠️', 
      body: 'الاستريك على وشك أن يضيع! ادخل فوراً واحصل على مكافأتك اليومية.', 
      hour: 22, 
      minute: 0,
      startingTomorrow: startingTomorrow,
    );
  }

  static Future<void> _scheduleDaily({
    required int id, 
    required String title, 
    required String body, 
    required int hour, 
    required int minute, 
    required bool startingTomorrow
  }) async {
    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
    tz.TZDateTime scheduledDate = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    
    if (startingTomorrow) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    } else if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }
    
    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'streak_reminders_channel',
      'إشعارات الاستريك',
      channelDescription: 'تنبيهات سلسلة الاستريك اليومية',
      importance: Importance.max,
      priority: Priority.high,
      color: Color(0xFF030A1A),
    );
    
    const NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidDetails,
      iOS: DarwinNotificationDetails(),
    );

    await _notificationsPlugin.zonedSchedule(
      id,
      title,
      body,
      scheduledDate,
      platformChannelSpecifics,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  static Future<void> cancelStreakReminders() async {
    await _notificationsPlugin.cancel(101);
    await _notificationsPlugin.cancel(102);
  }
}
