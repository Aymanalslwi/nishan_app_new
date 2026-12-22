import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/category.dart';
import '../models/game.dart';
import '../services/api_service.dart';
import '../utils/app_theme.dart';

/// Shared URL, offline asset fallback, and disk-precache helpers for all game/category images.
class AppMediaResolver {
  static const Map<String, String> _gameAssetByToken = {
    'midasbuy': 'assets/images/games/midasbuy.png',
    'pubg': 'assets/images/games/pubg.png',
    'free_fire': 'assets/images/games/freefire.png',
    'freefire': 'assets/images/games/freefire.png',
    'garena': 'assets/images/games/freefire.png',
    'razer': 'assets/images/games/razer.png',
    'itunes': 'assets/images/games/itunes.png',
    'google_play': 'assets/images/games/gplay.png',
    'gplay': 'assets/images/games/gplay.png',
    'roblox': 'assets/images/games/roblox.png',
    'minecraft': 'assets/images/games/minecraft.png',
    'clash': 'assets/images/games/clash.png',
    'tiktok': 'assets/images/games/tiktok.png',
    'bigo': 'assets/images/games/bigo.png',
    'likee': 'assets/images/games/likee.png',
    'tango': 'assets/images/games/tango.png',
    'shahid': 'assets/images/games/shahid.png',
    'netflix': 'assets/images/games/netflix.png',
    'spacetoon': 'assets/images/games/spacetoon.png',
    'bein': 'assets/images/games/bein.png',
    'shein': 'assets/images/games/shein.png',
    'noon': 'assets/images/games/noon.png',
    'amazon': 'assets/images/games/amazon.png',
    'steam': 'assets/images/games/steam.png',
    'xbox': 'assets/images/games/xbox.png',
    'nintendo': 'assets/images/games/nintendo.png',
    'valorant': 'assets/images/games/valorant.png',
    'windows': 'assets/images/games/windows.png',
    'office': 'assets/images/games/office.png',
    'kaspersky': 'assets/images/games/kaspersky.png',
    'stc': 'assets/images/games/stc.png',
    'yaahlan': 'assets/images/games/ahlan.png',
    'ahlan': 'assets/images/games/ahlan.png',
    'yalla': 'assets/images/games/yalla.png',
    'yoho': 'assets/images/games/yoho.png',
    'azar': 'assets/images/games/azar.png',
    'chamet': 'assets/images/games/chamet.png',
    'hago': 'assets/images/games/hago.png',
    'sango': 'assets/images/games/sango.png',
    'uplive': 'assets/images/games/uplive.png',
    'discord': 'assets/images/games/discord.png',
    'snapchat': 'assets/images/games/snapchat.png',
    'spotify': 'assets/images/games/spotify.png',
    'youtube': 'assets/images/games/youtube.png',
    'ff': 'assets/images/games/ff.png',
  };

  static const Set<String> _bundledCategoryFiles = {
    'cat_games.png',
    'cat_social.png',
    'cat_streaming.png',
    'cat_cards.png',
    'software.png',
  };

  static String resolveUrl(String? rawUrl) {
    final s = (rawUrl ?? '').trim();
    if (s.isEmpty) return '';
    if (s.startsWith('assets/') || s.startsWith('http://') || s.startsWith('https://')) {
      return s;
    }
    var base = ApiService.baseUrl;
    if (base.endsWith('/api')) base = base.substring(0, base.length - 4);
    return base + (s.startsWith('/') ? s : '/$s');
  }

  static String? resolveLocalGameAsset(String gameId, [String? rawIconPath]) {
    final path = (rawIconPath ?? '').toLowerCase();
    for (final entry in _gameAssetByToken.entries) {
      if (path.contains('/${entry.key}.png') || path.endsWith('${entry.key}.png')) {
        return entry.value;
      }
    }
    final normalized = gameId.toLowerCase();
    for (final entry in _gameAssetByToken.entries) {
      final token = entry.key;
      final re = RegExp('(^|[\\s_\\-])$token(\$|[\\s_\\-])');
      if (re.hasMatch(normalized)) {
        return entry.value;
      }
    }
    return null;
  }

