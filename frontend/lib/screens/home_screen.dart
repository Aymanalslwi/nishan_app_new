import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'dart:math';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:intl/intl.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/streak_provider.dart';
import '../widgets/user_avatar.dart';
import '../models/game.dart';
import '../models/game_data.dart';
import '../widgets/streak_badge.dart';
import '../models/category.dart';
import 'category_details_screen.dart';
import 'notifications_screen.dart';
import '../services/api_service.dart';
import '../services/cache_service.dart';
import 'transactions_screen.dart';
import 'rewards_screen.dart';
import 'settings_screen.dart';
import '../screens/game_details_screen.dart';
import '../screens/account_checker_screen.dart';
import '../screens/purchase_balance_screen.dart';
import '../widgets/brand_marks.dart';
import '../utils/app_theme.dart';
import '../utils/notifications.dart';
import '../l10n/app_translations.dart';
import '../services/local_notification_service.dart';
import '../utils/ad_helper.dart';
import '../providers/locale_provider.dart';
import '../widgets/glowing_background.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin, WidgetsBindingObserver {
  int _selectedIndex = 0;
  List<Category> _categories = [];
  List<Game> _games = [];
  List<Game> _allGames = [];
  List<dynamic> _mixedItems = [];
  String _searchQuery = '';
  bool _isLoading = true;
  late AnimationController _navAnimController;
  Timer? _notifTimer;
  int _unreadNotifsCount = 0;
  bool _isCelebratingPoints = false;
  int _lastAddedPoints = 1000;
  bool _isGridView = true;
  late AnimationController _pointsCelebrationController;
  DateTime? _lastPressedAt;
  DateTime? _lastTabSwitchTime;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _navAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _pointsCelebrationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _loadGridViewPreference();
    _loadCachedAndRefresh();
    _refreshProfile();
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<StreakProvider>(context, listen: false).init();
      _startNotifPolling();

      // Interstitial ads are now shown dynamically via user navigation/activities rather than a periodic timer
    });
  }

  Future<void> _loadGridViewPreference() async {
    final isGrid = await CacheService.loadIsGridView();
    if (mounted) {
      setState(() {
        _isGridView = isGrid;
      });
    }
  }

  void _startNotifPolling() {
    _pollNotifications();
    _notifTimer = Timer.periodic(const Duration(seconds: 15), (_) => _pollNotifications());
  }

  Future<void> _pollNotifications() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    if (authProvider.token == null) return;

    final response = await ApiService.getNotifications(authProvider.token!);
    if (response['status'] == 'success') {
      final List notifs = response['notifications'] ?? [];
      int unread = 0;
      for (var n in notifs) {
        if (n['is_read'] == false) unread++;
      }
      
      if (unread > _unreadNotifsCount) {
        // We no longer trigger local notification here because FCM data messages handle real-time pushing correctly.
        // This poll is only to update the badge count.
      }

      if (mounted && unread != _unreadNotifsCount) {
        setState(() => _unreadNotifsCount = unread);
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _notifTimer?.cancel();
    _navAnimController.dispose();
    _pointsCelebrationController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadCachedAndRefresh();
      _refreshProfile();
    }
  }

  void _triggerPointsCelebration(int addedPoints, {bool animateBorder = true}) {
    if (!mounted) return;
    
    setState(() {
      if (animateBorder) {
        _isCelebratingPoints = true;
      }
      _lastAddedPoints = addedPoints;
    });
    
    if (animateBorder) {
      _pointsCelebrationController.repeat();
    }
    
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(days: 365), // Persistent
        content: Container(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset('assets/images/nishan_coin.png', width: 28, height: 28),
                  const SizedBox(width: 10),
                  Text(
                    isAr
                        ? 'لقد حصلت على $addedPoints نقطة بنجاح! 🎉'
                        : 'You successfully obtained $addedPoints points! 🎉',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white24,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    ),
                    onPressed: () {
                      ScaffoldMessenger.of(context).hideCurrentSnackBar();
                    },
                    child: Text(
                      isAr ? 'موافق' : 'OK',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Cairo'),
                    ),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFFD700),
                      foregroundColor: const Color(0xFF0F172A),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    ),
                    onPressed: _watchAdForBonusTickets,
                    icon: Icon(
                      Icons.local_activity_rounded,
                      color: const Color(0xFF0F172A).withOpacity(0.8),
                      size: 16,
                    ),
                    label: Text(
                      isAr ? 'شاهد إعلان واربح 10 تذاكر' : 'Watch Ad & Get 10 Tickets',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Cairo'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        backgroundColor: const Color(0xFF0F172A),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xFFFFD700), width: 2.0),
        ),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      ),
    );
    
    if (animateBorder) {
      // Stop rotating the border glow after 5 seconds, but keep snackbar visible
      Future.delayed(const Duration(seconds: 5), () {
        if (mounted) {
          _pointsCelebrationController.stop();
          _pointsCelebrationController.reset();
          setState(() {
            _isCelebratingPoints = false;
          });
        }
      });
    }
  }

  void _watchAdForBonusTickets() {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final token = authProvider.token;
    if (token == null) return;
    
    setState(() => _isLoading = true);
    
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    
    AdHelper.showRewardedAd(
      () async { // onRewardEarned
        final res = await ApiService.claimBonusTickets(token);
        if (res['success'] == true || res['status'] == 'success') {
          await authProvider.refreshProfile();
          if (mounted) {
            _refreshProfile();
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            AppNotifications.showSuccess(
              context, 
              '🎉 ${context.tr('got_10_tickets_success')}'
            );
          }
        } else {
          if (mounted) {
            AppNotifications.showError(context, res['message'] ?? (isAr ? 'فشلت المطالبة بالتذاكر' : 'Failed to claim tickets'));
            Future.delayed(const Duration(seconds: 2), () {
              if (mounted) {
                _triggerPointsCelebration(_lastAddedPoints, animateBorder: false);
              }
            });
          }
        }
        if (mounted) setState(() => _isLoading = false);
      },
      () { // onAdFailedOrClosed
        if (mounted) setState(() => _isLoading = false);
      },
      onAdNotReady: () {
        if (mounted) {
          setState(() => _isLoading = false);
          AppNotifications.showError(
            context,
            context.tr('ad_not_ready') ?? (isAr ? 'الإعلان غير جاهز حالياً، جرب مرة أخرى بعد قليل.' : 'Ad is not ready, try again in a moment.')
          );
          Future.delayed(const Duration(seconds: 2), () {
            if (mounted) {
              _triggerPointsCelebration(_lastAddedPoints, animateBorder: false);
            }
          });
        }
      },
      onVpnDetected: () {
        if (mounted) {
          setState(() => _isLoading = false);
          AppNotifications.showError(
            context,
            context.tr('please_disable_vpn') ?? (isAr ? 'يرجى إيقاف الـ VPN لمشاهدة الإعلانات.' : 'Please disable VPN to watch ads.')
          );
          Future.delayed(const Duration(seconds: 2), () {
            if (mounted) {
              _triggerPointsCelebration(_lastAddedPoints, animateBorder: false);
            }
          });
        }
      },
      onExcessiveFails: () {
        if (mounted) {
          setState(() => _isLoading = false);
          AppNotifications.showError(
            context,
            'يمكنك تجربة العروض والمهام للحصول على نقاط وتذاكر بدلاً من الإعلانات التي قد لا تتوفر دائماً.'
          );
          Future.delayed(const Duration(seconds: 2), () {
            if (mounted) {
              _triggerPointsCelebration(_lastAddedPoints, animateBorder: false);
            }
          });
        }
      }
    );
  }

  Future<void> _loadCachedAndRefresh() async {
    // 1. Try loading cached data first for instant UI response
    try {
      final prefs = await SharedPreferences.getInstance();
      const catKey = 'cached_categories';
      const gameKey = 'cached_games_all_null'; // default key when parameters are null
      
      List<Category> cachedCats = [];
      List<Game> cachedGames = [];
      
      if (prefs.containsKey(catKey)) {
        final cached = prefs.getString(catKey)!;
        final List<dynamic> data = jsonDecode(cached);
        cachedCats = data.map((json) => Category.fromJson(json)).toList();
      }
      
      if (prefs.containsKey(gameKey)) {
        final cached = prefs.getString(gameKey)!;
        final List<dynamic> data = jsonDecode(cached);
        cachedGames = data.map((json) => Game.fromJson(json)).toList();
      }
      
      if (cachedCats.isNotEmpty || cachedGames.isNotEmpty) {
        if (mounted) {
          setState(() {
            _categories = cachedCats;
            _allGames = cachedGames;
            _games = cachedGames.where((g) => g.categoryId == null).toList();
            _mixedItems = [..._games, ..._categories];
            _isLoading = false;
          });
        }
      }
    } catch (_) {
      // Fail silently and let the background network request proceed
    }

    // 2. Fetch fresh data from network in background
    try {
      final cats = await ApiService.getCategories();
      final allGames = await ApiService.getGames();
      if (mounted) {
        setState(() {
          _categories = cats;
          _allGames = allGames;
          _games = allGames.where((g) => g.categoryId == null).toList();
          _mixedItems = [..._games, ..._categories];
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
      if (mounted && _categories.isEmpty && _allGames.isEmpty) {
        setState(() {
          _categories = [];
          _games = [];
          _mixedItems = [];
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _refreshProfile() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    await authProvider.refreshProfile();
  }

  final List<Key> _tabKeys = [UniqueKey(), UniqueKey(), UniqueKey(), UniqueKey()];

  void _onTabSelected(int index) {
    final now = DateTime.now();
    if (_lastTabSwitchTime != null && 
        now.difference(_lastTabSwitchTime!) < const Duration(milliseconds: 300)) {
      return; // Ignore extremely rapid clicks or simultaneous taps on two tabs to prevent duplicate key crashes
    }
    _lastTabSwitchTime = now;

    if (index == _selectedIndex) {
      HapticFeedback.mediumImpact();
      if (index == 0) {
        if (_mixedItems.isEmpty) {
          setState(() => _isLoading = true);
        }
        _loadCachedAndRefresh();
        _refreshProfile();
      } else {
        setState(() {
          _tabKeys[index] = UniqueKey();
        });
      }
      return;
    }
    setState(() => _selectedIndex = index);
    _navAnimController.forward(from: 0);
    HapticFeedback.lightImpact();
    AdHelper.recordActivityAndMaybeShow(context);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;

    final systemOverlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
    );

    final List<Widget> pages = [
      _buildHomePage(),
      RewardsScreen(key: _tabKeys[1]),
      TransactionsScreen(key: _tabKeys[2]),
      SettingsScreen(key: _tabKeys[3]),
    ];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemOverlayStyle,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) async {
          if (didPop) return;
          
          final now = DateTime.now();
          final backButtonHasNotBeenPressedOrDelayHasExpired =
              _lastPressedAt == null || now.difference(_lastPressedAt!) > const Duration(seconds: 2);
          
          if (backButtonHasNotBeenPressedOrDelayHasExpired) {
            _lastPressedAt = now;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'اضغط مرة أخرى للخروج من التطبيق',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Cairo', 
                    fontWeight: FontWeight.bold,
                    color: isDark ? AppColors.primary : AppColors.lightTextPrimary,
                  ),
                ),
                backgroundColor: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                duration: const Duration(seconds: 2),
              ),
            );
          } else {
            // Exit app completely by terminating the process
            exit(0);
          }
        },
        child: Scaffold(
          extendBody: false, // Don't let elements flow under nav bar
          backgroundColor: isDark ? AppColors.darkBg : AppColors.lightBg,
          body: Stack(
            children: [
              const GlowingBackground(),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: KeyedSubtree(
                  key: ValueKey(_selectedIndex),
                  child: pages[_selectedIndex],
                ),
              ),
            ],
          ),
          bottomNavigationBar: _buildFancyNavBar(isDark, context),
        ),
      ),
    );
  }

  Widget _buildFancyNavBar(bool isDark, BuildContext context) {
    final bg = isDark 
        ? const Color(0xFF010E24).withValues(alpha: 0.85) 
        : Colors.white.withValues(alpha: 0.85);
    final borderCol = isDark ? const Color(0x50D4AF37) : AppColors.royalBlue.withValues(alpha: 0.15);

    final List<_NavItem> navItems = [
      _NavItem(svgString: _svgStore, label: context.tr('home_nav')),
      _NavItem(svgString: _svgRewards, label: context.tr('rewards_nav')),
      _NavItem(svgString: _svgHistory, label: context.tr('history_nav')),
      _NavItem(svgString: _svgProfile, label: context.tr('profile_nav')),
    ];

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(context).padding.bottom > 0 ? MediaQuery.of(context).padding.bottom : 8),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(36),
          boxShadow: [
            BoxShadow(
              color: isDark ? const Color(0x30D4AF37) : const Color(0x15000000),
              blurRadius: 24,
              spreadRadius: 2,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(36),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Container(
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(36),
                border: Border.all(color: borderCol, width: 1.5),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                child: Row(
                  children: List.generate(navItems.length, (index) {
                    return Expanded(
                      child: _NavBarItem(
                        item: navItems[index],
                        isSelected: _selectedIndex == index,
                        isDark: isDark,
                        onTap: () => _onTabSelected(index),
                      ),
                    );
                  }),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHomePage() {
    final double searchBarHeight = 2 + 48 + 12; // Adjusted spacing to match new search bar padding
    final isDark = Provider.of<ThemeProvider>(context).isDark;

    return Column(
      children: [
        // 1. Static/Normal Top Header (respects SafeArea)
        SafeArea(
          bottom: false,
          child: _buildHeader(),
        ),
        
        // 2. Floating Search Bar & Scrollable Content area below the header
        Expanded(
          child: Stack(
            children: [
              // Grid Content (passes behind search bar)
              Positioned.fill(
                child: RefreshIndicator(
                  onRefresh: () async {
                    await _loadCachedAndRefresh();
                    await _refreshProfile();
                  },
                  edgeOffset: searchBarHeight + 10,
                  color: context.dynamicPrimary,
                  child: CustomScrollView(
                    slivers: [
                      SliverToBoxAdapter(child: SizedBox(height: searchBarHeight + 12)),
                      if (_searchQuery.isEmpty)
                        SliverToBoxAdapter(child: _buildQuickAccountCheckerStrip(isDark)),
                      _buildUnifiedGrid(),
                      const SliverToBoxAdapter(child: SizedBox(height: 16)), // Space at the bottom
                    ],
                  ),
                ),
              ),

              // Floating Glassmorphic Search Bar + Toggle Button Row
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildSearchBarBody(isDark),
                      ),
                      const SizedBox(width: 10),
                      _buildToggleLayoutButton(isDark),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSectionTitle(String title) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }



  Widget _buildHeader() {
    return Consumer<AuthProvider>(
        builder: (context, authProvider, _) {
          final user = authProvider.user;
          final isGuest = authProvider.isGuest;
          final isDark = Provider.of<ThemeProvider>(context).isDark;

          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    // Avatar
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: isDark ? context.dynamicPrimary : AppColors.royalBlue, width: 2),
                      ),
                      child: const UserAvatar(radius: 24),
                    ),
                    const SizedBox(width: 12),
                    // User Info
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isGuest ? context.tr('welcome_guest') : context.tr('welcome_user').replaceAll('{user}', user?.username ?? context.tr('default_user')),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        const SizedBox(height: 4),
                        if (!isGuest)
                          GestureDetector(
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => const PurchaseBalanceScreen()),
                              ).then((result) {
                                _loadCachedAndRefresh();
                                _refreshProfile();
                                if (result is int && result > 0) {
                                  _triggerPointsCelebration(result);
                                }
                              });
                            },
                            child: AnimatedBuilder(
                              animation: _pointsCelebrationController,
                              builder: (context, child) {
                                final isCelebrating = _isCelebratingPoints;
                                
                                return CustomPaint(
                                  foregroundPainter: isCelebrating
                                      ? RotatingBorderPainter(
                                          animationValue: _pointsCelebrationController.value,
                                          baseColor: context.dynamicPrimary,
                                        )
                                      : null,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: isCelebrating
                                          ? const Color(0xFF0F172A)
                                          : context.dynamicPrimary.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: isCelebrating
                                            ? Colors.transparent
                                            : context.dynamicPrimary.withValues(alpha: 0.2),
                                        width: 1.5,
                                      ),
                                    ),
                                    child: child,
                                  ),
                                );
                              },
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Image.asset('assets/images/nishan_coin.png', width: 32, height: 32),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${NumberFormat.decimalPattern('en').format(user?.points ?? 0)} ${context.tr('point_suffix')}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: _isCelebratingPoints
                                          ? Colors.white
                                          : context.dynamicPrimary,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          Text(
                            context.tr('login_to_collect_points'),
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                Row(
                  children: [
                    const StreakBadge(),
                    const SizedBox(width: 12),
                    Container(
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                        shape: BoxShape.circle,
                        border: Border.all(color: isDark ? Colors.white12 : Colors.black12),
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          IconButton(
                            icon: Icon(
                              Icons.notifications_outlined,
                              color: isDark ? Colors.white : AppColors.royalBlue,
                            ),
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => const NotificationsScreen()),
                              ).then((_) => _pollNotifications());
                            },
                          ),
                          if (_unreadNotifsCount > 0)
                            Positioned(
                              top: 8,
                              right: 8,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: const BoxDecoration(
                                  color: Colors.red,
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  '$_unreadNotifsCount',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      );
  }

  Widget _buildQuickAccountCheckerStrip(bool isDark) {
    final isAr = Provider.of<LocaleProvider>(context).isArabic;
    final textColor = isDark ? Colors.white : AppColors.royalBlue;
    final mutedColor = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    final borderCol = isDark
        ? context.dynamicPrimary.withValues(alpha: 0.22)
        : AppColors.royalBlue.withValues(alpha: 0.12);
    final outerBg = isDark ? const Color(0xFF031633).withValues(alpha: 0.72) : Colors.white;
    final tileBg = isDark ? const Color(0xFF06204A).withValues(alpha: 0.75) : const Color(0xFFF8FAFC);

    Widget checkerOption(String key, String title, String subtitle) {
      return Expanded(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AccountCheckerScreen(
                    initialGame: key,
                    storeGames: _allGames,
                  ),
                ),
              );
            },
            borderRadius: BorderRadius.circular(13),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              decoration: BoxDecoration(
                color: tileBg,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: borderCol),
              ),
              child: Row(
                children: [
                  BrandMarks.platformLogo(key, size: 32, radius: 8),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: textColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 12.5,
                            fontFamily: 'Cairo',
                          ),
                        ),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: mutedColor,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, size: 16, color: mutedColor),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: outerBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: borderCol),
          boxShadow: [
            BoxShadow(
              color: isDark ? Colors.black26 : AppColors.royalBlue.withValues(alpha: 0.05),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isAr ? 'التحقق من الحسابات' : 'Account Verification',
                  style: TextStyle(
                    color: textColor,
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo',
                  ),
                ),
                Text(
                  isAr ? 'قبل إتمام الشحن' : 'Before top-up',
                  style: TextStyle(
                    color: mutedColor,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            Row(
              children: [
                checkerOption(
                  'free_fire',
                  isAr ? 'فري فاير' : 'Free Fire',
                  isAr ? 'معرّف اللاعب' : 'Player UID',
                ),
                const SizedBox(width: 8),
                checkerOption(
                  'tiktok',
                  isAr ? 'تيك توك' : 'TikTok',
                  isAr ? 'اسم المستخدم' : 'Username',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToggleLayoutButton(bool isDark) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: isDark 
            ? const Color(0xFF031633).withValues(alpha: 0.65)
            : const Color(0xFFF1F5F9).withValues(alpha: 0.85),
        shape: BoxShape.circle,
        border: Border.all(
          color: isDark 
            ? context.dynamicPrimary.withValues(alpha: 0.25) 
            : AppColors.royalBlue.withValues(alpha: 0.15),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark 
              ? Colors.black.withValues(alpha: 0.35) 
              : AppColors.royalBlue.withValues(alpha: 0.08),
            blurRadius: 16,
            spreadRadius: 0,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipOval(
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: IconButton(
            padding: EdgeInsets.zero,
            icon: Icon(
              _isGridView ? Icons.view_list_rounded : Icons.grid_view_rounded,
              color: isDark ? context.dynamicPrimary : AppColors.royalBlue,
              size: 24,
            ),
            onPressed: () {
              setState(() {
                _isGridView = !_isGridView;
              });
              CacheService.saveIsGridView(_isGridView);
            },
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBarBody(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark 
            ? const Color(0xFF031633).withValues(alpha: 0.65)
            : const Color(0xFFF1F5F9).withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: isDark 
            ? context.dynamicPrimary.withValues(alpha: 0.25) 
            : AppColors.royalBlue.withValues(alpha: 0.15),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark 
              ? Colors.black.withValues(alpha: 0.35) 
              : AppColors.royalBlue.withValues(alpha: 0.08),
            blurRadius: 16,
            spreadRadius: 0,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: TextField(
            onChanged: (value) {
              setState(() {
                _searchQuery = value;
              });
            },
            style: TextStyle(
              color: isDark ? Colors.white : AppColors.royalBlue,
              fontWeight: FontWeight.w600,
              fontSize: 15,
            ),
            decoration: InputDecoration(
              hintText: context.tr('search_placeholder') ?? 'ابحث عن الألعاب أو الأقسام...',
              hintStyle: TextStyle(
                color: isDark ? Colors.white54 : AppColors.royalBlue.withValues(alpha: 0.45),
                fontWeight: FontWeight.normal,
                fontSize: 14,
              ),
              prefixIcon: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Icon(
                  Icons.search_rounded,
                  color: isDark ? context.dynamicPrimary : AppColors.royalBlue,
                  size: 24,
                ),
              ),
              prefixIconConstraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              suffixIcon: _searchQuery.isNotEmpty 
                ? Padding(
                    padding: const EdgeInsets.only(left: 8.0, right: 8.0),
                    child: IconButton(
                      icon: const Icon(Icons.clear_rounded, size: 20),
                      color: isDark ? Colors.white54 : AppColors.royalBlue.withValues(alpha: 0.6),
                      onPressed: () {
                        setState(() {
                          _searchQuery = '';
                        });
                        FocusScope.of(context).unfocus();
                      },
                    ),
                  ) 
                : null,
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUnifiedGrid() {
    if (_isLoading && _mixedItems.isEmpty) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(40.0),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    final isDark = Provider.of<ThemeProvider>(context).isDark;

    final isAr = Provider.of<LocaleProvider>(context, listen: false).isArabic;

    final List<dynamic> filteredItems;
    if (_searchQuery.isEmpty) {
      filteredItems = _mixedItems;
    } else {
      final q = _searchQuery.toLowerCase();
      filteredItems = _allGames.where((g) {
        final localizedName = isAr ? (g.nameAr ?? g.name) : (g.nameEn ?? g.name);
        return localizedName.toLowerCase().contains(q) || g.name.toLowerCase().contains(q);
      }).toList();
    }

    if (filteredItems.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(40.0),
          child: Center(
            child: Column(
              children: [
                Icon(Icons.search_off, size: 64, color: AppColors.darkTextFaint),
                const SizedBox(height: 12),
                const Text('لا توجد نتائج مطابقة لبحثك'),
              ],
            ),
          ),
        ),
      );
    }

    if (!_isGridView) {
      return SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final item = filteredItems[index];
              if (item is Game) {
                return _buildGameListCard(item);
              } else if (item is Category) {
                return _buildCategoryListCard(item);
              }
              return const SizedBox.shrink();
            },
            childCount: filteredItems.length,
          ),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          childAspectRatio: 0.85,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final item = filteredItems[index];
            if (item is Game) {
              return _buildGameCard(item);
            } else if (item is Category) {
              return _buildCategoryCard(item);
            }
            return const SizedBox.shrink();
          },
          childCount: filteredItems.length,
        ),
      ),
    );
  }

  Widget _buildGameListCard(Game game) {
    final isAr = Provider.of<LocaleProvider>(context, listen: false).isArabic;
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final serviceCount = game.packages.length;
    
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF031633).withValues(alpha: 0.6) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: game.hasDiscount
              ? const Color(0xFFFFD700)
              : (isDark ? Colors.white12 : AppColors.royalBlue.withValues(alpha: 0.1)),
          width: game.hasDiscount ? 1.8 : 1,
        ),
        boxShadow: [
          if (game.hasDiscount)
            BoxShadow(
              color: const Color(0xFFFFD700).withValues(alpha: 0.15),
              blurRadius: 8,
              spreadRadius: 1,
            )
          else
            BoxShadow(
              color: isDark ? Colors.black26 : Colors.black12,
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _navigateToDetails(game),
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 56,
                  height: 56,
                  child: _buildGameBackgroundImage(game),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            isAr ? (game.nameAr ?? game.name) : (game.nameEn ?? game.name),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isDark ? Colors.white : Colors.black87,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        if (game.hasDiscount) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE11D48).withValues(alpha: 0.15),
                              border: Border.all(color: const Color(0xFFE11D48).withValues(alpha: 0.3)),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              isAr ? 'عرض' : 'SALE',
                              style: const TextStyle(
                                color: Color(0xFFF43F5E),
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isAr ? 'الباقات المتاحة : $serviceCount' : 'Available packages: $serviceCount',
                      style: TextStyle(
                        color: isDark ? Colors.white60 : Colors.black54,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                isAr ? Icons.arrow_back_ios_new_rounded : Icons.arrow_forward_ios_rounded,
                size: 16,
                color: isDark ? Colors.white38 : Colors.black38,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryListCard(Category cat) {
    final isAr = Provider.of<LocaleProvider>(context, listen: false).isArabic;
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final gameCount = _allGames.where((g) => g.categoryId == cat.id).length;
    
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF031633).withValues(alpha: 0.6) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: cat.hasDiscount
              ? const Color(0xFFFFD700)
              : (isDark ? Colors.white12 : AppColors.royalBlue.withValues(alpha: 0.1)),
          width: cat.hasDiscount ? 1.8 : 1,
        ),
        boxShadow: [
          if (cat.hasDiscount)
            BoxShadow(
              color: const Color(0xFFFFD700).withValues(alpha: 0.15),
              blurRadius: 8,
              spreadRadius: 1,
            )
          else
            BoxShadow(
              color: isDark ? Colors.black26 : Colors.black12,
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _navigateToCategory(cat),
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 56,
                  height: 56,
                  child: _buildCategoryBackground(cat),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            isAr ? (cat.nameAr ?? cat.name) : (cat.nameEn ?? cat.name),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isDark ? Colors.white : Colors.black87,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        if (cat.hasDiscount) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE11D48).withValues(alpha: 0.15),
                              border: Border.all(color: const Color(0xFFE11D48).withValues(alpha: 0.3)),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              isAr ? 'عرض' : 'SALE',
                              style: const TextStyle(
                                color: Color(0xFFF43F5E),
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isAr ? 'الباقات المتاحة : $gameCount' : 'Available packages: $gameCount',
                      style: TextStyle(
                        color: isDark ? Colors.white60 : Colors.black54,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                isAr ? Icons.arrow_back_ios_new_rounded : Icons.arrow_forward_ios_rounded,
                size: 16,
                color: isDark ? Colors.white38 : Colors.black38,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGameCard(Game game) {
    final isAr = Provider.of<LocaleProvider>(context, listen: false).isArabic;
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: game.hasDiscount ? 8 : 1,
      shadowColor: game.hasDiscount ? const Color(0xFFFFD700) : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: game.hasDiscount
              ? const Color(0xFFFFD700)
              : (isDark ? Colors.white12 : AppColors.royalBlue.withValues(alpha: 0.15)),
          width: game.hasDiscount ? 2.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: () => _navigateToDetails(game),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: AspectRatio(
            aspectRatio: 0.85,
            child: Stack(
              children: [
                Positioned.fill(
                  child: _buildGameBackgroundImage(game),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withAlpha(0),
                          Colors.black.withAlpha((0.65 * 255).round()),
                        ],
                      ),
                    ),
                    child: Text(
                      isAr ? (game.nameAr ?? game.name) : (game.nameEn ?? game.name),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        shadows: [
                          Shadow(blurRadius: 4, color: Colors.black26, offset: Offset(0, 1)),
                        ],
                      ),
                    ),
                  ),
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
      ),
    );
  }

  Widget _buildCategoryCard(Category cat) {
    final isAr = Provider.of<LocaleProvider>(context, listen: false).isArabic;
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: cat.hasDiscount ? 8 : 1,
      shadowColor: cat.hasDiscount ? const Color(0xFFFFD700) : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: cat.hasDiscount
              ? const Color(0xFFFFD700)
              : (isDark ? Colors.white12 : AppColors.royalBlue.withValues(alpha: 0.15)),
          width: cat.hasDiscount ? 2.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: () => _navigateToCategory(cat),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: AspectRatio(
            aspectRatio: 0.85,
            child: Stack(
              children: [
                Positioned.fill(
                  child: _buildCategoryBackground(cat),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withAlpha(0),
                          Colors.black.withAlpha((0.65 * 255).round()),
                        ],
                      ),
                    ),
                    child: Text(
                      isAr ? (cat.nameAr ?? cat.name) : (cat.nameEn ?? cat.name),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        shadows: [
                          Shadow(blurRadius: 4, color: Colors.black26, offset: Offset(0, 1)),
                        ],
                      ),
                    ),
                  ),
                ),
                if (cat.hasDiscount)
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
      ),
    );
  }

  Widget _buildCategoryBackground(Category cat) {
    String imageUrl = cat.image;
    final baseRaw = ApiService.baseUrl;
    var base = baseRaw;
    if (base.endsWith('/api')) base = base.substring(0, base.length - 4);
    if (imageUrl.isNotEmpty && !imageUrl.startsWith('http')) {
      if (!imageUrl.startsWith('/')) imageUrl = '/$imageUrl';
      imageUrl = base + imageUrl;
    }

    if (imageUrl.isEmpty) {
      return Container(
        decoration: BoxDecoration(
          gradient: context.dynamicPrimaryGradient,
        ),
        child: const Center(
          child: Icon(Icons.folder, size: 48, color: Colors.white),
        ),
      );
    }

    return CachedNetworkImage(
      imageUrl: imageUrl,
      fit: BoxFit.cover,
      placeholder: (context, url) => Container(
        decoration: BoxDecoration(gradient: context.dynamicPrimaryGradient),
        child: const Center(child: CircularProgressIndicator(color: Colors.white)),
      ),
      errorWidget: (context, url, error) => Container(
        decoration: BoxDecoration(gradient: context.dynamicPrimaryGradient),
        child: const Center(child: Icon(Icons.broken_image, size: 48, color: Colors.white)),
      ),
    );
  }

  Widget _buildGameBackgroundImage(Game game) {
    String imageUrl = game.iconPath;
    final baseRaw = ApiService.baseUrl;
    var base = baseRaw;
    if (base.endsWith('/api')) base = base.substring(0, base.length - 4);
    if (imageUrl.startsWith('assets/')) {
      return Hero(
        tag: game.id,
        child: Image.asset(imageUrl, fit: BoxFit.cover),
      );
    }

    if (imageUrl.isNotEmpty && !imageUrl.startsWith('http')) {
      if (!imageUrl.startsWith('/')) imageUrl = '/$imageUrl';
      imageUrl = base + imageUrl;
    }

    if (imageUrl.isEmpty) {
      return Container(
        decoration: BoxDecoration(gradient: context.dynamicPrimaryGradient),
        child: const Center(
          child: Icon(Icons.videogame_asset_outlined, size: 48, color: Colors.white),
        ),
      );
    }

    return Hero(
      tag: game.id,
      child: CachedNetworkImage(
        imageUrl: imageUrl,
        fit: BoxFit.cover,
        placeholder: (context, url) => Container(
          decoration: BoxDecoration(gradient: context.dynamicPrimaryGradient),
          child: const Center(child: CircularProgressIndicator(color: Colors.white)),
        ),
        errorWidget: (context, url, error) => Container(
          decoration: BoxDecoration(gradient: context.dynamicPrimaryGradient),
          child: const Center(child: Icon(Icons.broken_image, size: 48, color: Colors.white)),
        ),
      ),
    );
  }

  Widget _buildGameImage(Game game) {
    final url = game.iconPath;
    String imageUrl = url;
    final baseRaw = ApiService.baseUrl;
    var base = baseRaw;
    if (base.endsWith('/api')) base = base.substring(0, base.length - 4);
    if (imageUrl.startsWith('assets/')) {
      return Hero(
        tag: game.id,
        child: Container(
          padding: const EdgeInsets.all(8),
          child: Image.asset(imageUrl, fit: BoxFit.contain),
        ),
      );
    }

    if (imageUrl.isNotEmpty && !imageUrl.startsWith('http')) {
      if (!imageUrl.startsWith('/')) imageUrl = '/$imageUrl';
      imageUrl = base + imageUrl;
    }

    return Hero(
      tag: game.id,
      child: Container(
        padding: const EdgeInsets.all(8),
        child: imageUrl.isEmpty
            ? const Center(child: Icon(Icons.videogame_asset_outlined, size: 48, color: Colors.white))
            : CachedNetworkImage(
                imageUrl: imageUrl,
                fit: BoxFit.contain,
                placeholder: (context, url) => const Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                ),
                errorWidget: (context, url, error) => const Center(
                  child: Icon(Icons.broken_image, size: 48, color: Colors.white),
                ),
              ),
      ),
    );
  }

  void _navigateToDetails(Game game) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => GameDetailsScreen(game: game)),
    ).then((_) {
      _loadCachedAndRefresh();
      _refreshProfile();
    });
    AdHelper.recordActivityAndMaybeShow(context);
  }

  void _navigateToCategory(Category cat) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CategoryDetailsScreen(category: cat)),
    ).then((_) {
      _loadCachedAndRefresh();
      _refreshProfile();
    });
    AdHelper.recordActivityAndMaybeShow(context);
  }

  void _showTopupModal(Game game) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    if (authProvider.isGuest) {
      AppNotifications.showInfo(context, context.tr('login_to_topup'));
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => TopupModal(game: game),
    );
  }
}

