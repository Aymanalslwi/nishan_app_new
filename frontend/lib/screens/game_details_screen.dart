import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../models/game.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';
import '../services/cache_service.dart';
import '../models/transaction.dart' as tmodel;
import '../utils/app_theme.dart';
import '../utils/notifications.dart';
import '../widgets/topup_receipt_dialog.dart';
import '../l10n/app_translations.dart';
import '../utils/ad_helper.dart';
import '../providers/locale_provider.dart';
import '../widgets/glowing_background.dart';
import '../widgets/brand_marks.dart';
import '../utils/package_translator.dart';
import 'account_checker_screen.dart';

String? _getRemainingPromoTime(String? dateStr, bool isAr) {
  if (dateStr == null) return null;
  final endDate = DateTime.tryParse(dateStr);
  if (endDate == null) return null;
  final difference = endDate.difference(DateTime.now());
  if (difference.isNegative) return null;
  
  if (difference.inDays > 0) {
    return isAr ? 'ينتهي خلال ${difference.inDays} يوم' : 'Ends in ${difference.inDays} days';
  } else if (difference.inHours > 0) {
    return isAr ? 'ينتهي خلال ${difference.inHours} ساعة' : 'Ends in ${difference.inHours} hrs';
  } else {
    return isAr ? 'ينتهي خلال دقائق' : 'Ends in minutes';
  }
}

class GameDetailsScreen extends StatefulWidget {
  final Game game;
  final String? initialPlayerId;
  final Map<String, dynamic>? initialVerifiedProfile;

  const GameDetailsScreen({
    super.key,
    required this.game,
    this.initialPlayerId,
    this.initialVerifiedProfile,
  });

  @override
  State<GameDetailsScreen> createState() => _GameDetailsScreenState();
}

class _GameDetailsScreenState extends State<GameDetailsScreen> {
  final _playerIdController = TextEditingController();
  int? _selectedIndex;
  bool _isLoading = false;
  bool _isGridView = false;
  Map<String, dynamic>? _verifiedProfile;
  String _verifiedQuery = '';

