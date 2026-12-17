import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_translations.dart';
import '../models/game.dart';
import '../providers/auth_provider.dart';
import '../providers/locale_provider.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';
import '../utils/ad_helper.dart';
import '../utils/app_theme.dart';
import '../utils/notifications.dart';
import '../widgets/account_share_card.dart';
import '../widgets/brand_marks.dart';
import '../widgets/glowing_background.dart';
import 'game_details_screen.dart';

class AccountCheckerScreen extends StatefulWidget {
  final String initialGame;
  final String initialQuery;
  final String initialRegion;
  final bool returnOnSelect;
  final List<Game> storeGames;

  const AccountCheckerScreen({
    super.key,
    this.initialGame = 'free_fire',
    this.initialQuery = '',
    this.initialRegion = '',
    this.returnOnSelect = false,
    this.storeGames = const [],
  });

  @override
  State<AccountCheckerScreen> createState() => _AccountCheckerScreenState();
}

class _AccountCheckerScreenState extends State<AccountCheckerScreen> {
  final TextEditingController _queryController = TextEditingController();
  final TextEditingController _secondQueryController = TextEditingController();

  late String _selectedGame;
  String _selectedRegion = '';
  bool _compareMode = false;
  bool _isLoading = false;
  bool _isPreparingCard = false;
  String? _errorMsg;
  Map<String, dynamic>? _result;
  Map<String, dynamic>? _compareResult;

  String _wishFilter = 'all';
  String _combatTab = 'squad';

  static const List<Map<String, String>> _regions = [
    {'value': '', 'ar': 'الخادم: تحديد تلقائي', 'en': 'Server: Auto'},
    {'value': 'me', 'ar': 'الشرق الأوسط (ME)', 'en': 'Middle East (ME)'},
    {'value': 'eu', 'ar': 'أوروبا (EU)', 'en': 'Europe (EU)'},
    {'value': 'ind', 'ar': 'الهند (IND)', 'en': 'India (IND)'},
    {'value': 'sg', 'ar': 'سنغافورة (SG)', 'en': 'Singapore (SG)'},
    {'value': 'br', 'ar': 'البرازيل (BR)', 'en': 'Brazil (BR)'},
    {'value': 'us', 'ar': 'أمريكا الشمالية (US)', 'en': 'North America (US)'},
    {'value': 'bd', 'ar': 'بنغلاديش (BD)', 'en': 'Bangladesh (BD)'},
    {'value': 'pk', 'ar': 'باكستان (PK)', 'en': 'Pakistan (PK)'},
  ];

  static const List<Map<String, String>> _standardSlots = [
    {'key': 'head', 'title': 'الرأس والشعر'},
    {'key': 'mask', 'title': 'القناع والوجه'},
    {'key': 'top', 'title': 'السترة والقميص'},
    {'key': 'bottom', 'title': 'البنطال'},
    {'key': 'shoes', 'title': 'الحذاء'},
  ];

