import 'dart:io';

class VpnChecker {
  // اجعل هذه القيمة true قبل نشر التطبيق لتفعيل الحظر
  // Set this to true before publishing to enable VPN blocking
  static const bool enableVpnBlocking = false;

  static Future<bool> isVpnActive() async {
    if (!enableVpnBlocking) return false;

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
            name.contains('vpn')) {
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
