import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/user.dart';

class OfferwallHelper {
  // TimeWall Campaign URL for Nishan App
  static const String _baseTimeWallUrl = "https://timewall.io/users/login?oid=f67480cc2e88c769";
  
  // BitLabs App Token for Nishan App
  static const String _bitLabsAppToken = "3b385b94-7880-4134-8fd0-ab177f37a50c";
  
  static Future<void> init() async {
    debugPrint("Offerwall Helper Initialized");
  }

  static void showOfferwall(BuildContext context) async {
    final user = User.current;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login to use Offerwall')),
      );
      return;
    }

    final separator = _baseTimeWallUrl.contains('?') ? '&' : '?';
    final urlString = '$_baseTimeWallUrl${separator}uid=${user.id}';
    final uri = Uri.parse(urlString);

    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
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

  static void showBitLabs(BuildContext context) async {
    final user = User.current;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login to use Surveys')),
      );
      return;
    }

    final urlString = 'https://web.bitlabs.ai/?uid=${user.id}&token=$_bitLabsAppToken';
    final uri = Uri.parse(urlString);

    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
      } else {
        throw 'Could not launch $urlString';
      }
    } catch (e) {
      debugPrint("Error launching BitLabs: $e");
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error opening surveys: $e')),
        );
      }
    }
  }
}
