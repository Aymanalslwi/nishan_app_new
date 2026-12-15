import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_translations.dart';
import '../models/game.dart';
import '../providers/locale_provider.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';
import '../utils/app_theme.dart';
import '../utils/notifications.dart';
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
  String? _errorMsg;
  Map<String, dynamic>? _result;
  Map<String, dynamic>? _compareResult;

  String _wishFilter = 'all';
  String _combatTab = 'squad';

  static const List<Map<String, String>> _regions = [
    {'value': '', 'ar': 'السيرفر: تلقائي ذكي (Auto)', 'en': 'Server: Auto Detect'},
    {'value': 'me', 'ar': 'الشرق الأوسط (ME)', 'en': 'Middle East (ME)'},
    {'value': 'eu', 'ar': 'أوروبا (Europe)', 'en': 'Europe (EU)'},
    {'value': 'ind', 'ar': 'الهند (IND)', 'en': 'India (IND)'},
    {'value': 'sg', 'ar': 'سنغافورة (SG)', 'en': 'Singapore (SG)'},
    {'value': 'br', 'ar': 'البرازيل (BR)', 'en': 'Brazil (BR)'},
    {'value': 'us', 'ar': 'أمريكا الشمالية (US)', 'en': 'North America (US)'},
    {'value': 'bd', 'ar': 'بنغلاديش (BD)', 'en': 'Bangladesh (BD)'},
    {'value': 'pk', 'ar': 'باكستان (PK)', 'en': 'Pakistan (PK)'},
  ];

  static const List<Map<String, String>> _standardSlots = [
    {'key': 'head', 'title': 'الرأس / الشعر', 'emoji': '🧢'},
    {'key': 'mask', 'title': 'القناع / الوجه', 'emoji': '🎭'},
    {'key': 'top', 'title': 'القميص / السترة', 'emoji': '👕'},
    {'key': 'bottom', 'title': 'السروال', 'emoji': '👖'},
    {'key': 'shoes', 'title': 'الحذاء', 'emoji': '👟'},
  ];

  @override
  void initState() {
    super.initState();
    _selectedGame = widget.initialGame == 'tiktok' ? 'tiktok' : 'free_fire';
    _selectedRegion = widget.initialRegion;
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
    final q1 = _queryController.text.trim();
    if (q1.isEmpty) {
      setState(() {
        _errorMsg = _selectedGame == 'tiktok'
            ? 'يرجى إدخال اسم مستخدم تيك توك أولاً.'
            : 'يرجى إدخال معرّف لاعب فري فاير أولاً.';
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

    if (_selectedGame == 'free_fire' && _compareMode) {
      final q2 = _secondQueryController.text.trim();
      if (q2.isEmpty) {
        setState(() {
          _isLoading = false;
          _errorMsg = 'يرجى إدخال معرّف اللاعب الثاني للمقارنة.';
        });
        return;
      }
      final resp = await ApiService.compareFreeFireAccounts(
        id1: q1,
        id2: q2,
        region: _selectedRegion,
      );
      if (!mounted) return;
      final p1 = resp['p1'] as Map<String, dynamic>?;
      final p2 = resp['p2'] as Map<String, dynamic>?;
      if (p1 == null || p2 == null || p1['status'] != 'success' || p2['status'] != 'success') {
        setState(() {
          _isLoading = false;
          _errorMsg = (p1?['message'] ?? p2?['message'] ?? resp['message'] ?? 'تعذر العثور على أحد الحسابين.').toString();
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
      query: q1,
      region: _selectedGame == 'free_fire' ? _selectedRegion : '',
    );
    if (!mounted) return;
    if (resp['status'] != 'success') {
      setState(() {
        _isLoading = false;
        _errorMsg = (resp['message'] ?? 'تعذر العثور على الحساب.').toString();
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
                  fontSize: 18,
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
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildGameSelectorRow(isDark, isAr, surfaceColor, textColor, mutedColor, borderCol, primaryColor),
                  const SizedBox(height: 14),
                  _buildSearchConsole(isDark, isAr, surfaceColor, textColor, mutedColor, borderCol, primaryColor),
                  if (_errorMsg != null) ...[
                    const SizedBox(height: 14),
                    _buildErrorBanner(_errorMsg!),
                  ],
                  if (_result != null) ...[
                    const SizedBox(height: 18),
                    _buildResultDossier(isDark, isAr, surfaceColor, textColor, mutedColor, borderCol, primaryColor),
                  ],
                  if (_compareResult != null) ...[
                    const SizedBox(height: 18),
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

  Widget _buildGameSelectorRow(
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
        'sub': isAr ? 'السكنات + الأمنيات + الرتب' : 'Skins, Wishlist & Ranks',
        'icon': Icons.local_fire_department_rounded,
        'accent': const Color(0xFFF59E0B),
      },
      {
        'key': 'tiktok',
        'title': isAr ? 'تيك توك' : 'TikTok',
        'sub': isAr ? 'الدولة + المتابعين + الصورة' : 'Country, Followers & Avatar',
        'icon': Icons.music_note_rounded,
        'accent': const Color(0xFF3B82F6),
      },
    ];

    return Row(
      children: items.map((item) {
        final key = item['key'] as String;
        final isSelected = _selectedGame == key;
        final accent = item['accent'] as Color;
        return Expanded(
          child: Padding(
            padding: EdgeInsetsDirectional.only(
              end: key == 'free_fire' ? 5 : 0,
              start: key == 'tiktok' ? 5 : 0,
            ),
            child: InkWell(
              onTap: () => _switchGame(key),
              borderRadius: BorderRadius.circular(16),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isSelected
                      ? accent.withValues(alpha: isDark ? 0.16 : 0.1)
                      : surfaceColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isSelected ? accent : borderCol,
                    width: isSelected ? 1.8 : 1.0,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(item['icon'] as IconData, color: accent, size: 22),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item['title'] as String,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: textColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              fontFamily: 'Cairo',
                            ),
                          ),
                          Text(
                            item['sub'] as String,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: mutedColor, fontSize: 10),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(20),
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
                      ? (isAr ? 'أدخل معرّف اللاعب (UID)' : 'Enter Player UID')
                      : (isAr ? 'أدخل اسم مستخدم تيك توك (@username)' : 'Enter TikTok Username'),
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
              if (isFF)
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.black26 : AppColors.lightElevated,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: borderCol),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _modeChip(isAr ? 'فحص' : 'Single', !_compareMode, primaryColor, textColor, mutedColor, () {
                        setState(() {
                          _compareMode = false;
                          _compareResult = null;
                          _errorMsg = null;
                        });
                      }),
                      _modeChip(isAr ? 'مقارنة' : '1v1', _compareMode, primaryColor, textColor, mutedColor, () {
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
          const SizedBox(height: 12),
          _buildInputField(
            controller: _queryController,
            hint: isFF ? (isAr ? 'مثال: 305000592' : 'e.g. 305000592') : (isAr ? 'مثال: banderitax' : 'e.g. banderitax'),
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
              hint: isAr ? 'معرّف اللاعب الثاني (UID 2)...' : 'Second Player UID...',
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
          const SizedBox(height: 14),
          Container(
            height: 48,
            decoration: BoxDecoration(
              gradient: context.dynamicPrimaryGradient,
              borderRadius: BorderRadius.circular(14),
            ),
            child: ElevatedButton.icon(
              onPressed: _isLoading ? null : _runLookup,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              icon: _isLoading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.search_rounded, size: 20),
              label: Text(
                _isLoading
                    ? context.tr('checking_account')
                    : (_compareMode ? (isAr ? 'مقارنة الحسابين الآن' : 'Compare Accounts') : context.tr('check_account_btn')),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, fontFamily: 'Cairo'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _modeChip(String label, bool active, Color primaryColor, Color textColor, Color mutedColor, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? primaryColor : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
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
      onSubmitted: (_) => _runLookup(),
      onChanged: (_) => setState(() {}),
      style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 15),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: mutedColor.withValues(alpha: 0.6), fontSize: 13),
        filled: true,
        fillColor: isDark ? Colors.black26 : AppColors.lightElevated,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: borderCol),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primaryColor, width: 1.8),
        ),
        suffixIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (controller.text.isNotEmpty)
              IconButton(
                icon: Icon(Icons.clear_rounded, size: 18, color: mutedColor),
                onPressed: () => setState(() => controller.clear()),
              ),
            IconButton(
              icon: Icon(Icons.content_paste_rounded, size: 18, color: primaryColor),
              onPressed: () => _pasteInto(controller),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorBanner(String msg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.red.shade400.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, color: Colors.red.shade300, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              msg,
              style: TextStyle(
                color: Colors.red.shade200,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                fontFamily: 'Cairo',
              ),
            ),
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
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderCol),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildDossierHeader(d, ff, isDark, textColor, mutedColor),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (canCharge) ...[
                  SizedBox(
                    height: 46,
                    child: ElevatedButton.icon(
                      onPressed: _useAccountForTopup,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF10B981),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.flash_on_rounded, size: 20),
                      label: Text(
                        widget.returnOnSelect ? context.tr('use_id_for_topup') : context.tr('topup_this_account'),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, fontFamily: 'Cairo'),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          final id = (d['account_id'] ?? '').toString();
                          Clipboard.setData(ClipboardData(text: id));
                          AppNotifications.showSuccess(context, context.tr('player_id_copied'));
                        },
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: borderCol),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: Icon(Icons.copy_rounded, size: 16, color: textColor),
                        label: Text(context.tr('copy_player_id'), style: TextStyle(color: textColor, fontSize: 12)),
                      ),
                    ),
                    if ((d['profile_url'] ?? '').toString().isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final uri = Uri.tryParse(d['profile_url'].toString());
                            if (uri != null) {
                              await launchUrl(uri, mode: LaunchMode.externalApplication);
                            }
                          },
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: borderCol),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: Icon(Icons.open_in_new_rounded, size: 16, color: primaryColor),
                          label: Text(
                            isAr ? 'الملف العام' : 'Public Profile',
                            style: TextStyle(color: primaryColor, fontSize: 12),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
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
                  _sectionTitle(isAr ? 'الشخصية المقاتلة والمهارات' : 'Character & Skills', textColor),
                  const SizedBox(height: 10),
                  _buildCharacterSkillsSection(ff, isDark, textColor, mutedColor, borderCol),
                  _sectionDivider(borderCol),
                  _sectionTitle(isAr ? 'خزانة السكنات والأسلحة' : 'Wardrobe Skins & Weapons', textColor),
                  const SizedBox(height: 10),
                  _buildWardrobeSection(ff, isDark, textColor, mutedColor, borderCol),
                  _sectionDivider(borderCol),
                  _sectionTitle(isAr ? 'قائمة الأمنيات' : 'Wishlist', textColor),
                  const SizedBox(height: 8),
                  _buildWishlistSection(ff, isDark, textColor, mutedColor, borderCol),
                  if (_hasPassData(ff['passes'])) ...[
                    _sectionDivider(borderCol),
                    _sectionTitle(isAr ? 'سجل البويا والفاير باس' : 'Booyah & Elite Passes', textColor),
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

  Widget _buildDossierHeader(
    Map<String, dynamic> d,
    Map<String, dynamic>? ff,
    bool isDark,
    Color textColor,
    Color mutedColor,
  ) {
    final avatarUrl = ApiService.resolveMediaUrl(d['avatar']?.toString());
    final bannerUrl = ApiService.resolveMediaUrl(d['banner_url']?.toString());
    final pinUrl = ApiService.resolveMediaUrl(d['pin_url']?.toString());
    final hasV = ff != null && ff['has_v_badge'] == true;
    final verified = d['verified'] == true || hasV;
    final region = (d['region'] ?? '').toString().trim();
    final bio = (d['bio'] ?? '').toString().trim();

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF13213D), Color(0xFF0A1428)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        image: bannerUrl.isNotEmpty
            ? DecorationImage(
                image: CachedNetworkImageProvider(bannerUrl),
                fit: BoxFit.cover,
                colorFilter: ColorFilter.mode(Colors.black.withValues(alpha: 0.65), BlendMode.darken),
              )
            : null,
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: const Color(0xFF152138),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.gold.withValues(alpha: 0.6), width: 2),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: avatarUrl.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: avatarUrl,
                            fit: BoxFit.cover,
                            errorWidget: (_, __, ___) => const Icon(Icons.person_rounded, color: Colors.white70, size: 34),
                          )
                        : const Icon(Icons.person_rounded, color: Colors.white70, size: 34),
                  ),
                  if (pinUrl.isNotEmpty)
                    Positioned(
                      bottom: -4,
                      right: -4,
                      child: Container(
                        width: 24,
                        height: 24,
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF09101D),
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(color: AppColors.gold.withValues(alpha: 0.6)),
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
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            (d['nickname'] ?? '-').toString(),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 18,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ),
                        if (verified) ...[
                          const SizedBox(width: 6),
                          Icon(
                            Icons.verified_rounded,
                            size: 18,
                            color: hasV ? AppColors.gold : const Color(0xFF38BDF8),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 5,
                      children: [
                        _headerChip((d['game_name'] ?? '').toString()),
                        _headerChip('${d['account_id'] ?? '-'}'),
                        if (region.isNotEmpty) _headerChip(region),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (bio.isNotEmpty && bio != '-') ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(8),
                border: const Border(
                  right: BorderSide(color: AppColors.gold, width: 3),
                ),
              ),
              child: Text(
                bio,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _headerChip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: Colors.white24),
      ),
      child: Text(
        text,
        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _buildStatsGrid(List<Map> stats, bool isDark, Color textColor, Color mutedColor, Color borderCol) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: stats.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 2.35,
      ),
      itemBuilder: (ctx, i) {
        final item = stats[i];
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkBg.withValues(alpha: 0.7) : AppColors.lightElevated,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderCol),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                (item['label'] ?? '').toString(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: mutedColor, fontSize: 10),
              ),
              const SizedBox(height: 2),
              Text(
                (item['value'] ?? '-').toString(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: textColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  fontFamily: 'Cairo',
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
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkBg.withValues(alpha: 0.7) : AppColors.lightElevated,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderCol),
          ),
          child: Row(
            children: [
              if (img.isNotEmpty)
                CachedNetworkImage(
                  imageUrl: img,
                  width: 44,
                  height: 44,
                  fit: BoxFit.contain,
                  errorWidget: (_, __, ___) => const Icon(Icons.emoji_events_rounded, color: AppColors.gold, size: 32),
                )
              else
                const Icon(Icons.emoji_events_rounded, color: AppColors.gold, size: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text((rk['mode'] ?? '').toString(), style: TextStyle(color: mutedColor, fontSize: 11)),
                    Text(
                      (rk['title'] ?? '-').toString(),
                      style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 14, fontFamily: 'Cairo'),
                    ),
                    Text(
                      '${rk['points'] ?? ''}${(rk['max_rank'] != null && rk['max_rank'] != '-') ? ' • أعلى رتبة: ${rk['max_rank']}' : ''}',
                      style: const TextStyle(color: AppColors.gold, fontSize: 12, fontWeight: FontWeight.w600),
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
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkBg.withValues(alpha: 0.7) : AppColors.lightElevated,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderCol),
          ),
          child: Row(
            children: [
              if (charImg.isNotEmpty)
                CachedNetworkImage(
                  imageUrl: charImg,
                  width: 58,
                  height: 70,
                  fit: BoxFit.contain,
                  errorWidget: (_, __, ___) => const Icon(Icons.shield_rounded, color: AppColors.gold, size: 42),
                )
              else
                const Icon(Icons.shield_rounded, color: AppColors.gold, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(charName, style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 14)),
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
                  color: isAct ? AppColors.gold.withValues(alpha: 0.1) : (isDark ? AppColors.darkBg.withValues(alpha: 0.7) : AppColors.lightElevated),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: isAct ? AppColors.gold.withValues(alpha: 0.45) : borderCol),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      isAct ? '⚡ مهارة فعّالة' : '🛡 مساندة',
                      style: TextStyle(
                        color: isAct ? AppColors.gold : const Color(0xFF60A5FA),
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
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
        color: isDark ? AppColors.darkBg.withValues(alpha: 0.75) : AppColors.lightElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: imgUrl.isNotEmpty ? const Color(0xFF3B82F6).withValues(alpha: 0.35) : borderCol),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFF2563EB).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              slot,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Color(0xFF93C5FD), fontSize: 9, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 5),
          Expanded(
            child: imgUrl.isNotEmpty
                ? CachedNetworkImage(
                    imageUrl: imgUrl,
                    fit: BoxFit.contain,
                    errorWidget: (_, __, ___) => Icon(Icons.auto_awesome_rounded, color: mutedColor, size: 26),
                  )
                : Icon(Icons.checkroom_rounded, color: mutedColor.withValues(alpha: 0.45), size: 26),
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
            height: 68,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: allPasses.length,
              separatorBuilder: (_, __) => const SizedBox(width: 7),
              itemBuilder: (_, i) {
                final item = allPasses[i];
                final owned = item['owned'] == true;
                return Container(
                  width: 74,
                  padding: const EdgeInsets.all(7),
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
                      const SizedBox(height: 3),
                      Text(
                        '${owned ? '👑' : '🔒'} ${item['cnt']}',
                        style: TextStyle(color: owned ? textColor : mutedColor, fontSize: 11),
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
          {'label': 'MVP', 'value': '👑 ${cs['mvp'] ?? 0}'},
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
    if ((g['name'] ?? '').toString().isNotEmpty) {
      cards.add(
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkBg : AppColors.lightElevated,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderCol),
          ),
          child: Row(
            children: [
              const Text('🏰', style: TextStyle(fontSize: 24)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('الكلان: ${g['name']}', style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 13)),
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
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkBg : AppColors.lightElevated,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderCol),
          ),
          child: Row(
            children: [
              const Text('🐾', style: TextStyle(fontSize: 24)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(hasPet ? '${p['name']}' : 'بدون مرافق', style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 13)),
                    if (hasPet)
                      Text('المستوى: ${p['level'] ?? '-'} • EXP: ${p['exp'] ?? '-'}', style: TextStyle(color: mutedColor, fontSize: 11)),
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
      return Expanded(
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkBg : AppColors.lightElevated,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderCol),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text((p['nickname'] ?? '-').toString(), style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 14)),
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
            style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 15, fontFamily: 'Cairo'),
          ),
          const SizedBox(height: 10),
          Row(children: [playerCol(p1), const SizedBox(width: 8), playerCol(p2)]),
          if (verdict != null && (verdict['verdict_roast'] ?? '').toString().isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: primaryColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: primaryColor.withValues(alpha: 0.35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('التفوق: ${verdict['winner_name'] ?? ''}', style: TextStyle(color: primaryColor, fontWeight: FontWeight.bold, fontSize: 13)),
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
            width: 4,
            height: 16,
            decoration: BoxDecoration(color: AppColors.gold, borderRadius: BorderRadius.circular(4)),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 14, fontFamily: 'Cairo'),
          ),
        ],
      );
}