// ── Pretty Navigation Item ────────────────────────────────────────────────
class _NavItem {
  final String svgString;
  final String label;
  const _NavItem({required this.svgString, required this.label});
}

const String _svgStore = '''<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
  <path d="M5 8L3 20C2.8 21.1 3.7 22 4.8 22H19.2C20.3 22 21.2 21.1 21 20L19 8H5Z" fill="url(#grad1)"/>
  <path d="M16 8V6C16 3.79 14.21 2 12 2C9.79 2 8 3.79 8 6V8" stroke="#ffffff" stroke-width="2" stroke-linecap="round"/>
  <circle cx="12" cy="14" r="2" fill="#ffffff"/>
  <defs>
    <linearGradient id="grad1" x1="3" y1="2" x2="21" y2="22" gradientUnits="userSpaceOnUse">
      <stop offset="0" stop-color="#D4AF37"/>
      <stop offset="1" stop-color="#F5A623"/>
    </linearGradient>
  </defs>
</svg>''';

const String _svgHistory = '''<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
  <path d="M4 2V22L7 19L10 22L14 19L17 22L20 19L23 22V2H4Z" fill="url(#grad1)"/>
  <path d="M8 8H16M8 12H16M8 16H12" stroke="#ffffff" stroke-width="2" stroke-linecap="round"/>
  <defs>
    <linearGradient id="grad1" x1="4" y1="2" x2="23" y2="22" gradientUnits="userSpaceOnUse">
      <stop offset="0" stop-color="#D4AF37"/>
      <stop offset="1" stop-color="#F5A623"/>
    </linearGradient>
  </defs>
</svg>''';

