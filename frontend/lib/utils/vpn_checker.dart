import 'dart:io';
import 'package:flutter/services.dart';

class VpnChecker {
  // اجعل هذه القيمة true قبل نشر التطبيق لتفعيل الحظر
  // Set this to true before publishing to enable VPN blocking
  static const bool enableVpnBlocking = true;
  static const MethodChannel _channel = MethodChannel('com.nishan.official/vpn');

  static Future<bool> isVpnActive() async {
    if (!enableVpnBlocking) return false;

    // 1. فحص على مستوى نظام التشغيل (الأندرويد) وهو أقوى ويكتشف سايفون وغيرها
    if (Platform.isAndroid) {
      try {
        final bool isNativeVpnActive = await _channel.invokeMethod('isVpnActive');
        if (isNativeVpnActive) return true;
      } catch (e) {
        // Fallback to old method if channel fails
      }
    }

    // 2. الفحص العادي القديم كبديل إضافي
    bool isVpnActive = false;
    try {
      final interfaces = await NetworkInterface.list(includeLoopback: false, type: InternetAddressType.any);
      for (var interface in interfaces) {
        final name = interface.name.toLowerCase();
        if (name.contains('tun') || 
            name.contains('tap') || 
            name.contains('ppp') || 
            name.contains('pptp') || 
            name.contains('l2tp') || 
            name.contains('ipsec') ||
            name.contains('vpn') ||
            name.contains('wireguard') ||
            name.contains('wg') ||
            name.contains('openvpn') ||
            name.contains('outline') ||
            name.contains('psiphon') ||
            name.contains('shadowsocks')) {
          isVpnActive = true;
          break;
        }
      }
    } catch (e) {
      // Ignore errors
    }
    
    return isVpnActive;
  }
}
