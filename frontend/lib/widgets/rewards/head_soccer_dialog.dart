import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';
import '../../utils/app_theme.dart';
import 'head_soccer_game.dart';
import '../points_success_dialog.dart';
import '../../l10n/app_translations.dart';

class HeadSoccerDialog extends StatefulWidget {
  const HeadSoccerDialog({super.key});

  @override
  State<HeadSoccerDialog> createState() => _HeadSoccerDialogState();
}

class _HeadSoccerDialogState extends State<HeadSoccerDialog> {
  bool _isPlaying = false;

  void _startGame() {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final user = authProvider.user;
    if (user == null) return;

    // Navigate to full screen game, passing the avatar
    Navigator.of(context).push(
      PageRouteBuilder(
        opaque: true,
        barrierColor: Colors.black,
        pageBuilder: (_, __, ___) => HeadSoccerGame(
          avatarUrl: user.avatarUrl,
          onGameFinished: (int points) async {
            await _submitScore(points);
          },
        ),
        transitionDuration: const Duration(milliseconds: 300),
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    ).then((_) {
      // If the game screen was closed without finishing (e.g. back button),
      // we just reset the state. If it was finished, _submitScore handles popping.
      if (mounted && !_isProcessing) {
        Navigator.pop(context);
      }
    });
  }

  bool _isProcessing = false;

  Future<void> _submitScore(int points) async {
    if (!mounted) return;
    setState(() => _isProcessing = true);
    
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final token = authProvider.token;
    if (token == null) return;

    final result = await ApiService.playGame(token, context.tr('head_soccer_title'), points: points);
    
    if (mounted) {
      setState(() => _isProcessing = false);
      if (result['status'] == 'success') {
        int earned = result['points_won'] ?? points;
        _showSuccessDialog(earned);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result['message'] ?? context.tr('error_adding_points'))),
        );
        Navigator.pop(context);
      }
    }
  }

  void _showSuccessDialog(int points) {
    if (!mounted) return;
    
    // In HeadSoccer: 5 = Win, 1 = Tie, 0 = Loss
    bool won = points == 5;
    bool tie = points == 1;
    bool lost = points == 0;
    
    Navigator.pop(context, true);
    
    String title = context.tr('won_head_soccer');
    if (tie) title = context.tr('tie_head_soccer');
    else if (lost) title = context.tr('loss_head_soccer');

    PointsSuccessDialog.show(
      context,
      title: title,
      points: points,
      pointsLabel: context.tr('point_suffix'),
      gameName: context.tr('head_soccer_title'),
      onDoubleRewardAdWatched: won ? () async {} : null,
      onLossAdWatched: lost ? () async {} : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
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
              color: Colors.green.withValues(alpha: isDark ? 0.2 : 0.08),
              blurRadius: 30,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [Color(0xFF1a6b2f), Color(0xFF2ecc71)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(color: const Color(0xFF2ecc71).withValues(alpha: isDark ? 0.5 : 0.25), blurRadius: 20),
                  ],
                ),
                child: const Icon(Icons.sports_soccer, size: 56, color: Colors.white),
              ),
              const SizedBox(height: 20),
              Text(
                context.tr('football_challenge_title'),
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : AppColors.darkSurface,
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
              const SizedBox(height: 16),
              Text(
                context.tr('head_soccer_desc'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14, 
                  color: isDark ? Colors.white70 : AppColors.lightTextMuted, 
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: _isPlaying ? null : _startGame,
                  icon: const Icon(Icons.confirmation_number_rounded),
                  label: Text(
                    context.tr('play_now_deduct_ticket'),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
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
