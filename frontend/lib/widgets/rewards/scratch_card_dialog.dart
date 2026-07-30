import 'dart:math';
import 'package:flutter/material.dart';
import 'package:scratcher/scratcher.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/api_service.dart';
import '../../utils/app_theme.dart';
import '../points_success_dialog.dart';
import '../../l10n/app_translations.dart';

class ScratchCardDialog extends StatefulWidget {
  const ScratchCardDialog({super.key});

  @override
  State<ScratchCardDialog> createState() => _ScratchCardDialogState();
}

class _ScratchCardDialogState extends State<ScratchCardDialog> {
  bool _isPlaying = false;
  bool _gameStarted = false;
  int _wonPoints = 0;
  
  late List<String> _board;
  late List<GlobalKey<ScratcherState>> _scratchKeys;
  late List<bool> _isScratched;

  bool _isRevealingAll = false;

  @override
  void initState() {
    super.initState();
    _scratchKeys = List.generate(9, (index) => GlobalKey<ScratcherState>()); // 3x3 grid
    _isScratched = List.generate(9, (index) => false);
  }

  Future<void> _startGame() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final token = authProvider.token;
    if (token == null) {
      Navigator.pop(context);
      return;
    }

    setState(() {
      _isPlaying = true;
    });

    final result = await ApiService.playGame(token, context.tr('scratch_card_title'));
    
    if (result['status'] == 'success') {
      _wonPoints = result['points_won'] ?? 1;
      
      _board = List.generate(9, (index) => ''); // We will fill the scratched one with the real prize
      
      setState(() {
        _gameStarted = true;
        _isPlaying = false;
        _isScratched = List.generate(9, (index) => false);
      });
    } else {
      setState(() => _isPlaying = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result['message'] ?? context.tr('general_error'))),
        );
        Navigator.pop(context);
      }
    }
  }

  Future<void> _handleScratchStart(int index) async {
    if (_isRevealingAll || _isScratched[index]) return;
    
    setState(() {
      _isScratched[index] = true;
      _board[index] = _wonPoints.toString();
    });
  }

  Future<void> _handleThreshold(int index) async {
    if (_isRevealingAll) return;
    
    setState(() {
      _isRevealingAll = true;
    });

    // Fill the rest of the board with fake numbers
    List<String> deck = ['0', '0', '0', '0', '1', '2', '3', '4', '5'];
    deck.remove(_wonPoints.toString());
    deck.shuffle(Random());
    int dIdx = 0;
    
    for (int i = 0; i < 9; i++) {
      if (i != index) {
        _board[i] = deck[dIdx++];
      }
    }

    // Reveal all
    for (int i = 0; i < 9; i++) {
      if (i != index) {
        _scratchKeys[i].currentState?.reveal(duration: const Duration(milliseconds: 300));
      }
    }

    await Future.delayed(const Duration(seconds: 2));

    if (mounted) {
      Navigator.pop(context, true);
      _showSuccessDialog(_wonPoints);
    }
  }

  void _showSuccessDialog(int points) {
    if (!mounted) return;
    bool won = points > 0;

    PointsSuccessDialog.show(
      context,
      title: won ? context.tr('won_scratch_card') : context.tr('loss_scratch_card'),
      points: points,
      pointsLabel: context.tr('point_suffix'),
      gameName: context.tr('scratch_card_title'),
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
                context.tr('scratch_card_title'),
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
              const SizedBox(height: 24),

              if (!_gameStarted) ...[
                if (_isPlaying)
                  CircularProgressIndicator(color: context.dynamicPrimary)
                else
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: _startGame,
                      icon: const Icon(Icons.confirmation_number_rounded),
                      label: Text(
                        context.tr('start_play_cost_1'),
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: context.dynamicPrimary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
              ] else ...[
                Text(
                  context.tr('choose_one_card_to_scratch'),
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: context.dynamicPrimary),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: min(MediaQuery.of(context).size.height * 0.4, 280),
                  child: GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                    ),
                    itemCount: 9,
                    itemBuilder: (context, index) {
                      return Scratcher(
                        key: _scratchKeys[index],
                        brushSize: 40,
                        threshold: 40,
                        color: isDark ? Colors.blueGrey.shade800 : Colors.blueGrey.shade300,
                        onScratchStart: () => _handleScratchStart(index),
                        onThreshold: () => _handleThreshold(index),
                        child: Container(
                          decoration: BoxDecoration(
                            color: isDark ? Colors.white10 : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: context.dynamicPrimary.withValues(alpha: 0.3), width: 2),
                          ),
                          child: Center(
                            child: Text(
                              _isScratched[index] || _isRevealingAll ? _board[index] : '',
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                                color: _board[index] == '0' ? Colors.grey : context.dynamicPrimary,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 16),
              if (!_isPlaying && !_isRevealingAll)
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
