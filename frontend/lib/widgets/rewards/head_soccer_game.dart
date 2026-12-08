import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;
import '../../l10n/app_translations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../utils/app_colors.dart';

// ════════════════════════════════════════════════════════════════
//  HEAD SOCCER  ─  Professional rebuild
//
//  RENDERING LAYERS (back → front):
//    1. Sky + Crowd
//    2. Ad boards
//    3. Grass (alternating stripes) + field lines
//    4. [GOAL INTERIOR + NET]   ← semi-transparent, players behind
//    5. Players + Ball
//    6. [GOAL POSTS/CROSSBAR]   ← always solid/on top
//    7. HUD overlay
//
//  PHYSICS:
//    - Smooth acceleration / micro-slide friction
//    - Players CAN enter goal zone (hollow goal)
//    - Crossbar is a physics ceiling inside goal
//    - Back wall bounces ball + triggers goal detection
//    - All objects bounded by screen walls
// ════════════════════════════════════════════════════════════════

// ── Constants ─────────────────────────────────────────────────────────────────
const double _kGravity   = 1450.0; // HB2: Medium heavy gravity
const double _kBallRes   = 0.68;   // HB2: Medium bouncy ball
const double _kGndFric   = 0.0;    // Not used (instant stop)
const double _kAirDrag   = 0.0;    // Not used (instant stop)
const double _kMaxSpd    = 380.0;  // HB2: Fast movement
const double _kAccel     = 0.0;    // Not used
const double _kJump      = -680.0; // HB2: High jump
const double _kKickLow   = 950.0;  // HB2: Stronger normal kick
const double _kKickHigh  = 750.0;  // HB2: Decreased power

// ════════════════════════════════════════════════════════════════
//  Widget
// ════════════════════════════════════════════════════════════════
class HeadSoccerGame extends StatefulWidget {
  final String? avatarUrl;
  final void Function(int points) onGameFinished;
  const HeadSoccerGame({super.key, this.avatarUrl, required this.onGameFinished});

  @override
  State<HeadSoccerGame> createState() => _HeadSoccerGameState();
}