const String _svgRewards = '''<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
  <path d="M19 3H5C3.9 3 3 3.9 3 5V8C3 11.31 5.69 14 9 14C9.5 15.66 10.74 17.06 12 17.5V20H9V22H15V20H12V17.5C13.26 17.06 14.5 15.66 15 14C18.31 14 21 11.31 21 8V5C21 3.9 20.1 3 19 3ZM5 8V5H7V12C5.9 12 5 11.1 5 8ZM19 8C19 11.1 18.1 12 17 12V5H19V8ZM12 12C10.9 12 10 11.1 10 10V5H14V10C14 11.1 13.1 12 12 12Z" fill="url(#grad1)"/>
  <circle cx="12" cy="7" r="2" fill="#ffffff"/>
  <defs>
    <linearGradient id="grad1" x1="3" y1="3" x2="21" y2="22" gradientUnits="userSpaceOnUse">
      <stop offset="0" stop-color="#D4AF37"/>
      <stop offset="1" stop-color="#F5A623"/>
    </linearGradient>
  </defs>
</svg>''';

const String _svgProfile = '''<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
  <circle cx="12" cy="8" r="4" fill="url(#grad1)"/>
  <path d="M4 22C4 17.5817 7.58172 14 12 14C16.4183 14 20 17.5817 20 22" stroke="url(#grad1)" stroke-width="4" stroke-linecap="round"/>
  <defs>
    <linearGradient id="grad1" x1="4" y1="4" x2="20" y2="22" gradientUnits="userSpaceOnUse">
      <stop offset="0" stop-color="#D4AF37"/>
      <stop offset="1" stop-color="#F5A623"/>
    </linearGradient>
  </defs>
</svg>''';

