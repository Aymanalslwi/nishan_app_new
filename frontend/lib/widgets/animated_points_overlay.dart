import 'dart:math';
import 'package:flutter/material.dart';

class AnimatedPointsOverlay {
  static void show(BuildContext context, int points) {
    if (points <= 0) return;

    final overlay = Overlay.of(context);
    late OverlayEntry overlayEntry;

    overlayEntry = OverlayEntry(
      builder: (context) => _PointsFountainAnimation(
        points: points,
        onComplete: () {
          overlayEntry.remove();
        },
      ),
    );

    overlay.insert(overlayEntry);
  }
}

class _PointsFountainAnimation extends StatefulWidget {
  final int points;
  final VoidCallback onComplete;

  const _PointsFountainAnimation({
    required this.points,
    required this.onComplete,
  });

  @override
  State<_PointsFountainAnimation> createState() => _PointsFountainAnimationState();
}

class _PointsFountainAnimationState extends State<_PointsFountainAnimation>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  final List<_Particle> _particles = [];
  final Random _random = Random();

  @override
  void initState() {
    super.initState();

    // Determine number of particles. 
    // If points is small (<= 10), show exactly that many particles.
    // Otherwise, scale it up to a maximum of 40 particles for a big fountain.
    int particleCount = widget.points;
    if (particleCount > 40) {
      particleCount = 40 + (_random.nextInt(10)); // Max around 50
    }

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );

    _controller.addListener(() {
      setState(() {});
    });

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        widget.onComplete();
      }
    });

    _generateParticles(particleCount);
    _controller.forward();
  }

  void _generateParticles(int count) {
    for (int i = 0; i < count; i++) {
      // Base angle pointing upwards (PI/2 is straight up, so between PI/4 and 3PI/4)
      double angle = -pi / 2 + (_random.nextDouble() * pi / 2) - pi / 4;
      // Speed multiplier
      double speed = 100 + _random.nextDouble() * 400; // Between 100 and 500

      // Calculate initial velocities
      double vx = cos(angle) * speed;
      double vy = sin(angle) * speed;

      // Random rotation speed
      double angularVelocity = (_random.nextDouble() - 0.5) * 10;

      // Random scale/size
      double size = 20 + _random.nextDouble() * 20;

      // Introduce slight delays so they don't all pop exactly at 0.0
      double delay = _random.nextDouble() * 0.2;

      _particles.add(_Particle(
        x: 0, // Starts at center
        y: 0,
        vx: vx,
        vy: vy,
        angularVelocity: angularVelocity,
        size: size,
        delay: delay,
      ));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Ignore pointer events so the user can still interact with the app
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final double screenWidth = constraints.maxWidth;
          final double screenHeight = constraints.maxHeight;

          // Eruption point (e.g. middle of the screen slightly towards bottom)
          final double originX = screenWidth / 2;
          final double originY = screenHeight * 0.6;

          return Stack(
            children: _particles.map((p) {
              double t = _controller.value;
              // If the time is before the particle's delay, it stays hidden
              if (t < p.delay) return const SizedBox.shrink();

              // Adjust time for this specific particle
              double pt = (t - p.delay) / (1.0 - p.delay); // Normalized 0 to 1

              // Physics calculations
              // time in seconds for physics (approx 3 seconds total)
              double physicsTime = pt * 3.0;

              // Gravity constant
              const double gravity = 400;

              // Current position
              double currentX = originX + p.vx * physicsTime;
              double currentY = originY + p.vy * physicsTime + 0.5 * gravity * physicsTime * physicsTime;

              // Current rotation
              double currentRotation = p.angularVelocity * physicsTime;

              // Opacity fades out towards the end of the animation
              double opacity = 1.0;
              if (pt > 0.7) {
                opacity = 1.0 - ((pt - 0.7) / 0.3);
              }

              // Also add an epic floating text for the total points if it's a big win,
              // but let's stick to the particles here as requested.

              return Positioned(
                left: currentX - p.size / 2,
                top: currentY - p.size / 2,
                child: Opacity(
                  opacity: opacity.clamp(0.0, 1.0),
                  child: Transform.rotate(
                    angle: currentRotation,
                    child: Image.asset(
                      'assets/images/nishan_coin.png',
                      width: p.size,
                      height: p.size,
                    ),
                  ),
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }
}

class _Particle {
  final double x;
  final double y;
  final double vx;
  final double vy;
  final double angularVelocity;
  final double size;
  final double delay;

  _Particle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.angularVelocity,
    required this.size,
    required this.delay,
  });
}