  @override
  void initState() {
    super.initState();
    _selectedGame = widget.initialGame == 'tiktok' ? 'tiktok' : 'free_fire';
    _selectedRegion = widget.initialRegion;
    if (!widget.returnOnSelect) {
      AdHelper.loadInterstitialAd();
      AdHelper.loadRewardedAd();
    }
    if (widget.initialQuery.trim().isNotEmpty) {
      _queryController.text = widget.initialQuery.trim();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _runLookup();
      });
    }
  }

  @override
  void dispose() {
    _queryController.dispose();
    _secondQueryController.dispose();
    super.dispose();
  }

  void _switchGame(String gameKey) {
    if (_selectedGame == gameKey) return;
    setState(() {
      _selectedGame = gameKey;
      if (gameKey != 'free_fire') _compareMode = false;
      _errorMsg = null;
      _result = null;
      _compareResult = null;
    });
  }

  Future<void> _pasteInto(TextEditingController ctrl) async {
    final data = await Clipboard.getData('text/plain');
    if (data?.text != null && mounted) {
      ctrl.text = data!.text!.trim();
      setState(() {});
    }
  }

  Future<void> _runLookup() async {
    final rawQ = _queryController.text.trim();
    if (rawQ.isEmpty) {
      setState(() {
        _errorMsg = _selectedGame == 'tiktok'
            ? 'يرجى إدخال اسم المستخدم في تيك توك للمتابعة.'
            : 'يرجى إدخال معرّف اللاعب (UID) للمتابعة.';
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isLoading = true;
      _errorMsg = null;
      _result = null;
      _compareResult = null;
      _wishFilter = 'all';
      _combatTab = 'squad';
    });

    if (!widget.returnOnSelect) {
      final token = Provider.of<AuthProvider>(context, listen: false).token;
      await AdHelper.tryShowCheckerAdGracefully(
        maxWait: const Duration(milliseconds: 1800),
        authToken: token,
      );
      if (!mounted) return;
    }

    if (_selectedGame == 'free_fire' && _compareMode) {
      final q2 = _secondQueryController.text.trim();
      if (q2.isEmpty) {
        setState(() {
          _isLoading = false;
          _errorMsg = 'يرجى إدخال معرّف اللاعب الثاني لإتمام المقارنة.';
        });
        return;
      }
      final resp = await ApiService.compareFreeFireAccounts(
        id1: rawQ,
        id2: q2,
        region: _selectedRegion,
      );
      if (!mounted) return;
      final p1 = resp['p1'] as Map<String, dynamic>?;
      final p2 = resp['p2'] as Map<String, dynamic>?;
      if (p1 == null || p2 == null || p1['status'] != 'success' || p2['status'] != 'success') {
        setState(() {
          _isLoading = false;
          _errorMsg = (p1?['message'] ?? p2?['message'] ?? resp['message'] ?? 'لم يتم العثور على أحد الحسابين.').toString();
        });
        return;
      }
      setState(() {
        _isLoading = false;
        _compareResult = resp;
      });
      return;
    }

    final resp = await ApiService.lookupAccount(
      gameKey: _selectedGame,
      query: rawQ,
      region: _selectedGame == 'free_fire' ? _selectedRegion : '',
    );
    if (!mounted) return;
    if (resp['status'] != 'success') {
      setState(() {
        _isLoading = false;
        _errorMsg = (resp['message'] ?? 'لم يتم العثور على حساب مطابق لهذا المعرّف.').toString();
      });
      return;
    }

    setState(() {
      _isLoading = false;
      _result = resp;
    });
  }

  Game? _findMatchingStoreGame(String gameKey) {
    if (widget.storeGames.isEmpty) return null;
    for (final g in widget.storeGames) {
      if (ApiService.detectLookupGameKey(g) == gameKey) return g;
    }
    return null;
  }

  void _useAccountForTopup() {
    if (_result == null) return;
    final accountId = (_result!['account_id'] ?? _queryController.text).toString().trim();
    if (widget.returnOnSelect) {
      Navigator.pop(context, _result);
      return;
    }
    final targetGame = _findMatchingStoreGame(_selectedGame);
    if (targetGame == null) {
      Clipboard.setData(ClipboardData(text: accountId));
      AppNotifications.showSuccess(context, context.tr('player_id_copied'));
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GameDetailsScreen(
          game: targetGame,
          initialPlayerId: accountId,
          initialVerifiedProfile: _result,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final isAr = Provider.of<LocaleProvider>(context).isArabic;
    final bgColor = isDark ? AppColors.darkBg : AppColors.lightBg;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final mutedColor = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    final borderCol = isDark ? Colors.white12 : AppColors.lightBorder;
    final primaryColor = context.dynamicPrimary;

    return Container(
      color: bgColor,
      child: Stack(
        children: [
          const GlowingBackground(),
          Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              title: Text(
                context.tr('account_checker_title'),
                style: TextStyle(
                  color: textColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 17,
                  fontFamily: 'Cairo',
                ),
              ),
              backgroundColor: Colors.transparent,
              foregroundColor: textColor,
              elevation: 0,
              centerTitle: true,
            ),
            body: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 36),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSegmentedPlatformSwitcher(isDark, isAr, surfaceColor, textColor, mutedColor, borderCol, primaryColor),
                  const SizedBox(height: 12),
                  _buildSearchConsole(isDark, isAr, surfaceColor, textColor, mutedColor, borderCol, primaryColor),
                  if (_errorMsg != null) ...[
                    const SizedBox(height: 14),
                    _buildNotFoundCard(_errorMsg!, isDark, isAr, surfaceColor, textColor, mutedColor, borderCol),
                  ],
                  if (_result != null) ...[
                    const SizedBox(height: 16),
                    _buildResultDossier(isDark, isAr, surfaceColor, textColor, mutedColor, borderCol, primaryColor),
                  ],
                  if (_compareResult != null) ...[
                    const SizedBox(height: 16),
                    _buildCompareDossier(isDark, isAr, surfaceColor, textColor, mutedColor, borderCol, primaryColor),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentedPlatformSwitcher(
    bool isDark,
    bool isAr,
    Color surfaceColor,
    Color textColor,
    Color mutedColor,
    Color borderCol,
    Color primaryColor,
  ) {
    final items = [
      {
        'key': 'free_fire',
        'title': isAr ? 'فري فاير' : 'Free Fire',
        'sub': isAr ? 'معرّف اللاعب' : 'Player UID',
      },
      {
        'key': 'tiktok',
        'title': isAr ? 'تيك توك' : 'TikTok',
        'sub': isAr ? 'اسم المستخدم' : 'Username',
      },
    ];

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderCol),
      ),
      child: Row(
        children: items.map((item) {
          final key = item['key']!;
          final isSelected = _selectedGame == key;
          return Expanded(
            child: GestureDetector(
              onTap: () => _switchGame(key),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                decoration: BoxDecoration(
                  color: isSelected
                      ? (isDark ? AppColors.darkElevated : Colors.white)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected ? primaryColor.withValues(alpha: 0.45) : Colors.transparent,
                  ),
                  boxShadow: isSelected && !isDark
                      ? [
                          BoxShadow(
                            color: AppColors.royalBlue.withValues(alpha: 0.08),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    BrandMarks.platformLogo(key, size: 32, radius: 8),
                    const SizedBox(width: 9),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            item['title']!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isSelected ? textColor : mutedColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              fontFamily: 'Cairo',
                            ),
                          ),
                          Text(
                            item['sub']!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: mutedColor.withValues(alpha: 0.85),
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildSearchConsole(
    bool isDark,
    bool isAr,
    Color surfaceColor,
    Color textColor,
    Color mutedColor,
    Color borderCol,
    Color primaryColor,
  ) {
    final isFF = _selectedGame == 'free_fire';

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderCol),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isFF
                      ? (isAr ? 'معرّف اللاعب (UID)' : 'Player UID')
                      : (isAr ? 'اسم المستخدم' : 'Username'),
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
              if (isFF)
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.black26 : AppColors.lightElevated,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: borderCol),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _modeChip(isAr ? 'فحص فردي' : 'Single', !_compareMode, primaryColor, mutedColor, () {
                        setState(() {
                          _compareMode = false;
                          _compareResult = null;
                          _errorMsg = null;
                        });
                      }),
                      _modeChip(isAr ? 'مقارنة' : 'Compare', _compareMode, primaryColor, mutedColor, () {
                        setState(() {
                          _compareMode = true;
                          _result = null;
                          _errorMsg = null;
                        });
                      }),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          _buildInputField(
            controller: _queryController,
            hint: isFF ? '305000592' : 'banderitax',
            prefixLabel: isFF ? '#' : '@',
            keyboardType: isFF ? TextInputType.number : TextInputType.text,
            isDark: isDark,
            textColor: textColor,
            mutedColor: mutedColor,
            borderCol: borderCol,
            primaryColor: primaryColor,
          ),
          if (isFF && _compareMode) ...[
            const SizedBox(height: 10),
            _buildInputField(
              controller: _secondQueryController,
              hint: isAr ? 'معرّف اللاعب الثاني' : 'Second Player UID',
              prefixLabel: '#',
              keyboardType: TextInputType.number,
              isDark: isDark,
              textColor: textColor,
              mutedColor: mutedColor,
              borderCol: borderCol,
              primaryColor: primaryColor,
            ),
          ],
          if (isFF) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: isDark ? Colors.black26 : AppColors.lightElevated,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderCol),
              ),
              child: Row(
                children: [
                  Icon(Icons.public_rounded, size: 17, color: mutedColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedRegion,
                        isExpanded: true,
                        dropdownColor: surfaceColor,
                        icon: Icon(Icons.keyboard_arrow_down_rounded, color: mutedColor),
                        style: TextStyle(color: textColor, fontSize: 13, fontFamily: 'Cairo'),
                        items: _regions.map((r) {
                          return DropdownMenuItem<String>(
                            value: r['value'],
                            child: Text(isAr ? r['ar']! : r['en']!),
                          );
                        }).toList(),
                        onChanged: (val) => setState(() => _selectedRegion = val ?? ''),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 13),
          Container(
            height: 46,
            decoration: BoxDecoration(
              gradient: context.dynamicPrimaryGradient,
              borderRadius: BorderRadius.circular(13),
            ),
            child: ElevatedButton.icon(
              onPressed: _isLoading ? null : _runLookup,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
              ),
              icon: _isLoading
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.search_rounded, size: 19),
              label: Text(
                _isLoading
                    ? context.tr('checking_account')
                    : (_compareMode ? (isAr ? 'مقارنة الحسابين' : 'Compare Accounts') : context.tr('check_account_btn')),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5, fontFamily: 'Cairo'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _modeChip(String label, bool active, Color primaryColor, Color mutedColor, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
        decoration: BoxDecoration(
          color: active ? primaryColor : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : mutedColor,
            fontSize: 11,
            fontWeight: FontWeight.bold,
            fontFamily: 'Cairo',
          ),
        ),
      ),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String hint,
    required String prefixLabel,
    required TextInputType keyboardType,
    required bool isDark,
    required Color textColor,
    required Color mutedColor,
    required Color borderCol,
    required Color primaryColor,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.left,
      onSubmitted: (_) => _runLookup(),
      onChanged: (_) => setState(() {}),
      style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 15),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: mutedColor.withValues(alpha: 0.55), fontSize: 13.5),
        filled: true,
        fillColor: isDark ? Colors.black26 : AppColors.lightElevated,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: borderCol),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primaryColor, width: 1.7),
        ),
        prefixIcon: Container(
          width: 40,
          alignment: Alignment.center,
          child: Text(
            prefixLabel,
            style: TextStyle(
              color: mutedColor,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
        ),
        suffixIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (controller.text.isNotEmpty)
              IconButton(
                icon: Icon(Icons.close_rounded, size: 17, color: mutedColor),
                onPressed: () => setState(() => controller.clear()),
              ),
            IconButton(
              icon: Icon(Icons.content_paste_rounded, size: 18, color: primaryColor),
              tooltip: context.tr('paste'),
              onPressed: () => _pasteInto(controller),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotFoundCard(
    String msg,
    bool isDark,
    bool isAr,
    Color surfaceColor,
    Color textColor,
    Color mutedColor,
    Color borderCol,
  ) {
    final alertColor = isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: alertColor.withValues(alpha: 0.4)),
      ),
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: alertColor.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.person_off_outlined, color: alertColor, size: 24),
          ),
          const SizedBox(height: 10),
          Text(
            isAr ? 'الحساب غير موجود' : 'Account Not Found',
            style: TextStyle(
              color: textColor,
              fontWeight: FontWeight.bold,
              fontSize: 15,
              fontFamily: 'Cairo',
            ),
          ),
          const SizedBox(height: 6),
          Text(
            msg,
            textAlign: TextAlign.center,
            style: TextStyle(color: mutedColor, fontSize: 12.5, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _buildResultDossier(
    bool isDark,
    bool isAr,
    Color surfaceColor,
    Color textColor,
    Color mutedColor,
    Color borderCol,
    Color primaryColor,
  ) {
    final d = _result!;
    final ff = d['ff_full'] as Map<String, dynamic>?;
    final stats = (d['stats'] as List?)?.whereType<Map>().toList() ?? [];
    final ranks = (d['ranks'] as List?)?.whereType<Map>().toList() ?? [];
    final canCharge = widget.returnOnSelect || _findMatchingStoreGame(_selectedGame) != null;

    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderCol),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildDossierHeader(d, ff, isDark, textColor, mutedColor, borderCol, primaryColor),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildActionStrip(d, canCharge, isAr, isDark, textColor, borderCol, primaryColor),
                if (stats.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  _buildStatsGrid(stats, isDark, textColor, mutedColor, borderCol),
                ],
                if (ranks.isNotEmpty) ...[
                  _sectionDivider(borderCol),
                  _sectionTitle(isAr ? 'التصنيف والرتب التنافسية' : 'Competitive Ranks', textColor),
                  const SizedBox(height: 10),
                  _buildRanksSection(ranks, isDark, textColor, mutedColor, borderCol),
                ],
                if (ff != null) ...[
                  _sectionDivider(borderCol),
                  _sectionTitle(isAr ? 'الشخصية والمهارات' : 'Character & Skills', textColor),
                  const SizedBox(height: 10),
                  _buildCharacterSkillsSection(ff, isDark, textColor, mutedColor, borderCol),
                  _sectionDivider(borderCol),
                  _sectionTitle(isAr ? 'السكنات والأسلحة المجهّزة' : 'Equipped Skins & Weapons', textColor),
                  const SizedBox(height: 10),
                  _buildWardrobeSection(ff, isDark, textColor, mutedColor, borderCol),
                  _sectionDivider(borderCol),
                  _sectionTitle(isAr ? 'قائمة الأمنيات' : 'Wishlist', textColor),
                  const SizedBox(height: 8),
                  _buildWishlistSection(ff, isDark, textColor, mutedColor, borderCol),
                  if (_hasPassData(ff['passes'])) ...[
                    _sectionDivider(borderCol),
                    _sectionTitle(isAr ? 'سجل التصاريح المواسم' : 'Season Passes History', textColor),
                    const SizedBox(height: 10),
                    _buildPassesSection(ff['passes'] as Map<String, dynamic>, isDark, textColor, mutedColor, borderCol),
                  ],
                  _sectionDivider(borderCol),
                  _sectionTitle(isAr ? 'الإحصائيات القتالية' : 'Combat Statistics', textColor),
                  const SizedBox(height: 8),
                  _buildCombatSection(ff, isDark, textColor, mutedColor, borderCol),
                  if (_hasGuildOrPet(ff)) ...[
                    _sectionDivider(borderCol),
                    _sectionTitle(isAr ? 'الكلان والمرافق' : 'Guild & Pet', textColor),
                    const SizedBox(height: 10),
                    _buildGuildPetSection(ff, isDark, textColor, mutedColor, borderCol),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionStrip(
    Map<String, dynamic> d,
    bool canCharge,
    bool isAr,
    bool isDark,
    Color textColor,
    Color borderCol,
    Color primaryColor,
  ) {
    final profileUrl = (d['profile_url'] ?? '').toString().trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (canCharge) ...[
              Expanded(
                flex: 3,
                child: Container(
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: context.dynamicPrimaryGradient,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: ElevatedButton.icon(
                    onPressed: _useAccountForTopup,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                    ),
                    icon: const Icon(Icons.check_circle_outline_rounded, size: 17),
                    label: Text(
                      widget.returnOnSelect ? context.tr('use_id_for_topup') : context.tr('topup_this_account'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, fontFamily: 'Cairo'),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              flex: canCharge ? 2 : 1,
              child: SizedBox(
                height: 44,
                child: OutlinedButton.icon(
                  onPressed: () {
                    final id = (d['account_id'] ?? '').toString();
                    Clipboard.setData(ClipboardData(text: id));
                    AppNotifications.showSuccess(context, context.tr('player_id_copied'));
                  },
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: borderCol),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                  ),
                  icon: Icon(Icons.copy_rounded, size: 15, color: textColor),
                  label: Text(
                    isAr ? 'نسخ' : 'Copy',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: textColor, fontSize: 12.5, fontFamily: 'Cairo'),
                  ),
                ),
              ),
            ),
            if (profileUrl.isNotEmpty) ...[
              const SizedBox(width: 8),
              SizedBox(
                height: 44,
                width: 44,
                child: OutlinedButton(
                  onPressed: () async {
                    final uri = Uri.tryParse(profileUrl);
                    if (uri != null) {
                      await launchUrl(uri, mode: LaunchMode.externalApplication);
                    }
                  },
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: borderCol),
                    padding: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                  ),
                  child: Icon(Icons.open_in_new_rounded, size: 17, color: primaryColor),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 9),
        Container(
          height: 44,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
            ),
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.28),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: ElevatedButton.icon(
            onPressed: _isPreparingCard ? null : _openCollectibleCard,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              shadowColor: Colors.transparent,
              foregroundColor: const Color(0xFF0F172A),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            icon: _isPreparingCard
                ? const SizedBox(
                    width: 17,
                    height: 17,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0F172A)),
                  )
                : const Icon(Icons.style_rounded, size: 18),
            label: Text(
              _isPreparingCard
                  ? (isAr ? 'جاري تجهيز البطاقة المميزة...' : 'Preparing VIP Card...')
                  : (isAr ? 'حفظ بطاقة الحساب المميزة (صورة HD)' : 'Save Collectible VIP Card (HD)'),
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, fontFamily: 'Cairo'),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openCollectibleCard() async {
    if (_result == null || _isPreparingCard) return;
    setState(() => _isPreparingCard = true);
    bool watched = false;
    try {
      watched = await AdHelper.tryShowRewardedWithGrace(
        maxWait: const Duration(seconds: 3),
      );
    } catch (_) {}
    if (!mounted) return;
    setState(() => _isPreparingCard = false);
    await AccountShareCardDialog.show(
      context,
      gameKey: _selectedGame,
      data: _result!,
      watchedRewardedAd: watched,
    );
  }

  Widget _buildDossierHeader(
    Map<String, dynamic> d,
    Map<String, dynamic>? ff,
    bool isDark,
    Color textColor,
    Color mutedColor,
    Color borderCol,
    Color primaryColor,
  ) {
    final avatarUrl = ApiService.resolveMediaUrl(d['avatar']?.toString());
    final bannerUrl = ApiService.resolveMediaUrl(d['banner_url']?.toString());
    final pinUrl = ApiService.resolveMediaUrl(d['pin_url']?.toString());
    final hasV = ff != null && ff['has_v_badge'] == true;
    final verified = d['verified'] == true || hasV;
    final nickname = BrandMarks.cleanDisplayText((d['nickname'] ?? '-').toString());
    final region = BrandMarks.cleanDisplayText((d['region'] ?? '').toString());
    final bioRaw = (d['bio'] ?? '').toString().trim();
    final bio = (bioRaw == '-' || bioRaw == 'لا يوجد توقيع') ? '' : BrandMarks.cleanDisplayText(bioRaw);

    final hasBanner = bannerUrl.isNotEmpty;
    final headerText = (isDark || hasBanner) ? Colors.white : AppColors.royalBlue;
    final headerMuted = (isDark || hasBanner) ? Colors.white70 : AppColors.lightTextMuted;
    final chipBg = (isDark || hasBanner) ? Colors.black.withValues(alpha: 0.4) : Colors.white;
    final chipBorder = (isDark || hasBanner) ? Colors.white24 : borderCol;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0A1D42) : const Color(0xFFF1F5F9),
        border: Border(bottom: BorderSide(color: borderCol)),
        image: hasBanner
            ? DecorationImage(
                image: CachedNetworkImageProvider(
                  bannerUrl,
                  headers: const {'User-Agent': 'Mozilla/5.0'},
                ),
                fit: BoxFit.cover,
                colorFilter: ColorFilter.mode(Colors.black.withValues(alpha: 0.65), BlendMode.darken),
              )
            : null,
      ),
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF152138) : Colors.white,
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(
                        color: hasV ? AppColors.gold : primaryColor.withValues(alpha: 0.45),
                        width: 1.8,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: avatarUrl.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: avatarUrl,
                            httpHeaders: const {'User-Agent': 'Mozilla/5.0', 'Referer': 'https://www.tiktok.com/'},
                            fit: BoxFit.cover,
                            placeholder: (_, __) => Center(
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2, color: primaryColor),
                              ),
                            ),
                            errorWidget: (_, __, ___) => BrandMarks.platformLogo(_selectedGame, size: 64, radius: 13),
                          )
                        : BrandMarks.platformLogo(_selectedGame, size: 64, radius: 13),
                  ),
                  if (pinUrl.isNotEmpty)
                    Positioned(
                      bottom: -4,
                      right: -4,
                      child: Container(
                        width: 22,
                        height: 22,
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF09101D) : Colors.white,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.gold.withValues(alpha: 0.7)),
                        ),
                        child: CachedNetworkImage(
                          imageUrl: pinUrl,
                          fit: BoxFit.contain,
                          errorWidget: (_, __, ___) => const SizedBox.shrink(),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            nickname.isNotEmpty ? nickname : '-',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: headerText,
                              fontWeight: FontWeight.w800,
                              fontSize: 16.5,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ),
                        if (verified) ...[
                          const SizedBox(width: 5),
                          Icon(
                            Icons.verified_rounded,
                            size: 17,
                            color: hasV ? AppColors.gold : const Color(0xFF0EA5E9),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 5,
                      children: [
                        _headerChip((d['game_name'] ?? '').toString(), chipBg, chipBorder, headerText),
                        _headerChip('${d['account_id'] ?? '-'}', chipBg, chipBorder, headerText),
                        if (region.isNotEmpty) _headerChip(region, chipBg, chipBorder, headerText),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (bio.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: (isDark || hasBanner) ? Colors.black.withValues(alpha: 0.28) : Colors.white,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: chipBorder),
              ),
              child: Text(
                bio,
                style: TextStyle(color: headerMuted, fontSize: 12),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _headerChip(String text, Color bg, Color border, Color txtColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: border),
      ),
      child: Text(
        text,
        style: TextStyle(color: txtColor, fontSize: 10.5, fontWeight: FontWeight.w600),
      ),
    );
  }

  ({IconData icon, Color color}) _statMeta(String label) {
    final l = label.toLowerCase();
    if (l.contains('مستوى') || l.contains('level')) {
      return (icon: Icons.military_tech_rounded, color: const Color(0xFFF59E0B));
    }
    if (l.contains('إعجاب') || l.contains('like')) {
      return (icon: Icons.favorite_rounded, color: const Color(0xFFF43F5E));
    }
    if (l.contains('سمعة') || l.contains('honor')) {
      return (icon: Icons.verified_user_rounded, color: const Color(0xFF10B981));
    }
    if (l.contains('جيل') || l.contains('era')) {
      return (icon: Icons.auto_awesome_rounded, color: const Color(0xFFA855F7));
    }
    if (l.contains('تاريخ') || l.contains('إنشاء') || l.contains('created')) {
      return (icon: Icons.calendar_month_rounded, color: const Color(0xFF38BDF8));
    }
    if (l.contains('عمر') || l.contains('age')) {
      return (icon: Icons.hourglass_bottom_rounded, color: const Color(0xFFEC4899));
    }
    if (l.contains('آخر') || l.contains('دخول') || l.contains('login')) {
      return (icon: Icons.access_time_filled_rounded, color: const Color(0xFF0EA5E9));
    }
    if (l.contains('ماس') || l.contains('diamond') || l.contains('إنفاق')) {
      return (icon: Icons.diamond_rounded, color: const Color(0xFF06B6D4));
    }
    if (l.contains('مصدر') || l.contains('source')) {
      return (icon: Icons.cloud_done_rounded, color: const Color(0xFF22C55E));
    }
    if (l.contains('متابع') || l.contains('follower')) {
      return (icon: Icons.groups_rounded, color: const Color(0xFF38BDF8));
    }
    if (l.contains('يتابع') || l.contains('following')) {
      return (icon: Icons.person_add_alt_1_rounded, color: const Color(0xFFA855F7));
    }
    if (l.contains('فيديو') || l.contains('video')) {
      return (icon: Icons.play_circle_fill_rounded, color: const Color(0xFFF43F5E));
    }
    if (l.contains('دول') || l.contains('country') || l.contains('منطق') || l.contains('لغ')) {
      return (icon: Icons.public_rounded, color: const Color(0xFF10B981));
    }
    return (icon: Icons.analytics_rounded, color: AppColors.gold);
  }

  Widget _buildStatsGrid(List<Map> stats, bool isDark, Color textColor, Color mutedColor, Color borderCol) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: stats.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 9,
        crossAxisSpacing: 9,
        childAspectRatio: 2.05,
      ),
      itemBuilder: (ctx, i) {
        final item = stats[i];
        final label = (item['label'] ?? '').toString();
        final value = BrandMarks.cleanDisplayText((item['value'] ?? '-').toString());
        final meta = _statMeta(label);
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkBg.withValues(alpha: 0.72) : AppColors.lightElevated,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: meta.color.withValues(alpha: isDark ? 0.25 : 0.18)),
          ),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: meta.color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(meta.icon, color: meta.color, size: 17),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: mutedColor, fontSize: 9.8, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: textColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 11.3,
                        height: 1.15,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRanksSection(List<Map> ranks, bool isDark, Color textColor, Color mutedColor, Color borderCol) {
    return Column(
      children: ranks.map((rk) {
        final img = ApiService.resolveMediaUrl(rk['badge_img']?.toString());
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkBg.withValues(alpha: 0.65) : AppColors.lightElevated,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderCol),
          ),
          child: Row(
            children: [
              if (img.isNotEmpty)
                CachedNetworkImage(
                  imageUrl: img,
                  width: 42,
                  height: 42,
                  fit: BoxFit.contain,
                  errorWidget: (_, __, ___) => const Icon(Icons.workspace_premium_outlined, color: AppColors.gold, size: 30),
                )
              else
                const Icon(Icons.workspace_premium_outlined, color: AppColors.gold, size: 30),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text((rk['mode'] ?? '').toString(), style: TextStyle(color: mutedColor, fontSize: 10.5)),
                    Text(
                      (rk['title'] ?? '-').toString(),
                      style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 13.5, fontFamily: 'Cairo'),
                    ),
                    Text(
                      '${rk['points'] ?? ''}${(rk['max_rank'] != null && rk['max_rank'] != '-') ? ' • أعلى رتبة: ${rk['max_rank']}' : ''}',
                      style: const TextStyle(color: AppColors.gold, fontSize: 11.5, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildCharacterSkillsSection(Map<String, dynamic> ff, bool isDark, Color textColor, Color mutedColor, Color borderCol) {
    final skills = (ff['skills'] as List?)?.whereType<Map>().toList() ?? [];
    final charObj = ff['character'] is Map ? ff['character'] as Map : const {};
    final charImg = ApiService.resolveMediaUrl((charObj['char_full_img'] ?? ff['char_full_img'])?.toString());
    final activeSk = skills.cast<Map?>().firstWhere(
          (s) => s?['is_active'] == true || s?['type'] == 'active',
          orElse: () => null,
        );
    final charName = (activeSk?['character'] ?? 'الشخصية المقاتلة').toString();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkBg.withValues(alpha: 0.65) : AppColors.lightElevated,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: borderCol),
          ),
          child: Row(
            children: [
              if (charImg.isNotEmpty)
                CachedNetworkImage(
                  imageUrl: charImg,
                  width: 54,
                  height: 64,
                  fit: BoxFit.contain,
                  errorWidget: (_, __, ___) => const Icon(Icons.person_outline_rounded, color: AppColors.gold, size: 36),
                )
              else
                const Icon(Icons.person_outline_rounded, color: AppColors.gold, size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(charName, style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 13.5)),
                    if ((ff['avatar_id'] ?? '').toString().isNotEmpty && ff['avatar_id'].toString() != '0')
                      Text('#${ff['avatar_id']}', style: TextStyle(color: mutedColor, fontSize: 11)),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (skills.isNotEmpty) ...[
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: skills.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2.0,
            ),
            itemBuilder: (_, i) {
              final sk = skills[i];
              final isAct = sk['is_active'] == true || sk['type'] == 'active';
              return Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: isAct ? AppColors.gold.withValues(alpha: 0.1) : (isDark ? AppColors.darkBg.withValues(alpha: 0.65) : AppColors.lightElevated),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: isAct ? AppColors.gold.withValues(alpha: 0.45) : borderCol),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      children: [
                        Icon(
                          isAct ? Icons.bolt_rounded : Icons.shield_outlined,
                          size: 12,
                          color: isAct ? AppColors.gold : const Color(0xFF3B82F6),
                        ),
                        const SizedBox(width: 3),
                        Text(
                          isAct ? 'فعّالة' : 'مساندة',
                          style: TextStyle(
                            color: isAct ? AppColors.gold : const Color(0xFF3B82F6),
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      (sk['name'] ?? '-').toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: textColor, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                    if ((sk['character'] ?? '').toString().isNotEmpty)
                      Text(
                        sk['character'].toString(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: mutedColor, fontSize: 10),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ],
    );
  }

  Widget _buildWardrobeSection(Map<String, dynamic> ff, bool isDark, Color textColor, Color mutedColor, Color borderCol) {
    final clothes = (ff['clothes'] as List?)?.whereType<Map>().toList() ?? [];
    final weapons = (ff['weapons'] as List?)?.whereType<Map>().toList() ?? [];
    final items = <Map<String, String>>[];

    for (final slot in _standardSlots) {
      final found = clothes.cast<Map?>().firstWhere((c) => c?['slot_key'] == slot['key'], orElse: () => null);
      items.add({
        'slot': slot['title']!,
        'img': found != null ? ApiService.resolveMediaUrl(found['image_url']?.toString()) : '',
        'title': found != null ? 'سكن مجهّز' : 'افتراضي',
        'sub': found != null ? '#${found['item_id'] ?? ''}' : '-',
      });
    }
    for (final extra in clothes) {
      if (_standardSlots.any((s) => s['key'] == extra['slot_key'])) continue;
      items.add({
        'slot': (extra['slot'] ?? 'إكسسوار').toString(),
        'img': ApiService.resolveMediaUrl(extra['image_url']?.toString()),
        'title': 'سكن إضافي',
        'sub': '#${extra['item_id'] ?? ''}',
      });
    }
    final bpImg = ApiService.resolveMediaUrl(ff['backpack_img']?.toString());
    if (bpImg.isNotEmpty) {
      items.add({
        'slot': 'حقيبة الظهر',
        'img': bpImg,
        'title': 'حقيبة مجهّزة',
        'sub': '#${ff['backpack_id'] ?? ''}',
      });
    }
    for (var i = 0; i < weapons.length; i++) {
      items.add({
        'slot': 'سلاح ${i + 1}',
        'img': ApiService.resolveMediaUrl(weapons[i]['image_url']?.toString()),
        'title': 'سكن سلاح',
        'sub': '#${weapons[i]['id'] ?? ''}',
      });
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 0.78,
      ),
      itemBuilder: (_, i) {
        final it = items[i];
        return _visualItemTile(
          slot: it['slot']!,
          imgUrl: it['img']!,
          title: it['title']!,
          sub: it['sub']!,
          isDark: isDark,
          textColor: textColor,
          mutedColor: mutedColor,
          borderCol: borderCol,
        );
      },
    );
  }

  String _wishCategory(String cat) {
    final c = cat.toLowerCase();
    if (c.contains('سلاح')) return 'weapon';
    if (c.contains('قميص') || c.contains('سترة') || c.contains('بنطال') || c.contains('سروال') || c.contains('رأس') || c.contains('شعر') || c.contains('ملابس') || c.contains('حذاء') || c.contains('قناع')) {
      return 'clothing';
    }
    if (c.contains('رقصة') || c.contains('حركة')) return 'emote';
    return 'other';
  }

  Widget _buildWishlistSection(Map<String, dynamic> ff, bool isDark, Color textColor, Color mutedColor, Color borderCol) {
    final allWish = (ff['wishlist'] as List?)?.whereType<Map>().toList() ?? [];
    final filtered = _wishFilter == 'all'
        ? allWish
        : allWish.where((w) => _wishCategory((w['category'] ?? '').toString()) == _wishFilter).toList();
    const tabs = [
      {'k': 'all', 'l': 'الكل'},
      {'k': 'weapon', 'l': 'الأسلحة'},
      {'k': 'clothing', 'l': 'الملابس'},
      {'k': 'emote', 'l': 'الرقصات'},
      {'k': 'other', 'l': 'أخرى'},
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: tabs.map((t) {
              final active = _wishFilter == t['k'];
              return Padding(
                padding: const EdgeInsetsDirectional.only(end: 6),
                child: ChoiceChip(
                  label: Text(t['l']!, style: TextStyle(fontSize: 11, color: active ? Colors.white : textColor)),
                  selected: active,
                  selectedColor: AppColors.gold,
                  backgroundColor: isDark ? AppColors.darkBg : AppColors.lightElevated,
                  onSelected: (_) => setState(() => _wishFilter = t['k']!),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 8),
        if (filtered.isEmpty)
          Text('لا توجد عناصر في قائمة الأمنيات ضمن هذا التصنيف.', style: TextStyle(color: mutedColor, fontSize: 12))
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: filtered.length > 24 ? 24 : filtered.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 0.78,
            ),
            itemBuilder: (_, i) {
              final w = filtered[i];
              return _visualItemTile(
                slot: (w['category'] ?? 'عنصر').toString(),
                imgUrl: ApiService.resolveMediaUrl(w['image_url']?.toString()),
                title: (w['release_date'] ?? 'أمنية مفضّلة').toString(),
                sub: (w['item_id'] ?? '').toString().isNotEmpty ? '#${w['item_id']}' : '',
                isDark: isDark,
                textColor: textColor,
                mutedColor: mutedColor,
                borderCol: borderCol,
              );
            },
          ),
      ],
    );
  }

  Widget _visualItemTile({
    required String slot,
    required String imgUrl,
    required String title,
    required String sub,
    required bool isDark,
    required Color textColor,
    required Color mutedColor,
    required Color borderCol,
  }) {
    return Container(
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkBg.withValues(alpha: 0.7) : AppColors.lightElevated,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: imgUrl.isNotEmpty ? const Color(0xFF3B82F6).withValues(alpha: 0.3) : borderCol),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFF2563EB).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              slot,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isDark ? const Color(0xFF93C5FD) : AppColors.royalBlue,
                fontSize: 9,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 5),
          Expanded(
            child: imgUrl.isNotEmpty
                ? CachedNetworkImage(
                    imageUrl: imgUrl,
                    fit: BoxFit.contain,
                    errorWidget: (_, __, ___) => Icon(Icons.layers_outlined, color: mutedColor, size: 24),
                  )
                : Icon(Icons.checkroom_outlined, color: mutedColor.withValues(alpha: 0.45), size: 24),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(color: textColor, fontSize: 10, fontWeight: FontWeight.bold),
          ),
          if (sub.isNotEmpty)
            Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: mutedColor, fontSize: 9)),
        ],
      ),
    );
  }

  bool _hasPassData(dynamic rawPasses) {
    if (rawPasses is! Map) return false;
    final bp = rawPasses['booyah_passes'];
    final ep = rawPasses['elite_passes'];
    return (bp is List && bp.isNotEmpty) || (ep is List && ep.isNotEmpty) || (rawPasses['badge_cnt'] != null);
  }

  Widget _buildPassesSection(Map<String, dynamic> passes, bool isDark, Color textColor, Color mutedColor, Color borderCol) {
    final bp = (passes['booyah_passes'] as List?)?.whereType<Map>().toList() ?? [];
    final ep = (passes['elite_passes'] as List?)?.whereType<Map>().toList() ?? [];
    final allPasses = [
      ...bp.map((p) => {'label': 'BP S${p['season']}', 'owned': p['owned'] == true, 'cnt': p['badge_cnt'] ?? 0}),
      ...ep.map((p) => {'label': 'EP S${p['season']}', 'owned': p['owned'] == true, 'cnt': p['badge_cnt'] ?? 0}),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _miniSummaryBox('شارات الموسم', '${passes['badge_cnt'] ?? 0}', isDark, textColor, mutedColor, borderCol),
            const SizedBox(width: 6),
            _miniSummaryBox('المواسم المفعّلة', '${passes['total_owned'] ?? 0}', isDark, AppColors.gold, mutedColor, borderCol),
            const SizedBox(width: 6),
            _miniSummaryBox('التفعيل', '${passes['activation_rate'] ?? 0}%', isDark, textColor, mutedColor, borderCol),
          ],
        ),
        if (allPasses.isNotEmpty) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 66,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: allPasses.length,
              separatorBuilder: (_, __) => const SizedBox(width: 7),
              itemBuilder: (_, i) {
                final item = allPasses[i];
                final owned = item['owned'] == true;
                return Container(
                  width: 72,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: owned ? AppColors.gold.withValues(alpha: 0.14) : (isDark ? AppColors.darkBg : AppColors.lightElevated),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: owned ? AppColors.gold.withValues(alpha: 0.5) : borderCol),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        item['label'].toString(),
                        style: TextStyle(color: owned ? AppColors.gold : mutedColor, fontWeight: FontWeight.bold, fontSize: 11),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            owned ? Icons.workspace_premium_outlined : Icons.lock_outline_rounded,
                            size: 12,
                            color: owned ? AppColors.gold : mutedColor,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            '${item['cnt']}',
                            style: TextStyle(color: owned ? textColor : mutedColor, fontSize: 11),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _miniSummaryBox(String label, String val, bool isDark, Color valColor, Color mutedColor, Color borderCol) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkBg : AppColors.lightElevated,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: borderCol),
        ),
        child: Column(
          children: [
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: mutedColor, fontSize: 10)),
            const SizedBox(height: 2),
            Text(val, style: TextStyle(color: valColor, fontWeight: FontWeight.bold, fontSize: 13)),
          ],
        ),
      ),
    );
  }

  Widget _buildCombatSection(Map<String, dynamic> ff, bool isDark, Color textColor, Color mutedColor, Color borderCol) {
    const modes = [
      {'k': 'squad', 'l': 'سكواد'},
      {'k': 'duo', 'l': 'دو'},
      {'k': 'solo', 'l': 'سولو'},
      {'k': 'cs', 'l': 'كلاش سكواد'},
    ];
    final br = ff['combat_br'] is Map ? ff['combat_br'] as Map : const {};
    final cs = ff['combat_cs'] is Map ? ff['combat_cs'] as Map : const {};

    List<Map<String, String>> rows = [];
    if (_combatTab == 'cs') {
      if (cs['has_stats'] == true) {
        rows = [
          {'label': 'معدل القتل K/D', 'value': '${cs['kd'] ?? '0.0'}'},
          {'label': 'نسبة الفوز', 'value': '${cs['win_rate'] ?? 0}%'},
          {'label': 'أفضل لاعب (MVP)', 'value': '${cs['mvp'] ?? 0}'},
          {'label': 'المباريات', 'value': '${cs['games'] ?? 0}'},
          {'label': 'الانتصارات', 'value': '${cs['wins'] ?? 0}'},
          {'label': 'القتلات', 'value': '${cs['kills'] ?? 0}'},
        ];
      }
    } else {
      final m = br[_combatTab];
      if (m is Map && ((m['games'] ?? 0) != 0 || (m['kills'] ?? 0) != 0 || (m['wins'] ?? 0) != 0)) {
        rows = [
          {'label': 'معدل القتل K/D', 'value': '${m['kd'] ?? '0.0'}'},
          {'label': 'نسبة الفوز', 'value': '${m['win_rate'] ?? 0}%'},
          {'label': 'نسبة الهيدشوت', 'value': '${m['headshot_rate'] ?? 0}%'},
          {'label': 'المباريات', 'value': '${m['games'] ?? 0}'},
          {'label': 'الانتصارات', 'value': '${m['wins'] ?? 0}'},
          {'label': 'القتلات', 'value': '${m['kills'] ?? 0}'},
        ];
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: modes.map((m) {
              final active = _combatTab == m['k'];
              return Padding(
                padding: const EdgeInsetsDirectional.only(end: 6),
                child: ChoiceChip(
                  label: Text(m['l']!, style: TextStyle(fontSize: 11, color: active ? Colors.white : textColor)),
                  selected: active,
                  selectedColor: context.dynamicPrimary,
                  backgroundColor: isDark ? AppColors.darkBg : AppColors.lightElevated,
                  onSelected: (_) => setState(() => _combatTab = m['k']!),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 8),
        if (rows.isEmpty)
          Text('لا توجد إحصائيات مسجّلة في هذا النمط حالياً.', style: TextStyle(color: mutedColor, fontSize: 12))
        else
          _buildStatsGrid(rows, isDark, textColor, mutedColor, borderCol),
      ],
    );
  }

  bool _hasGuildOrPet(Map<String, dynamic> ff) {
    final g = ff['guild'];
    final p = ff['pet'];
    return (g is Map && (g['name'] ?? '').toString().isNotEmpty) || (p is Map && (p['name'] ?? '').toString().isNotEmpty);
  }

  Widget _buildGuildPetSection(Map<String, dynamic> ff, bool isDark, Color textColor, Color mutedColor, Color borderCol) {
    final g = ff['guild'] is Map ? ff['guild'] as Map : const {};
    final p = ff['pet'] is Map ? ff['pet'] as Map : const {};
    final cards = <Widget>[];
    final guildName = BrandMarks.cleanDisplayText((g['name'] ?? '').toString());
    if (guildName.isNotEmpty) {
      cards.add(
        Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkBg : AppColors.lightElevated,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderCol),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.gold.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(Icons.groups_outlined, color: AppColors.gold, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('الكلان: $guildName', style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 13)),
                    Text('المستوى: ${g['level'] ?? '-'} • الأعضاء: ${g['members'] ?? '-'}', style: TextStyle(color: mutedColor, fontSize: 11)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    if ((p['name'] ?? '').toString().isNotEmpty) {
      final hasPet = p['has_pet'] == true;
      cards.add(
        Container(
          margin: EdgeInsets.only(top: cards.isNotEmpty ? 8 : 0),
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkBg : AppColors.lightElevated,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderCol),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFF3B82F6).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(Icons.pets_outlined, color: Color(0xFF3B82F6), size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(hasPet ? '${p['name']}' : 'بدون مرافق', style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 13)),
                    if (hasPet)
                      Text('المستوى: ${p['level'] ?? '-'} • الخبرة: ${p['exp'] ?? '-'}', style: TextStyle(color: mutedColor, fontSize: 11)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Column(children: cards);
  }

  Widget _buildCompareDossier(
    bool isDark,
    bool isAr,
    Color surfaceColor,
    Color textColor,
    Color mutedColor,
    Color borderCol,
    Color primaryColor,
  ) {
    final p1 = _compareResult!['p1'] as Map<String, dynamic>;
    final p2 = _compareResult!['p2'] as Map<String, dynamic>;
    final verdict = _compareResult!['ai_verdict'] as Map<String, dynamic>?;

    Widget playerCol(Map<String, dynamic> p) {
      final nick = BrandMarks.cleanDisplayText((p['nickname'] ?? '-').toString());
      return Expanded(
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkBg : AppColors.lightElevated,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: borderCol),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(nick.isNotEmpty ? nick : '-', style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 13.5)),
              Text('${p['uid'] ?? ''} • ${p['region'] ?? ''}', style: TextStyle(color: mutedColor, fontSize: 10)),
              const Divider(height: 14),
              Text('المستوى: ${p['level'] ?? '-'}', style: TextStyle(color: textColor, fontSize: 12)),
              Text('الإعجابات: ${p['likes'] ?? 0}', style: TextStyle(color: textColor, fontSize: 12)),
              Text('BR: ${p['br_rank_title'] ?? '-'}', style: const TextStyle(color: AppColors.gold, fontSize: 11, fontWeight: FontWeight.bold)),
              Text('CS: ${p['cs_rank_title'] ?? '-'}', style: TextStyle(color: primaryColor, fontSize: 11, fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderCol),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            isAr ? 'مقارنة الحسابين (1 ضد 1)' : '1v1 Comparison',
            style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 14.5, fontFamily: 'Cairo'),
          ),
          const SizedBox(height: 10),
          Row(children: [playerCol(p1), const SizedBox(width: 8), playerCol(p2)]),
          if (verdict != null && (verdict['verdict_roast'] ?? '').toString().isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: primaryColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: primaryColor.withValues(alpha: 0.35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('التفوق الإحصائي: ${verdict['winner_name'] ?? ''}', style: TextStyle(color: primaryColor, fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 4),
                  Text(verdict['verdict_roast'].toString(), style: TextStyle(color: textColor, fontSize: 12)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sectionDivider(Color borderCol) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Divider(color: borderCol, height: 1),
      );

  Widget _sectionTitle(String title, Color textColor) => Row(
        children: [
          Container(
            width: 3.5,
            height: 15,
            decoration: BoxDecoration(color: AppColors.gold, borderRadius: BorderRadius.circular(4)),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 13.5, fontFamily: 'Cairo'),
          ),
        ],
      );
}
