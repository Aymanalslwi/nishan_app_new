import re

file_path = r'c:\Users\user\Desktop\aps\nishan_app_new\frontend\lib\screens\rewards_screen.dart'

with open(file_path, 'r', encoding='utf-8') as f:
    content = f.read()

# 1. Add import 'dart:ui' as ui;
if "import 'dart:ui' as ui;" not in content:
    content = content.replace("import 'dart:math' as math;", "import 'dart:math' as math;\nimport 'dart:ui' as ui;")

# 2. Add _PathPainter class at the end
path_painter_code = """

class _PathPainter extends CustomPainter {
  final double startX;
  final double endX;
  final Color color;
  final bool isCompleted;

  _PathPainter({required this.startX, required this.endX, required this.color, required this.isCompleted});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = isCompleted ? color : color.withValues(alpha: 0.3)
      ..strokeWidth = 6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path();
    final centerX = size.width / 2;
    // Map -1.0 -> 1.0 to screen bounds. 0.6 means 60% away from center
    final startPx = centerX + (startX * size.width * 0.4);
    final endPx = centerX + (endX * size.width * 0.4);

    path.moveTo(startPx, 0);
    path.cubicTo(
      startPx, size.height * 0.5,
      endPx, size.height * 0.5,
      endPx, size.height,
    );

    if (!isCompleted) {
      double dashWidth = 8, dashSpace = 8;
      double distance = 0;
      for (ui.PathMetric pathMetric in path.computeMetrics()) {
        while (distance < pathMetric.length) {
          canvas.drawPath(
            pathMetric.extractPath(distance, distance + dashWidth),
            paint,
          );
          distance += dashWidth + dashSpace;
        }
      }
    } else {
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _PathPainter oldDelegate) {
    return oldDelegate.startX != startX ||
           oldDelegate.endX != endX ||
           oldDelegate.color != color ||
           oldDelegate.isCompleted != isCompleted;
  }
}
"""
if "class _PathPainter" not in content:
    content += path_painter_code

# 3. Replace _buildTierCard and _connector with _buildMapNode and _mapConnector
# Use regex to find the block from "// ── Tier card ──" to "// ── Build ──"
pattern_card = re.compile(r'// ── Tier card ──.*?// ── Build ──', re.DOTALL)

replacement_card = """// ── Map Node ─────────────────────────────────────────────────────────────
  Widget _buildMapNode({
    required int index,
    required String title,
    required IconData icon,
    required bool isLocked,
    required bool isCompleted,
    required bool isActive,
    required VoidCallback onTap,
    String? progressText,
    Color? accentColor,
    required double alignmentX,
  }) {
    final isDark = Provider.of<ThemeProvider>(context, listen: false).isDark;
    final Color resolvedAccent = accentColor ?? (isDark ? AppColors.primary : AppColors.primaryDark);

    Color iconBgColor;
    Color iconColor;

    if (isCompleted) {
      iconBgColor = Colors.green.withValues(alpha: 0.15);
      iconColor = Colors.green;
    } else if (isActive) {
      iconBgColor = resolvedAccent.withValues(alpha: 0.15);
      iconColor = resolvedAccent;
    } else {
      iconBgColor = (isDark ? Colors.white : Colors.black).withValues(alpha: 0.05);
      iconColor = isDark ? AppColors.darkTextFaint : AppColors.lightTextFaint;
    }

    return Align(
      alignment: Alignment(alignmentX, 0),
      child: SizedBox(
        width: 140,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedBuilder(
              animation: _pulseController,
              builder: (context, child) {
                final double scale = isActive && !isLocked
                    ? 1.0 + (_pulseController.value * 0.08)
                    : 1.0;
                return Transform.scale(
                  scale: scale,
                  child: GestureDetector(
                    onTap: isLocked ? null : onTap,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 300),
                      opacity: isLocked ? 0.6 : 1.0,
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: iconBgColor,
                          shape: BoxShape.circle,
                          border: isActive
                              ? Border.all(color: resolvedAccent, width: 3)
                              : (isCompleted ? Border.all(color: Colors.green, width: 2) : Border.all(color: Colors.transparent, width: 2)),
                          boxShadow: isActive
                              ? [
                                  BoxShadow(
                                    color: resolvedAccent.withValues(alpha: 0.4),
                                    blurRadius: 12,
                                    spreadRadius: 2,
                                  ),
                                ]
                              : null,
                        ),
                        child: Icon(
                          isLocked ? Icons.lock_rounded : (isCompleted ? Icons.check_circle_rounded : icon),
                          color: iconColor,
                          size: 32,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (progressText != null && !isLocked) ...[
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isCompleted ? Colors.green.withValues(alpha: 0.12) : resolvedAccent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  progressText,
                  style: TextStyle(
                    color: isCompleted ? Colors.green : resolvedAccent,
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ── Connector line between tiers ─────────────────────────────────────────
  Widget _mapConnector(bool filled, {Color? color, required double startX, required double endX}) {
    final clr = filled ? (color ?? AppColors.primary) : (AppColors.darkTextFaint.withValues(alpha: 0.3));
    return SizedBox(
      height: 60,
      width: double.infinity,
      child: CustomPaint(
        painter: _PathPainter(startX: startX, endX: endX, color: clr, isCompleted: filled),
      ),
    );
  }

  // ── Build ──"""

