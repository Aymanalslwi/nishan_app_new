import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../../models/user.dart';
import '../../utils/notifications.dart';
import '../../l10n/app_translations.dart';

enum _GS { intro, playing, done }

class ArenaDoorsDialog extends StatefulWidget {
  final User user;
  final int currentTier4Points;
  final Function(int) onGameFinished;

  const ArenaDoorsDialog({
    Key? key,
    required this.user,
    required this.currentTier4Points,
    required this.onGameFinished,
  }) : super(key: key);

  @override
  State<ArenaDoorsDialog> createState() => _ArenaDoorsDialogState();
}

class _ArenaDoorsDialogState extends State<ArenaDoorsDialog> with TickerProviderStateMixin {
  _GS _gs = _GS.intro;
  bool _adLoad = false;
  Ticker? _ticker;

  // Board Game State
  int _droneSquare = 1; // start at 1
  int _rollsLeft = 5;
  int _tickets = 9;
  int _points = 21; // progress out of 30
  int _score = 0; // accumulated score

  // Dice simulation state
  bool _isRolling = false;
  List<int> _diceValues = [1, 2, 3];
  double _rollAnimationValue = 0.0;
  AnimationController? _diceController;

  // Board board config: 5x5 grid (1 to 25)
  // Jump pads (Green sci-fi) move player forward
  // Landmines (Red warnings) move player backward
  final Map<int, int> _jumpPads = {
    3: 8,
    7: 15,
    12: 19,
    16: 22,
  };
  final Map<int, int> _landmines = {
    6: 2,
    11: 5,
    17: 10,
    23: 18,
  };

  // Game loop elapsed time (for animations/glowing effects)
  double _time = 0.0;

  @override
  void initState() {
    super.initState();
    _diceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _diceController?.dispose();
    super.dispose();
  }

  void _startGame() {
    setState(() {
      _gs = _GS.playing;
      _droneSquare = 1;
      _rollsLeft = 5;
      _score = 0;
      _tickets = 9;
      _points = 21;
      _time = 0.0;
    });

    _ticker?.dispose();
    _ticker = createTicker((elapsed) {
      if (!mounted || _gs != _GS.playing) return;
      setState(() {
        _time = elapsed.inMilliseconds / 1000.0;
      });
    });
    _ticker!.start();
  }

  void _rollDice() {
    if (_isRolling || _rollsLeft <= 0 || _gs != _GS.playing) return;

    setState(() {
      _isRolling = true;
      _rollsLeft--;
    });

    _diceController!.reset();
    _diceController!.forward().then((_) {
      if (!mounted) return;

      final rng = Random();
      int die1 = rng.nextInt(6) + 1;
      int die2 = rng.nextInt(6) + 1;
      int die3 = rng.nextInt(6) + 1;

      setState(() {
        _diceValues = [die1, die2, die3];
        _isRolling = false;

        // Sum the dice
        int steps = die1 + die2 + die3;
        _movePlayer(steps);
      });
    });

    // Randomize dice values during rotation
    Timer.periodic(const Duration(milliseconds: 80), (timer) {
      if (!_isRolling) {
        timer.cancel();
        return;
      }
      if (mounted) {
        setState(() {
          final rng = Random();
          _diceValues = [
            rng.nextInt(6) + 1,
            rng.nextInt(6) + 1,
            rng.nextInt(6) + 1,
          ];
        });
      }
    });
  }

