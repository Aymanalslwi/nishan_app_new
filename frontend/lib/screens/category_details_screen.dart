import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../models/category.dart';
import '../models/game.dart';
import '../models/game_data.dart';
import '../services/api_service.dart';
import '../services/cache_service.dart';
import '../providers/theme_provider.dart';
import '../utils/app_colors.dart';
import 'game_details_screen.dart';
import '../l10n/app_translations.dart';
import '../providers/locale_provider.dart';
import '../widgets/glowing_background.dart';
import '../utils/notifications.dart';
import '../utils/ad_helper.dart';

class CategoryDetailsScreen extends StatefulWidget {
  final Category category;

  const CategoryDetailsScreen({super.key, required this.category});

  @override
  State<CategoryDetailsScreen> createState() => _CategoryDetailsScreenState();
}

class _CategoryDetailsScreenState extends State<CategoryDetailsScreen> {
  List<Game> _games = [];
  bool _isLoading = true;
  bool _isGridView = true;

  @override
  void initState() {
    super.initState();
    _loadLayoutPreference();
    _loadGames();
    
    // Check and maybe show interstitial ad
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        AdHelper.recordActivityAndMaybeShow(context);
      }
    });
  }

  Future<void> _loadLayoutPreference() async {
    final isGrid = await CacheService.loadCategoryIsGridView();
    if (mounted) {
      setState(() {
        _isGridView = isGrid;
      });
    }
  }

  Future<void> _loadGames() async {
    // 1. Try loading cached data first for instant UI response
    try {
      final prefs = await SharedPreferences.getInstance();
      final cacheKey = 'cached_games_${widget.category.id}_null';
      
      if (prefs.containsKey(cacheKey)) {
        final cached = prefs.getString(cacheKey)!;
        final List<dynamic> data = jsonDecode(cached);
        final cachedGames = data.map((json) => Game.fromJson(json)).toList();
        if (cachedGames.isNotEmpty && mounted) {
          setState(() {
            _games = cachedGames;
            _isLoading = false;
          });
        }
      }
    } catch (_) {}

    // 2. Fetch fresh data from network in background
    try {
      final games = await ApiService.getGames(categoryId: widget.category.id);
      if (mounted) {
        setState(() {
          _games = games;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        AppNotifications.showError(
          context,
          '${context.tr('connection_error') ?? 'فشل الاتصال بالخادم'}: $e',
        );
      }
      if (mounted && _games.isEmpty) {
        setState(() {
          _games = [];
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final isAr = Provider.of<LocaleProvider>(context).isArabic;
    final localizedCatName = isAr ? (widget.category.nameAr ?? widget.category.name) : (widget.category.nameEn ?? widget.category.name);
    
    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBg : AppColors.lightBg,
      appBar: AppBar(
        title: Text(localizedCatName),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(
              _isGridView ? Icons.view_list_rounded : Icons.grid_view_rounded,
              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
            ),
            onPressed: () {
              setState(() {
                _isGridView = !_isGridView;
              });
              CacheService.saveCategoryIsGridView(_isGridView);
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          const GlowingBackground(),
          RefreshIndicator(
            onRefresh: _loadGames,
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _games.isEmpty
                    ? Center(child: Text(context.tr('no_services_in_category')))
                    : _isGridView
                        ? GridView.builder(
                            padding: const EdgeInsets.all(16),
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              childAspectRatio: 0.85,
                              crossAxisSpacing: 16,
                              mainAxisSpacing: 16,
                            ),
                            itemCount: _games.length,
                            itemBuilder: (context, index) {
                              final g = _games[index];
                              return _buildGameCard(g, isDark, isAr);
                            },
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: _games.length,
                            itemBuilder: (context, index) {
                              final g = _games[index];
                              return _buildGameListCard(g, isDark, isAr);
                            },
                          ),
          ),
        ],
      ),
    );
  }

  Widget _buildGameListCard(Game game, bool isDark, bool isAr) {
    String imageUrl = game.iconPath;
    var base = ApiService.baseUrl;
    if (base.endsWith('/api')) base = base.substring(0, base.length - 4);
    if (imageUrl.isNotEmpty && !imageUrl.startsWith('http')) {
      if (!imageUrl.startsWith('/')) imageUrl = '/$imageUrl';
      imageUrl = base + imageUrl;
    }

    final cardBg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final defaultBorderColor = isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.05);
    final borderColor = game.hasDiscount ? const Color(0xFFFFD700) : defaultBorderColor;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final mutedTextColor = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: borderColor,
          width: game.hasDiscount ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark ? Colors.black26 : Colors.black.withValues(alpha: 0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => GameDetailsScreen(game: game))),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                imageUrl.isEmpty
                    ? Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: (isDark ? AppColors.primary : AppColors.royalBlue).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Center(
                          child: Icon(Icons.broken_image,
                              size: 24, color: isDark ? AppColors.primary : AppColors.royalBlue),
                        ),
                      )
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: CachedNetworkImage(
                          imageUrl: imageUrl,
                          width: 54,
                          height: 54,
                          fit: BoxFit.cover,
                          placeholder: (ctx, url) => Container(
                            width: 54,
                            height: 54,
                            color: (isDark ? AppColors.primary : AppColors.royalBlue).withValues(alpha: 0.05),
                            child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                          ),
                          errorWidget: (ctx, url, error) => Container(
                            width: 54,
                            height: 54,
                            color: (isDark ? AppColors.primary : AppColors.royalBlue).withValues(alpha: 0.05),
                            child: const Center(child: Icon(Icons.broken_image, size: 24, color: Colors.grey)),
                          ),
                        ),
                      ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        isAr ? (game.nameAr ?? game.name) : (game.nameEn ?? game.name),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: textColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      if (game.packages.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          isAr 
                              ? 'يحتوي على ${game.packages.length} باقة' 
                              : 'Contains ${game.packages.length} packages',
                          style: TextStyle(
                            color: mutedTextColor,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (game.hasDiscount) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFE11D48), Color(0xFFF43F5E)],
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.local_offer, color: Colors.white, size: 8),
                        const SizedBox(width: 4),
                        Text(
                          isAr ? 'عرض' : 'SALE',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 14,
                  color: isDark ? Colors.white30 : Colors.black26,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGameCard(Game game, bool isDark, bool isAr) {
    String imageUrl = game.iconPath;
    var base = ApiService.baseUrl;
    if (base.endsWith('/api')) base = base.substring(0, base.length - 4);
    if (imageUrl.isNotEmpty && !imageUrl.startsWith('http')) {
      if (!imageUrl.startsWith('/')) imageUrl = '/$imageUrl';
      imageUrl = base + imageUrl;
    }

    final cardBg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final defaultBorderColor = isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.05);
    final borderColor = game.hasDiscount ? const Color(0xFFFFD700) : defaultBorderColor;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: borderColor,
          width: game.hasDiscount ? 2.5 : 1,
        ),
        boxShadow: [
          if (game.hasDiscount)
            BoxShadow(
              color: const Color(0xFFFFD700).withValues(alpha: 0.15),
              blurRadius: 10,
              spreadRadius: 1,
              offset: const Offset(0, 4),
            )
          else
            BoxShadow(
              color: isDark ? Colors.black.withValues(alpha: 0.2) : Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => GameDetailsScreen(game: game))),
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: imageUrl.isEmpty
                        ? Container(
                            color: (isDark ? AppColors.primary : AppColors.royalBlue).withValues(alpha: 0.1),
                           child: Center(
                            child: Icon(Icons.broken_image,
                                size: 48, color: isDark ? AppColors.primary : AppColors.royalBlue)),
                          )
                        : CachedNetworkImage(
                            imageUrl: imageUrl,
                            fit: BoxFit.cover,
                            placeholder: (ctx, url) => Container(
                              color: (isDark ? AppColors.primary : AppColors.royalBlue).withValues(alpha: 0.05),
                              child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                            ),
                            errorWidget: (ctx, url, error) => Container(
                              color: (isDark ? AppColors.primary : AppColors.royalBlue).withValues(alpha: 0.05),
                              child: const Center(
                                  child: Icon(Icons.broken_image,
                                      size: 48, color: Colors.grey)),
                            ),
                          ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    color: cardBg,
                    child: Text(
                      isAr ? (game.nameAr ?? game.name) : (game.nameEn ?? game.name),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: textColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
              if (game.hasDiscount)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFE11D48), Color(0xFFF43F5E)],
                      ),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFE11D48).withValues(alpha: 0.4),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        )
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.local_offer, color: Colors.white, size: 10),
                        const SizedBox(width: 4),
                        Text(
                          isAr ? 'عرض' : 'SALE',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