class _HeadSoccerGameState extends State<HeadSoccerGame>
    with SingleTickerProviderStateMixin {

  late final _Physics _p;
  late final AnimationController _loop;
  DateTime _lastTick = DateTime.now();

  int _playerScore = 0, _botScore = 0;
  bool _gameOver = false, _scoreLock = false;
  String? _goalMsg;
  Timer? _lockTimer;
  Timer? _matchTimer;
  int _timeLeft = 60;

  // Pointer hold state
  bool _holdLeft = false, _holdRight = false;

  ui.Image? _avatar;

  // ── init ──────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setPreferredOrientations(
        [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);

    _p = _Physics();
    _loadAvatar();

    _loop = AnimationController(vsync: this, duration: const Duration(days: 365))
      ..addListener(_tick)
      ..forward();

    _matchTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_gameOver || _scoreLock) return;
      setState(() {
        if (_timeLeft > 0) {
          _timeLeft--;
        } else {
          _end();
        }
      });
    });
  }

  Future<void> _loadAvatar() async {
    final url = widget.avatarUrl;
    if (url == null || url.isEmpty) return;
    try {
      final c = Completer<ui.Image>();
      NetworkImage(url).resolve(ImageConfiguration.empty).addListener(
          ImageStreamListener((i, _) { if (!c.isCompleted) c.complete(i.image); }));
      final img = await c.future.timeout(const Duration(seconds: 5));
      if (mounted) setState(() => _avatar = img);
    } catch (_) {}
  }

  // ── Game loop ──────────────────────────────────────────────────

  void _tick() {
    if (_gameOver) return;
    final now = DateTime.now();
    final dt = (now.difference(_lastTick).inMicroseconds / 1e6).clamp(0.001, 0.04);
    _lastTick = now;

    // HB2 Snappy Movement: Reset velocity before checking inputs
    _p.player.vx = 0; 
    if (_holdLeft)  _p.player.moveLeft();
    if (_holdRight) _p.player.moveRight();

    _p.step(dt);
    _checkGoals();
    if (mounted) setState(() {});
  }

  void _checkGoals() {
    if (_scoreLock) return;
    final b = _p.ball;
    
    final double leftGoalLine = _p.goalD + 18.0;
    final double rightGoalLine = _p.worldW - _p.goalD - 18.0;

    if (b.x < leftGoalLine && _p.isInsideLeftGoal(b.x, b.y)) {
      _goal(false); // Bot scored in Left Goal
    } else if (b.x > rightGoalLine && _p.isInsideRightGoal(b.x, b.y)) {
      _goal(true);  // Player scored in Right Goal
    }
  }

  void _goal(bool playerScored) {
    _scoreLock = true;
    setState(() {
      if (playerScored) { _playerScore++; _goalMsg = '⚽  ${context.tr('goal_you_scored')}'; }
      else              { _botScore++;    _goalMsg = '😤  ${context.tr('bot_scored')}'; }
      
      // Reduced bot difficulty (locked at 2 instead of 3, ~40% easier)
      _p.difficulty = 2;
    });
    _lockTimer?.cancel();
    _lockTimer = Timer(const Duration(milliseconds: 1700), () {
      if (!mounted) return;
      setState(() => _goalMsg = null);
      if (_playerScore >= 10 || _botScore >= 10) {
        _end();
        return;
      }
      _p.resetAll();
      Future.delayed(const Duration(milliseconds: 350), () => _scoreLock = false);
    });
  }

  void _end() {
    if (_gameOver) return;
    _gameOver = true;
    _loop.stop();
    _matchTimer?.cancel();
    Future.delayed(const Duration(seconds: 3), () {
      if (!mounted) return;
      Navigator.of(context).pop();
      
      int pointsToAward = 0; // Lose
      if (_playerScore > _botScore) {
        pointsToAward = 5; // Win
      } else if (_playerScore == _botScore) {
        pointsToAward = 1; // Tie
      }
      
      widget.onGameFinished(pointsToAward);
    });
  }

  void _confirmExit() {
    if (_gameOver) return;
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        final isAr = Localizations.localeOf(context).languageCode == 'ar';
        return AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            isAr ? 'تأكيد الانسحاب' : 'Confirm Withdrawal',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          content: Text(
            isAr 
              ? 'هل تريد الخروج والانسحاب؟' 
              : 'Do you want to exit and withdraw?',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 16),
          ),
          actionsAlignment: MainAxisAlignment.spaceEvenly,
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },
              child: Text(
                isAr ? 'إلغاء' : 'Cancel',
                style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _exitWithZeroPoints();
              },
              child: Text(
                isAr ? 'انسحاب' : 'Withdraw',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
          ],
        );
      },
    );
  }

  void _exitWithZeroPoints() {
    if (_gameOver) return;
    _gameOver = true;
    _loop.stop();
    _matchTimer?.cancel();
    Navigator.of(context).pop();
    widget.onGameFinished(0);
  }

  @override
  void dispose() {
    _matchTimer?.cancel();
    _lockTimer?.cancel();
    _loop.dispose();
    // Restore default app system UI mode so it doesn't mess up spaces
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    super.dispose();
  }

  // ── Build ──────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Directionality(
        textDirection: TextDirection.ltr,
        child: LayoutBuilder(builder: (_, c) {
          _p.init(c.maxWidth, c.maxHeight);
          return Stack(children: [
            Positioned.fill(child: CustomPaint(
                painter: _Painter(
                  physics: _p,
                  avatar: _avatar,
                  primaryColor: context.dynamicPrimary,
                  primaryDarkColor: context.dynamicPrimaryDark,
                ))),
            _hud(),
            if (_goalMsg != null) _goalBanner(),
            if (_gameOver) _gameOverPanel(),
            if (!_gameOver) _controls(),
          ]);
        }),
      ),
    );
  }

  // ── HUD ───────────────────────────────────────────────────────

  Widget _hud() => Positioned(
    top: 0, left: 0, right: 0,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 2),
          child: Row(children: [
            _iconBtn(Icons.close, _confirmExit),
            const Spacer(),
            _scoreBox(context.tr('you_player'),   _playerScore, const Color(0xFF1565C0)),
            const SizedBox(width: 8),
            Container(
              width: 80,
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.75),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _timeLeft <= 10 ? Colors.redAccent : Colors.amber, width: 2),
                boxShadow: _timeLeft <= 10 ? [BoxShadow(color: Colors.red.withOpacity(0.5), blurRadius: 8)] : [],
              ),
              child: Center(
                child: Text('00:${_timeLeft.toString().padLeft(2, '0')}',
                    style: TextStyle(color: _timeLeft <= 10 ? Colors.redAccent : Colors.amber, fontSize: 18, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(width: 8),
            _scoreBox(context.tr('bot_player'), _botScore,   const Color(0xFFC62828)),
            const Spacer(),
            const SizedBox(width: 38),
          ]),
        ),
      ],
    ),
  );

  Widget _iconBtn(IconData ic, VoidCallback fn) => GestureDetector(
    onTap: fn,
    child: Container(
      width: 36, height: 36,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55), shape: BoxShape.circle,
        border: Border.all(color: Colors.white24, width: 1.5),
      ),
      child: Icon(ic, color: Colors.white, size: 18),
    ),
  );

  Widget _scoreBox(String label, int score, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10),
      boxShadow: [BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 8)],
    ),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Text(label, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
      Text('$score', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
    ]),
  );

  Widget _goalBanner() => Center(child: Container(
    padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.9),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.amber, width: 2.5),
      boxShadow: [BoxShadow(color: Colors.amber.withValues(alpha: 0.3), blurRadius: 22)],
    ),
    child: Text(_goalMsg!,
        style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
  ));

  Widget _gameOverPanel() {
    final won = _playerScore > _botScore || _playerScore >= 10;
    final tie = _playerScore == _botScore && _playerScore < 10;
    
    String title = '😞 ${context.tr('you_lost')}!';
    if (won) title = '🏆 ${context.tr('you_won')}!';
    else if (tie) title = '🤝 ${context.tr('tie_game')}!';

    return Center(child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 44, vertical: 26),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: won
            ? [const Color(0xFF1a472a), const Color(0xFF2d6a4f)]
            : tie 
                ? [const Color(0xFFb8860b), const Color(0xFFdaa520)] 
                : [const Color(0xFF4a0000), const Color(0xFF700000)]),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.amber, width: 3),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(title,
            style: const TextStyle(color: Colors.amber, fontSize: 36, fontWeight: FontWeight.w900)),
        const SizedBox(height: 8),
        Text(context.tr('you_scored_points').replaceAll('{points}', _playerScore.toString()),
            style: const TextStyle(color: Colors.white, fontSize: 20)),
        const SizedBox(height: 8),
        Text('$_playerScore — $_botScore',
            style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold)),
      ]),
    ));
  }

  // ── Controls  ─────────────────────────────────────────────────
  //
  //  Uses Listener (onPointerDown/Up) for zero-latency response.
  //  Buttons raised 24px from bottom, 24px from sides.
  //  Size: 74px (≈30% larger than old 64px).
  //  Layout: [←] [→]  on bottom-left │ [Low Shot] [Jump+Kick] on bottom-right
  //  Buttons: transparent glass style, no solid fill.

  Widget _controls() => Positioned.fill(child: Stack(children: [
    // ← Left
    Positioned(left: 60, bottom: 30,
        child: _pointerHold(Icons.chevron_left_rounded,
            () => _holdLeft  = true, () => _holdLeft  = false)),
    // → Right
    Positioned(left: 170, bottom: 30,
        child: _pointerHold(Icons.chevron_right_rounded,
            () => _holdRight = true, () => _holdRight = false)),

    // Low Shot
    Positioned(right: 170, bottom: 30,
        child: _pointerTap(Icons.sports_soccer_outlined, context.tr('shoot_btn'),
            () => _p.player.lowShot(_p.ball))),

    // Jump + Kick (combined, higher impulse)
    Positioned(right: 60, bottom: 30,
        child: _pointerTap(Icons.keyboard_double_arrow_up_rounded, context.tr('jump_kick_btn'),
            () => _p.player.jumpKick(_p.ball))),
  ]));

  // ── Control builders using Listener for instant response ───────

  Widget _pointerHold(IconData icon, VoidCallback onDown, VoidCallback onUp) =>
      Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => onDown(),
        onPointerUp:   (_) => onUp(),
        onPointerCancel: (_) => onUp(),
        child: _btnShape(Icon(icon, color: Colors.white.withValues(alpha: 0.90), size: 48)),
      );

  Widget _pointerTap(IconData icon, String label, VoidCallback fn) =>
      Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => fn(),
        child: _btnShape(Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white.withValues(alpha: 0.90), size: 36),
            Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.80),
                fontSize: 10, fontWeight: FontWeight.bold)),
          ],
        )),
      );

  Widget _btnShape(Widget child) => Container(
    width: 90, height: 90,
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.12),
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white.withValues(alpha: 0.32), width: 2),
    ),
    child: child,
  );
}

// ════════════════════════════════════════════════════════════════
//  PHYSICS ENGINE
//
//  Hollow goal design:
//  ┌────┐                                           ┌────┐
//  │NET │   [ F I E L D ]                           │NET │
//  │    │                                           │    │
//  └────┘                                           └────┘
//  Players CAN walk INTO the goal box.
//  Crossbar acts as ceiling inside goal.
//  Back wall at x=0 / x=worldW is the scoring line.
// ════════════════════════════════════════════════════════════════

class _Ball {
  double x, y, vx = 0, vy = 0;
  double prevX = 0, prevY = 0;
  final double r;
  double spin = 0;
  _Ball(this.x, this.y, {this.r = 20}) {
    prevX = x;
    prevY = y;
  }
}

class _Player {
  double x, y, vx = 0, vy = 0;
  double prevX = 0, prevY = 0;
  final double r;
  bool onGround = false;
  _Player(this.x, this.y, {this.r = 28}) {
    prevX = x;
    prevY = y;
  }