class _NavBarItem extends StatefulWidget {
  final _NavItem item;
  final bool isSelected;
  final bool isDark;
  final VoidCallback onTap;

  const _NavBarItem({
    required this.item,
    required this.isSelected,
    required this.isDark,
    required this.onTap,
  });

  @override
  State<_NavBarItem> createState() => _NavBarItemState();
}

class _NavBarItemState extends State<_NavBarItem> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));
    if (widget.isSelected) _controller.forward();
  }

  @override
  void didUpdateWidget(covariant _NavBarItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isSelected != oldWidget.isSelected) {
      if (widget.isSelected) _controller.forward();
      else _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeColor = context.dynamicPrimary;
    final mutedColor = widget.isDark 
        ? Colors.white.withOpacity(0.6)
        : AppColors.royalBlue.withOpacity(0.5);

    return GestureDetector(
      onTap: widget.onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final val = Curves.easeOutBack.transform(_controller.value);
          
          // Calculate background color transition
          final Color targetBgColor = widget.isDark 
              ? Colors.white.withOpacity(0.08) 
              : const Color(0xFFE8F0FE);
          final Color bgColor = Color.lerp(Colors.transparent, targetBgColor, _controller.value)!;

          // Calculate border color transition
          final Color targetBorderColor = widget.isDark 
              ? Colors.white.withOpacity(0.15) 
              : const Color(0xFFC2D6FF);
          final Color borderColor = Color.lerp(Colors.transparent, targetBorderColor, _controller.value)!;

          return Container(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: borderColor,
                width: 1.2,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Transform.translate(
                  offset: Offset(0, -2 * val),
                  child: Transform.scale(
                    scale: 1.0 + (0.1 * val),
                    child: SvgPicture.string(
                      widget.item.svgString,
                      width: 24,
                      height: 24,
                      colorFilter: widget.isSelected ? null : ColorFilter.mode(mutedColor, BlendMode.srcIn),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    widget.item.label,
                    maxLines: 1,
                    style: TextStyle(
                      color: widget.isSelected ? activeColor : mutedColor,
                      fontWeight: widget.isSelected ? FontWeight.bold : FontWeight.w500,
                      fontSize: 10,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ── Topup Modal ───────────────────────────────────────────────────────────
class TopupModal extends StatefulWidget {
  final Game game;

  const TopupModal({super.key, required this.game});

  @override
  State<TopupModal> createState() => _TopupModalState();
}

class _TopupModalState extends State<TopupModal> {
  final _playerIdController = TextEditingController();
  double _amount = 1.0;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _playerIdController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _playerIdController.dispose();
    super.dispose();
  }

  Future<void> _submitTopup() async {
    if (_playerIdController.text.isEmpty) {
      AppNotifications.showError(context, context.tr('error_enter_player_id'));
      return;
    }

    setState(() => _isLoading = true);

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final token = authProvider.token;
    if (token == null) {
      setState(() => _isLoading = false);
      AppNotifications.showError(context, context.tr('error_login_again'));
      return;
    }

    final result = await ApiService.createTransaction(
      token,
      gameId: widget.game.id,
      playerIdentifier: _playerIdController.text,
      amount: (_amount * 100).toInt(),
      imageUrl: (() {
        String imageUrl = widget.game.iconPath;
        final baseRaw = ApiService.baseUrl;
        var base = baseRaw;
        if (base.endsWith('/api')) base = base.substring(0, base.length - 4);
        if (!imageUrl.startsWith('assets/') && imageUrl.isNotEmpty && !imageUrl.startsWith('http')) {
          if (!imageUrl.startsWith('/')) imageUrl = '/$imageUrl';
          imageUrl = base + imageUrl;
        }
        return imageUrl;
      })(),
      context: context,
    );

    setState(() => _isLoading = false);

    if (mounted) {
      if (result['status'] == 'success') {
        await authProvider.refreshProfile();
        Navigator.pop(context);
        AppNotifications.showSuccess(context, context.tr('success_topup'));
        
        // Interstitial ad trigger removed from points recharge to show periodically instead
      } else {
        AppNotifications.showError(context, result['message'] ?? context.tr('error_occurred'));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final bg = isDark ? AppColors.darkSurface : Colors.white;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        left: 20,
        right: 20,
        top: 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Handle
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? Colors.white24 : Colors.black12,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: context.dynamicPrimaryGradient,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.games_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  widget.game.name,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                icon: Icon(Icons.close, color: isDark ? Colors.white54 : Colors.black38),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _playerIdController,
            keyboardType: TextInputType.number,
            style: TextStyle(color: textColor),
            decoration: InputDecoration(
              labelText: context.tr('player_id_label'),
              hintText: context.tr('player_id_hint'),
              suffixIcon: IconButton(
                icon: Icon(Icons.paste_rounded,
                    color: isDark ? context.dynamicPrimary : context.dynamicPrimaryDark),
                onPressed: () async {
                  final data = await Clipboard.getData('text/plain');
                  if (data?.text != null) _playerIdController.text = data!.text!.trim();
                },
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            context.tr('choose_amount'),
            style: TextStyle(
              color: textColor,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [1.0, 2.0, 5.0, 10.0].map((amount) {
              final isSelected = _amount == amount;
              return GestureDetector(
                onTap: () => setState(() => _amount = amount),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  decoration: BoxDecoration(
                    gradient: isSelected ? context.dynamicPrimaryGradient : null,
                    color: isSelected ? null : (isDark ? AppColors.darkElevated : AppColors.lightElevated),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected
                          ? Colors.transparent
                          : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                    ),
                  ),
                  child: Text(
                    '\$$amount',
                    style: TextStyle(
                      color: isSelected ? Colors.white : textColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 28),
          SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: (_isLoading || _playerIdController.text.trim().isEmpty) ? null : _submitTopup,
              style: ElevatedButton.styleFrom(
                backgroundColor: context.dynamicPrimary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: _isLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Text(context.tr('confirm_topup'), style: const TextStyle(fontSize: 16, color: Colors.white)),
            ),
          ),
        ],
      ),
    );
  }
}

class RotatingBorderPainter extends CustomPainter {
  final double animationValue;
  final Color baseColor;

  RotatingBorderPainter({
    required this.animationValue,
    required this.baseColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(12));
    
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..shader = SweepGradient(
        colors: const [
          Color(0xFFFFD700), // Gold
          Colors.transparent,
          Color(0xFFFFD700), // Gold
          Colors.transparent,
          Color(0xFFFFD700), // Gold
        ],
        stops: const [0.0, 0.3, 0.5, 0.8, 1.0],
        transform: GradientRotation(animationValue * 2.0 * pi),
      ).createShader(rect);

    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(RotatingBorderPainter oldDelegate) {
    return oldDelegate.animationValue != animationValue ||
        oldDelegate.baseColor != baseColor;
  }
}
