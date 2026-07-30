import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_fortune_wheel/flutter_fortune_wheel.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/api_service.dart';
import '../../utils/app_theme.dart';
import '../points_success_dialog.dart';
import '../../l10n/app_translations.dart';

class LuckyWheelDialog extends StatefulWidget {
  const LuckyWheelDialog({super.key});

  @override
  State<LuckyWheelDialog> createState() => _LuckyWheelDialogState();
}

class _LuckyWheelDialogState extends State<LuckyWheelDialog> {
  final StreamController<int> _selected = StreamController<int>.broadcast();
  bool _isSpinning = false;
  bool _isSaving = false;
  
  final List<String> _items = ['0', '1', '2', '3', '4', '5'];
  
  final List<Color> _sliceColors = [
    const Color(0xFF607D8B), // 0 (Grey / Bomb color)
    const Color(0xFF00BCD4), // 1
    const Color(0xFF8BC34A), // 2
    const Color(0xFF4CAF50), // 3
    const Color(0xFFFF9800), // 4
    const Color(0xFFF44336), // 5
  ];

  @override
  void dispose() {
    _selected.close();
    super.dispose();
  }

  Future<void> _spinWheel() async {
    if (_isSpinning) return;

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final token = authProvider.token;
    if (token == null) {
      Navigator.pop(context);
      return;
    }

    setState(() {
      _isSpinning = true;
      _isSaving = true;
    });

    // Request points from backend (uses 1 ticket)
    final result = await ApiService.playGame(token, context.tr('lucky_wheel_title'));
    
    if (result['status'] == 'success') {
      int wonPoints = result['points_won'] ?? 1;
      
      // Find the index of the won points on the wheel
      int targetIndex = _items.indexOf(wonPoints.toString());
      if (targetIndex == -1) targetIndex = 0;

      // Animate the wheel to that index
      _selected.add(targetIndex);

      // Wait for wheel animation (approx 5 secs)
      await Future.delayed(const Duration(seconds: 5));

      setState(() => _isSaving = false);
      
      if (mounted) {
        _showSuccessDialog(wonPoints);
      }
    } else {
      // Failed to play (e.g., no tickets)
      setState(() {
        _isSpinning = false;
        _isSaving = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result['message'] ?? context.tr('general_error'))),
        );
        Navigator.pop(context);
      }
    }
  }

  void _showSuccessDialog(int points) {
    if (!mounted) return;
    bool won = points > 0;
    Navigator.pop(context, true);

    PointsSuccessDialog.show(
      context,
      title: won ? context.tr('won_lucky_wheel') : context.tr('better_luck_next_time'),
      points: points,
      pointsLabel: context.tr('point_suffix'),
      gameName: context.tr('lucky_wheel_title'),
      onDoubleRewardAdWatched: won ? () async {} : null,
      onLossAdWatched: !won ? () async {} : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
          ),
          boxShadow: [
            BoxShadow(
              color: context.dynamicPrimary.withValues(alpha: 0.2),
              blurRadius: 30,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                context.tr('amazing_lucky_wheel'),
                style: TextStyle(
                  color: isDark ? Colors.white : AppColors.darkSurface,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                context.tr('play_cost_one_ticket'),
                style: TextStyle(
                  color: isDark ? Colors.white60 : Colors.black54,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 32),
              SizedBox(
                height: min(MediaQuery.of(context).size.height * 0.35, 250),
                child: FortuneWheel(
                  selected: _selected.stream,
                  animateFirst: false,
                  items: [
                    for (int i = 0; i < _items.length; i++)
                      FortuneItem(
                        child: Text(
                          _items[i],
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        style: FortuneItemStyle(
                          color: _sliceColors[i % _sliceColors.length],
                          borderColor: Colors.black26,
                          borderWidth: 2,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              if (_isSaving)
                CircularProgressIndicator(color: context.dynamicPrimary)
              else
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: _isSpinning ? null : _spinWheel,
                    icon: const Icon(Icons.confirmation_number_rounded),
                    label: Text(
                      _isSpinning ? context.tr('spinning_now') : context.tr('spin_wheel_cost_1'),
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: context.dynamicPrimary,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: Colors.grey,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              if (!_isSpinning)
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(context.tr('close'), style: const TextStyle(color: Colors.grey)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
