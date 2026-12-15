import 'package:flutter/material.dart';

/// Shared brand emblems and text sanitization helpers for account verification UIs.
class BrandMarks {
  BrandMarks._();

  /// Local asset-backed emblem for Free Fire or TikTok with graceful fallback icon.
  static Widget platformLogo(String gameKey, {double size = 34, double radius = 9}) {
    final isTikTok = gameKey == 'tiktok';
    final assetPath = isTikTok
        ? 'assets/images/games/tiktok.png'
        : 'assets/images/games/freefire.png';

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.asset(
        assetPath,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: isTikTok ? const Color(0xFF0F172A) : const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(radius),
          ),
          child: Icon(
            isTikTok ? Icons.video_library_rounded : Icons.sports_esports_rounded,
            color: isTikTok ? const Color(0xFF25F4EE) : const Color(0xFFF59E0B),
            size: size * 0.56,
          ),
        ),
      ),
    );
  }

  /// Strip Garena inline bracket formatting tags like [00FF00] or [b].
  static String cleanDisplayText(String raw) {
    final stripped = raw.replaceAll(RegExp(r'\[(?:/?(?:[0-9a-fA-F]{6,8}|[biucBIUC]))\]'), '');
    return stripped.replaceAll(RegExp(r'\s{2,}'), ' ').trim();
  }
}