content = pattern_card.sub(replacement_card, content)

# 4. Replace SliverList block
pattern_sliver = re.compile(r'sliver: SliverList\(\s*delegate: SliverChildListDelegate\(\[\s*_buildTierCard\(.*?const SizedBox\(height: 24\),\s*\]\),\s*\),', re.DOTALL)

replacement_sliver = """sliver: SliverToBoxAdapter(
                  child: Column(
                    children: [
                      const SizedBox(height: 10),
                      _buildMapNode(
                        index: 1,
                        title: 'البداية السريعة',
                        icon: Icons.play_circle_outline_rounded,
                        isLocked: false,
                        isCompleted: tier1Completed,
                        isActive: !tier1Completed,
                        progressText: '$displayTier1Points/${AppConstants.tier1MaxPoints}',
                        onTap: () => _showStarterSystemSheet(progress),
                        accentColor: AppColors.accent,
                        alignmentX: 0.0,
                      ),
                      _mapConnector(tier1Completed, color: AppColors.accent, startX: 0.0, endX: -0.6),
                      _buildMapNode(
                        index: 2,
                        title: 'عجلة الحظ',
                        icon: Icons.casino_rounded,
                        isLocked: tier2Locked,
                        isCompleted: tier2Completed,
                        isActive: !tier2Locked && !tier2Completed,
                        progressText: '${progress.tier2Points}/${AppConstants.tier2MaxPoints}',
                        onTap: () => _showLuckyWheelSheet(progress),
                        accentColor: AppColors.primary,
                        alignmentX: -0.6,
                      ),
                      _mapConnector(tier2Completed, color: AppColors.primary, startX: -0.6, endX: 0.6),
                      _buildMapNode(
                        index: 3,
                        title: 'بطاقة الخدش',
                        icon: Icons.style_rounded,
                        isLocked: tier3Locked,
                        isCompleted: tier3Completed,
                        isActive: !tier3Locked && !tier3Completed,
                        progressText: '${progress.tier3Points}/${AppConstants.tier3MaxPoints}',
                        onTap: () => _showScratchCardSheet(progress),
                        accentColor: AppColors.secondary,
                        alignmentX: 0.6,
                      ),
                      _mapConnector(tier3Completed, color: AppColors.secondary, startX: 0.6, endX: 0.0),
                      _buildMapNode(
                        index: 4,
                        title: 'تحدي Head Soccer',
                        icon: Icons.sports_soccer_rounded,
                        isLocked: tier4Locked,
                        isCompleted: tier4Completed,
                        isActive: !tier4Locked && !tier4Completed,
                        progressText: '${progress.tier4Points}/${AppConstants.tier4MaxPoints}',
                        onTap: () {
                          if (!tier4Locked) _showHeadSoccerSheet(user, progress);
                        },
                        accentColor: AppColors.gold,
                        alignmentX: 0.0,
                      ),
                      _mapConnector(false, color: AppColors.gold, startX: 0.0, endX: 0.0),
                      _buildPremiumReservoirCard(
                        isLocked: tier5Locked,
                        isCompleted: tier5Completed,
                        isActive: !tier5Locked && !tier5Completed,
                        progress: progress,
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),"""

content = pattern_sliver.sub(replacement_sliver, content)

with open(file_path, 'w', encoding='utf-8') as f:
    f.write(content)

print("Done")