  // Instant movement (Snappy HB2 style)
  void moveLeft()  { vx = -_kMaxSpd; }
  void moveRight() { vx = _kMaxSpd; }

  void lowShot(_Ball b) {
    final dx = b.x - x, dy = b.y - y;
    final d = sqrt(dx * dx + dy * dy);
    // Tighter hitbox (must be almost touching)
    if (d < r + b.r + 15) {
      final dir = dx >= 0 ? 1.0 : -1.0;
      b.vx = dir * _kKickLow + vx * 0.4;
      b.vy = -200 + vy * 0.1; // slight lift
      b.spin = dir * 15;
    }
  }

  void jumpKick(_Ball b) {
    if (onGround) { vy = _kJump; onGround = false; }
    final dx = b.x - x, dy = b.y - y;
    final d = sqrt(dx * dx + dy * dy);
    // Tighter hitbox, satisfying lob
    if (d < r + b.r + 20) {
      final dir = dx >= 0 ? 1.0 : -1.0;
      b.vx = dir * 550 + vx * 0.5;
      b.vy = -850; // Higher lift/lob (رفعة ممتازة)
      b.spin = dir * 15; 
    }
  }
}

class _Physics {
  double worldW = 800, worldH = 400;
  bool _ready = false;
  int difficulty = 2; // Reduced difficulty baseline (~40% easier than 3)

  late _Ball   ball;
  late _Player player;
  late _Player bot;

  // ── Field geometry ─────────────────────────────────────────────
  double get grassTop => worldH * 0.32;   // grass starts at 32% from top
  double get groundY  => worldH - 65.0;   // raised ground so bottom touchline is visible
  double get goalH    => (groundY - grassTop) * 0.65;  // reduced goal height
  double get goalD    => (worldW * 0.075).clamp(58.0, 78.0);  // goal depth

  void init(double w, double h) {
    if (_ready && worldW == w && worldH == h) return;
    worldW = w; worldH = h; _ready = true;
    resetAll();
  }

  void resetAll() {
    ball   = _Ball(worldW / 2, grassTop + (groundY - grassTop) * 0.28);
    player = _Player(worldW * 0.22, groundY - 28);
    bot    = _Player(worldW * 0.78, groundY - 28);
  }

  void resetBall() {
    ball = _Ball(worldW / 2, grassTop + (groundY - grassTop) * 0.25);
  }

  void step(double dt) {
    _stepPlayer(dt, player);
    _stepPlayer(dt, bot);
    _stepBall(dt);
    _ballVsPlayer(player);
    _ballVsPlayer(bot);
    _clampRoofPassage();
    _playerVsPlayer();
    _botAI();
  }

  // ── Player integration ─────────────────────────────────────────

  void _stepPlayer(double dt, _Player p) {
    p.vy += _kGravity * dt;
    p.x  += p.vx * dt;
    p.y  += p.vy * dt;

    // Ground
    final gnd = groundY - p.r;
    if (p.y >= gnd) {
      p.y = gnd; p.vy = 0; p.onGround = true;
    } else {
      p.onGround = false;
    }

    // Ceiling at grass top
    if (p.y < grassTop + p.r) { p.y = grassTop + p.r; p.vy = 0; }

    // Goal collisions
    _goalCollision(p, p.r, false);

    // Global screen bounds restricted inside the goal back walls (18.0 px padding)
    final double limitL = 18.0 + p.r;
    final double limitR = worldW - 18.0 - p.r;
    if (p.x < limitL) { p.x = limitL; p.vx = 0; }
    if (p.x > limitR) { p.x = limitR; p.vx = 0; }
  }

  // ── Ball integration ──────────────────────────────────────────

  void _stepBall(double dt) {
    final b  = ball;
    final r  = b.r;
    final gY = groundY;
    final gT = grassTop;

    b.prevX = b.x;
    b.prevY = b.y;

    b.vy += _kGravity * dt;
    b.vx *= 0.993;
    b.vy *= 0.999;
    b.x  += b.vx * dt;
    b.y  += b.vy * dt;
    b.spin += b.vx * dt * 0.045;

    // Ceiling (grass top = top of play area)
    if (b.y - r < gT) { b.y = gT + r; b.vy = b.vy.abs() * _kBallRes; }
    // Ground
    if (b.y + r > gY) { b.y = gY - r; b.vy = -b.vy.abs() * _kBallRes; b.vx *= 0.82; }

    // Goal collisions
    _goalCollision(b, r, true);
    _clampRoofPassage();

    // Screen bounds restricted inside the goal back walls (18.0 px padding)
    final double limitL = 18.0 + r;
    final double limitR = worldW - 18.0 - r;
    if (b.x < limitL) { b.x = limitL; b.vx = b.vx.abs() * _kBallRes; }
    if (b.x > limitR) { b.x = limitR; b.vx = -b.vx.abs() * _kBallRes; }
  }

  void _ballVsPlayer(_Player p) {
    final dx = ball.x - p.x, dy = ball.y - p.y;
    final d2 = dx * dx + dy * dy;
    final md = ball.r + p.r;
    if (d2 >= md * md || d2 == 0) return;
    final d  = sqrt(d2);
    final nx = dx / d, ny = dy / d;
    final ov = md - d;
    ball.x += nx * ov * 0.8;
    ball.y += ny * ov * 0.8;
    final relV = (ball.vx - p.vx) * nx + (ball.vy - p.vy) * ny;
    if (relV < 0) {
      double e = 1.55;
      // HB2 Header mechanic: if player is jumping and hits ball, massive impact!
      if (!p.onGround && p.vy < 0 && ny < -0.2) {
          e = 1.8; 
          ball.vy -= 150; // Extra lift
      }
      ball.vx -= e * relV * nx;
      ball.vy -= e * relV * ny;
    }
  }

  // ── Player ↔ Player solid collision ───────────────────────────

  void _playerVsPlayer() {
    final dx = player.x - bot.x, dy = player.y - bot.y;
    final d2 = dx * dx + dy * dy;
    final md = player.r + bot.r;
    if (d2 >= md * md || d2 == 0) return;
    final d  = sqrt(d2);
    final nx = dx / d, ny = dy / d;
    final ov = (md - d) * 0.52;
    player.x += nx * ov; player.y += ny * ov;
    bot.x    -= nx * ov; bot.y    -= ny * ov;
    final pVn = player.vx * nx + player.vy * ny;
    final bVn = bot.vx    * nx + bot.vy    * ny;
    if (pVn - bVn < 0) {
      const e = 0.55;
      final imp = (1 + e) * (pVn - bVn) * 0.5;
      player.vx -= imp * nx; player.vy -= imp * ny;
      bot.vx    += imp * nx; bot.vy    += imp * ny;
    }
  }

  // ── Professional Bot AI ────────────────────────────────────────
  // States: DEFEND | POSITION | ATTACK
  // Predicts ball landing position for smarter play.

  final _rng = Random();
  double _aiCd = 0;
  double _aiTX = 0;
  _BotState _aiState = _BotState.position;
  int _kickCooldown = 0;

