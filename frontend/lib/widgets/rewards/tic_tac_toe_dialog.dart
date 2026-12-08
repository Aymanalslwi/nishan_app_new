import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';
import '../../utils/app_colors.dart';
import '../points_success_dialog.dart';
import '../../l10n/app_translations.dart';

class TicTacToeDialog extends StatefulWidget {
  const TicTacToeDialog({super.key});

  @override
  State<TicTacToeDialog> createState() => _TicTacToeDialogState();
}

enum PlayerSide { x, o }
enum GameState { selecting, playing, finished }

class _TicTacToeDialogState extends State<TicTacToeDialog> with TickerProviderStateMixin {
  GameState _gameState = GameState.selecting;
  PlayerSide? _userSide;
  PlayerSide? _botSide;
  
  bool _isUserTurn = false;
  bool _isProcessing = false;
  
  // Board: 0=Empty, 1=X, 2=O
  List<int> _board = List.filled(9, 0);
  
  // Track order of moves for infinite logic
  List<int> _xMoves = [];
  List<int> _oMoves = [];

  // Timers
  Timer? _gameTimer;
  int _userTimeLeft = 59;
  int _botTimeLeft = 59;

  // Animation for winning line
  late AnimationController _lineController;
  List<int>? _winningLine;

  @override
  void initState() {
    super.initState();
    _lineController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
  }

  @override
  void dispose() {
    _lineController.dispose();
    _gameTimer?.cancel();
    super.dispose();
  }

  Future<void> _startGame(PlayerSide selectedSide) async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final token = authProvider.token;
    if (token == null) return;

    setState(() {
      _userSide = selectedSide;
      _botSide = selectedSide == PlayerSide.x ? PlayerSide.o : PlayerSide.x;
      _gameState = GameState.playing;
      _isProcessing = false;
      _board = List.filled(9, 0);
      _xMoves.clear();
      _oMoves.clear();
      _userTimeLeft = 59;
      _botTimeLeft = 59;
      _winningLine = null;
      _lineController.reset();
      
      // Randomly decide who starts
      _isUserTurn = Random().nextBool();
    });

