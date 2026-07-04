import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/storage_service.dart';
import '../services/local_notification_service.dart';

class StreakProvider with ChangeNotifier {
  int _streakDays = 0;
  DateTime? _lastClaimDate;
  bool _hasShield = false;
  bool _isClaimedToday = false;
  String _userId = 'guest';

  int get streakDays => _streakDays;
  bool get hasShield => _hasShield;
  bool get isClaimedToday => _isClaimedToday;
  DateTime? get lastClaimDate => _lastClaimDate;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    
    // Get the current user ID
    final uid = await StorageService.getUserId();
    _userId = uid != null ? uid.toString() : 'guest';
    
    _streakDays = prefs.getInt('streak_days_$_userId') ?? 0;
    _hasShield = prefs.getBool('streak_shield_$_userId') ?? false;
    
    final lastClaimIso = prefs.getString('streak_last_claim_$_userId');
    if (lastClaimIso != null) {
      _lastClaimDate = DateTime.parse(lastClaimIso);
    } else {
      _lastClaimDate = null;
    }

    _checkStreakStatus();
    _updateNotifications();
    notifyListeners();
  }

  void _checkStreakStatus() {
    if (_lastClaimDate == null) {
      _isClaimedToday = false;
      return;
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final lastClaimDay = DateTime(_lastClaimDate!.year, _lastClaimDate!.month, _lastClaimDate!.day);
    
    final difference = today.difference(lastClaimDay).inDays;

    if (difference == 0) {
      // Already claimed today
      _isClaimedToday = true;
    } else if (difference == 1) {
      // Yesterday claimed, can claim today
      _isClaimedToday = false;
    } else if (difference > 1) {
      // Missed a day!
      if (_hasShield) {
        // Shield used
        _hasShield = false;
        _isClaimedToday = false;
        // Save the broken shield
        _saveState();
      } else {
        // Streak broken
        _streakDays = 0;
        _isClaimedToday = false;
        _saveState();
      }
    }
  }

  void _updateNotifications() {
    if (_isClaimedToday) {
      // Cancel today's reminders, but schedule for tomorrow to keep them coming if they don't open app tomorrow
      LocalNotificationService.cancelStreakReminders();
      LocalNotificationService.scheduleStreakReminders(startingTomorrow: true);
    } else {
      // Not claimed today, so make sure today's reminders are active
      LocalNotificationService.scheduleStreakReminders(startingTomorrow: false);
    }
  }

  /// Increments streak locally after a successful backend claim
  Future<void> incrementStreak() async {
    if (_isClaimedToday) return;

    _streakDays++;
    _lastClaimDate = DateTime.now();
    _isClaimedToday = true;
    
    await _saveState();
    _updateNotifications();
    notifyListeners();
  }

  Future<bool> buyShield(int cost, int currentPoints) async {
    if (_hasShield) return false;
    if (currentPoints < cost) return false;

    _hasShield = true;
    await _saveState();
    notifyListeners();
    return true; // indicates success, calling UI should deduct points via API
  }

  Future<void> _saveState() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('streak_days_$_userId', _streakDays);
    await prefs.setBool('streak_shield_$_userId', _hasShield);
    if (_lastClaimDate != null) {
      await prefs.setString('streak_last_claim_$_userId', _lastClaimDate!.toIso8601String());
    }
  }
}