  @override
  void initState() {
    super.initState();
    _loadGridViewPreference();
    if (widget.initialPlayerId != null && widget.initialPlayerId!.trim().isNotEmpty) {
      _playerIdController.text = widget.initialPlayerId!.trim();
    }
    if (widget.initialVerifiedProfile != null) {
      _verifiedProfile = widget.initialVerifiedProfile;
      _verifiedQuery = _playerIdController.text.trim();
    }
    _playerIdController.addListener(() {
      if (_verifiedProfile != null && _playerIdController.text.trim() != _verifiedQuery) {
        _verifiedProfile = null;
      }
      setState(() {});
    });
    
    // Check and maybe show interstitial ad
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        AdHelper.recordActivityAndMaybeShow(context);
      }
    });
  }

  Future<void> _loadGridViewPreference() async {
    final isGrid = await CacheService.loadPackagesIsGridView();
    if (mounted) {
      setState(() {
        _isGridView = isGrid;
      });
    }
  }

  @override
  void dispose() {
    _playerIdController.dispose();
    super.dispose();
  }

  // To enable the "Continue" button on main screen, only a package needs to be selected.
  bool get _canContinue => _selectedIndex != null;

  void _showErrorSnackBar(String message, {bool isWarning = false}) {
    if (isWarning) {
      AppNotifications.showInfo(context, message);
    } else {
      AppNotifications.showError(context, message);
    }
  }

  Future<void> _openAccountChecker(String lookupKey, {StateSetter? sheetSetState}) async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => AccountCheckerScreen(
          initialGame: lookupKey,
          initialQuery: _playerIdController.text.trim(),
          returnOnSelect: true,
        ),
      ),
    );
    if (result != null && result['status'] == 'success' && mounted) {
      final rawChosen = (result['account_id'] ?? '').toString().trim();
      final chosenId = lookupKey == 'tiktok' ? rawChosen.replaceFirst(RegExp(r'^@+'), '') : rawChosen;
      setState(() {
        if (chosenId.isNotEmpty) {
          _playerIdController.text = chosenId;
          _verifiedQuery = chosenId;
        }
        _verifiedProfile = result;
      });
      sheetSetState?.call(() {});
    }
  }

  Widget _buildVerifiedMiniCard(
    Map<String, dynamic> profile,
    bool isDark,
    Color textColor,
    Color mutedColor,
    Color primaryColor, {
    String? lookupKey,
    StateSetter? sheetSetState,
  }) {
    final avatarUrl = ApiService.resolveMediaUrl(profile['avatar']?.toString());
    final nickname = BrandMarks.cleanDisplayText((profile['nickname'] ?? '-').toString());
    final region = BrandMarks.cleanDisplayText((profile['region'] ?? '').toString());
    final gameKey = (profile['game'] ?? lookupKey ?? 'free_fire').toString();
    final stats = (profile['stats'] as List?)?.whereType<Map>().take(2).toList() ?? [];

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF06253A) : const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: 44,
              height: 44,
              color: isDark ? Colors.black26 : Colors.white,
              child: avatarUrl.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: avatarUrl,
                      httpHeaders: const {'User-Agent': 'Mozilla/5.0', 'Referer': 'https://www.tiktok.com/'},
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Center(
                        child: SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2, color: primaryColor),
                        ),
                      ),
                      errorWidget: (_, __, ___) => BrandMarks.platformLogo(gameKey, size: 44, radius: 10),
                    )
                  : BrandMarks.platformLogo(gameKey, size: 44, radius: 10),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        nickname.isNotEmpty ? nickname : '-',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 13, fontFamily: 'Cairo'),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.verified_rounded, color: Color(0xFF10B981), size: 15),
                  ],
                ),
                Text(
                  [
                    if (region.isNotEmpty) region,
                    ...stats.map((s) => '${s['label']}: ${s['value']}'),
                  ].join(' • '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: mutedColor, fontSize: 10.5),
                ),
              ],
            ),
          ),
          if (lookupKey != null)
            TextButton(
              onPressed: () => _openAccountChecker(lookupKey, sheetSetState: sheetSetState),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                context.tr('view_full_details'),
                style: TextStyle(color: primaryColor, fontSize: 11.5, fontWeight: FontWeight.bold, fontFamily: 'Cairo'),
              ),
            ),
        ],
      ),
    );
  }

  void _showBottomSheetWizard(BuildContext context) {
    if (_selectedIndex == null) {
      _showErrorSnackBar(context.tr('please_select_package_first'));
      return;
    }

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    if (authProvider.isGuest) {
      _showErrorSnackBar(context.tr('please_login_to_topup'), isWarning: true);
      return;
    }

    final pkg = widget.game.packages[_selectedIndex!];

    final isDark = Provider.of<ThemeProvider>(context, listen: false).isDark;
    final bgColor = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final mutedColor = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    final primaryColor = isDark ? const Color(0xFF3B82F6) : AppColors.royalBlue;
    final borderCol = isDark ? AppColors.darkBorder.withValues(alpha: 0.15) : AppColors.lightBorder;

    final isAr = Provider.of<LocaleProvider>(context, listen: false).isArabic;
    final localizedGameName = isAr ? (widget.game.nameAr ?? widget.game.name) : (widget.game.nameEn ?? widget.game.name);
    final String inputType = widget.game.inputType ?? 'id';
    final String? lookupKey = ApiService.detectLookupGameKey(widget.game);
    bool isReviewingDetails = inputType == 'none';
    bool isVerifyingInSheet = false;
    String? verifyErrorInSheet;

    String imageUrl = widget.game.iconPath;
    final baseRaw = ApiService.baseUrl;
    var base = baseRaw;
    if (base.endsWith('/api')) base = base.substring(0, base.length - 4);
    if (!imageUrl.startsWith('assets/') &&
        imageUrl.isNotEmpty &&
        !imageUrl.startsWith('http')) {
      if (!imageUrl.startsWith('/')) imageUrl = '/$imageUrl';
      imageUrl = base + imageUrl;
    }

    if (inputType == 'none') {
      _playerIdController.text = '-';
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        String? sheetError;
        return StatefulBuilder(
          builder: (BuildContext sheetCtx, StateSetter setSheetState) {
            final rawTrimmed = _playerIdController.text.trim();
            final idLength = rawTrimmed.length;
            final effectiveLength = lookupKey == 'tiktok'
                ? rawTrimmed.replaceFirst(RegExp(r'^@+'), '').length
                : idLength;
            final minRequired = lookupKey == 'tiktok' ? 2 : 4;
            bool canProceedFromId = false;
            if (inputType == 'none') {
              canProceedFromId = true;
            } else if (inputType == 'phone') {
              canProceedFromId = idLength >= 9;
            } else if (inputType == 'email') {
              canProceedFromId = _playerIdController.text.contains('@') && _playerIdController.text.contains('.');
            } else if (lookupKey == 'tiktok') {
              canProceedFromId = effectiveLength >= 2;
            } else {
              canProceedFromId = idLength >= 4;
            }

            return Padding(
              padding: EdgeInsets.only(
                bottom: isReviewingDetails ? 0 : MediaQuery.of(sheetCtx).viewInsets.bottom,
              ),
              child: Container(
                padding: const EdgeInsets.only(left: 20, right: 20, top: 12, bottom: 24),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(28),
                    topRight: Radius.circular(28),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.2),
                      blurRadius: 20,
                      spreadRadius: 5,
                    )
                  ],
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Pull indicator
                      Container(
                        width: 50,
                        height: 5,
                        decoration: BoxDecoration(
                          color: mutedColor.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      const SizedBox(height: 24),
                      
                      if (!isReviewingDetails) ...[
                        // ---------------- STATE 1: ENTER ID ----------------
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor: primaryColor.withValues(alpha: 0.1),
                              backgroundImage: (pkg.image != null && pkg.image!.isNotEmpty)
                                  ? (pkg.image!.startsWith('http')
                                      ? CachedNetworkImageProvider(pkg.image!)
                                      : AssetImage(pkg.image!) as ImageProvider)
                                  : (imageUrl.isNotEmpty
                                      ? (imageUrl.startsWith('http')
                                          ? CachedNetworkImageProvider(imageUrl)
                                          : AssetImage(imageUrl) as ImageProvider)
                                      : null),
                              child: (pkg.image == null || pkg.image!.isEmpty) && imageUrl.isEmpty
                                  ? Icon(Icons.card_giftcard, color: primaryColor, size: 16)
                                  : null,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    context.tr('topup_package').replaceAll('{package}', PackageTranslator.translate(isAr ? (pkg.nameAr ?? pkg.name) : (pkg.nameEn ?? pkg.name), isAr)),
                                    style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 16),
                                  ),
                                  Text(
                                    localizedGameName,
                                    style: TextStyle(color: mutedColor, fontSize: 13),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.gold.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (pkg.isOnSale) ...[
                                    Text(
                                      NumberFormat.decimalPattern('en').format(pkg.price),
                                      style: TextStyle(
                                        color: isDark ? Colors.white38 : Colors.black38,
                                        fontWeight: FontWeight.bold,
                                        decoration: TextDecoration.lineThrough,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  Text(
                                    NumberFormat.decimalPattern('en').format(pkg.isOnSale ? pkg.discountPrice ?? pkg.price : pkg.price),
                                    style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(width: 4),
                                  Image.asset('assets/images/nishan_coin.png', width: 24, height: 24),
                                ],
                              ),
                            ),
                          ],
                        ),
                        
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16.0),
                          child: Divider(),
                        ),

                        Row(
                          children: [
                            Text(
                              lookupKey == 'tiktok'
                                  ? context.tr('enter_tiktok_username_or_id')
                                  : (inputType == 'phone'
                                      ? 'رقم الهاتف'
                                      : (inputType == 'email' ? 'البريد الإلكتروني' : (isAr ? 'معرف المستخدم' : 'User ID'))),
                              style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                            const Spacer(),
                            Tooltip(
                              message: context.tr('enter_id_carefully'),
                              triggerMode: TooltipTriggerMode.tap,
                              child: Icon(Icons.help_outline, color: primaryColor, size: 18),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _playerIdController,
                          textDirection: TextDirection.ltr,
                          textAlign: TextAlign.left,
                          style: TextStyle(
                            color: textColor, 
                            fontWeight: FontWeight.bold,
                            letterSpacing: lookupKey == 'tiktok' ? 0.3 : 1.5,
                            fontSize: 17,
                          ),
                          onChanged: (val) {
                            verifyErrorInSheet = null;
                            if (_verifiedProfile != null && val.trim() != _verifiedQuery) {
                              _verifiedProfile = null;
                            }
                            setSheetState(() {});
                            setState(() {}); // sync with parent
                          },
                          decoration: InputDecoration(
                            hintText: lookupKey == 'tiktok' ? context.tr('tiktok_id_hint') : context.tr('enter_id_here'),
                            hintStyle: TextStyle(color: mutedColor.withValues(alpha: 0.5), letterSpacing: 0, fontSize: 14),
                            filled: true,
                            fillColor: isDark ? Colors.black12 : Colors.grey.shade100,
                            contentPadding: const EdgeInsets.symmetric(vertical: 15, horizontal: 14),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14.0),
                              borderSide: BorderSide(color: borderCol, width: 1.0),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14.0),
                              borderSide: BorderSide(color: primaryColor, width: 2),
                            ),
                            prefixIcon: lookupKey == 'tiktok'
                                ? Container(
                                    width: 40,
                                    alignment: Alignment.center,
                                    child: Text(
                                      '@',
                                      style: TextStyle(
                                        color: effectiveLength > 0 ? primaryColor : mutedColor,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                  )
                                : Icon(Icons.person, color: idLength > 0 ? primaryColor : mutedColor),
                            suffixIcon: IconButton(
                              icon: Icon(Icons.content_paste, color: primaryColor, size: 20),
                              tooltip: context.tr('paste'),
                              onPressed: () async {
                                final data = await Clipboard.getData('text/plain');
                                if (data != null && data.text != null) {
                                  _playerIdController.text = data.text!.trim();
                                  verifyErrorInSheet = null;
                                  setSheetState(() {});
                                  setState(() {});
                                }
                              },
                            ),
                          ),
                          keyboardType: lookupKey == 'tiktok'
                              ? TextInputType.text
                              : ((inputType == 'phone' || inputType == 'id') ? TextInputType.number : TextInputType.emailAddress),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              effectiveLength < minRequired && effectiveLength > 0
                                  ? context.tr('incomplete_id')
                                  : (effectiveLength >= minRequired ? context.tr('valid_id') : ''),
                              style: TextStyle(
                                color: effectiveLength < minRequired ? Colors.red.shade400 : Colors.green.shade500,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              context.tr('chars_length').replaceAll('{length}', effectiveLength.toString()),
                              style: TextStyle(color: mutedColor, fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        if (lookupKey != null) ...[
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: (isVerifyingInSheet || !canProceedFromId)
                                  ? null
                                  : () async {
                                      final q = _playerIdController.text.trim();
                                      FocusScope.of(sheetCtx).unfocus();
                                      setSheetState(() {
                                        isVerifyingInSheet = true;
                                        verifyErrorInSheet = null;
                                      });
                                      final res = await ApiService.lookupAccount(gameKey: lookupKey, query: q);
                                      if (!mounted) return;
                                      setSheetState(() {
                                        isVerifyingInSheet = false;
                                        if (res['status'] == 'success') {
                                          _verifiedProfile = res;
                                          _verifiedQuery = q;
                                        } else {
                                          _verifiedProfile = null;
                                          verifyErrorInSheet = (res['message'] ?? context.tr('unexpected_error')).toString();
                                        }
                                      });
                                      setState(() {});
                                    },
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                side: BorderSide(color: primaryColor.withValues(alpha: 0.6)),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              icon: isVerifyingInSheet
                                  ? SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: primaryColor),
                                    )
                                  : Icon(Icons.manage_search_rounded, color: primaryColor, size: 20),
                              label: Text(
                                isVerifyingInSheet ? context.tr('checking_account') : context.tr('check_account_btn'),
                                style: TextStyle(color: primaryColor, fontWeight: FontWeight.bold, fontSize: 13, fontFamily: 'Cairo'),
                              ),
                            ),
                          ),
                          if (verifyErrorInSheet != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              verifyErrorInSheet!,
                              style: TextStyle(color: Colors.red.shade400, fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                          ],
                          if (_verifiedProfile != null && _verifiedQuery == _playerIdController.text.trim()) ...[
                            const SizedBox(height: 10),
                            _buildVerifiedMiniCard(
                              _verifiedProfile!,
                              isDark,
                              textColor,
                              mutedColor,
                              primaryColor,
                              lookupKey: lookupKey,
                              sheetSetState: setSheetState,
                            ),
                          ],
                        ],
                        
                        const SizedBox(height: 24),
                        
                        // Action Buttons for State 1
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => Navigator.pop(ctx),
                                style: OutlinedButton.styleFrom(
                                  side: BorderSide(color: mutedColor.withValues(alpha: 0.5)),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                child: Text(context.tr('cancel'), style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: ElevatedButton(
                                onPressed: canProceedFromId ? () {
                                  FocusScope.of(sheetCtx).unfocus();
                                  SystemChannels.textInput.invokeMethod('TextInput.hide');
                                  Future.delayed(const Duration(milliseconds: 120), () {
                                    if (mounted) {
                                      setSheetState(() {
                                        isReviewingDetails = true;
                                      });
                                    }
                                  });
                                } : null,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: primaryColor,
                                  foregroundColor: Colors.white,
                                  disabledBackgroundColor: isDark ? Colors.white10 : Colors.black12,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                child: Text(context.tr('continue_action'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
                        // ---------------- STATE 2: REVIEW & CONFIRM ----------------
                        Icon(Icons.assignment_turned_in_outlined, size: 48, color: primaryColor),
                        const SizedBox(height: 12),
                        Text(
                          context.tr('transaction_details'),
                          style: TextStyle(
                            color: textColor,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Outfit',
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          context.tr('review_before_confirm'),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: mutedColor, fontSize: 13),
                        ),
                        const SizedBox(height: 24),
                        
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: isDark 
                                ? const Color(0xFF0B1528) 
                                : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: isDark 
                                  ? const Color(0x40D4AF37) 
                                  : AppColors.royalBlue.withValues(alpha: 0.15),
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: isDark 
                                    ? Colors.black.withValues(alpha: 0.4) 
                                    : AppColors.royalBlue.withValues(alpha: 0.08),
                                blurRadius: 20,
                                offset: const Offset(0, 8),
                              )
                            ],
                          ),
                          child: Column(
                            children: [
                              // 1. Game & Package Section
                              Row(
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: isDark ? Colors.white12 : Colors.black12,
                                        width: 1,
                                      ),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: imageUrl.isEmpty
                                          ? Icon(Icons.videogame_asset_outlined, size: 24, color: primaryColor)
                                          : (imageUrl.startsWith('assets/')
                                              ? Image.asset(imageUrl, fit: BoxFit.cover)
                                              : CachedNetworkImage(
                                                  imageUrl: imageUrl,
                                                  fit: BoxFit.cover,
                                                  placeholder: (context, url) => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                                                  errorWidget: (context, url, error) => const Icon(Icons.broken_image, size: 24),
                                                )),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          localizedGameName,
                                          style: TextStyle(
                                            color: isDark ? Colors.white70 : Colors.black54,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          PackageTranslator.translate(isAr ? (pkg.nameAr ?? pkg.name) : (pkg.nameEn ?? pkg.name), isAr),
                                          style: TextStyle(
                                            color: textColor,
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 16.0),
                                child: Divider(color: isDark ? Colors.white10 : Colors.black12, height: 1),
                              ),
                              
                              // 2. User ID Section
                              if (inputType != 'none') ...[
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                  decoration: BoxDecoration(
                                    color: isDark 
                                        ? Colors.white.withValues(alpha: 0.04) 
                                        : Colors.black.withValues(alpha: 0.03),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: isDark ? Colors.white12 : Colors.black12,
                                      width: 1,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        inputType == 'phone' ? 'رقم الهاتف' : (inputType == 'email' ? 'البريد الإلكتروني' : (isAr ? 'معرف اللاعب في اللعبة' : 'Player ID in Game')),
                                        style: TextStyle(
                                          color: isDark ? Colors.white54 : Colors.black54,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        _playerIdController.text.trim(),
                                        style: TextStyle(
                                          color: isDark ? const Color(0xFF60A5FA) : AppColors.royalBlue,
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          fontFamily: 'monospace',
                                          letterSpacing: 1.2,
                                        ),
                                      ),
                                      if (_verifiedProfile != null && _verifiedQuery == _playerIdController.text.trim()) ...[
                                        const SizedBox(height: 10),
                                        _buildVerifiedMiniCard(
                                          _verifiedProfile!,
                                          isDark,
                                          textColor,
                                          mutedColor,
                                          primaryColor,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 16.0),
                                  child: Divider(color: isDark ? Colors.white10 : Colors.black12, height: 1),
                                ),
                              ],
                              
                              // 3. Cost Section
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                decoration: BoxDecoration(
                                  color: isDark 
                                      ? const Color(0xFF1E1B10) 
                                      : const Color(0xFFFFFDF5), 
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: const Color(0x30D4AF37),
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Text(
                                      context.tr('total_discount'),
                                      style: TextStyle(
                                        color: isDark ? Colors.white70 : Colors.black87,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      NumberFormat.decimalPattern('en').format(pkg.isOnSale ? pkg.discountPrice ?? pkg.price : pkg.price),
                                      style: const TextStyle(
                                        color: Color(0xFFD4AF37), 
                                        fontSize: 20,
                                        fontWeight: FontWeight.w800,
                                        fontFamily: 'Outfit',
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Image.asset('assets/images/nishan_coin.png', width: 24, height: 24),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        
                        const SizedBox(height: 24),
                        
                        if (sheetError != null) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            margin: const EdgeInsets.only(bottom: 16),
                            decoration: BoxDecoration(
                              color: Colors.red.shade50.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.red.shade400.withValues(alpha: 0.3)),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.error_outline_rounded, color: Colors.red.shade400, size: 20),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    sheetError!,
                                    style: TextStyle(
                                      color: Colors.red.shade400,
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      fontFamily: 'Cairo',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        
                        // Action Buttons for State 2
                        Row(
                          children: [
                            if (inputType != 'none') ...[
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () {
                                    // Go back to State 1 to edit ID
                                    setSheetState(() {
                                      isReviewingDetails = false;
                                    });
                                  },
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(vertical: 14),
                                    side: BorderSide(color: mutedColor.withValues(alpha: 0.5)),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  child: Text(context.tr('edit_action'), style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
                                ),
                              ),
                              const SizedBox(width: 12),
                            ],
                            Expanded(
                              flex: inputType == 'none' ? 1 : 2,
                              child: ElevatedButton(
                                onPressed: () {
                                  final authProvider = Provider.of<AuthProvider>(context, listen: false);
                                  final finalPrice = pkg.isOnSale ? (pkg.discountPrice ?? pkg.price) : pkg.price;
                                  if (authProvider.user == null || authProvider.user!.points < finalPrice) {
                                    setSheetState(() {
                                      sheetError = context.tr('insufficient_points_for_topup');
                                    });
                                    return;
                                  }
                                  Navigator.pop(ctx);
                                  _submitFinal(); // Execute the actual request
                                },
                                style: ElevatedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  backgroundColor: primaryColor,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                child: Text(context.tr('confirm_topup'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white)),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildDetailRow(String label, String value, Color valueColor, Color labelColor, {bool isBold = false, bool isMono = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(color: labelColor, fontSize: 14)),
        Text(
          value,
          style: TextStyle(
            color: valueColor,
            fontSize: 15,
            fontWeight: isBold || isMono ? FontWeight.bold : FontWeight.w600,
            fontFamily: isMono ? 'monospace' : null,
            letterSpacing: isMono ? 1.5 : null,
          ),
        ),
      ],
    );
  }

  Future<void> _submitFinal() async {
    setState(() => _isLoading = true);

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final pkg = widget.game.packages[_selectedIndex!];
    final finalPrice = pkg.isOnSale ? (pkg.discountPrice ?? pkg.price) : pkg.price;

    // Ensure server is reachable
    final healthy = await ApiService.checkHealth();
    if (!healthy) {
      setState(() => _isLoading = false);
      if (!mounted) return;
      _showErrorSnackBar(context.tr('must_connect_internet'), isWarning: true);
      return;
    }

    final token = authProvider.token;
    if (token == null) {
      setState(() => _isLoading = false);
      _showErrorSnackBar(context.tr('error_login_again'));
      return;
    }

    // Check balance ONLY upon clicking "Confirm" in the bottom sheet.
    if (authProvider.user == null || authProvider.user!.points < finalPrice) {
      setState(() => _isLoading = false);
      _showErrorSnackBar(context.tr('insufficient_points_for_topup'), isWarning: true);
      return;
    }

    // Build image URL for the game
    String imageUrl = widget.game.iconPath;
    final baseRaw = ApiService.baseUrl;
    var base = baseRaw;
    if (base.endsWith('/api')) base = base.substring(0, base.length - 4);
    if (!imageUrl.startsWith('assets/') &&
        imageUrl.isNotEmpty &&
        !imageUrl.startsWith('http')) {
      if (!imageUrl.startsWith('/')) imageUrl = '/$imageUrl';
      imageUrl = base + imageUrl;
    }

    final isAr = Provider.of<LocaleProvider>(context, listen: false).isArabic;
    final localizedGameName = isAr ? (widget.game.nameAr ?? widget.game.name) : (widget.game.nameEn ?? widget.game.name);
    final localizedPkgName = PackageTranslator.translate(isAr ? (pkg.nameAr ?? pkg.name) : (pkg.nameEn ?? pkg.name), isAr);

    final result = await ApiService.createTransaction(
      token,
      gameId: widget.game.id,
      playerIdentifier: _playerIdController.text.trim(),
      amount: finalPrice,
      packageId: pkg.id,
      packageName: localizedPkgName,
      imageUrl: imageUrl,
      context: context,
    );

    setState(() => _isLoading = false);

    if (!mounted) return;

    if (result['status'] == 'success') {
      tmodel.Transaction? newTx;
      try {
        final uid = authProvider.user?.id ?? 0;
        newTx = tmodel.Transaction(
          id: (result['transaction'] != null &&
                  result['transaction']['id'] is int)
              ? result['transaction']['id'] as int
              : DateTime.now().millisecondsSinceEpoch,
          userId: uid,
          username: authProvider.user?.username,
          gameId: widget.game.id,
          gameName: localizedGameName,
          gameIcon: widget.game.iconPath,
          playerIdentifier: _playerIdController.text.trim(),
          amount: finalPrice,
          status: (result['transaction'] != null &&
                  result['transaction']['status'] != null)
              ? result['transaction']['status'].toString()
              : 'Pending',
          providerResponse: (result['transaction'] != null &&
                  result['transaction']['provider_response'] != null)
              ? result['transaction']['provider_response'].toString()
              : null,
          packageName: localizedPkgName,
          createdAt: DateTime.now(),
        );

        final cached = await CacheService.loadTransactions();
        cached.insert(0, newTx);
        await CacheService.saveTransactions(cached);
      } catch (_) {}

      await authProvider.refreshProfile();
      
      // Save variables before clearing
      final String finalPlayerId = _playerIdController.text.trim();

      // Clear selections after successful payment
      _playerIdController.clear();
      _selectedIndex = null;
      setState(() {});

      final String rawId = (newTx?.id ?? DateTime.now().millisecondsSinceEpoch).toString();
      final String displayId = int.tryParse(rawId) != null && rawId.length < 6
          ? (1000000 + int.parse(rawId)).toString()
          : rawId;

      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => TopupReceiptDialog(
          gameName: localizedGameName,
          gameIcon: widget.game.iconPath,
          packageName: localizedPkgName,
          price: finalPrice.toString(),
          playerIdentifier: finalPlayerId,
          transactionId: displayId,
          rawTransactionId: rawId,
          createdAt: newTx?.createdAt ?? DateTime.now(),
          status: 'Pending', // Force pending on new request
          inputType: widget.game.inputType,
        ),
      );

      // Interstitial ad trigger removed from purchase action to show periodically instead
    } else {
      _showErrorSnackBar(result['message'] ?? context.tr('unexpected_error'));
    }
  }

  Widget _buildPackageBackground(PackageModel pkg, bool selected, bool isDark, Color primaryColor) {
    String? imgPath = pkg.image;
    bool hasPkgImage = imgPath != null && imgPath.isNotEmpty;
    
    String finalImgPath = "";
    if (hasPkgImage) {
      finalImgPath = imgPath!;
    } else if (widget.game.iconPath.isNotEmpty) {
      finalImgPath = widget.game.iconPath;
      final baseRaw = ApiService.baseUrl;
      var base = baseRaw;
      if (base.endsWith('/api')) base = base.substring(0, base.length - 4);
      if (!finalImgPath.startsWith('assets/') && !finalImgPath.startsWith('http')) {
        if (!finalImgPath.startsWith('/')) finalImgPath = '/$finalImgPath';
        finalImgPath = base + finalImgPath;
      }
    }
    
    if (finalImgPath.isEmpty) {
      return Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: selected
                ? [
                    primaryColor.withValues(alpha: 0.25),
                    primaryColor.withValues(alpha: 0.05),
                  ]
                : [
                    isDark ? const Color(0xFF041937) : Colors.grey.shade200,
                    isDark ? const Color(0xFF020D1E) : Colors.grey.shade100,
                  ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Center(
          child: Opacity(
            opacity: selected ? 0.35 : 0.15,
            child: Icon(
              Icons.card_giftcard_rounded,
              color: selected ? primaryColor : (isDark ? Colors.white : Colors.black54),
              size: 54,
            ),
          ),
        ),
      );
    }

    return finalImgPath.startsWith('http')
        ? CachedNetworkImage(
            imageUrl: finalImgPath,
            fit: BoxFit.cover,
            placeholder: (context, url) => Container(
              color: isDark ? const Color(0xFF020D1E) : Colors.grey.shade100,
              child: const Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
            errorWidget: (context, url, error) => Container(
              color: isDark ? const Color(0xFF020D1E) : Colors.grey.shade100,
              child: const Center(
                child: Icon(Icons.broken_image_rounded, size: 36, color: Colors.white30),
              ),
            ),
          )
        : Image.asset(
            finalImgPath,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => Container(
              color: isDark ? const Color(0xFF020D1E) : Colors.grey.shade100,
              child: const Center(
                child: Icon(Icons.broken_image_rounded, size: 36, color: Colors.white30),
              ),
            ),
          );
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final isDark = Provider.of<ThemeProvider>(context).isDark;

    // Theme colors
    final bgColor = isDark ? AppColors.darkBg : AppColors.lightBg;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final mutedTextColor = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    final cardColor = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final borderCol = isDark ? AppColors.darkBorder.withValues(alpha: 0.15) : AppColors.lightBorder;
    final primaryColor = isDark ? AppColors.primary : AppColors.primaryDark;

    // build network image URL
    String imageUrl = game.iconPath;
    final baseRaw = ApiService.baseUrl;
    var base = baseRaw;
    if (base.endsWith('/api')) base = base.substring(0, base.length - 4);
    if (!imageUrl.startsWith('assets/') &&
        imageUrl.isNotEmpty &&
        !imageUrl.startsWith('http')) {
      if (!imageUrl.startsWith('/')) imageUrl = '/$imageUrl';
      imageUrl = base + imageUrl;
    }

    return Container(
      color: bgColor,
      child: Stack(
        children: [
          const GlowingBackground(),
          Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              title: Text(
                isDark ? (Provider.of<LocaleProvider>(context).isArabic ? (game.nameAr ?? game.name) : (game.nameEn ?? game.name)) : (Provider.of<LocaleProvider>(context).isArabic ? (game.nameAr ?? game.name) : (game.nameEn ?? game.name)),
                style: TextStyle(
                  color: textColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  fontFamily: 'Outfit',
                ),
              ),
              backgroundColor: Colors.transparent,
              foregroundColor: textColor,
              elevation: 0,
              centerTitle: true,
            ),
            body: Stack(
              children: [
                CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Top Hero Image Banner (Teaser Area)
                          Container(
                            height: 160,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  primaryColor.withValues(alpha: 0.1),
                                  primaryColor.withValues(alpha: 0.02),
                                ],
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                              ),
                              border: Border(bottom: BorderSide(color: borderCol, width: 1)),
                            ),
                            child: Center(
                              child: Hero(
                                tag: game.id,
                                child: Container(
                                  width: 110,
                                  height: 110,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(22),
                                    border: Border.all(
                                      color: primaryColor.withValues(alpha: 0.35),
                                      width: 2,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: isDark ? Colors.black45 : primaryColor.withValues(alpha: 0.15),
                                        blurRadius: 12,
                                        spreadRadius: 2,
                                        offset: const Offset(0, 6),
                                      ),
                                    ],
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(20),
                                    child: imageUrl.isEmpty
                                        ? Container(
                                            color: isDark ? Colors.white10 : Colors.black12,
                                            child: Icon(Icons.videogame_asset_outlined, size: 48, color: primaryColor),
                                          )
                                        : (imageUrl.startsWith('assets/')
                                            ? Image.asset(imageUrl, fit: BoxFit.cover)
                                            : CachedNetworkImage(
                                                imageUrl: imageUrl,
                                                fit: BoxFit.cover,
                                                placeholder: (context, url) => const Center(
                                                    child: CircularProgressIndicator()),
                                                errorWidget: (context, url, error) => Container(
                                                  color: isDark ? Colors.white10 : Colors.black12,
                                                  child: Icon(Icons.broken_image, size: 48, color: primaryColor),
                                                ),
                                              )),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          
                          // Pre-Topup Account Verification Banner (Free Fire & TikTok)
                          if (ApiService.detectLookupGameKey(game) != null) ...[
                            Builder(
                              builder: (ctx) {
                                final lKey = ApiService.detectLookupGameKey(game)!;
                                final isArBanner = Provider.of<LocaleProvider>(ctx).isArabic;
                                final hasChecked = _verifiedProfile != null && _verifiedQuery.isNotEmpty;
                                return Padding(
                                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 2),
                                  child: InkWell(
                                    onTap: () => _openAccountChecker(lKey),
                                    borderRadius: BorderRadius.circular(14),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                                      decoration: BoxDecoration(
                                        color: hasChecked
                                            ? const Color(0xFF10B981).withValues(alpha: isDark ? 0.14 : 0.1)
                                            : primaryColor.withValues(alpha: isDark ? 0.12 : 0.08),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: hasChecked
                                              ? const Color(0xFF10B981).withValues(alpha: 0.45)
                                              : primaryColor.withValues(alpha: 0.32),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          BrandMarks.platformLogo(lKey, size: 36, radius: 9),
                                          const SizedBox(width: 11),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  hasChecked
                                                      ? '${BrandMarks.cleanDisplayText((_verifiedProfile!['nickname'] ?? _verifiedQuery).toString())} ($_verifiedQuery)'
                                                      : ctx.tr('quick_check_banner'),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    color: textColor,
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 13,
                                                    fontFamily: 'Cairo',
                                                  ),
                                                ),
                                                Text(
                                                  hasChecked
                                                      ? ((_verifiedProfile!['region'] ?? '').toString().isNotEmpty
                                                          ? BrandMarks.cleanDisplayText(_verifiedProfile!['region'].toString())
                                                          : (isArBanner ? 'الحساب مؤكد — اضغط لعرض الملف' : 'Verified — tap for details'))
                                                      : ctx.tr('check_before_topup_hint'),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(color: mutedTextColor, fontSize: 11),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Icon(Icons.arrow_forward_ios_rounded, size: 14, color: primaryColor),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],

                          // Packages Section Header
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16.0),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.local_offer_outlined, color: primaryColor, size: 20),
                                    const SizedBox(width: 8),
                                    Text(
                                      context.tr('choose_suitable_package'),
                                      style: TextStyle(
                                        color: textColor,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 17,
                                      ),
                                    ),
                                  ],
                                ),
                                // View mode toggle button
                                IconButton(
                                  icon: Icon(
                                    _isGridView ? Icons.view_list_rounded : Icons.grid_view_rounded,
                                    color: primaryColor,
                                    size: 20,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _isGridView = !_isGridView;
                                    });
                                    CacheService.savePackagesIsGridView(_isGridView);
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                      ),
                    ),
                    
                    // Packages List (ID Field is completely removed from main screen)
                    game.packages.isEmpty
                        ? SliverFillRemaining(
                            hasScrollBody: false,
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(32.0).copyWith(bottom: 120),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.inventory_2_outlined,
                                      size: 54,
                                      color: isDark ? Colors.white30 : Colors.black26,
                                    ),
                                    const SizedBox(height: 16),
                                    Text(
                                      context.tr('no_packages_available'),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        : _isGridView
                            ? SliverPadding(
                                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0).copyWith(bottom: 130),
                                sliver: SliverGrid(
                                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2,
                                    crossAxisSpacing: 12,
                                    mainAxisSpacing: 12,
                                    childAspectRatio: 0.8, // Elegant tall poster layout matching home screen game cards
                                  ),
                                  delegate: SliverChildBuilderDelegate(
                                    (context, index) {
                                      final pkg = game.packages[index];
                                      final isAr = Provider.of<LocaleProvider>(context, listen: false).isArabic;
                                      final rawPkgName = isAr ? (pkg.nameAr ?? pkg.name) : (pkg.nameEn ?? pkg.name);
                                      final localizedPkgName = PackageTranslator.translate(rawPkgName, isAr);
                                      final selected = _selectedIndex == index;
                                      final borderColor = selected ? primaryColor : borderCol;

                                  return Container(
                                    decoration: BoxDecoration(
                                      color: isDark ? const Color(0xFF020D1F) : Colors.white,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: borderColor,
                                        width: selected ? 1.8 : 1.0,
                                      ),
                                      boxShadow: selected
                                          ? [
                                              BoxShadow(
                                                color: primaryColor.withValues(alpha: 0.25),
                                                blurRadius: 10,
                                                spreadRadius: 1,
                                                offset: const Offset(0, 4),
                                              )
                                            ]
                                          : [
                                              BoxShadow(
                                                color: Colors.black.withValues(alpha: 0.15),
                                                blurRadius: 6,
                                                offset: const Offset(0, 2),
                                              )
                                            ],
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(19),
                                      child: Stack(
                                        children: [
                                          // 1. Premium background layer (full bleed cover style)
                                          Positioned.fill(
                                            child: _buildPackageBackground(pkg, selected, isDark, primaryColor),
                                          ),
                                          
                                          // 2. Dark Gradient Overlay at the bottom for high contrast text readability
                                          Positioned(
                                            left: 0,
                                            right: 0,
                                            bottom: 0,
                                            child: Container(
                                              padding: const EdgeInsets.fromLTRB(8, 24, 8, 12),
                                              decoration: BoxDecoration(
                                                gradient: LinearGradient(
                                                  begin: Alignment.topCenter,
                                                  end: Alignment.bottomCenter,
                                                  colors: [
                                                    Colors.black.withValues(alpha: 0.0),
                                                    Colors.black.withValues(alpha: 0.65),
                                                    Colors.black.withValues(alpha: 0.9),
                                                  ],
                                                  stops: const [0.0, 0.45, 1.0],
                                                ),
                                              ),
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  // Package Name (styled in white overlay)
                                                  Text(
                                                    localizedPkgName,
                                                    textAlign: TextAlign.center,
                                                    maxLines: 2,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 12,
                                                      fontWeight: FontWeight.bold,
                                                      height: 1.25,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 8),
                                                  
                                                  // Price Badge
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
                                                    decoration: BoxDecoration(
                                                      color: AppColors.gold.withValues(alpha: selected ? 0.2 : 0.08),
                                                      borderRadius: BorderRadius.circular(8),
                                                      border: Border.all(
                                                        color: AppColors.gold.withValues(alpha: selected ? 0.5 : 0.25),
                                                        width: 1,
                                                      ),
                                                    ),
                                                    child: Row(
                                                      mainAxisSize: MainAxisSize.min,
                                                      children: [
                                                        if (pkg.isOnSale) ...[
                                                          Text(
                                                            NumberFormat.decimalPattern('en').format(pkg.price),
                                                            style: const TextStyle(
                                                              color: Colors.white54,
                                                              fontWeight: FontWeight.bold,
                                                              decoration: TextDecoration.lineThrough,
                                                              fontSize: 9,
                                                            ),
                                                          ),
                                                          const SizedBox(width: 4),
                                                        ],
                                                        Text(
                                                          NumberFormat.decimalPattern('en').format(pkg.isOnSale ? pkg.discountPrice ?? pkg.price : pkg.price),
                                                          style: const TextStyle(
                                                            color: AppColors.gold,
                                                            fontWeight: FontWeight.w900,
                                                            fontSize: 11,
                                                          ),
                                                        ),
                                                        const SizedBox(width: 3),
                                                        Image.asset(
                                                          'assets/images/nishan_coin.png',
                                                          width: 13,
                                                          height: 13,
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  if (pkg.isOnSale && _getRemainingPromoTime(pkg.promotionEndDate, isAr) != null) ...[
                                                    const SizedBox(height: 4),
                                                    Row(
                                                      mainAxisAlignment: MainAxisAlignment.center,
                                                      children: [
                                                        const Icon(Icons.timer_outlined, size: 10, color: Color(0xFFF43F5E)),
                                                        const SizedBox(width: 3),
                                                        Text(
                                                          _getRemainingPromoTime(pkg.promotionEndDate, isAr)!,
                                                          style: const TextStyle(
                                                            color: Color(0xFFF43F5E),
                                                            fontSize: 9,
                                                            fontWeight: FontWeight.bold,
                                                            fontFamily: 'Cairo',
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                          ),
                                          
                                          // 3. Interactive InkWell overlay
                                          Positioned.fill(
                                            child: Material(
                                              color: Colors.transparent,
                                              child: InkWell(
                                                onTap: () => setState(() => _selectedIndex = index),
                                                borderRadius: BorderRadius.circular(20),
                                                splashColor: primaryColor.withValues(alpha: 0.1),
                                                highlightColor: primaryColor.withValues(alpha: 0.05),
                                              ),
                                            ),
                                          ),
                                          
                                          if (pkg.isOnSale)
                                            Positioned(
                                              top: 8,
                                              right: isAr ? null : 8,
                                              left: isAr ? 8 : null,
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                decoration: BoxDecoration(
                                                  gradient: const LinearGradient(
                                                    colors: [Color(0xFFE11D48), Color(0xFFF43F5E)],
                                                  ),
                                                  borderRadius: BorderRadius.circular(8),
                                                  boxShadow: [
                                                    BoxShadow(
                                                      color: const Color(0xFFE11D48).withValues(alpha: 0.3),
                                                      blurRadius: 4,
                                                    )
                                                  ],
                                                ),
                                                child: Text(
                                                  '-${pkg.discountPercent}%',
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 9,
                                                    fontWeight: FontWeight.w900,
                                                    fontFamily: 'Cairo',
                                                  ),
                                                ),
                                              ),
                                            ),
                                          
                                          // 4. Floating selection check badge
                                          if (selected)
                                            Positioned(
                                              top: 8,
                                              right: isAr ? 8 : null,
                                              left: isAr ? null : 8,
                                              child: Container(
                                                padding: const EdgeInsets.all(4),
                                                decoration: BoxDecoration(
                                                  color: primaryColor,
                                                  shape: BoxShape.circle,
                                                  boxShadow: [
                                                    BoxShadow(
                                                      color: primaryColor.withValues(alpha: 0.4),
                                                      blurRadius: 4,
                                                      spreadRadius: 1,
                                                    )
                                                  ],
                                                ),
                                                child: const Icon(
                                                  Icons.check,
                                                  color: Colors.white,
                                                  size: 10,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                                childCount: game.packages.length,
                              ),
                            ),
                          )
                        : SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0).copyWith(bottom: 130),
                            sliver: SliverList(
                              delegate: SliverChildBuilderDelegate(
                                (context, index) {
                                  final pkg = game.packages[index];
                                  final isAr = Provider.of<LocaleProvider>(context, listen: false).isArabic;
                                  final rawPkgName = isAr ? (pkg.nameAr ?? pkg.name) : (pkg.nameEn ?? pkg.name);
                                  final localizedPkgName = PackageTranslator.translate(rawPkgName, isAr);
                                  final String rawNote = isAr ? (pkg.noteAr ?? pkg.note ?? '') : (pkg.noteEn ?? pkg.note ?? '');
                                  final String localizedNote;
                                  if (rawNote.isNotEmpty && rawNote != 'شحن مباشر' && rawNote != 'Direct Topup' && rawNote != 'Direct topup' && rawNote != 'Direct') {
                                    localizedNote = rawNote;
                                  } else {
                                    if (game.inputType == 'none') {
                                      localizedNote = isAr ? 'تسليم فوري' : 'Instant Delivery';
                                    } else {
                                      localizedNote = isAr ? 'وقت التنفيذ: 5-15 دقيقة' : 'Execution time: 5-15 mins';
                                    }
                                  }
                                  final selected = _selectedIndex == index;
                                  final borderColor = selected ? primaryColor : borderCol;
                                  final cardBg = selected
                                      ? primaryColor.withValues(alpha: 0.05)
                                      : cardColor;

                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    decoration: BoxDecoration(
                                      color: cardBg,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: borderColor,
                                        width: selected ? 1.5 : 1.0,
                                      ),
                                    ),
                                    child: Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        onTap: () => setState(() => _selectedIndex = index),
                                        borderRadius: BorderRadius.circular(14),
                                        splashColor: primaryColor.withValues(alpha: 0.1),
                                        highlightColor: primaryColor.withValues(alpha: 0.05),
                                        child: Padding(
                                          padding: const EdgeInsets.all(12),
                                          child: Row(
                                            children: [
                                              CircleAvatar(
                                                radius: 20,
                                                backgroundColor: isDark ? AppColors.darkBg : AppColors.lightBg,
                                                backgroundImage: (pkg.image != null &&
                                                        pkg.image!.isNotEmpty)
                                                    ? (pkg.image!.startsWith('http')
                                                        ? CachedNetworkImageProvider(pkg.image!)
                                                        : AssetImage(pkg.image!) as ImageProvider)
                                                    : (imageUrl.isNotEmpty
                                                        ? (imageUrl.startsWith('http')
                                                            ? CachedNetworkImageProvider(imageUrl)
                                                            : AssetImage(imageUrl) as ImageProvider)
                                                        : null),
                                                child: (pkg.image == null || pkg.image!.isEmpty) && imageUrl.isEmpty
                                                    ? Icon(Icons.card_giftcard,
                                                        color: primaryColor, size: 18)
                                                    : null,
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Row(
                                                      mainAxisSize: MainAxisSize.min,
                                                      children: [
                                                        Flexible(
                                                          child: Text(
                                                            localizedPkgName,
                                                            style: TextStyle(
                                                              color: selected ? primaryColor : textColor,
                                                              fontSize: 15,
                                                              fontWeight: FontWeight.bold,
                                                            ),
                                                          ),
                                                        ),
                                                        if (pkg.isOnSale) ...[
                                                          const SizedBox(width: 8),
                                                          Container(
                                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                            decoration: BoxDecoration(
                                                              color: const Color(0xFFE11D48).withValues(alpha: 0.15),
                                                              border: Border.all(color: const Color(0xFFE11D48).withValues(alpha: 0.3)),
                                                              borderRadius: BorderRadius.circular(6),
                                                            ),
                                                            child: Text(
                                                              '-${pkg.discountPercent}%',
                                                              style: const TextStyle(
                                                                color: Color(0xFFF43F5E),
                                                                fontSize: 9,
                                                                fontWeight: FontWeight.w900,
                                                                fontFamily: 'Cairo',
                                                              ),
                                                            ),
                                                          ),
                                                        ],
                                                      ],
                                                    ),
                                                    if (localizedNote != null && localizedNote.isNotEmpty) ...[
                                                      const SizedBox(height: 4),
                                                      Row(
                                                        children: [
                                                          Icon(Icons.info_outline, size: 12, color: mutedTextColor),
                                                          const SizedBox(width: 4),
                                                          Expanded(
                                                            child: Text(
                                                              localizedNote,
                                                              style: TextStyle(
                                                                color: mutedTextColor,
                                                                fontSize: 11,
                                                              ),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ],
                                                    if (pkg.isOnSale && _getRemainingPromoTime(pkg.promotionEndDate, isAr) != null) ...[
                                                      const SizedBox(height: 4),
                                                      Row(
                                                        children: [
                                                          const Icon(Icons.timer_outlined, size: 12, color: Color(0xFFF43F5E)),
                                                          const SizedBox(width: 4),
                                                          Text(
                                                            _getRemainingPromoTime(pkg.promotionEndDate, isAr)!,
                                                            style: const TextStyle(
                                                              color: Color(0xFFF43F5E),
                                                              fontSize: 10,
                                                              fontWeight: FontWeight.bold,
                                                              fontFamily: 'Cairo',
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                              Column(
                                                crossAxisAlignment: CrossAxisAlignment.end,
                                                children: [
                                                  if (pkg.isOnSale) ...[
                                                    Text(
                                                      NumberFormat.decimalPattern('en').format(pkg.price),
                                                      style: TextStyle(
                                                        color: isDark ? Colors.white38 : Colors.black38,
                                                        fontWeight: FontWeight.bold,
                                                        decoration: TextDecoration.lineThrough,
                                                        fontSize: 11,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 4),
                                                  ],
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(
                                                        horizontal: 10, vertical: 6),
                                                    decoration: BoxDecoration(
                                                      color: AppColors.gold.withValues(alpha: selected ? 0.2 : 0.08),
                                                      borderRadius: BorderRadius.circular(10),
                                                      border: Border.all(
                                                        color: AppColors.gold.withValues(alpha: selected ? 0.4 : 0.0),
                                                        width: 1,
                                                      ),
                                                    ),
                                                    child: Row(
                                                      mainAxisSize: MainAxisSize.min,
                                                      children: [
                                                        Text(
                                                          NumberFormat.decimalPattern('en').format(pkg.isOnSale ? pkg.discountPrice ?? pkg.price : pkg.price),
                                                          style: const TextStyle(
                                                            color: AppColors.gold,
                                                            fontWeight: FontWeight.w900,
                                                            fontSize: 14,
                                                          ),
                                                        ),
                                                        const SizedBox(width: 4),
                                                        Image.asset('assets/images/nishan_coin.png', width: 24, height: 24),
                                                      ],
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                                childCount: game.packages.length,
                              ),
                            ),
                          ),
              ],
            ),
          ],
        ),
      ),
          
          // Bottom Sticky "Continue" Area
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.only(left: 16, right: 16, top: 12, bottom: 20),
              decoration: BoxDecoration(
                color: bgColor,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, -4),
                  )
                ],
              ),
              child: SafeArea(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: double.infinity,
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: _canContinue ? context.dynamicPrimaryGradient : null,
                    color: _canContinue ? null : (isDark ? Colors.white10 : Colors.black12),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: _canContinue
                        ? [
                            BoxShadow(
                              color: context.dynamicPrimary.withValues(alpha: 0.3),
                              blurRadius: 8,
                              offset: const Offset(0, 4),
                            ),
                          ]
                        : [],
                  ),
                  child: ElevatedButton(
                    onPressed: _isLoading || !_canContinue ? null : () => _showBottomSheetWizard(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      foregroundColor: Colors.white,
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white)))
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                context.tr('continue_action'),
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              SizedBox(width: 8),
                              Icon(Icons.arrow_forward_rounded, size: 20),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