    _gameTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_gameState != GameState.playing) return;
      setState(() {
        if (_isUserTurn) {
          _userTimeLeft--;
          if (_userTimeLeft <= 0) _endGame(false); // User timeout
        } else {
          _botTimeLeft--;
          if (_botTimeLeft <= 0) _endGame(true); // Bot timeout
        }
      });
    });

    if (!_isUserTurn) {
      _makeBotMove();
    }
  }

  Future<void> _submitScore(int points) async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final token = authProvider.token;
    if (token == null) return;

    setState(() => _isProcessing = true);
    final result = await ApiService.playGame(token, 'X vs O', points: points);
    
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
    bool won = points > 0;
    
    Navigator.pop(context, true);

    PointsSuccessDialog.show(
      context,
      title: won ? context.tr('won_tic_tac_toe') : context.tr('loss_tic_tac_toe'),
      points: points,
      pointsLabel: context.tr('point_suffix'),
      gameName: 'X vs O',
      onDoubleRewardAdWatched: won ? () async {} : null,
      onLossAdWatched: !won ? () async {} : null,
    );
  }

  void _handleCellTap(int index) {
    if (!_isUserTurn || _gameState != GameState.playing || _board[index] != 0 || _isProcessing) return;

    bool gameOver = _makeMove(index, _userSide!);
    if (gameOver) return; // _makeMove handles _endGame

    if (_board.every((val) => val != 0)) {
      _handleDrawReset();
      return;
    }

    setState(() {
      _isUserTurn = false;
    });

    _makeBotMove();
  }

  // Returns true if game ended
  bool _makeMove(int index, PlayerSide side) {
    int val = side == PlayerSide.x ? 1 : 2;
    List<int> movesList = side == PlayerSide.x ? _xMoves : _oMoves;

    setState(() {
      _board[index] = val;
      movesList.add(index);
    });

    // Check win
    List<int>? winLine = _getWinningLine(side);
    if (winLine != null) {
      _endGame(side == _userSide, winLine);
      return true;
    }

    return false;
  }

  List<int>? _getWinningLine(PlayerSide side) {
    int val = side == PlayerSide.x ? 1 : 2;
    const lines = [
      [0, 1, 2], [3, 4, 5], [6, 7, 8], // rows
      [0, 3, 6], [1, 4, 7], [2, 5, 8], // cols
      [0, 4, 8], [2, 4, 6]             // diagonals
    ];

    for (var line in lines) {
      if (_board[line[0]] == val && _board[line[1]] == val && _board[line[2]] == val) {
        return line;
      }
    }
    return null;
  }

  bool _checkWin(PlayerSide side) {
    return _getWinningLine(side) != null;
  }

  void _endGame(bool userWon, [List<int>? winLine]) {
    _gameTimer?.cancel();
    
    setState(() {
      _gameState = GameState.finished;
      _winningLine = winLine;
    });

    // Draw the line if there's a winner (not a timeout tie)
    if (winLine != null) {
      _lineController.forward();
    }

    // Delay showing the result screen so the player can see the winning line
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) {
        _submitScore(userWon ? 3 : 0);
      }
    });
  }

  void _handleDrawReset() {
    setState(() {
      _isProcessing = true;
    });

    // Quietly wait 1.2 seconds before clearing the board smoothly
    Future.delayed(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      setState(() {
        _board = List.filled(9, 0);
        _xMoves.clear();
        _oMoves.clear();
        
        // Toggle whose turn is next on a clean board
        _isUserTurn = !_isUserTurn;
        _isProcessing = false;
      });

      // If it is bot's turn, trigger bot move
      if (!_isUserTurn) {
        _makeBotMove();
      }
    });
  }

  Future<void> _makeBotMove() async {
    if (_gameState != GameState.playing) return;
    
    setState(() => _isProcessing = true);
    await Future.delayed(Duration(milliseconds: 600 + Random().nextInt(500))); // Simulate thinking
    if (!mounted || _gameState != GameState.playing) return;

    int move = _getBestBotMove();
    bool gameOver = _makeMove(move, _botSide!);
    if (gameOver) return;

    if (_board.every((val) => val != 0)) {
      _handleDrawReset();
      return;
    }

    setState(() {
      _isUserTurn = true;
      _isProcessing = false;
    });
  }

  int _getBestBotMove() {
    // 0. 50% chance to play completely randomly to reduce difficulty
    if (Random().nextDouble() < 0.5) {
      List<int> available = [];
      for (int i = 0; i < 9; i++) {
        if (_board[i] == 0) available.add(i);
      }
      if (available.isNotEmpty) {
        available.shuffle();
        return available.first;
      }
    }

    // 1. Try to win (evaluating the board as if we put the 4th piece and win immediately)
    int winMove = _findWinningMove(_botSide!);
    if (winMove != -1) return winMove;

    // 2. Try to block user (always block, 100% chance)
    int blockMove = _findWinningMove(_userSide!);
    if (blockMove != -1) return blockMove;

    // 3. Get available slots
    List<int> available = [];
    for (int i = 0; i < 9; i++) {
      if (_board[i] == 0) available.add(i);
    }
    
    // 4. Take center if available
    if (available.contains(4)) return 4;
    
    // 5. Take corners if available (0, 2, 6, 8)
    List<int> corners = [0, 2, 6, 8].where((c) => available.contains(c)).toList();
    if (corners.isNotEmpty) {
      corners.shuffle();
      return corners.first;
    }
    
    // 6. Take remaining available (edges)
    available.shuffle();
    return available.first;
  }

  int _findWinningMove(PlayerSide side) {
    int val = side == PlayerSide.x ? 1 : 2;
    
    for (int i = 0; i < 9; i++) {
      if (_board[i] == 0) {
        // Simulate move
        _board[i] = val;
        bool wins = _checkWin(side);
        // Revert
        _board[i] = 0;
        
        if (wins) return i;
      }
    }
    return -1;
  }

  Widget _buildSelectionScreen() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isDark ? AppColors.darkElevated : AppColors.lightElevated,
          ),
          child: const Icon(Icons.grid_3x3_rounded, size: 40, color: Colors.amber),
        ),
        const SizedBox(height: 20),
        Text(
          'X vs O',
          style: TextStyle(
            fontSize: 24, 
            fontWeight: FontWeight.bold, 
            color: isDark ? Colors.white : AppColors.darkSurface,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          context.tr('tic_tac_toe_desc'),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: isDark ? Colors.white70 : AppColors.lightTextMuted, 
            fontSize: 14, 
            height: 1.5,
          ),
        ),
        const SizedBox(height: 30),
        Text(
          context.tr('choose_your_symbol'), 
          style: TextStyle(
            color: isDark ? Colors.white : AppColors.darkSurface, 
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildSelectionButton(PlayerSide.x, Icons.close_rounded, Colors.blue),
            const SizedBox(width: 20),
            _buildSelectionButton(PlayerSide.o, Icons.circle_outlined, Colors.red),
          ],
        ),
        const SizedBox(height: 20),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.tr('cancel'), style: const TextStyle(color: Colors.grey)),
        ),
      ],
    );
  }

  Widget _buildSelectionButton(PlayerSide side, IconData icon, Color color) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: () => _startGame(side),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 100,
        height: 100,
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkElevated : AppColors.lightElevated,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: isDark ? 0.5 : 0.3), width: 2),
          boxShadow: [
            BoxShadow(color: color.withValues(alpha: isDark ? 0.2 : 0.08), blurRadius: 15),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 48, color: color),
            const SizedBox(height: 8),
            Text(context.tr('select'), style: TextStyle(color: color, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _buildTimer(String label, int timeLeft, bool isActive, Color color, IconData icon) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      children: [
        Row(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 6),
            Text(
              label, 
              style: TextStyle(
                color: isDark ? Colors.white : AppColors.darkSurface, 
                fontSize: 16, 
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: isActive ? color.withValues(alpha: 0.2) : (isDark ? AppColors.darkElevated : AppColors.lightElevated),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: isActive ? color : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05))),
            boxShadow: isActive ? [BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 12)] : [],
          ),
          child: Text(
            '00:${timeLeft.toString().padLeft(2, '0')}',
            style: TextStyle(
              color: isActive ? color : (isDark ? Colors.white54 : AppColors.lightTextMuted),
              fontSize: 18,
              fontWeight: FontWeight.bold,
              fontFamily: 'monospace',
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPlayingScreen() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    Color userColor = _userSide == PlayerSide.x ? Colors.blue : Colors.red;
    Color botColor = _botSide == PlayerSide.x ? Colors.blue : Colors.red;
    IconData userIcon = _userSide == PlayerSide.x ? Icons.close_rounded : Icons.circle_outlined;
    IconData botIcon = _botSide == PlayerSide.x ? Icons.close_rounded : Icons.circle_outlined;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _buildTimer(context.tr('you_player'), _userTimeLeft, _isUserTurn, userColor, userIcon),
            Text(
              'VS',
              style: TextStyle(
                color: isDark ? Colors.white24 : Colors.black26, 
                fontSize: 24, 
                fontStyle: FontStyle.italic, 
                fontWeight: FontWeight.w900,
              ),
            ),
            _buildTimer(context.tr('bot_player'), _botTimeLeft, !_isUserTurn, botColor, botIcon),
          ],
        ),
        const SizedBox(height: 30),
        LayoutBuilder(
          builder: (context, constraints) {
            final boardSize = min(MediaQuery.of(context).size.height * 0.35, 280.0);
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: boardSize,
                  height: boardSize,
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkElevated : AppColors.lightElevated,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: isDark 
                            ? Colors.black.withValues(alpha: 0.5) 
                            : AppColors.royalBlue.withValues(alpha: 0.05), 
                        blurRadius: 20,
                      ),
                    ],
                  ),
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Stack(
                      children: [
                        GridView.builder(
                          physics: const NeverScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(8),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            crossAxisSpacing: 8,
                            mainAxisSpacing: 8,
                          ),
                          itemCount: 9,
                          itemBuilder: (context, index) {
                            return _buildCell(index);
                          },
                        ),
                        if (_winningLine != null)
                          AnimatedBuilder(
                            animation: _lineController,
                            builder: (context, child) {
                              return CustomPaint(
                                size: Size(boardSize, boardSize),
                                painter: WinLinePainter(
                                  line: _winningLine!,
                                  progress: _lineController.value,
                                  color: _board[_winningLine![0]] == 1 ? Colors.blue : Colors.red,
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 30),
                SizedBox(
                  width: boardSize,
                  child: ElevatedButton.icon(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.exit_to_app_rounded, color: isDark ? Colors.white70 : AppColors.royalBlue),
                    label: Text(
                      context.tr('surrender'), 
                      style: TextStyle(color: isDark ? Colors.white70 : AppColors.royalBlue, fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildCell(int index) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    int val = _board[index];
    bool isEmpty = val == 0;
    
    PlayerSide? cellSide;
    if (val == 1) cellSide = PlayerSide.x;
    if (val == 2) cellSide = PlayerSide.o;

    Widget cellContent = const SizedBox();
    if (!isEmpty) {
      IconData icon = cellSide == PlayerSide.x ? Icons.close_rounded : Icons.circle_outlined;
      Color color = cellSide == PlayerSide.x ? Colors.blue : Colors.red;
      
      cellContent = Icon(icon, size: 48, color: color);
    }

    return GestureDetector(
      onTap: () => _handleCellTap(index),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: isDark ? null : Border.all(color: Colors.black.withValues(alpha: 0.05)),
        ),
        child: Center(child: cellContent),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      backgroundColor: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
          boxShadow: [
            BoxShadow(
              color: isDark 
                  ? Colors.black.withValues(alpha: 0.4) 
                  : AppColors.royalBlue.withValues(alpha: 0.1), 
              blurRadius: 40, 
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: SingleChildScrollView(
          child: _gameState == GameState.selecting 
              ? _buildSelectionScreen()
              : _buildPlayingScreen(),
        ),
      ),
    );
  }
}

class WinLinePainter extends CustomPainter {
  final List<int> line;
  final double progress;
  final Color color;

  WinLinePainter({required this.line, required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (progress == 0) return;

    final paint = Paint()
      ..color = color
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round;

    // Calculate center coordinates for a specific cell index
    Offset getCenter(int index) {
      int row = index ~/ 3;
      int col = index % 3;
      double cellSize = (size.width - 32) / 3; // 16 padding on both sides
      double x = 8 + col * (cellSize + 8) + cellSize / 2;
      double y = 8 + row * (cellSize + 8) + cellSize / 2;
      return Offset(x, y);
    }

    Offset start = getCenter(line[0]);
    Offset end = getCenter(line[2]);

    // Extend line slightly outwards
    Offset diff = end - start;
    Offset dir = diff / diff.distance;
    start = start - dir * 24;
    end = end + dir * 24;

    // Current endpoint based on animation progress
    Offset currentEnd = start + (end - start) * progress;

    canvas.drawLine(start, currentEnd, paint);
  }

  @override
  bool shouldRepaint(WinLinePainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.line != line;
  }
}
