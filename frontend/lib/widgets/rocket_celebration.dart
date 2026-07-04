import 'dart:math';
import 'package:flutter/material.dart';
import '../l10n/app_translations.dart';

class RocketCelebration extends StatefulWidget {
  final VoidCallback onComplete;
  
  const RocketCelebration({super.key, required this.onComplete});

  static void show(BuildContext context) {
    showGeneralDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      barrierDismissible: false,
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (context, animation, secondaryAnimation) {
        return RocketCelebration(
          onComplete: () {
            Navigator.of(context).pop();
          },
        );
      },
    );
  }

  @override
  State<RocketCelebration> createState() => _RocketCelebrationState();
}

class _RocketCelebrationState extends State<RocketCelebration> with TickerProviderStateMixin {
  late AnimationController _flightController;
  late AnimationController _explosionController;
  final List<FireworkParticle> _particles = [];
  final Random _random = Random();
  bool _exploded = false;

  @override
  void initState() {
    super.initState();

    _flightController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _explosionController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );

    _flightController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        setState(() => _exploded = true);
        _generateFireworks();
        _explosionController.forward();
        
        Future.delayed(const Duration(seconds: 3), () {
          if (mounted) widget.onComplete();
        });
      }
    });

    _flightController.forward();
    _explosionController.addListener(() => setState(() {
      _updateFireworks();
    }));
  }

  void _generateFireworks() {
    final colors = [Colors.amberAccent, Colors.amberAccent, Colors.pinkAccent, Colors.white];
    for (int i = 0; i < 80; i++) {
      final angle = _random.nextDouble() * pi * 2;
      final speed = _random.nextDouble() * 20 + 5;
      _particles.add(FireworkParticle(
        x: 0,
        y: 0,
        vx: cos(angle) * speed,
        vy: sin(angle) * speed,
        color: colors[_random.nextInt(colors.length)],
        size: _random.nextDouble() * 8 + 4,
        life: 1.0,
      ));
    }
  }

  void _updateFireworks() {
    for (var p in _particles) {
      if (p.life > 0) {
        p.x += p.vx;
        p.y += p.vy;
        p.vy += 0.5; // Gravity
        p.vx *= 0.95; // Air resistance
        p.life -= 0.02;
      }
    }
  }

  @override
  void dispose() {
    _flightController.dispose();
    _explosionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: AnimatedBuilder(
        animation: Listenable.merge([_flightController, _explosionController]),
        builder: (context, child) {
          final size = MediaQuery.of(context).size;
          
          // Rocket flies from bottom to center
          final flightY = Curves.easeInExpo.transform(1.0 - _flightController.value) * (size.height / 2 + 100);
          
          return Stack(
            alignment: Alignment.center,
            children: [
              if (!_exploded)
                Positioned(
                  top: (size.height / 2) + flightY - 50,
                  child: Column(
                    children: [
                      const Icon(Icons.rocket_launch_rounded, size: 80, color: Colors.amber),
                      // Thruster fire
                      Container(
                        width: 20,
                        height: 40 + (_random.nextDouble() * 20),
                        decoration: BoxDecoration(
                          color: Colors.orangeAccent,
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: [
                            BoxShadow(color: Colors.redAccent, blurRadius: 20, spreadRadius: 5)
                          ]
                        ),
                      )
                    ],
                  ),
                ),
                
              if (_exploded) ...[
                CustomPaint(
                  size: size,
                  painter: FireworksOverlayPainter(_particles),
                ),
                // Victory Message
                ScaleTransition(
                  scale: CurvedAnimation(parent: _explosionController, curve: Curves.elasticOut),
                  child: FadeTransition(
                    opacity: Tween<double>(begin: 1.0, end: 0.0).animate(
                      CurvedAnimation(parent: _explosionController, curve: const Interval(0.8, 1.0))
                    ),
                    child: Container(
                      width: 320,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF0F172A), Color(0xFF1E293B), Color(0xFF0F172A)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(color: const Color(0xFFFFD700), width: 2),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFFFD700).withValues(alpha: 0.3),
                            blurRadius: 40,
                            spreadRadius: 4,
                          ),
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.6),
                            blurRadius: 20,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          Positioned.fill(
                            child: Container(
                              margin: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: const Color(0xFFFFD700).withValues(alpha: 0.15),
                                  width: 1,
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(24, 48, 24, 28),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: List.generate(3, (index) => Icon(
                                    Icons.star_rounded,
                                    color: const Color(0xFFFFD700),
                                    size: index == 1 ? 28 : 20,
                                  )),
                                ),
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFFFFD700).withValues(alpha: 0.2),
                                        blurRadius: 25,
                                        spreadRadius: 8,
                                      )
                                    ],
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: LinearGradient(
                                        colors: [
                                          Color(0xFFFFD700),
                                          Color(0xFFFFA500),
                                        ],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.all(6),
                                      decoration: const BoxDecoration(
                                        color: Color(0xFF0F172A),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Image.asset(
                                        'assets/images/nishan_coin.png',
                                        width: 72,
                                        height: 72,
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 24),
                                Text(
                                  context.tr('added_successfully'),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 26,
                                    fontWeight: FontWeight.bold,
                                    fontFamily: 'Cairo',
                                    shadows: [
                                      Shadow(
                                        color: Colors.black54,
                                        blurRadius: 6,
                                        offset: Offset(0, 3),
                                      )
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        const Color(0xFFFFD700).withValues(alpha: 0.15),
                                        const Color(0xFFFFD700).withValues(alpha: 0.05),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(30),
                                    border: Border.all(
                                      color: const Color(0xFFFFD700).withValues(alpha: 0.4),
                                      width: 1.2,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.check_circle_rounded,
                                        color: Color(0xFFFFD700),
                                        size: 16,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        Localizations.localeOf(context).languageCode == 'ar'
                                            ? 'تمت العملية بنجاح'
                                            : 'Operation Completed',
                                        style: const TextStyle(
                                          color: Color(0xFFFFD700),
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                          fontFamily: 'Cairo',
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Positioned(
                            top: -20,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 10),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Color(0xFFFFD700), Color(0xFFFF8C00)],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(30),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFFFFD700).withValues(alpha: 0.3),
                                    blurRadius: 15,
                                    offset: const Offset(0, 5),
                                  ),
                                ],
                              ),
                              child: Text(
                                Localizations.localeOf(context).languageCode == 'ar'
                                    ? 'تهانينا! 🎉'
                                    : 'Congratulations! 🎉',
                                style: const TextStyle(
                                  color: Color(0xFF0F172A),
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              ]
            ],
          );
        },
      ),
    );
  }
}

class FireworkParticle {
  double x, y, vx, vy, size, life;
  Color color;
  FireworkParticle({
    required this.x, required this.y, required this.vx, required this.vy,
    required this.color, required this.size, required this.life,
  });
}

class FireworksOverlayPainter extends CustomPainter {
  final List<FireworkParticle> particles;
  FireworksOverlayPainter(this.particles);

  @override
  void paint(Canvas canvas, Size size) {
    if (particles.isEmpty) return;
    final cx = size.width / 2;
    final cy = size.height / 2;
    final paint = Paint();
    
    for (var p in particles) {
      if (p.life <= 0) continue;
      paint.color = p.color.withValues(alpha: p.life.clamp(0.0, 1.0));
      canvas.drawCircle(Offset(cx + p.x, cy + p.y), p.size * p.life, paint);
    }
  }

  @override
  bool shouldRepaint(FireworksOverlayPainter oldDelegate) => true;
}