  static String? resolveLocalCategoryAsset(String name, [String? rawImageUrl]) {
    final urlLower = (rawImageUrl ?? '').toLowerCase();
    for (final file in _bundledCategoryFiles) {
      if (urlLower.contains(file)) {
        return 'assets/images/categories/$file';
      }
    }
    final lower = name.toLowerCase();
    if (lower.contains('تفعيل') || lower.contains('software')) {
      return 'assets/images/categories/software.png';
    }
    if (lower.contains('بث') || lower.contains('stream') || lower.contains('اشتراك')) {
      return 'assets/images/categories/cat_streaming.png';
    }
    if (lower.contains('بطائق') || lower.contains('بطاق') || lower.contains('card')) {
      return 'assets/images/categories/cat_cards.png';
    }
    if (lower.contains('تواصل') || lower.contains('دردش') || lower.contains('social')) {
      return 'assets/images/categories/cat_social.png';
    }
    if (lower.contains('لع') || lower.contains('game')) {
      return 'assets/images/categories/cat_games.png';
    }
    return 'assets/images/categories/cat_games.png';
  }

  static ImageProvider? resolveProvider(String? rawUrl, {String? localAsset}) {
    final resolved = resolveUrl(rawUrl);
    if (resolved.startsWith('assets/')) return AssetImage(resolved);
    if (resolved.startsWith('http')) return CachedNetworkImageProvider(resolved);
    if (localAsset != null && localAsset.isNotEmpty) return AssetImage(localAsset);
    return null;
  }

  /// Preloads bundled category & top game icons into Flutter's image cache for 0ms transitions.
  static Future<void> precacheCatalog(
    BuildContext context,
    List<Category> categories,
    List<Game> games,
  ) async {
    if (!context.mounted) return;
    final seenAssets = <String>{};
    for (final cat in categories) {
      final asset = resolveLocalCategoryAsset('${cat.name} ${cat.nameEn ?? ''}', cat.image);
      if (asset != null && seenAssets.add(asset) && context.mounted) {
        await precacheImage(AssetImage(asset), context).catchError((_) {});
      }
    }
    for (final g in games.take(40)) {
      final asset = resolveLocalGameAsset(g.id, g.iconPath);
      if (asset != null && seenAssets.add(asset) && context.mounted) {
        await precacheImage(AssetImage(asset), context).catchError((_) {});
      }
    }
  }
}

class AppMediaImage extends StatelessWidget {
  final String? imageUrl;
  final String? localAsset;
  final BoxFit fit;
  final double? width;
  final double? height;
  final IconData fallbackIcon;
  final bool useDarkGradientFallback;
  final Color? fallbackBgColor;
  final Color? fallbackIconColor;
  final double fallbackIconSize;
  final int memCacheWidth;

  const AppMediaImage({
    super.key,
    required this.imageUrl,
    this.localAsset,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.fallbackIcon = Icons.videogame_asset_outlined,
    this.useDarkGradientFallback = true,
    this.fallbackBgColor,
    this.fallbackIconColor,
    this.fallbackIconSize = 36,
    this.memCacheWidth = 480,
  });

  Widget _buildFallback(BuildContext context) {
    if (localAsset != null && localAsset!.isNotEmpty) {
      return Image.asset(
        localAsset!,
        fit: fit,
        width: width,
        height: height,
        errorBuilder: (_, __, ___) => _buildIconBox(context),
      );
    }
    return _buildIconBox(context);
  }

  Widget _buildIconBox(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: useDarkGradientFallback ? null : (fallbackBgColor ?? AppColors.primary.withValues(alpha: 0.1)),
        gradient: useDarkGradientFallback ? context.dynamicPrimaryGradient : null,
      ),
      child: Center(
        child: Icon(
          fallbackIcon,
          size: fallbackIconSize,
          color: fallbackIconColor ?? (useDarkGradientFallback ? Colors.white : AppColors.primary),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final resolved = AppMediaResolver.resolveUrl(imageUrl);
    if (resolved.isEmpty) {
      return _buildFallback(context);
    }
    if (resolved.startsWith('assets/')) {
      return Image.asset(
        resolved,
        fit: fit,
        width: width,
        height: height,
        errorBuilder: (_, __, ___) => _buildFallback(context),
      );
    }
    return CachedNetworkImage(
      imageUrl: resolved,
      fit: fit,
      width: width,
      height: height,
      memCacheWidth: memCacheWidth,
      fadeInDuration: const Duration(milliseconds: 150),
      placeholder: (ctx, _) => _buildFallback(ctx),
      errorWidget: (ctx, _, __) => _buildFallback(ctx),
    );
  }
}