  void _botAI() {
    _aiCd -= 0.016;
    if (_kickCooldown > 0) _kickCooldown--;

    final bx = ball.x, bvx = ball.vx;

    // ── State decision every 150–300ms (Medium difficulty) ──────
    if (_aiCd <= 0) {
      double baseCd = max(0.01, 0.05 - difficulty * 0.003);
      double varCd = max(0.02, 0.10 - difficulty * 0.005);
      _aiCd = baseCd + _rng.nextDouble() * varCd;

      // Predict ball position 0.15s ahead (better prediction with higher difficulty)
      double predTime = 0.15 + (difficulty * 0.005);
      final predX = (bx + bvx * predTime)
          .clamp(goalD + 18.0 + 28.0, worldW - goalD - 18.0 - 28.0);

      if (bx > worldW * 0.60) {
        // Ball is dangerously close to bot's goal (Right side).
        // Bot must get behind the ball (further right) to block and clear it.
        _aiState = _BotState.defend;
        _aiTX = predX + 35; 
      } else {
        // Ball is in the center or on the player's side.
        // Bot should aggressively attack! Get slightly to the right of the ball and push left.
        _aiState = _BotState.attack;
        _aiTX = predX + 15; 
      }
      _aiTX = _aiTX.clamp(goalD + 18.0 + 28.0, worldW - goalD - 18.0 - 28.0);
    }

    // ── Move ────────────────────────────────────────────────────
    bot.vx = 0; // HB2 Snappy stop
    final dx = _aiTX - bot.x;
    
    final dxBall = (ball.x - bot.x).abs();
    final dyBall = ball.y - bot.y;
    final isBehindBall = bot.x < ball.x;

    if (dx.abs() > 8) {
      if (isBehindBall && dx > 0 && dxBall < 110 && dyBall > -50) {
        // Bot is behind the ball and needs to move right to get to its target.
        // It must leap OVER the ball without kicking it.
        bot.moveRight();
        bot.vx *= 1.3; // Balanced recovery
        if (bot.onGround) { bot.vy = _kJump * 0.8; bot.onGround = false; }
      } else {
        // Restored original dynamic speed
        double speedMult = 1.05 + (difficulty * 0.015);
        if (dx < 0) { bot.moveLeft(); bot.vx *= speedMult; } else { bot.moveRight(); bot.vx *= speedMult; }
      }
    }

    // ── Jump ─────────────
    if (bot.onGround) {
      if (dyBall < -18 && dxBall < 95) {
        // Medium jump chance when ball is above
        // Restored dynamic jump chance
        double jumpThresh = max(0.15, 0.6 - difficulty * 0.03);
        if (_rng.nextDouble() > jumpThresh) bot.jumpKick(ball);
      }
    }

    // ── Kick (when close, smart choice of shot type) ─────────
    if (_kickCooldown == 0 && dxBall < 55 && (ball.y - bot.y).abs() < 60) {
      // ALWAYS kick when in range to prevent player from pushing through
      final chance = 0.0;
      
      if (_rng.nextDouble() >= chance) {
        if (ball.y < bot.y - 8) {
          bot.jumpKick(ball);
        } else {
          bot.lowShot(ball);
        }
        _kickCooldown = max(5, 15 - difficulty); // prevent spam kicks
      }
    }
  }

  // ── Goal Physics Refined Helpers ───────────────────────────────
  
  void _clampRoofPassage() {
    final b = ball;
    final r = b.r;
    const double goalOffset = 18.0;

    // Left Goal
    final double leftBackX = goalOffset;
    final double leftFrontX = goalOffset + goalD;
    final double leftRoofBackY = groundY - goalH * 0.95;
    final double leftRoofFrontY = groundY - goalH;

    if (b.x >= leftBackX && b.x <= leftFrontX) {
      final double prevT = ((b.prevX - leftBackX) / (leftFrontX - leftBackX)).clamp(0.0, 1.0);
      final double prevRoofY = leftRoofBackY + prevT * (leftRoofFrontY - leftRoofBackY);
      final double currT = ((b.x - leftBackX) / (leftFrontX - leftBackX)).clamp(0.0, 1.0);
      final double currRoofY = leftRoofBackY + currT * (leftRoofFrontY - leftRoofBackY);

      if (b.prevY <= prevRoofY && b.y > currRoofY) {
        b.y = currRoofY - r;
        b.vy = -b.vy.abs() * _kBallRes;
      } else if (b.prevY >= prevRoofY && b.y < currRoofY) {
        b.y = currRoofY + r;
        b.vy = b.vy.abs() * _kBallRes;
      }
    }

    // Right Goal
    final double rightBackX = worldW - goalOffset;
    final double rightFrontX = worldW - goalOffset - goalD;
    final double rightRoofBackY = groundY - goalH * 0.95;
    final double rightRoofFrontY = groundY - goalH;

    if (b.x >= rightFrontX && b.x <= rightBackX) {
      final double prevT = ((b.prevX - rightFrontX) / (rightBackX - rightFrontX)).clamp(0.0, 1.0);
      final double prevRoofY = rightRoofFrontY + prevT * (rightRoofBackY - rightRoofFrontY);
      final double currT = ((b.x - rightFrontX) / (rightBackX - rightFrontX)).clamp(0.0, 1.0);
      final double currRoofY = rightRoofFrontY + currT * (rightRoofBackY - rightRoofFrontY);

      if (b.prevY <= prevRoofY && b.y > currRoofY) {
        b.y = currRoofY - r;
        b.vy = -b.vy.abs() * _kBallRes;
      } else if (b.prevY >= prevRoofY && b.y < currRoofY) {
        b.y = currRoofY + r;
        b.vy = b.vy.abs() * _kBallRes;
      }
    }
  }

  bool isInsideLeftGoal(double x, double y) {
    const double goalOffset = 18.0;
    final double backX = goalOffset;
    final double frontX = goalOffset + goalD;
    if (x < backX || x > frontX) return false;
    
    final double roofBackY = groundY - goalH * 0.95; // Use physical roof line
    final double roofFrontY = groundY - goalH;
    
    final double t = (x - backX) / (frontX - backX);
    final double roofY = roofBackY + t * (roofFrontY - roofBackY);
    
    return y > roofY + 15 && y < groundY; // Add padding so resting on roof doesn't count
  }

  bool isInsideRightGoal(double x, double y) {
    const double goalOffset = 18.0;
    final double backX = worldW - goalOffset;
    final double frontX = worldW - goalOffset - goalD;
    if (x < frontX || x > backX) return false;
    
    final double roofBackY = groundY - goalH * 0.95; // Use physical roof line
    final double roofFrontY = groundY - goalH;
    
    final double t = (x - frontX) / (backX - frontX);
    final double roofY = roofFrontY + t * (roofBackY - roofFrontY);
    
    return y > roofY + 15 && y < groundY; // Add padding so resting on roof doesn't count
  }

  void _goalCollision(dynamic obj, double r, bool isBall) {
    _checkGoalCollisionForSide(obj, r, isBall, isLeft: true);
    _checkGoalCollisionForSide(obj, r, isBall, isLeft: false);
  }

