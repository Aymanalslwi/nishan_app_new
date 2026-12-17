import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../services/api_service.dart';
import '../utils/app_theme.dart';
import '../utils/notifications.dart';
import 'brand_marks.dart';

class AccountShareCardDialog extends StatefulWidget {
  final String gameKey;
  final Map<String, dynamic> data;
  final bool watchedRewardedAd;

  const AccountShareCardDialog({
    super.key,
    required this.gameKey,
    required this.data,
    required this.watchedRewardedAd,
  });

  static Future<void> show(
    BuildContext context, {
    required String gameKey,
    required Map<String, dynamic> data,
    required bool watchedRewardedAd,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => AccountShareCardDialog(
        gameKey: gameKey,
        data: data,
        watchedRewardedAd: watchedRewardedAd,
      ),
    );
  }

  @override
  State<AccountShareCardDialog> createState() => _AccountShareCardDialogState();
}

class _AccountShareCardDialogState extends State<AccountShareCardDialog> {
  static const MethodChannel _mediaChannel = MethodChannel('com.nishan.official/media');
  final GlobalKey _cardBoundaryKey = GlobalKey();
  bool _isSaving = false;
  bool _savedOnce = false;

  Future<void> _captureAndSaveCard() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    final isAr = Localizations.localeOf(context).languageCode == 'ar';

    try {
      await Future.delayed(const Duration(milliseconds: 120));
      final boundary = _cardBoundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) throw Exception('Boundary not ready');

