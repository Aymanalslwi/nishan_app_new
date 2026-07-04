import 'dart:math';
import 'package:flutter/material.dart';
import '../../l10n/app_translations.dart';

class LuckyBallDialog extends StatefulWidget {
  final VoidCallback onAdWatched;

  const LuckyBallDialog({super.key, required this.onAdWatched});

  @override
  State<LuckyBallDialog> createState() => _LuckyBallDialogState();
}

enum BallPitState { idle, shaking, selecting, revealing, opened }

class _LuckyBallDialogState extends State<LuckyBallDialog>
    with TickerProviderStateMixin {
  BallPitState _state = BallPitState.idle;
  int _tickets = 0; // Number of tickets the user has
  bool _isLoadingAd = false;
  
  // Animation controllers
  late AnimationController _shakeController;
  late AnimationController _revealController;
  late Animation<double> _revealScale;

  // Balls data
  final int _numberOfBalls = 15;
  List<BallData> _balls = [];
  BallData? _selectedBall;
  int _wonPoints = 0;

  final Random _random = Random();

  @override
  void initState() {
    super.initState();
    _initBalls();

    // Controller for shaking balls
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    )..addListener(() {
        if (_state == BallPitState.shaking) {
          _randomizeBallsPositions();
        }
      });

    // Controller for revealing the prize
    _revealController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    
    _revealScale = Tween<double>(begin: 1.0, end: 4.0).animate(
      CurvedAnimation(parent: _revealController, curve: Curves.easeOutBack),
    );
  }

  void _initBalls() {
    _balls.clear();
    List<Color> ballColors = [
      Colors.cyanAccent,
      Colors.amberAccent,
      Colors.amberAccent,
      Colors.amberAccent,
      Colors.amberAccent,
    ];

    for (int i = 0; i < _numberOfBalls; i++) {
      _balls.add(
        BallData(
          id: i,
          color: ballColors[_random.nextInt(ballColors.length)],
          alignment: _getRandomAlignmentInCircle(),
        ),
      );
    }
  }

  Alignment _getRandomAlignmentInCircle() {
    // Generate random point within a circle of radius 0.8 (to keep balls inside the glass)
    double angle = _random.nextDouble() * 2 * pi;
    double radius = sqrt(_random.nextDouble()) * 0.8;
    return Alignment(radius * cos(angle), radius * sin(angle));
  }

  void _randomizeBallsPositions() {
    setState(() {
      for (var ball in _balls) {
        ball.alignment = _getRandomAlignmentInCircle();
      }
    });
  }

  void _watchAdForTicket() async {
    setState(() {
      _isLoadingAd = true;
    });
    
    // Simulate watching an ad for 2 seconds
    await Future.delayed(const Duration(seconds: 2));
    
    if (mounted) {
      setState(() {
        _isLoadingAd = false;
        _tickets++;
      });
      widget.onAdWatched(); // Callback to notify parent if needed
    }
  }

  void _startShaking() {
    if (_tickets <= 0) return;

    setState(() {
      _tickets--;
      _state = BallPitState.shaking;
    });

    _shakeController.repeat();

    // Stop shaking after 2 seconds
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        _shakeController.stop();
        setState(() {
          _state = BallPitState.selecting;
        });
      }
    });
  }

  void _selectBall(BallData ball) {
    if (_state != BallPitState.selecting) return;

    setState(() {
      _selectedBall = ball;
      _state = BallPitState.revealing;
      // Determine prize
      List<int> prizes = [5, 10, 15, 20, 50, 100];
      _wonPoints = prizes[_random.nextInt(prizes.length)];
    });

    _revealController.forward().then((_) {
      if (mounted) {
        setState(() {
          _state = BallPitState.opened;
        });
      }
    });
  }

  void _reset() {
    setState(() {
      _state = BallPitState.idle;
      _selectedBall = null;
      _revealController.reset();
      _initBalls();
    });
  }

  @override
  void dispose() {
    _shakeController.dispose();
    _revealController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
        decoration: BoxDecoration(
          color: const Color(0xFF13132B), // Deep premium background
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.amberAccent.withOpacity(0.3), width: 2),
          boxShadow: [
            BoxShadow(
              color: Colors.amber.withOpacity(0.2),
              blurRadius: 40,
              spreadRadius: 10,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Title
            Text(
              context.tr('magic_lucky_bowl'),
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    shadows: [
                      const Shadow(color: Colors.amberAccent, blurRadius: 10)
                    ],
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              context.tr('shake_bowl_to_win'),
              style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 16),
            ),
            const SizedBox(height: 32),

            // Tickets Status
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.5),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.amberAccent.withOpacity(0.5)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.local_activity, color: Colors.amberAccent, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    '${context.tr('tickets_balance')}: $_tickets',
                    style: const TextStyle(
                      color: Colors.amberAccent,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // The Glass Bowl Area
            SizedBox(
              height: 300,
              width: 300,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Glass Bowl Background
                  Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          Colors.amber.withOpacity(0.1),
                          Colors.blue.withOpacity(0.2),
                          Colors.black.withOpacity(0.5),
                        ],
                      ),
                      border: Border.all(
                        color: Colors.cyanAccent.withOpacity(0.4),
                        width: 3,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.cyanAccent.withOpacity(0.1),
                          blurRadius: 30,
                          spreadRadius: 5,
                        ),
                      ],
                    ),
                  ),
                  
                  // Glass Reflection Highlight
                  Positioned(
                    top: 20,
                    left: 40,
                    child: Container(
                      width: 100,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(50),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Colors.white.withOpacity(0.3),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),

                  // The Balls
                  if (_state != BallPitState.revealing && _state != BallPitState.opened)
                    ..._balls.map((ball) => AnimatedAlign(
                          duration: const Duration(milliseconds: 100),
                          alignment: ball.alignment,
                          child: GestureDetector(
                            onTap: () => _selectBall(ball),
                            child: _buildBall(ball.color, 40),
                          ),
                        )),

                  // Selected Ball Revealing Animation
                  if (_state == BallPitState.revealing || _state == BallPitState.opened)
                    AnimatedBuilder(
                      animation: _revealController,
                      builder: (context, child) {
                        return Transform.scale(
                          scale: _revealScale.value,
                          child: Opacity(
                            opacity: _state == BallPitState.opened ? 0.0 : 1.0,
                            child: _buildBall(_selectedBall!.color, 40),
                          ),
                        );
                      },
                    ),

                  // The Prize (when opened)
                  if (_state == BallPitState.opened)
                    TweenAnimationBuilder(
                      tween: Tween<double>(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 800),
                      builder: (context, double val, child) {
                        return Transform.scale(
                          scale: val,
                          child: Opacity(
                            opacity: val,
                            child: child,
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.amberAccent.withOpacity(0.2),
                          boxShadow: [
                            BoxShadow(color: Colors.amberAccent.withOpacity(0.6), blurRadius: 40)
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              context.tr('congratulations'),
                              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '+$_wonPoints',
                              style: const TextStyle(
                                color: Colors.amberAccent,
                                fontSize: 36,
                                fontWeight: FontWeight.bold,
                                shadows: [Shadow(color: Colors.black, blurRadius: 10)],
                              ),
                            ),
                            Text(
                              context.tr('point_suffix'),
                              style: const TextStyle(color: Colors.amberAccent, fontSize: 14),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // Controls
            if (_state == BallPitState.idle)
              _tickets > 0
                  ? ElevatedButton.icon(
                      onPressed: _startShaking,
                      icon: const Icon(Icons.vibration),
                      label: Text(context.tr('shake_bowl'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.amberAccent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                        elevation: 10,
                        shadowColor: Colors.amberAccent,
                      ),
                    )
                  : ElevatedButton.icon(
                      onPressed: _isLoadingAd ? null : _watchAdForTicket,
                      icon: _isLoadingAd 
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2))
                          : const Icon(Icons.ondemand_video),
                      label: Text(_isLoadingAd ? context.tr('loading_ad') : context.tr('watch_ad_for_ticket'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.amberAccent,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                        elevation: 10,
                        shadowColor: Colors.amberAccent,
                      ),
                    ),
            
            if (_state == BallPitState.shaking)
              Text(
                context.tr('balls_spinning'),
                style: const TextStyle(color: Colors.cyanAccent, fontSize: 18, fontWeight: FontWeight.bold),
              ),

            if (_state == BallPitState.selecting)
              Text(
                context.tr('touch_ball_to_draw'),
                style: const TextStyle(color: Colors.amberAccent, fontSize: 18, fontWeight: FontWeight.bold),
              ),

            if (_state == BallPitState.opened)
              ElevatedButton(
                onPressed: _reset,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white.withOpacity(0.2),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                ),
                child: Text(context.tr('play_again'), style: const TextStyle(fontSize: 16)),
              ),
              
            const SizedBox(height: 16),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(context.tr('close'), style: const TextStyle(color: Colors.grey)),
            ),
          ],
        ),
      ),
    );
  }

  // Helper widget to draw a beautiful 3D-looking neon ball
  Widget _buildBall(Color color, double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.3, -0.5),
          radius: 0.8,
          colors: [
            Colors.white,
            color,
            color.withOpacity(0.5),
            Colors.black,
          ],
          stops: const [0.0, 0.4, 0.8, 1.0],
        ),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.6),
            blurRadius: 15,
            spreadRadius: 2,
          ),
        ],
      ),
    );
  }
}

class BallData {
  final int id;
  final Color color;
  Alignment alignment;

  BallData({required this.id, required this.color, required this.alignment});
}