  // Resolves collision between a circle (obj) and a line segment (x1,y1) to (x2,y2)
  // Ensures standard rigid-body physics (like hitting a solid wall).
  void _collideSegment(dynamic obj, double r, bool isBall, double x1, double y1, double x2, double y2) {
    final double effR = r + 3.0;
    
    // Vector from A to B
    double dx = x2 - x1;
    double dy = y2 - y1;
    double len2 = dx * dx + dy * dy;
    
    if (len2 == 0) return; // Degenerate segment
    
    // Project object center onto segment, clamped to [0, 1]
    double t = ((obj.x - x1) * dx + (obj.y - y1) * dy) / len2;
    t = t.clamp(0.0, 1.0);
    
    // Closest point on segment
    double closestX = x1 + t * dx;
    double closestY = y1 + t * dy;
    
    // Distance vector from closest point to object center
    double diffX = obj.x - closestX;
    double diffY = obj.y - closestY;
    double dist = sqrt(diffX * diffX + diffY * diffY);
    
    if (dist < effR) {
      // Collision detected!
      if (dist == 0) {
        // Fallback normal if exactly on the line
        diffX = -dy; diffY = dx;
        dist = sqrt(diffX * diffX + diffY * diffY);
      }
      
      double nx = diffX / dist;
      double ny = diffY / dist;
      
      // Position correction (push out along normal)
      double penetration = effR - dist;
      obj.x += nx * penetration;
      obj.y += ny * penetration;
      
      // Velocity resolution
      double vn = obj.vx * nx + obj.vy * ny;
      if (vn < 0) {
        double res = isBall ? _kBallRes : 0.0;
        obj.vx -= (1.0 + res) * vn * nx;
        obj.vy -= (1.0 + res) * vn * ny;
        
        // If normal points significantly upwards, consider it on ground
        if (!isBall && ny < -0.5) obj.onGround = true;
      }
    }
  }

  void _checkGoalCollisionForSide(dynamic obj, double r, bool isBall, {required bool isLeft}) {
    const double goalOffset = 18.0;
    final double frontX = isLeft ? goalOffset + goalD : worldW - goalOffset - goalD;
    final double backX = isLeft ? goalOffset : worldW - goalOffset;
    
    final double roofFrontY = groundY - goalH;
    final double roofBackY = groundY - goalH * 0.95;

    // We strictly use the VISUAL NEAR FRAME coordinates (roofFrontY, roofBackY)
    // so the player's circle perfectly kisses the drawn graphics without any hovering or overlaps!

    // 1. Back Wall (Solid)
    _collideSegment(obj, r, isBall, backX, groundY, backX, roofBackY);
    
    // 2. Roof (Hit from INSIDE or OUTSIDE)
    _collideSegment(obj, r, isBall, backX, roofBackY, frontX, roofFrontY);

    // 3. Front Post Drop / Crossbar (Hit from front, pushes Away)
    _collideSegment(obj, r, isBall, frontX, roofFrontY, frontX, roofFrontY + 15.0);
  }

  void _pointCollision(dynamic obj, double cx, double cy, double effR, bool isBall) {
    double dx = obj.x - cx;
    double dy = obj.y - cy;
    double dist = sqrt(dx * dx + dy * dy);
    if (dist < effR) {
      double nx = dist > 0 ? dx / dist : 0.0;
      double ny = dist > 0 ? dy / dist : -1.0;
      if (nx == 0 && ny == 0) ny = -1.0;

      obj.x = cx + nx * effR;
      obj.y = cy + ny * effR;

      double vn = obj.vx * nx + obj.vy * ny;
      if (vn < 0) {
        if (isBall) {
          obj.vx -= (1.0 + _kBallRes) * vn * nx;
          obj.vy -= (1.0 + _kBallRes) * vn * ny;
        } else {
          obj.vx -= vn * nx;
          obj.vy -= vn * ny;
        }
      }
    }
  }
}

enum _BotState { defend, position, attack }

// ════════════════════════════════════════════════════════════════
//  PAINTER  —  Professional layered rendering
//
//  LAYER ORDER:
//    1. Sky + Crowd + Ad boards
//    2. Grass (alternating stripes + anti-aliased lines)
//    3. Field markings (AA white lines)
//    4. Goal INTERIOR + translucent net  [behind players]
//    5. Players + Ball
//    6. Goal POSTS + CROSSBAR            [always on top]
// ════════════════════════════════════════════════════════════════

class _Painter extends CustomPainter {
  final _Physics physics;
  final ui.Image? avatar;
  final Color primaryColor;
  final Color primaryDarkColor;
  const _Painter({required this.physics, this.avatar, required this.primaryColor, required this.primaryDarkColor});

  Offset project(double x, double y, double w, double gT, double gY) {
    final double t = (y - gT) / (gY - gT);
    final double scale = 0.75 + t * 0.25;
    final double px = w / 2 + (x - w / 2) * scale;
    return Offset(px, y);
  }

  Offset _getQuadPoint(Offset p00, Offset p10, Offset p01, Offset p11, double u, double v) {
    final double x = (1 - u) * (1 - v) * p00.dx + u * (1 - v) * p10.dx + (1 - u) * v * p01.dx + u * v * p11.dx;
    final double y = (1 - u) * (1 - v) * p00.dy + u * (1 - v) * p10.dy + (1 - u) * v * p01.dy + u * v * p11.dy;
    return Offset(x, y);
  }

  void _drawDiamondNet(Canvas canvas, Offset p00, Offset p10, Offset p01, Offset p11, int divU, int divV, Paint paint) {
    for (int i = 0; i < divU; i++) {
      for (int j = 0; j < divV; j++) {
        final double u1 = i / divU, u2 = (i + 1) / divU, v1 = j / divV, v2 = (j + 1) / divV;
        final Offset pA = _getQuadPoint(p00, p10, p01, p11, u1, v1);
        final Offset pB = _getQuadPoint(p00, p10, p01, p11, u2, v2);
        final Offset pC = _getQuadPoint(p00, p10, p01, p11, u2, v1);
        final Offset pD = _getQuadPoint(p00, p10, p01, p11, u1, v2);
        canvas.drawLine(pA, pB, paint);
        canvas.drawLine(pC, pD, paint);
      }
    }
  }