      final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) throw Exception('PNG encode failed');
      final bytes = byteData.buffer.asUint8List();

      final safeId = (widget.data['account_id'] ?? 'card')
          .toString()
          .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');
      final fileName = 'nishan_${widget.gameKey}_${safeId}_${DateTime.now().millisecondsSinceEpoch}.png';

      await _mediaChannel.invokeMethod<String>('savePngToGallery', {
        'bytes': bytes,
        'fileName': fileName,
      });

      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _savedOnce = true;
      });
      AppNotifications.showSuccess(
        context,
        isAr ? '📸 تم حفظ بطاقة الحساب في المعرض (Pictures/Nishan Cards)!' : '📸 Account Card saved to Gallery!',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      AppNotifications.showError(
        context,
        isAr ? 'تعذر حفظ الصورة بالمعرض: $e' : 'Could not save card: $e',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RepaintBoundary(
              key: _cardBoundaryKey,
              child: _CollectibleCardCanvas(
                gameKey: widget.gameKey,
                data: widget.data,
                isAr: isAr,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: _isSaving ? null : _captureAndSaveCard,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _savedOnce ? const Color(0xFF10B981) : AppColors.gold,
                        foregroundColor: _savedOnce ? Colors.white : const Color(0xFF0F172A),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        elevation: 6,
                      ),
                      icon: _isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0F172A)),
                            )
                          : Icon(_savedOnce ? Icons.check_circle_rounded : Icons.download_rounded),
                      label: Text(
                        _isSaving
                            ? (isAr ? 'جاري التصدير HD...' : 'Exporting HD...')
                            : (_savedOnce
                                ? (isAr ? 'تم الحفظ بالمعرض ✓' : 'Saved to Gallery ✓')
                                : (isAr ? 'حفظ البطاقة بالمعرض' : 'Save HD Card')),
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, fontFamily: 'Cairo'),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: const Color(0xFF091834).withValues(alpha: 0.9),
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white24),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: Text(
                      isAr ? 'إغلاق' : 'Close',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontFamily: 'Cairo'),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CollectibleCardCanvas extends StatelessWidget {
  final String gameKey;
  final Map<String, dynamic> data;
  final bool isAr;

  const _CollectibleCardCanvas({
    required this.gameKey,
    required this.data,
    required this.isAr,
  });

  @override
  Widget build(BuildContext context) {
    final isFF = gameKey == 'free_fire';
    final ff = data['ff_full'] as Map<String, dynamic>?;
    final stats = (data['stats'] as List?)?.whereType<Map>().toList() ?? [];
    final ranks = (data['ranks'] as List?)?.whereType<Map>().toList() ?? [];

    final nickname = BrandMarks.cleanDisplayText((data['nickname'] ?? 'Player').toString());
    final accountId = (data['account_id'] ?? '-').toString();
    final region = BrandMarks.cleanDisplayText((data['region'] ?? '').toString());
    final avatarUrl = ApiService.resolveMediaUrl(data['avatar']?.toString());
    final bannerUrl = ApiService.resolveMediaUrl(data['banner_url']?.toString());
    final pinUrl = ApiService.resolveMediaUrl(data['pin_url']?.toString());
    final hasV = (ff != null && ff['has_v_badge'] == true) || data['verified'] == true;
    final bioRaw = (data['bio'] ?? '').toString().trim();
    final bio = (bioRaw == '-' || bioRaw == 'لا يوجد توقيع') ? '' : BrandMarks.cleanDisplayText(bioRaw);

    final primaryAccent = isFF ? const Color(0xFFF59E0B) : const Color(0xFF38BDF8);
    final secondaryAccent = isFF ? const Color(0xFFEA580C) : const Color(0xFFF43F5E);
    final topStats = stats.take(6).toList();

    return Container(
      width: 360,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF030B1D), Color(0xFF081F4A), Color(0xFF041028)],
        ),
        border: Border.all(color: primaryAccent.withValues(alpha: 0.78), width: 2.0),
        boxShadow: [
          BoxShadow(color: primaryAccent.withValues(alpha: 0.25), blurRadius: 24, spreadRadius: 1),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // Top banner / light flare overlay
          if (bannerUrl.isNotEmpty)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 120,
              child: Opacity(
                opacity: 0.28,
                child: CachedNetworkImage(
                  imageUrl: bannerUrl,
                  httpHeaders: const {'User-Agent': 'Mozilla/5.0'},
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            ),
          Positioned(
            top: -50,
            right: -40,
            child: Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [primaryAccent.withValues(alpha: 0.30), Colors.transparent],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -40,
            left: -40,
            child: Container(
              width: 160,
              height: 160,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [secondaryAccent.withValues(alpha: 0.22), Colors.transparent],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Brand ribbon
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [primaryAccent, secondaryAccent]),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isFF ? Icons.local_fire_department_rounded : Icons.music_note_rounded,
                            size: 13.5,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isFF ? 'NISHAN PRO PASS' : 'NISHAN CREATOR CARD',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      'nishan-app.site',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.62),
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                // Profile hero
                Row(
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: primaryAccent, width: 2.2),
                            boxShadow: [
                              BoxShadow(color: primaryAccent.withValues(alpha: 0.35), blurRadius: 12),
                            ],
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: avatarUrl.isNotEmpty
                              ? CachedNetworkImage(
                                  imageUrl: avatarUrl,
                                  httpHeaders: const {'User-Agent': 'Mozilla/5.0', 'Referer': 'https://www.tiktok.com/'},
                                  fit: BoxFit.cover,
                                  errorWidget: (_, __, ___) => BrandMarks.platformLogo(gameKey, size: 72, radius: 16),
                                )
                              : BrandMarks.platformLogo(gameKey, size: 72, radius: 16),
                        ),
                        if (pinUrl.isNotEmpty)
                          Positioned(
                            bottom: -5,
                            right: -5,
                            child: Container(
                              width: 24,
                              height: 24,
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: const Color(0xFF091834),
                                borderRadius: BorderRadius.circular(7),
                                border: Border.all(color: AppColors.gold),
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
                                  nickname,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                              ),
                              if (hasV) ...[
                                const SizedBox(width: 5),
                                Icon(Icons.verified_rounded, size: 17, color: primaryAccent),
                              ],
                            ],
                          ),
                          const SizedBox(height: 5),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              _pillTag(isFF ? 'UID: $accountId' : accountId, primaryAccent),
                              if (region.isNotEmpty) _pillTag(region, Colors.white70),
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
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                    ),
                    child: Text(
                      bio,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white70, fontSize: 11),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                // Highlights Grid
                if (topStats.isNotEmpty)
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: topStats.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 7,
                      crossAxisSpacing: 7,
                      childAspectRatio: 2.55,
                    ),
                    itemBuilder: (_, idx) {
                      final st = topStats[idx];
                      final lbl = (st['label'] ?? '').toString();
                      final val = BrandMarks.cleanDisplayText((st['value'] ?? '-').toString());
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.07),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: primaryAccent.withValues(alpha: 0.25)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              lbl,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white60, fontSize: 9.5, fontWeight: FontWeight.w600),
                            ),
                            Text(
                              val,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w900,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                if (ranks.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: ranks.take(2).map((rk) {
                      final badgeUrl = ApiService.resolveMediaUrl(rk['badge_img']?.toString());
                      return Expanded(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                primaryAccent.withValues(alpha: 0.16),
                                Colors.white.withValues(alpha: 0.04),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: primaryAccent.withValues(alpha: 0.35)),
                          ),
                          child: Row(
                            children: [
                              if (badgeUrl.isNotEmpty)
                                CachedNetworkImage(
                                  imageUrl: badgeUrl,
                                  width: 28,
                                  height: 28,
                                  errorWidget: (_, __, ___) => Icon(Icons.shield_rounded, color: primaryAccent, size: 22),
                                )
                              else
                                Icon(Icons.shield_rounded, color: primaryAccent, size: 22),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      (rk['title'] ?? '-').toString(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900),
                                    ),
                                    Text(
                                      (rk['points'] ?? '').toString(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(color: primaryAccent, fontSize: 9.5, fontWeight: FontWeight.w800),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 12),
                // Signature Footer
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.34),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.verified_rounded, color: primaryAccent, size: 14),
                          const SizedBox(width: 5),
                          Text(
                            isAr ? 'موثّق عبر تطبيق نيشان' : 'Verified via Nishan App',
                            style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                      Text(
                        '★ NISHAN OFFICIAL',
                        style: TextStyle(
                          color: primaryAccent,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pillTag(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        text,
        style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w800),
      ),
    );
  }
}