  void _movePlayer(int steps) {
    int target = _droneSquare + steps;
    if (target > 25) {
      // Bounce back logic or just cap at 25
      target = 25 - (target - 25);
    }
    if (target < 1) target = 1;

    setState(() {
      _droneSquare = target;
    });

    // Check features with delay for neat transition feel
    Future.delayed(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      
      if (_jumpPads.containsKey(_droneSquare)) {
        int next = _jumpPads[_droneSquare]!;
        _showEventDialog(context.tr('arena_jump_pad_title'), context.tr('arena_jump_pad_desc').replaceAll('{next}', next.toString()), Colors.amberAccent);
        setState(() {
          _droneSquare = next;
        });
      } else if (_landmines.containsKey(_droneSquare)) {
        int next = _landmines[_droneSquare]!;
        _showEventDialog(context.tr('arena_landmine_title'), context.tr('arena_landmine_desc').replaceAll('{next}', next.toString()), Colors.redAccent);
        setState(() {
          _droneSquare = next;
        });
      } else if (_droneSquare == 25) {
        // Supply Crate reached!
        setState(() {
          _score += 15;
          _points = (_points + 5).clamp(0, 30);
          _tickets += 3;
          _droneSquare = 1; // loop or finish
        });
        _showEventDialog(context.tr('arena_supply_crate_title'), context.tr('arena_supply_crate_desc'), Colors.amberAccent);
      }

      // Check game end conditions
      if (_rollsLeft <= 0) {
        Future.delayed(const Duration(seconds: 1), () {
          if (mounted) setState(() => _gs = _GS.done);
        });
      }
    });
  }

  void _showEventDialog(String title, String desc, Color accent) {
    if (accent == Colors.redAccent) {
      AppNotifications.showError(context, '$title\n$desc');
    } else if (accent == Colors.amberAccent) {
      AppNotifications.showPointsEarned(context, 15, customMessage: title);
    } else {
      AppNotifications.showSuccess(context, '$title\n$desc');
    }
  }

  @override
  Widget build(BuildContext c) {
    return Container(
      height: MediaQuery.of(c).size.height * 0.94,
      decoration: const BoxDecoration(
        color: Color(0xFF0B0E14),
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: Column(children: [
        const SizedBox(height: 12),
        Container(width: 44, height: 5, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(10))),
        const SizedBox(height: 12),
        Expanded(child: _page()),
      ]),
    );
  }

  Widget _page() {
    if (_gs == _GS.intro) return _intro();
    if (_gs == _GS.playing) return _game();
    return _result();
  }

  Widget _intro() {
    final avail = (30 - widget.currentTier4Points).clamp(0, 30);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.green.withOpacity(0.12),
              border: Border.all(color: Colors.green.withOpacity(0.5), width: 2),
            ),
            child: const Icon(Icons.grid_on, size: 60, color: Colors.amberAccent),
          ),
          const SizedBox(height: 18),
          Text(
            context.tr('arena_title'),
            style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold, fontFamily: 'Outfit'),
          ),
          const SizedBox(height: 10),
          Text(
            avail > 0 ? context.tr('points_remaining_today').replaceAll('{avail}', avail.toString()) : context.tr('daily_limit_reached_play_for_fun'),
            style: TextStyle(color: avail > 0 ? Colors.amberAccent : Colors.orangeAccent, fontSize: 14, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 22),
          _r('🚀', context.tr('arena_jump_pad_desc_intro')),
          _r('💥', context.tr('arena_landmine_desc_intro')),
          _r('🎁', context.tr('arena_supply_crate_desc_intro')),
          _r('🎲', context.tr('arena_roll_dice_desc_intro')),
          const SizedBox(height: 28),
          _adLoad
              ? const CircularProgressIndicator(color: Colors.amberAccent)
              : SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      setState(() => _adLoad = true);
                      await Future.delayed(const Duration(seconds: 2));
                      if (mounted) {
                        setState(() => _adLoad = false);
                        _startGame();
                      }
                    },
                    icon: const Icon(Icons.play_circle_fill, color: Colors.white),
                    label: Text(context.tr('enter_challenge_watch_ad'), style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1E88E5),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                ),
          TextButton(onPressed: () => Navigator.pop(context), child: Text(context.tr('close'), style: const TextStyle(color: Colors.grey))),
        ],
      ),
    );
  }

  Widget _r(String e, String t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Text(e, style: const TextStyle(fontSize: 17)),
            const SizedBox(width: 10),
            Expanded(child: Text(t, style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.4))),
          ],
        ),
      );

  Widget _game() {
    return Column(
      children: [
        // Top UI Dashboard
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Logo
              Row(
                children: [
                  const Icon(Icons.gps_fixed, color: Colors.amberAccent, size: 18),
                  const SizedBox(width: 4),
                  const Text(
                    'NISHAN',
                    style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1.2),
                  ),
                ],
              ),
              // Golden Tickets
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF161B22),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.amberAccent.withOpacity(0.5)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.confirmation_num, color: Colors.amberAccent, size: 14),
                    const SizedBox(width: 4),
                    Text('Tickets: $_tickets', style: const TextStyle(color: Colors.amberAccent, fontSize: 12, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
              // Progress Points bar
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('$_points/30 pts', style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 2),
                  Container(
                    width: 70,
                    height: 6,
                    decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(3)),
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: (_points / 30).clamp(0.0, 1.0),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.amberAccent,
                          borderRadius: BorderRadius.circular(3),
                          boxShadow: [
                            BoxShadow(color: Colors.amberAccent.withOpacity(0.5), blurRadius: 4),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // 5x5 board custom paint widget
        Expanded(
          child: Center(
            child: Container(
              width: 320,
              height: 320,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFF10141D),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF1F2937), width: 2),
              ),
              child: CustomPaint(
                painter: _BoardPainter(
                  droneSquare: _droneSquare,
                  jumpPads: _jumpPads,
                  landmines: _landmines,
                  time: _time,
                ),
                size: const Size(312, 312),
              ),
            ),
          ),
        ),

        const SizedBox(height: 10),

        // Bottom UI Actions (Roll and Dice indicators)
        Container(
          padding: const EdgeInsets.all(16),
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFF161C24),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withOpacity(0.05)),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Rolls indicator
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.tr('rolls_left_ar'), style: const TextStyle(color: Colors.white38, fontSize: 11)),
                      Text('Rolls Left: $_rollsLeft', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  // Dice panel
                  Row(
                    children: [
                      _buildDiceElement(_diceValues[0], _isRolling, 0),
                      const SizedBox(width: 6),
                      _buildDiceElement(_diceValues[1], _isRolling, 1),
                      const SizedBox(width: 6),
                      _buildDiceElement(_diceValues[2], _isRolling, 2),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _rollDice,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amberAccent[700],
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    elevation: 8,
                    shadowColor: Colors.amberAccent.withOpacity(0.4),
                  ),
                  child: Text(
                    _isRolling ? context.tr('rolling_dice') : 'ROLL DICE 🎲',
                    style: const TextStyle(color: Colors.black, fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1.5),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDiceElement(int val, bool rolling, int index) {
    // Give one of the dice rotating animation effect if rolling
    bool isThisRolling = rolling && index == 0;
    return RotationTransition(
      turns: isThisRolling ? _diceController! : const AlwaysStoppedAnimation(0),
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: Colors.amberAccent[700],
          borderRadius: BorderRadius.circular(8),
          boxShadow: [
            BoxShadow(color: Colors.amberAccent.withOpacity(0.3), blurRadius: 6, spreadRadius: 1),
          ],
        ),
        child: Center(
          child: Text(
            val.toString(),
            style: const TextStyle(color: Colors.black, fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }

  Widget _result() {
    final cap = (30 - widget.currentTier4Points).clamp(0, 30);
    final pts = _score.clamp(0, cap);
    return Padding(
      padding: const EdgeInsets.all(26),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.emoji_events, color: Colors.amberAccent, size: 76),
          const SizedBox(height: 14),
          Text(context.tr('tactical_round_ended'), style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(context.tr('tactical_round_score').replaceAll('{score}', _score.toString()), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white54, fontSize: 14)),
          const SizedBox(height: 26),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.black38,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.amberAccent.withOpacity(0.4)),
            ),
            child: Column(
              children: [
                Text(context.tr('round_winnings'), style: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 12)),
                const SizedBox(height: 4),
                Text(context.tr('plus_points').replaceAll('{score}', _score.toString()), style: const TextStyle(color: Colors.amberAccent, fontSize: 32, fontWeight: FontWeight.bold)),
                Text(context.tr('plus_golden_tickets').replaceAll('{tickets}', _tickets.toString()), style: const TextStyle(color: Colors.amberAccent, fontSize: 14)),
              ],
            ),
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: () {
                widget.onGameFinished(pts);
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD4AF37),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: Text(context.tr('claim_rewards_and_return'), style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }
}

class _BoardPainter extends CustomPainter {
  final int droneSquare;
  final Map<int, int> jumpPads;
  final Map<int, int> landmines;
  final double time;

  const _BoardPainter({
    required this.droneSquare,
    required this.jumpPads,
    required this.landmines,
    required this.time,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double cellW = size.width / 5;
    final double cellH = size.height / 5;

    // Draw Grid Squares
    for (int row = 0; row < 5; row++) {
      for (int col = 0; col < 5; col++) {
        // Calculate cell number in boustrophedon (snake layout)
        int index;
        if (row % 2 == 0) {
          index = (4 - row) * 5 + col + 1;
        } else {
          index = (4 - row) * 5 + (4 - col) + 1;
        }

        final double left = col * cellW;
        final double top = row * cellH;
        final rect = Rect.fromLTWH(left + 2, top + 2, cellW - 4, cellH - 4);

        // Draw tactical square base
        final squarePaint = Paint()
          ..color = (index == droneSquare)
              ? const Color(0xFF0A3780)
              : const Color(0xFF0F172A)
          ..style = PaintingStyle.fill;
        canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(6)), squarePaint);

        // Grid board border lines with glow accent
        final borderPaint = Paint()
          ..color = const Color(0xFF334155)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0;
        canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(6)), borderPaint);

        // Grid index label
        final TextPainter textPainter = TextPainter(
          text: TextSpan(
            text: index.toString(),
            style: const TextStyle(color: Colors.white24, fontSize: 10, fontWeight: FontWeight.bold),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        textPainter.paint(canvas, Offset(left + 6, top + 6));

        // Draw Supply Loot Box (Square 25)
        if (index == 25) {
          final pulse = 0.5 + 0.5 * sin(time * 6.0);
          final boxPaint = Paint()
            ..color = Colors.amberAccent.withOpacity(0.2 + pulse * 0.15)
            ..style = PaintingStyle.fill;
          canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(6)), boxPaint);

          // Draw Golden Lootbox graphics
          final lootPaint = Paint()
            ..color = Colors.amberAccent
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0;
          canvas.drawRect(Rect.fromLTWH(left + cellW * 0.25, top + cellH * 0.25, cellW * 0.5, cellH * 0.5), lootPaint);
          canvas.drawLine(Offset(left + cellW * 0.25, top + cellH * 0.25), Offset(left + cellW * 0.75, top + cellH * 0.75), lootPaint);
        }

        // Draw Jump Pads (Moving forward)
        if (jumpPads.containsKey(index)) {
          final glow = 0.3 * sin(time * 5.0 + index).abs();
          final padPaint = Paint()
            ..color = Colors.amberAccent.withOpacity(0.5 + glow)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5;
          canvas.drawCircle(Offset(left + cellW / 2, top + cellH / 2), cellW * 0.25, padPaint);

          // Draw inner arrow pointing forward
          final path = Path()
            ..moveTo(left + cellW / 2, top + cellH * 0.3)
            ..lineTo(left + cellW * 0.35, top + cellH * 0.6)
            ..lineTo(left + cellW * 0.65, top + cellH * 0.6)
            ..close();
          canvas.drawPath(path, Paint()..color = Colors.amberAccent.withOpacity(0.7));
        }

        // Draw Landmines (Moving backward)
        if (landmines.containsKey(index)) {
          final glowRed = 0.4 * sin(time * 7.0 + index).abs();
          final minePaint = Paint()
            ..color = Colors.redAccent.withOpacity(0.6 + glowRed)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5;

          // Hazard symbol inside square
          canvas.drawRect(Rect.fromLTWH(left + cellW * 0.3, top + cellH * 0.3, cellW * 0.4, cellH * 0.4), minePaint);
          canvas.drawLine(Offset(left + cellW * 0.3, top + cellH * 0.3), Offset(left + cellW * 0.7, top + cellH * 0.7), minePaint);
        }

        // Draw Drone (Futuristic Hovering Piece over Square)
        if (index == droneSquare) {
          final hoverOffset = 3.0 * sin(time * 6.0);
          final droneCx = left + cellW / 2;
          final droneCy = top + cellH / 2 + hoverOffset;

          // Glowing shadow ring underneath drone
          final shadowPaint = Paint()
            ..color = Colors.cyanAccent.withOpacity(0.3)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
          canvas.drawOval(
              Rect.fromCenter(center: Offset(droneCx, top + cellH / 2 + 10), width: cellW * 0.4, height: cellH * 0.15), shadowPaint);

          // Futuristic Drone Body (Sci-fi Cross structure)
          final bodyPaint = Paint()
            ..color = Colors.cyanAccent
            ..style = PaintingStyle.fill;
          canvas.drawCircle(Offset(droneCx, droneCy), 6.0, bodyPaint);

          final armPaint = Paint()
            ..color = const Color(0xFF64748B)
            ..strokeWidth = 2.0;
          canvas.drawLine(Offset(droneCx - 10, droneCy - 6), Offset(droneCx + 10, droneCy + 6), armPaint);
          canvas.drawLine(Offset(droneCx - 10, droneCy + 6), Offset(droneCx + 10, droneCy - 6), armPaint);

          // Rotors (Glowing green indicators)
          final rotorPaint = Paint()..color = Colors.amberAccent;
          canvas.drawCircle(Offset(droneCx - 10, droneCy - 6), 2, rotorPaint);
          canvas.drawCircle(Offset(droneCx + 10, droneCy - 6), 2, rotorPaint);
          canvas.drawCircle(Offset(droneCx - 10, droneCy + 6), 2, rotorPaint);
          canvas.drawCircle(Offset(droneCx + 10, droneCy + 6), 2, rotorPaint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BoardPainter oldDelegate) {
    return oldDelegate.droneSquare != droneSquare || oldDelegate.time != time;
  }
}