  void _drawStripedLine(Canvas canvas, Offset p1, Offset p2, Paint basePaint, Color stripeColor, double thickness, double alpha) {
    canvas.drawLine(p1, p2, basePaint);
    final double dx = p2.dx - p1.dx, dy = p2.dy - p1.dy;
    final double len = sqrt(dx * dx + dy * dy);
    if (len == 0) return;
    const double sh = 10.0;
    final int n = (len / sh).ceil();
    final Paint stripePaint = Paint()
      ..color = stripeColor.withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = thickness
      ..strokeCap = StrokeCap.butt
      ..isAntiAlias = true;
    for (int i = 0; i < n; i++) {
      if (i.isOdd) {
        final double t1 = i / n, t2 = (i + 1) / n;
        canvas.drawLine(Offset(p1.dx + t1 * dx, p1.dy + t1 * dy), Offset(p1.dx + t2 * dx, p1.dy + t2 * dy), stripePaint);
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, p = physics;
    final gY = p.groundY, gT = p.grassTop, gH = p.goalH, gD = p.goalD;

    _drawStadium(canvas, w, h, gT, gY, gD);
    _drawFieldMarkings(canvas, w, gT, gY, gD);
    
    // 1. Draw Interior Nets (Far background)
    _drawGoalInterior(canvas, w, gT, gY, gH, gD, isLeft: true);
    _drawGoalInterior(canvas, w, gT, gY, gH, gD, isLeft: false);
    
    // 2. Draw Players and Ball (Inside the goal)
    _drawPlayer(canvas, p.player, Colors.blue.shade500, gY, isBot: false);
    _drawPlayer(canvas, p.bot, Colors.red.shade500, gY, isBot: true);
    _drawBall(canvas, p.ball, gY);

    // 3. Draw Front Posts and Crossbar (Foreground, covers the player if they stand behind it)
    _drawGoalPosts(canvas, w, gT, gY, gH, gD, isLeft: true);
    _drawGoalPosts(canvas, w, gT, gY, gH, gD, isLeft: false);
  }

  void _drawStadium(Canvas canvas, double w, double h, double gT, double gY, double gD) {
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFF0F172A));
    final crowdH = h * 0.45;
    final palette = [const Color(0xFFEF4444), const Color(0xFF3B82F6), const Color(0xFFF5A623), const Color(0xFFF59E0B), const Color(0xFF8B5CF6), const Color(0xFFEC4899), const Color(0xFFFFFFFF), const Color(0xFFFCD34D)];
    final rng = Random(42);
    final rows = 12;
    final rowH = crowdH / rows;
    for (int row = 0; row < rows; row++) {
      final yMid = row * rowH + rowH * 0.5;
      final headR = 3.5 + row * 0.4;
      final colW = headR * 2.8;
      final count = (w / colW).ceil() + 2;
      final off = row.isOdd ? colW * 0.5 : 0.0;
      for (int i = 0; i < count; i++) {
        final x = i * colW - off;
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, yMid + headR), width: headR * 1.8, height: headR * 2.2), Radius.circular(headR * 0.4)), Paint()..color = palette[rng.nextInt(palette.length)].withValues(alpha: 0.85));
        canvas.drawCircle(Offset(x, yMid), headR, Paint()..color = const Color(0xFFFFD180));
      }
    }
    final grassLeft = 4.0, grassRight = w - 4.0, grassTopY = gY - 110.0, grassBottomY = gY + 55.0;
    const dark = Color(0xFF2E7D32), light = Color(0xFF4CAF50);
    const n = 12;
    final sw = (grassRight - grassLeft) / n;
    for (int i = 0; i < n; i++) {
      final pTL = project(grassLeft + i * sw, grassTopY, w, gT, gY), pTR = project(grassLeft + (i + 1) * sw, grassTopY, w, gT, gY), pBR = project(grassLeft + (i + 1) * sw, grassBottomY, w, gT, gY), pBL = project(grassLeft + i * sw, grassBottomY, w, gT, gY);
      canvas.drawPath(Path()..moveTo(pTL.dx, pTL.dy)..lineTo(pTR.dx, pTR.dy)..lineTo(pBR.dx, pBR.dy)..lineTo(pBL.dx, pBL.dy)..close(), Paint()..color = i.isEven ? dark : light);
    }
    final wallPaint = Paint()..color = const Color(0xFF1E40AF), wallTopPaint = Paint()..color = const Color(0xFF60A5FA);
    final wallH = 45.0;
    final pTLGrass = project(grassLeft, grassTopY, w, gT, gY), pTRGrass = project(grassRight, grassTopY, w, gT, gY), pBLGrass = project(grassLeft, grassBottomY, w, gT, gY), pBRGrass = project(grassRight, grassBottomY, w, gT, gY);
    canvas.drawPath(Path()..moveTo(pTLGrass.dx, pTLGrass.dy)..lineTo(pTRGrass.dx, pTRGrass.dy)..lineTo(pTRGrass.dx, pTRGrass.dy - wallH)..lineTo(pTLGrass.dx, pTLGrass.dy - wallH)..close(), wallPaint);
    canvas.drawLine(Offset(pTLGrass.dx, pTLGrass.dy - wallH), Offset(pTRGrass.dx, pTRGrass.dy - wallH), wallTopPaint..strokeWidth=3);
    canvas.drawPath(Path()..moveTo(pBLGrass.dx, pBLGrass.dy)..lineTo(pTLGrass.dx, pTLGrass.dy)..lineTo(pTLGrass.dx, pTLGrass.dy - wallH)..lineTo(pBLGrass.dx, pBLGrass.dy - wallH)..close(), wallPaint);
    canvas.drawLine(Offset(pBLGrass.dx, pBLGrass.dy - wallH), Offset(pTLGrass.dx, pTLGrass.dy - wallH), wallTopPaint..strokeWidth=3);
    canvas.drawPath(Path()..moveTo(pBRGrass.dx, pBRGrass.dy)..lineTo(pTRGrass.dx, pTRGrass.dy)..lineTo(pTRGrass.dx, pTRGrass.dy - wallH)..lineTo(pBRGrass.dx, pBRGrass.dy - wallH)..close(), wallPaint);
    canvas.drawLine(Offset(pBRGrass.dx, pBRGrass.dy - wallH), Offset(pTRGrass.dx, pTRGrass.dy - wallH), wallTopPaint..strokeWidth=3);
    final adW = (pTRGrass.dx - pTLGrass.dx) / 5;
    final adColors = [const Color(0xFFEF4444), const Color(0xFFF5A623), const Color(0xFFF59E0B), const Color(0xFF8B5CF6), const Color(0xFFEC4899)];
    for (int i = 0; i < 5; i++) canvas.drawRect(Rect.fromLTWH(pTLGrass.dx + i * adW + 5, pTLGrass.dy - wallH + 10, adW - 10, wallH - 15), Paint()..color = adColors[i]);
  }

  void _drawFieldMarkings(Canvas canvas, double w, double gT, double gY, double gD) {
    final lp = Paint()..color = Colors.white.withValues(alpha: 0.70)..strokeWidth = 2.5..style = PaintingStyle.stroke..isAntiAlias = true;
    final fieldLeft = gD + 18.0, fieldRight = w - gD - 18.0, cY = gY - 17.5, fieldTop = cY - 70.0, fieldBottom = cY + 70.0, fieldHeight = fieldBottom - fieldTop, fieldWidth = fieldRight - fieldLeft, cR = fieldHeight * 0.28;
    Offset pj(double x, double y) => project(x, y, w, gT, gY);
    void drawPjLine(double x1, double y1, double x2, double y2) => canvas.drawLine(pj(x1, y1), pj(x2, y2), lp);
    void drawPjRect(double left, double top, double right, double bottom) {
      canvas.drawPath(Path()..moveTo(pj(left, top).dx, pj(left, top).dy)..lineTo(pj(right, top).dx, pj(right, top).dy)..lineTo(pj(right, bottom).dx, pj(right, bottom).dy)..lineTo(pj(left, bottom).dx, pj(left, bottom).dy)..close(), lp);
    }
    drawPjRect(fieldLeft, fieldTop, fieldRight, fieldBottom);
    drawPjLine(w / 2, fieldTop, w / 2, fieldBottom);
    final Path path = Path();
    for (int i = 0; i <= 16; i++) {
      final double angle = 2 * pi * i / 16, cx = w / 2 + cos(angle) * cR, cy = cY + sin(angle) * cR * 0.85;
      final Offset pt = pj(cx, cy);
      if (i == 0) path.moveTo(pt.dx, pt.dy); else path.lineTo(pt.dx, pt.dy);
    }
    canvas.drawPath(path, lp);
    canvas.drawCircle(pj(w / 2, cY), 4.0, Paint()..color = Colors.white.withValues(alpha: 0.70));
    final boxW = fieldWidth * 0.18, boxTop = fieldTop + fieldHeight * 0.16, boxBottom = fieldBottom - fieldHeight * 0.16;
    drawPjRect(fieldLeft, boxTop, fieldLeft + boxW, boxBottom);
    drawPjRect(fieldRight - boxW, boxTop, fieldRight, boxBottom);
    final areaW = fieldWidth * 0.07, areaTop = fieldTop + fieldHeight * 0.33, areaBottom = fieldBottom - fieldHeight * 0.33;
    drawPjRect(fieldLeft, areaTop, fieldLeft + areaW, areaBottom);
    drawPjRect(fieldRight - areaW, areaTop, fieldRight, areaBottom);
  }

  void _drawGoalInterior(Canvas canvas, double w, double gT, double gY, double gH, double gD, {required bool isLeft}) {
    final double dir = isLeft ? 1.0 : -1.0;
    const double goalOffset = 18.0;
    final double frontX = isLeft ? goalOffset + gD : w - goalOffset - gD;
    final double backX = isLeft ? goalOffset : w - goalOffset;
    final double roofFrontY = gY - gH, roofBackY = gY - gH * 0.95; 
    final double farYDep = 35.0; 
    final Offset pFarFrontBase = project(frontX, gY - farYDep, w, gT, gY), pFarBackBase = project(backX, gY - farYDep, w, gT, gY);
    final double farFrontX = pFarFrontBase.dx, farBackX = pFarBackBase.dx, farBotY = pFarFrontBase.dy;
    final Offset pFarFrontRoof = project(frontX, roofFrontY - farYDep, w, gT, gY), pFarBackRoof = project(backX, roofBackY - farYDep, w, gT, gY);
    final double farRoofFrontY = pFarFrontRoof.dy, farRoofBackY = pFarBackRoof.dy;
    const double R = 7.0;
    final double farCx = farFrontX - dir * R;

    // Dark background for inside goal
    canvas.drawPath(Path()..moveTo(project(backX, gY, w, gT, gY).dx, gY)..lineTo(project(backX, gY, w, gT, gY).dx, roofBackY)..lineTo(project(frontX, gY, w, gT, gY).dx, roofFrontY)..lineTo(farFrontX, farRoofFrontY)..lineTo(farFrontX, farBotY)..lineTo(farBackX, farBotY)..lineTo(farBackX, farRoofBackY)..close(), Paint()..color = Colors.black.withValues(alpha: 0.15));

    final farFramePaint = Paint()..color = Colors.white.withValues(alpha: 0.95)..strokeWidth = 5.5..style = PaintingStyle.stroke..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round..isAntiAlias = true;
    final farBackPostPaint = Paint()..color = Colors.white.withValues(alpha: 0.70)..strokeWidth = 4.5..style = PaintingStyle.stroke..strokeCap = StrokeCap.round..isAntiAlias = true;
    
    // Far frame
    canvas.drawPath(Path()..moveTo(farFrontX, farBotY)..lineTo(farFrontX, farRoofFrontY + R)..quadraticBezierTo(farFrontX, farRoofFrontY, farCx, farRoofFrontY)..lineTo(farBackX, farRoofBackY), farFramePaint);
    canvas.drawLine(Offset(farBackX, farBotY), Offset(farBackX, farRoofBackY), farBackPostPaint);
    canvas.drawLine(Offset(farBackX, farBotY), Offset(farFrontX, farBotY), farBackPostPaint);
    canvas.drawLine(Offset(project(backX, gY, w, gT, gY).dx, roofBackY), Offset(farBackX, farRoofBackY), farBackPostPaint);
    canvas.drawLine(Offset(project(backX, gY, w, gT, gY).dx, gY), Offset(farBackX, farBotY), farBackPostPaint);

    final netPaint = Paint()..color = Colors.white.withValues(alpha: 0.65)..strokeWidth = 1.35..style = PaintingStyle.stroke..isAntiAlias = true;
    // Roof Net
    _drawDiamondNet(canvas, Offset(project(backX, gY, w, gT, gY).dx, roofBackY), Offset(project(frontX, gY, w, gT, gY).dx, roofFrontY), Offset(farBackX, farRoofBackY), Offset(farFrontX, farRoofFrontY), 8, 3, netPaint);
    // Back Net
    _drawDiamondNet(canvas, Offset(project(backX, gY, w, gT, gY).dx, roofBackY), Offset(farBackX, farRoofBackY), Offset(project(backX, gY, w, gT, gY).dx, gY), Offset(farBackX, farBotY), 8, 6, netPaint);
    // Far Side Net
    _drawDiamondNet(canvas, Offset(farBackX, farRoofBackY), Offset(farFrontX, farRoofFrontY), Offset(farBackX, farBotY), Offset(farFrontX, farBotY), 6, 6, netPaint);
    // Note: Near Side Net moved to _drawGoalPosts!

    // Draw BACK HALF of the crossbar (so player is in front of it)
    final double projFrontX = project(frontX, gY, w, gT, gY).dx;
    final double midX = (projFrontX + farFrontX) / 2.0;
    final double midY = (roofFrontY + farRoofFrontY) / 2.0;
    final Paint nearFramePaint = Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 7.0..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round..isAntiAlias = true;
    canvas.drawLine(Offset(midX, midY), Offset(farFrontX, farRoofFrontY), nearFramePaint);
  }

  void _drawGoalPosts(Canvas canvas, double w, double gT, double gY, double gH, double gD, {required bool isLeft}) {
    final double dir = isLeft ? 1.0 : -1.0;
    const double goalOffset = 18.0;
    final double frontX = isLeft ? goalOffset + gD : w - goalOffset - gD;
    final double backX  = isLeft ? goalOffset : w - goalOffset;
    final double roofFrontY = gY - gH, roofBackY = gY - gH * 0.95;
    final double farYDep = 35.0; 
    final double farFrontX = project(frontX, gY - farYDep, w, gT, gY).dx;
    final double farRoofFrontY = project(frontX, roofFrontY - farYDep, w, gT, gY).dy;
    const double R = 7.0;
    final double projFrontX = project(frontX, gY, w, gT, gY).dx, projBackX = project(backX, gY, w, gT, gY).dx;
    final double cxCorner = projFrontX - dir * R, cyCorner = roofFrontY + R;

    final Paint nearFramePaint = Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 7.0..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round..isAntiAlias = true;
    final Paint nearBackPostPaint = Paint()..color = Colors.white.withValues(alpha: 0.70)..style = PaintingStyle.stroke..strokeWidth = 6.5..strokeCap = StrokeCap.round..isAntiAlias = true;
    final netPaint = Paint()..color = Colors.white.withValues(alpha: 0.65)..strokeWidth = 1.35..style = PaintingStyle.stroke..isAntiAlias = true;

    // Draw the Near Side Net (OVER the player)
    _drawDiamondNet(canvas, Offset(projBackX, roofBackY), Offset(projFrontX, roofFrontY), Offset(projBackX, gY), Offset(projFrontX, gY), 6, 6, netPaint);

    // Draw Near Frame
    canvas.drawPath(Path()..moveTo(projFrontX, gY)..lineTo(projFrontX, cyCorner)..quadraticBezierTo(projFrontX, roofFrontY, cxCorner, roofFrontY)..lineTo(projBackX, roofBackY), nearFramePaint);
    
    // Draw FRONT HALF of the crossbar (so player is behind it)
    final double midX = (projFrontX + farFrontX) / 2.0;
    final double midY = (roofFrontY + farRoofFrontY) / 2.0;
    canvas.drawLine(Offset(projFrontX, roofFrontY), Offset(midX, midY), nearFramePaint);
    
    canvas.drawLine(Offset(projBackX, roofBackY), Offset(projBackX, gY), nearBackPostPaint);
  }

  void _drawPlayer(Canvas canvas, _Player p, Color color, double gY, {required bool isBot}) {
    final cx = p.x, cy = p.y, r = p.r;
    canvas.drawOval(Rect.fromCenter(center: Offset(cx, gY - 2), width: r * 1.5, height: 7), Paint()..color = Colors.black.withValues(alpha: 0.28) ..isAntiAlias = true);
    canvas.drawCircle(Offset(cx, cy), r, Paint()..shader = RadialGradient(colors: [Color.lerp(color, Colors.white, 0.48)!, color, Color.lerp(color, Colors.black, 0.40)!], center: const Alignment(-0.30, -0.40)).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: r))..isAntiAlias = true);
    canvas.drawCircle(Offset(cx, cy), r, Paint()..color = Colors.white.withValues(alpha: 0.52)..style = PaintingStyle.stroke ..strokeWidth = 2.2 ..isAntiAlias = true);
    if (avatar != null && !isBot) {
      canvas.save();
      canvas.clipPath(Path()..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r - 2)));
      paintImage(canvas: canvas, rect: Rect.fromCircle(center: Offset(cx, cy), radius: r - 2), image: avatar!, fit: BoxFit.cover, isAntiAlias: true);
      canvas.restore();
      canvas.drawCircle(Offset(cx, cy), r, Paint()..color = Colors.white.withValues(alpha: 0.50)..style = PaintingStyle.stroke ..strokeWidth = 2.2 ..isAntiAlias = true);
    } else {
      final eY = cy - r * 0.18, eR = r * 0.15, eDx = r * 0.22;
      for (final sx in [-1.0, 1.0]) {
        canvas.drawCircle(Offset(cx + sx * eDx, eY), eR, Paint()..color = Colors.white ..isAntiAlias = true);
        canvas.drawCircle(Offset(cx + sx * eDx + (isBot ? -1.5 : 1.5), eY + 1.5), eR * 0.54, Paint()..color = Colors.black ..isAntiAlias = true);
      }
      canvas.drawArc(Rect.fromCenter(center: Offset(cx, cy + r * 0.35), width: r * 0.65, height: r * 0.38), isBot ? 0 : pi, pi, false, Paint()..color = Colors.white.withValues(alpha: 0.8)..style = PaintingStyle.stroke ..strokeWidth = 1.8 ..isAntiAlias = true);
    }
  }

  void _drawBall(Canvas canvas, _Ball ball, double gY) {
    final cx = ball.x, cy = ball.y, r = ball.r;
    // Shadow
    canvas.drawOval(Rect.fromCenter(center: Offset(cx, gY - 2), width: r * 2.2, height: 5.5), 
        Paint()..color = Colors.black.withValues(alpha: 0.3) ..isAntiAlias = true);
        
    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(ball.spin);

    // Clip to circle
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: r)));

    // Base White Sphere
    final bgPaint = Paint()..color = const Color(0xFFF0F0F0)..isAntiAlias = true;
    canvas.drawCircle(Offset.zero, r, bgPaint);

    // Black Pentagons
    final patchPaint = Paint()..color = const Color(0xFF151515)..isAntiAlias = true;
    final linePaint = Paint()..color = const Color(0xFF151515)..strokeWidth = 1.5..style = PaintingStyle.stroke..isAntiAlias = true;
    
    void drawPentagon(Offset center, double radius, double angle) {
      final path = Path();
      for (int i = 0; i < 5; i++) {
        final a = angle + i * 2 * pi / 5;
        final x = center.dx + cos(a) * radius;
        final y = center.dy + sin(a) * radius;
        if (i == 0) path.moveTo(x, y);
        else path.lineTo(x, y);
      }
      path.close();
      canvas.drawPath(path, patchPaint);
    }

    // Center pentagon
    drawPentagon(Offset.zero, r * 0.38, 0);

    // Surrounding pentagons & lines
    for (int i = 0; i < 5; i++) {
      final a = (i * 2 * pi / 5) + pi / 5; // Offset by half a step
      
      // Lines connecting center to outer pentagons
      final lx1 = cos(a) * (r * 0.31);
      final ly1 = sin(a) * (r * 0.31);
      final lx2 = cos(a) * (r * 0.75);
      final ly2 = sin(a) * (r * 0.75);
      canvas.drawLine(Offset(lx1, ly1), Offset(lx2, ly2), linePaint);
      
      // Outer pentagons
      drawPentagon(Offset(cos(a) * r * 0.95, sin(a) * r * 0.95), r * 0.38, a);
    }

    // Light reflection for 3D sphere look
    canvas.drawCircle(Offset.zero, r, Paint()..shader = RadialGradient(
      colors: [Colors.white.withValues(alpha: 0.9), Colors.transparent, Colors.black.withValues(alpha: 0.65)],
      stops: const [0.0, 0.4, 1.0],
      center: const Alignment(-0.35, -0.35),
      radius: 1.0
    ).createShader(Rect.fromCircle(center: Offset.zero, radius: r)));
    
    canvas.restore();
    
    // Outline
    canvas.drawCircle(Offset(cx, cy), r, Paint()..color = Colors.black.withValues(alpha: 0.5)..style = PaintingStyle.stroke..strokeWidth = 1.5..isAntiAlias = true);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
