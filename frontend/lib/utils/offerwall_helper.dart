import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/user.dart';

class OfferwallHelper {
  // TimeWall Campaign URL for Nishan App
  static const String _baseTimeWallUrl = "https://timewall.io/users/login?oid=f67480cc2e88c769";
  
  static Future<void> init() async {
    // No SDK initialization needed for TimeWall Web Offerwalls!
    debugPrint("TimeWall Helper Initialized");
  }

  static void showOfferwall(BuildContext context) async {
    final user = User.current;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login to use Offerwall')),
      );
      return;
    }

    if (_baseTimeWallUrl == "YOUR_TIMEWALL_IFRAME_URL") {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('TimeWall URL not configured yet!')),
      );
      return;
    }

    // Append the user ID to the TimeWall URL so they know who completed the offer
    final separator = _baseTimeWallUrl.contains('?') ? '&' : '?';
    final urlString = '$_baseTimeWallUrl${separator}uid=${user.id}';
    
    final uri = Uri.parse(urlString);

    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(
          uri,
          mode: LaunchMode.externalApplication, // Opens in external browser as recommended by TimeWall
        );
      } else {
        throw 'Could not launch $urlString';
      }
    } catch (e) {
      debugPrint("Error launching TimeWall: $e");
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error opening offers: $e')),
        );
      }
    }
  }
}
