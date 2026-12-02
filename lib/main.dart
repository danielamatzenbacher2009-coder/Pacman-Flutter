import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const PacManApp());
}

class PacManApp extends StatelessWidget {
  const PacManApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter Pac-Man 2P',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: Colors.black,
      ),
      home: const PacManGameScreen(),
    );
  }
}

enum Direction { up, down, left, right, none }

enum GhostType { blinky, pinky, inky, clyde }

enum GhostState { scatter, chase, frightened, eaten }

class PlayerEntity {
  final int id;
  final Color color;
  final Point<double> spawnPos;
  final Direction initialDir;

  double x;
  double y;
  Direction dir;
  Direction nextDir;
  double mouthAngle = 0.2;
  bool mouthOpening = true;

  int score = 0;
  int lives = 3;
  bool alive = true;

  // Controle de poder de 5.000 em 5.000 pontos
  int powerCharges = 0;
  int nextPowerMilestone = 5000;

  // Controle de vida a cada 7 fantasmas comidos
  int ghostsEaten = 0;

  PlayerEntity({
    required this.id,
    required this.color,
    required this.spawnPos,
    required this.initialDir,
  })  : x = spawnPos.x,
        y = spawnPos.y,
        dir = Direction.none,
        nextDir = Direction.none;

  bool get powerReady => powerCharges > 0 && alive;

  void resetPosition() {
    x = spawnPos.x;
    y = spawnPos.y;
    dir = Direction.none;
    nextDir = Direction.none;
    alive = lives > 0;
  }

  void fullReset() {
    score = 0;
    lives = 3;
    alive = true;
    powerCharges = 0;
    nextPowerMilestone = 5000;
    ghostsEaten = 0;
    resetPosition();
  }
}

class Ghost {
  final GhostType type;
  final Color baseColor;
  final Point<int> scatterTarget;
  final Point<double> spawnPos;

  double x;
  double y;
  Direction dir;
  GhostState state;
  double releaseTimer;

  Ghost({
    required this.type,
    required this.baseColor,
    required this.scatterTarget,
    required this.spawnPos,
    this.releaseTimer = 0,
  })  : x = spawnPos.x,
        y = spawnPos.y,
        dir = Direction.up,
        state = GhostState.scatter;

  void reset() {
    x = spawnPos.x;
    y = spawnPos.y;
    dir = Direction.up;
    state = GhostState.scatter;
  }
}

class _ScorePopup {
  double x;
  double y;
  final String text;
  final Color color;
  double timer = 1.15;

  _ScorePopup({
    required this.x,
    required this.y,
    required this.text,
    this.color = Colors.cyanAccent,
  });
}

class _ShockwaveEffect {
  double x;
  double y;
  final Color color;
  double radius = 0.2;
  final double maxRadius = 4.6;
  double timer = 0.55;

  _ShockwaveEffect({
    required this.x,
    required this.y,
    required this.color,
  });
}

class PacManGameScreen extends StatefulWidget {
  const PacManGameScreen({super.key});

  @override
  State<PacManGameScreen> createState() => _PacManGameScreenState();
}

class _PacManGameScreenState extends State<PacManGameScreen>
    with SingleTickerProviderStateMixin {
  late Ticker _ticker;
  Duration _lastElapsed = Duration.zero;

  static const int powerInterval = 5000;
  static const int ghostsPerExtraLife = 7;
  static const int maxLives = 5;

  static const List<List<int>> initialMap = [
    [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
    [1, 3, 2, 2, 2, 2, 2, 2, 2, 1, 2, 2, 2, 2, 2, 2, 2, 3, 1],
    [1, 2, 1, 1, 2, 1, 1, 1, 2, 1, 2, 1, 1, 1, 2, 1, 1, 2, 1],
    [1, 2, 1, 1, 2, 1, 1, 1, 2, 1, 2, 1, 1, 1, 2, 1, 1, 2, 1],
    [1, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 1],
    [1, 2, 1, 1, 2, 1, 2, 1, 1, 1, 1, 1, 2, 1, 2, 1, 1, 2, 1],
    [1, 2, 2, 2, 2, 1, 2, 2, 2, 1, 2, 2, 2, 1, 2, 2, 2, 2, 1],
    [1, 1, 1, 1, 2, 1, 1, 1, 0, 1, 0, 1, 1, 1, 2, 1, 1, 1, 1],
    [0, 0, 0, 1, 2, 1, 0, 0, 0, 0, 0, 0, 0, 1, 2, 1, 0, 0, 0],
    [1, 1, 1, 1, 2, 1, 0, 1, 1, 4, 1, 1, 0, 1, 2, 1, 1, 1, 1],
    [0, 0, 0, 0, 2, 0, 0, 1, 0, 0, 0, 1, 0, 0, 2, 0, 0, 0, 0],
    [1, 1, 1, 1, 2, 1, 0, 1, 1, 1, 1, 1, 0, 1, 2, 1, 1, 1, 1],
    [0, 0, 0, 1, 2, 1, 0, 0, 0, 0, 0, 0, 0, 1, 2, 1, 0, 0, 0],
    [1, 1, 1, 1, 2, 1, 0, 1, 1, 1, 1, 1, 0, 1, 2, 1, 1, 1, 1],
    [1, 2, 2, 2, 2, 2, 2, 2, 2, 1, 2, 2, 2, 2, 2, 2, 2, 2, 1],
    [1, 2, 1, 1, 2, 1, 1, 1, 2, 1, 2, 1, 1, 1, 2, 1, 1, 2, 1],
    [1, 3, 2, 1, 2, 2, 2, 2, 2, 0, 2, 2, 2, 2, 2, 1, 2, 3, 1],
    [1, 1, 2, 1, 2, 1, 2, 1, 1, 1, 1, 1, 2, 1, 2, 1, 2, 1, 1],
    [1, 2, 2, 2, 2, 1, 2, 2, 2, 1, 2, 2, 2, 1, 2, 2, 2, 2, 1],
    [1, 2, 1, 1, 1, 1, 1, 1, 2, 1, 2, 1, 1, 1, 1, 1, 1, 2, 1],
    [1, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 1],
    [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
  ];

  late List<List<int>> grid;
  int get rows => grid.length;
  int get cols => grid[0].length;

  int playerCount = 1;
  late List<PlayerEntity> players;

  int highScore = 0;
  int level = 1;
  int pelletsRemaining = 0;

  bool showModeSelection = true;
  bool isCountdownActive = false;
  double countdownTimer = 3.0;
  bool isPaused = false;
  bool isGameOver = false;

  double frightenedTimer = 0.0;
  int ghostComboMultiplier = 1;
  double modeTimer = 0.0;
  bool isChaseMode = false;

  bool fruitActive = false;
  double fruitTimer = 0.0;
  int pelletsEatenInLevel = 0;

  final List<_ScorePopup> popups = [];
  final List<_ShockwaveEffect> shockwaves = [];
  late List<Ghost> ghosts;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _initPlayers();
    _initGhosts();
    _prepareMap(fullReset: true, startCountdown: false);
    _ticker = createTicker(_onTick)..start();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  void _initPlayers() {
    players = [
      PlayerEntity(
        id: 1,
        color: Colors.yellow,
        spawnPos: const Point(8.0, 16.0),
        initialDir: Direction.left,
      ),
      PlayerEntity(
        id: 2,
        color: const Color(0xFF4ADE80),
        spawnPos: const Point(10.0, 16.0),
        initialDir: Direction.right,
      ),
    ];
  }

  void _initGhosts() {
    ghosts = [
      Ghost(
        type: GhostType.blinky,
        baseColor: const Color(0xFFFF0000),
        scatterTarget: const Point(17, 0),
        spawnPos: const Point(9.0, 8.0),
        releaseTimer: 0,
      ),
      Ghost(
        type: GhostType.pinky,
        baseColor: const Color(0xFFFFB8FF),
        scatterTarget: const Point(1, 0),
        spawnPos: const Point(9.0, 10.0),
        releaseTimer: 2.0,
      ),
      Ghost(
        type: GhostType.inky,
        baseColor: const Color(0xFF00FFFF),
        scatterTarget: const Point(18, 21),
        spawnPos: const Point(8.0, 10.0),
        releaseTimer: 5.0,
      ),
      Ghost(
        type: GhostType.clyde,
        baseColor: const Color(0xFFFFB852),
        scatterTarget: const Point(0, 21),
        spawnPos: const Point(10.0, 10.0),
        releaseTimer: 8.0,
      ),
    ];
  }

  void _startGameWithPlayers(int count) {
    setState(() {
      playerCount = count;
      showModeSelection = false;
      isPaused = false;
      isGameOver = false;
      _prepareMap(fullReset: true, startCountdown: true);
    });
    _focusNode.requestFocus();
  }

  void _returnToModeSelectionAfterGameOver() {
    setState(() {
      isGameOver = false;
      isCountdownActive = false;
      isPaused = false;
      showModeSelection = true;
      _prepareMap(fullReset: true, startCountdown: false);
    });
    _focusNode.requestFocus();
  }

  void _prepareMap({bool fullReset = false, bool startCountdown = true}) {
    if (fullReset) {
      level = 1;
      isGameOver = false;
      for (int i = 0; i < players.length; i++) {
        players[i].fullReset();
        if (i == 1 && playerCount == 1) {
          players[i].alive = false;
        }
      }
    } else {
      for (int i = 0; i < playerCount; i++) {
        if (players[i].lives > 0) players[i].alive = true;
      }
    }

    grid = initialMap.map((row) => List<int>.from(row)).toList();
    pelletsRemaining = 0;
    pelletsEatenInLevel = 0;
    for (var row in grid) {
      for (var cell in row) {
        if (cell == 2 || cell == 3) pelletsRemaining++;
      }
    }

    _resetPositions(startCountdown: startCountdown);
  }

  void _resetPositions({bool startCountdown = true}) {
    for (int i = 0; i < playerCount; i++) {
      if (players[i].lives > 0) {
        players[i].resetPosition();
      }
    }

    frightenedTimer = 0.0;
    fruitActive = false;
    isCountdownActive = startCountdown;
    countdownTimer = 3.0;
    shockwaves.clear();

    for (int i = 0; i < ghosts.length; i++) {
      ghosts[i].reset();
      ghosts[i].releaseTimer = i * 2.2;
    }
  }

  int get _displayCountdownNumber {
    if (countdownTimer > 2.0) return 3;
    if (countdownTimer > 1.0) return 2;
    if (countdownTimer > 0.0) return 1;
    return 0;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    if (_lastElapsed == Duration.zero) {
      _lastElapsed = elapsed;
      return;
    }
    final double dt =
        ((elapsed - _lastElapsed).inMicroseconds / 1000000.0).clamp(0.0, 0.05);
    _lastElapsed = elapsed;

    if (!mounted || showModeSelection || isPaused || isGameOver) return;

    setState(() {
      if (isCountdownActive) {
        countdownTimer -= dt;
        if (countdownTimer <= 0) {
          countdownTimer = 0;
          isCountdownActive = false;
          for (int i = 0; i < playerCount; i++) {
            if (players[i].alive && players[i].dir == Direction.none) {
              players[i].dir = players[i].nextDir != Direction.none
                  ? players[i].nextDir
                  : players[i].initialDir;
              players[i].nextDir = Direction.none;
            }
          }
        }
        return;
      }

      _updateTimers(dt);
      for (int i = 0; i < playerCount; i++) {
        if (players[i].alive) {
          _updatePlayer(players[i], dt);
        }
      }
      _updateGhosts(dt);
      _checkCollisions();
      _updateEffects(dt);
    });
  }

  void _updateTimers(double dt) {
    if (frightenedTimer > 0) {
      frightenedTimer -= dt;
      if (frightenedTimer <= 0) {
        frightenedTimer = 0;
        ghostComboMultiplier = 1;
        for (var g in ghosts) {
          if (g.state == GhostState.frightened) {
            g.state = isChaseMode ? GhostState.chase : GhostState.scatter;
          }
        }
      }
    } else {
      modeTimer += dt;
      if (!isChaseMode && modeTimer > 7.0) {
        isChaseMode = true;
        modeTimer = 0;
        _switchGhostModes(GhostState.chase);
      } else if (isChaseMode && modeTimer > 20.0) {
        isChaseMode = false;
        modeTimer = 0;
        _switchGhostModes(GhostState.scatter);
      }
    }

    if (fruitActive) {
      fruitTimer -= dt;
      if (fruitTimer <= 0) fruitActive = false;
    }
  }

  void _switchGhostModes(GhostState newState) {
    for (var g in ghosts) {
      if (g.state == GhostState.scatter || g.state == GhostState.chase) {
        g.state = newState;
        g.dir = _oppositeDir(g.dir);
      }
    }
  }

  void _triggerSpecialPower(PlayerEntity player) {
    if (showModeSelection || isGameOver || isPaused || isCountdownActive) {
      return;
    }
    if (!player.alive || player.powerCharges <= 0) return;

    player.powerCharges--;

    shockwaves.add(_ShockwaveEffect(
      x: player.x,
      y: player.y,
      color: player.color,
    ));

    popups.add(_ScorePopup(
      x: player.x,
      y: player.y - 0.5,
      text: 'PULSO EMP!',
      color: player.color,
    ));

    frightenedTimer = max(frightenedTimer, 6.5);
    ghostComboMultiplier = 1;

    for (var ghost in ghosts) {
      if (ghost.state == GhostState.eaten) continue;
      final double dx = ghost.x - player.x;
      final double dy = ghost.y - player.y;
      final double dist = sqrt(dx * dx + dy * dy);

      if (dist <= 4.6) {
        ghost.state = GhostState.frightened;
        if (dist > 0.01) {
          final double pushX = ghost.x + (dx / dist) * 1.1;
          final double pushY = ghost.y + (dy / dist) * 1.1;
          final int rx = pushX.round().clamp(0, cols - 1);
          final int ry = pushY.round().clamp(0, rows - 1);
          if (_isWalkable(rx, ry, isGhost: true)) {
            ghost.x = pushX;
            ghost.y = pushY;
          }
        }
      } else if (ghost.state == GhostState.scatter ||
          ghost.state == GhostState.chase) {
        ghost.state = GhostState.frightened;
      }
    }
  }

  void _updatePlayer(PlayerEntity p, double dt) {
    if (p.dir != Direction.none) {
      if (p.mouthOpening) {
        p.mouthAngle += dt * 4.2;
        if (p.mouthAngle >= 0.75) p.mouthOpening = false;
      } else {
        p.mouthAngle -= dt * 4.2;
        if (p.mouthAngle <= 0.05) p.mouthOpening = true;
      }
    }

    final double speed = 6.2 + (level - 1) * 0.25;
    final int gridX = p.x.round();
    final int gridY = p.y.round();

    if (p.nextDir != Direction.none && p.nextDir != p.dir) {
      final bool nearCenterX = (p.x - gridX).abs() <= 0.42;
      final bool nearCenterY = (p.y - gridY).abs() <= 0.42;

      if (nearCenterX && nearCenterY) {
        if (_canMove(gridX, gridY, p.nextDir, isGhost: false)) {
          p.x += (gridX - p.x) * min(1.0, dt * 28);
          p.y += (gridY - p.y) * min(1.0, dt * 28);

          if ((p.x - gridX).abs() < 0.14 && (p.y - gridY).abs() < 0.14) {
            p.x = gridX.toDouble();
            p.y = gridY.toDouble();
            p.dir = p.nextDir;
            p.nextDir = Direction.none;
          }
        }
      }
    }

    final offset = _dirOffset(p.dir);
    double nextX = p.x + offset.dx * speed * dt;
    double nextY = p.y + offset.dy * speed * dt;

    if (nextX < -0.4) {
      p.x = cols - 0.6;
      return;
    } else if (nextX > cols - 0.6) {
      p.x = -0.4;
      return;
    }

    int targetCellX = (p.x + offset.dx * 0.5).round();
    int targetCellY = (p.y + offset.dy * 0.5).round();

    if (_isWalkable(targetCellX, targetCellY, isGhost: false)) {
      p.x = nextX;
      p.y = nextY;

      if (p.dir == Direction.left || p.dir == Direction.right) {
        p.y += (gridY - p.y) * min(1.0, dt * 22);
      } else if (p.dir == Direction.up || p.dir == Direction.down) {
        p.x += (gridX - p.x) * min(1.0, dt * 22);
      }
    } else {
      p.x = gridX.toDouble();
      p.y = gridY.toDouble();

      if (p.nextDir != Direction.none &&
          _canMove(gridX, gridY, p.nextDir, isGhost: false)) {
        p.dir = p.nextDir;
        p.nextDir = Direction.none;
      }
    }

    int eatX = p.x.round().clamp(0, cols - 1);
    int eatY = p.y.round().clamp(0, rows - 1);

    if (grid[eatY][eatX] == 2) {
      grid[eatY][eatX] = 0;
      _addScore(p, 10);
      _onPelletEaten();
    } else if (grid[eatY][eatX] == 3) {
      grid[eatY][eatX] = 0;
      _addScore(p, 50);
      _onPelletEaten();
      _activatePowerPellet();
    }

    if (fruitActive && (p.x - 9.0).abs() < 0.55 && (p.y - 12.0).abs() < 0.55) {
      fruitActive = false;
      int fruitPoints = 100 * level;
      _addScore(p, fruitPoints);
      popups.add(_ScorePopup(
        x: 9.0,
        y: 12.0,
        text: '$fruitPoints',
        color: p.color,
      ));
    }
  }

  void _onPelletEaten() {
    pelletsRemaining--;
    pelletsEatenInLevel++;
    if (pelletsEatenInLevel == 60 || pelletsEatenInLevel == 130) {
      fruitActive = true;
      fruitTimer = 9.0;
    }

    if (pelletsRemaining <= 0) {
      level++;
      _prepareMap(fullReset: false, startCountdown: true);
    }
  }

  void _activatePowerPellet() {
    frightenedTimer = max(2.5, 8.0 - (level - 1) * 0.8);
    ghostComboMultiplier = 1;
    for (var g in ghosts) {
      if (g.state != GhostState.eaten) {
        g.state = GhostState.frightened;
        g.dir = _oppositeDir(g.dir);
      }
    }
  }

  void _updateGhosts(double dt) {
    for (var ghost in ghosts) {
      if (ghost.releaseTimer > 0) {
        ghost.releaseTimer -= dt;
        continue;
      }

      if (ghost.y >= 9 &&
          ghost.y <= 11 &&
          ghost.x >= 7 &&
          ghost.x <= 11 &&
          ghost.state != GhostState.eaten) {
        _moveGhostOutOfHouse(ghost, dt);
        continue;
      }

      double speed = 5.2 + (level - 1) * 0.22;
      if (ghost.state == GhostState.frightened) speed *= 0.55;
      if (ghost.state == GhostState.eaten) speed *= 1.85;

      if (ghost.state == GhostState.eaten &&
          (ghost.x - 9.0).abs() < 0.3 &&
          (ghost.y - 8.0).abs() < 0.3) {
        ghost.x = 9.0;
        ghost.y = 8.0;
        ghost.state = isChaseMode ? GhostState.chase : GhostState.scatter;
      }

      int gx = ghost.x.round();
      int gy = ghost.y.round();

      if ((ghost.x - gx).abs() < 0.12 && (ghost.y - gy).abs() < 0.12) {
        ghost.dir = _chooseGhostDirection(ghost, gx, gy);
      }

      final offset = _dirOffset(ghost.dir);
      double nextX = ghost.x + offset.dx * speed * dt;
      double nextY = ghost.y + offset.dy * speed * dt;

      if (nextX < -0.4) {
        ghost.x = cols - 0.6;
        continue;
      } else if (nextX > cols - 0.6) {
        ghost.x = -0.4;
        continue;
      }

      int checkX = (ghost.x + offset.dx * 0.51).round();
      int checkY = (ghost.y + offset.dy * 0.51).round();

      if (_isWalkable(checkX, checkY,
          isGhost: true, allowDoor: ghost.state == GhostState.eaten)) {
        ghost.x = nextX;
        ghost.y = nextY;
        if (ghost.dir == Direction.left || ghost.dir == Direction.right) {
          ghost.y += (gy - ghost.y) * 10 * dt;
        } else {
          ghost.x += (gx - ghost.x) * 10 * dt;
        }
      } else {
        ghost.x = gx.toDouble();
        ghost.y = gy.toDouble();
        ghost.dir = _chooseGhostDirection(ghost, gx, gy);
      }
    }
  }

  void _moveGhostOutOfHouse(Ghost ghost, double dt) {
    const double exitX = 9.0;
    const double exitY = 8.0;
    const double speed = 3.5;

    if ((ghost.x - exitX).abs() > 0.1) {
      ghost.x += (exitX - ghost.x).sign * speed * dt;
    } else {
      ghost.x = exitX;
      ghost.y -= speed * dt;
      ghost.dir = Direction.up;
      if (ghost.y <= exitY) {
        ghost.y = exitY;
        ghost.dir = Direction.left;
      }
    }
  }

  Direction _chooseGhostDirection(Ghost ghost, int gx, int gy) {
    final possibleDirs = [
      Direction.up,
      Direction.left,
      Direction.down,
      Direction.right,
    ].where((d) {
      if (d == _oppositeDir(ghost.dir)) return false;
      return _canMove(gx, gy, d,
          isGhost: true, allowDoor: ghost.state == GhostState.eaten);
    }).toList();

    if (possibleDirs.isEmpty) {
      return _oppositeDir(ghost.dir);
    }
    if (possibleDirs.length == 1) {
      return possibleDirs.first;
    }

    if (ghost.state == GhostState.frightened) {
      return possibleDirs[Random().nextInt(possibleDirs.length)];
    }

    Point<int> target = _getGhostTarget(ghost);

    Direction bestDir = possibleDirs.first;
    double minDistance = double.infinity;

    for (var dir in possibleDirs) {
      final off = _dirOffset(dir);
      int nx = gx + off.dx.toInt();
      int ny = gy + off.dy.toInt();
      double dist = pow(nx - target.x, 2) + pow(ny - target.y, 2).toDouble();
      if (dist < minDistance) {
        minDistance = dist;
        bestDir = dir;
      }
    }

    return bestDir;
  }

  PlayerEntity _nearestAlivePlayer(Ghost ghost) {
    PlayerEntity nearest = players.first;
    double bestDist = double.infinity;
    for (int i = 0; i < playerCount; i++) {
      final p = players[i];
      if (!p.alive) continue;
      final d = pow(ghost.x - p.x, 2) + pow(ghost.y - p.y, 2).toDouble();
      if (d < bestDist) {
        bestDist = d;
        nearest = p;
      }
    }
    return nearest;
  }

  Point<int> _getGhostTarget(Ghost ghost) {
    if (ghost.state == GhostState.eaten) {
      return const Point(9, 8);
    }
    if (ghost.state == GhostState.scatter) {
      return ghost.scatterTarget;
    }

    final targetPlayer = _nearestAlivePlayer(ghost);
    int px = targetPlayer.x.round();
    int py = targetPlayer.y.round();
    final pOff = _dirOffset(targetPlayer.dir);

    switch (ghost.type) {
      case GhostType.blinky:
        return Point(px, py);
      case GhostType.pinky:
        return Point(
          px + (pOff.dx * 4).toInt(),
          py + (pOff.dy * 4).toInt(),
        );
      case GhostType.inky:
        final blinky = ghosts.first;
        int aheadX = px + (pOff.dx * 2).toInt();
        int aheadY = py + (pOff.dy * 2).toInt();
        return Point(
          aheadX + (aheadX - blinky.x.round()),
          aheadY + (aheadY - blinky.y.round()),
        );
      case GhostType.clyde:
        double dist = sqrt(pow(ghost.x - px, 2) + pow(ghost.y - py, 2));
        return dist > 6.0 ? Point(px, py) : ghost.scatterTarget;
    }
  }

  void _onGhostEatenByPlayer(PlayerEntity p, Ghost ghost) {
    ghost.state = GhostState.eaten;
    int points = 200 * ghostComboMultiplier;
    ghostComboMultiplier *= 2;
    _addScore(p, points);

    p.ghostsEaten++;
    bool recoveredLife = false;
    if (p.ghostsEaten % ghostsPerExtraLife == 0) {
      if (p.lives < maxLives) {
        p.lives++;
        recoveredLife = true;
      }
    }

    popups.add(_ScorePopup(
      x: ghost.x,
      y: ghost.y,
      text: recoveredLife ? '$points  +1 VIDA!' : '$points',
      color: recoveredLife ? Colors.lightGreenAccent : p.color,
    ));
  }

  void _checkCollisions() {
    for (int i = 0; i < playerCount; i++) {
      final p = players[i];
      if (!p.alive) continue;

      for (var ghost in ghosts) {
        if (ghost.releaseTimer > 0) continue;

        double dist = sqrt(pow(p.x - ghost.x, 2) + pow(p.y - ghost.y, 2));
        if (dist < 0.65) {
          if (ghost.state == GhostState.frightened) {
            _onGhostEatenByPlayer(p, ghost);
          } else if (ghost.state != GhostState.eaten) {
            p.lives--;
            if (p.lives <= 0) {
              p.alive = false;
            }

            final bool anyAlive =
                players.take(playerCount).any((pl) => pl.alive);
            if (!anyAlive) {
              isGameOver = true;
            } else {
              _resetPositions(startCountdown: true);
            }
            return;
          }
        }
      }
    }
  }

  void _updateEffects(double dt) {
    popups.removeWhere((p) {
      p.timer -= dt;
      p.y -= dt * 0.8;
      return p.timer <= 0;
    });

    shockwaves.removeWhere((sw) {
      sw.timer -= dt;
      sw.radius += (sw.maxRadius - sw.radius) * min(1.0, dt * 11);
      return sw.timer <= 0;
    });
  }

  void _addScore(PlayerEntity p, int points) {
    p.score += points;
    if (p.score > highScore) highScore = p.score;

    bool gainedCharge = false;
    while (p.score >= p.nextPowerMilestone) {
      p.powerCharges++;
      p.nextPowerMilestone += powerInterval;
      gainedCharge = true;
    }

    if (gainedCharge) {
      popups.add(_ScorePopup(
        x: p.x,
        y: p.y - 0.8,
        text: 'PODER PRONTO! (x${p.powerCharges})',
        color: Colors.amberAccent,
      ));
    }
  }

  bool _canMove(int gx, int gy, Direction dir,
      {required bool isGhost, bool allowDoor = false}) {
    final off = _dirOffset(dir);
    return _isWalkable(gx + off.dx.toInt(), gy + off.dy.toInt(),
        isGhost: isGhost, allowDoor: allowDoor);
  }

  bool _isWalkable(int x, int y,
      {required bool isGhost, bool allowDoor = false}) {
    if (y == 10 && (x < 0 || x >= cols)) return true;
    if (x < 0 || x >= cols || y < 0 || y >= rows) return false;
    int cell = grid[y][x];
    if (cell == 1) return false;
    if (cell == 4 && !allowDoor) return false;
    return true;
  }

  Offset _dirOffset(Direction dir) {
    switch (dir) {
      case Direction.up:
        return const Offset(0, -1);
      case Direction.down:
        return const Offset(0, 1);
      case Direction.left:
        return const Offset(-1, 0);
      case Direction.right:
        return const Offset(1, 0);
      case Direction.none:
        return Offset.zero;
    }
  }

  Direction _oppositeDir(Direction dir) {
    switch (dir) {
      case Direction.up:
        return Direction.down;
      case Direction.down:
        return Direction.up;
      case Direction.left:
        return Direction.right;
      case Direction.right:
        return Direction.left;
      case Direction.none:
        return Direction.none;
    }
  }

  void _setPlayerDirection(PlayerEntity p, Direction dir) {
    if (showModeSelection || isGameOver || dir == Direction.none || !p.alive) {
      return;
    }

    if (isCountdownActive) {
      p.nextDir = dir;
      return;
    }

    if (p.dir == Direction.none) {
      final int gx = p.x.round();
      final int gy = p.y.round();
      if (_canMove(gx, gy, dir, isGhost: false)) {
        p.x = gx.toDouble();
        p.y = gy.toDouble();
        p.dir = dir;
        p.nextDir = Direction.none;
      } else {
        p.nextDir = dir;
      }
      return;
    }

    if (dir == _oppositeDir(p.dir)) {
      p.dir = dir;
      p.nextDir = Direction.none;
      return;
    }

    if (dir == p.dir) {
      p.nextDir = Direction.none;
      return;
    }

    p.nextDir = dir;
  }

  @override
  Widget build(BuildContext context) {
    return KeyboardListener(
      focusNode: _focusNode,
      onKeyEvent: (event) {
        if (event is KeyDownEvent) {
          if (showModeSelection) {
            if (event.logicalKey == LogicalKeyboardKey.digit1 ||
                event.logicalKey == LogicalKeyboardKey.numpad1) {
              _startGameWithPlayers(1);
            } else if (event.logicalKey == LogicalKeyboardKey.digit2 ||
                event.logicalKey == LogicalKeyboardKey.numpad2) {
              _startGameWithPlayers(2);
            }
            return;
          }

          if (isGameOver) {
            if (event.logicalKey == LogicalKeyboardKey.enter ||
                event.logicalKey == LogicalKeyboardKey.numpadEnter ||
                event.logicalKey == LogicalKeyboardKey.space) {
              _returnToModeSelectionAfterGameOver();
            }
            return;
          }

          // Jogador 1: Setas + Enter para o poder
          if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
            _setPlayerDirection(players[0], Direction.up);
          } else if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
            _setPlayerDirection(players[0], Direction.down);
          } else if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
            _setPlayerDirection(players[0], Direction.left);
          } else if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
            _setPlayerDirection(players[0], Direction.right);
          } else if (event.logicalKey == LogicalKeyboardKey.enter ||
              event.logicalKey == LogicalKeyboardKey.numpadEnter) {
            _triggerSpecialPower(players[0]);
          }

          // Jogador 2: WASD + Espaço para o poder
          if (playerCount == 2) {
            if (event.logicalKey == LogicalKeyboardKey.keyW) {
              _setPlayerDirection(players[1], Direction.up);
            } else if (event.logicalKey == LogicalKeyboardKey.keyS) {
              _setPlayerDirection(players[1], Direction.down);
            } else if (event.logicalKey == LogicalKeyboardKey.keyA) {
              _setPlayerDirection(players[1], Direction.left);
            } else if (event.logicalKey == LogicalKeyboardKey.keyD) {
              _setPlayerDirection(players[1], Direction.right);
            } else if (event.logicalKey == LogicalKeyboardKey.space) {
              _triggerSpecialPower(players[1]);
            }
          }
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: showModeSelection
              ? _buildStartModeScreen()
              : Column(
                  children: [
                    _buildTopBar(),
                    _buildPlayerScoreboard(),
                    Expanded(
                      child: GestureDetector(
                        onPanUpdate: (details) {
                          if (details.delta.distance < 3.5) return;
                          final Direction d =
                              details.delta.dx.abs() > details.delta.dy.abs()
                                  ? (details.delta.dx > 0
                                      ? Direction.right
                                      : Direction.left)
                                  : (details.delta.dy > 0
                                      ? Direction.down
                                      : Direction.up);
                          _setPlayerDirection(players[0], d);
                        },
                        child: Center(
                          child: AspectRatio(
                            aspectRatio: cols / rows,
                            child: Stack(
                              children: [
                                CustomPaint(
                                  size: Size.infinite,
                                  painter: _PacManBoardPainter(
                                    grid: grid,
                                    players:
                                        players.take(playerCount).toList(),
                                    ghosts: ghosts,
                                    frightenedTimer: frightenedTimer,
                                    fruitActive: fruitActive,
                                    popups: popups,
                                    shockwaves: shockwaves,
                                  ),
                                ),
                                if (isCountdownActive)
                                  _buildCountdownOverlay(),
                                if (isGameOver) _buildGameOverOverlay(),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    _buildControlsFooter(),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildStartModeScreen() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'PAC-MAN',
              style: TextStyle(
                color: Colors.yellow,
                fontSize: 42,
                fontWeight: FontWeight.w900,
                letterSpacing: 6,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Escolha quantos jogadores vão participar',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 15),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _startGameWithPlayers(1),
                icon: const Icon(Icons.person, size: 24),
                label: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Text(
                    '1 JOGADOR',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.yellow,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _startGameWithPlayers(2),
                icon: const Icon(Icons.people, size: 24),
                label: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Text(
                    '2 JOGADORES',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF4ADE80),
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 28),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white12),
              ),
              child: const Column(
                children: [
                  Text(
                    '⚡ A cada 5.000 pts: ganha carga de Pulso EMP  •  A cada 7 fantasmas: +1 vida',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.amberAccent, fontSize: 12),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'P1: Swipe ou Setas (Enter = Poder)  •  P2: Botões ou WASD (Espaço = Poder)',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white54, fontSize: 11.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCountdownOverlay() {
    final int num = _displayCountdownNumber;
    return Container(
      color: Colors.black.withAlpha(115),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'PREPARAR...',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 14,
                fontWeight: FontWeight.bold,
                letterSpacing: 3,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              num > 0 ? '$num' : 'GO!',
              style: TextStyle(
                color: num == 3
                    ? Colors.redAccent
                    : num == 2
                        ? Colors.amberAccent
                        : Colors.greenAccent,
                fontSize: 64,
                fontWeight: FontWeight.w900,
                shadows: const [
                  Shadow(blurRadius: 16, color: Colors.black),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TextButton.icon(
            onPressed: () {
              setState(() {
                showModeSelection = true;
                isPaused = false;
                isCountdownActive = false;
                isGameOver = false;
              });
              _focusNode.requestFocus();
            },
            icon: const Icon(Icons.group, size: 18, color: Colors.yellow),
            label: Text(
              playerCount == 1 ? '1P' : '2P',
              style: const TextStyle(
                color: Colors.yellow,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          Text(
            'LV $level',
            style: const TextStyle(
              color: Colors.cyanAccent,
              fontWeight: FontWeight.w900,
              fontSize: 15,
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () {
              setState(() => isPaused = !isPaused);
              _focusNode.requestFocus();
            },
            icon: Icon(
              isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlayerScoreboard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Row(
        children: [
          Expanded(child: _playerCard(players[0], 'P1')),
          if (playerCount == 2) ...[
            const SizedBox(width: 8),
            Expanded(child: _playerCard(players[1], 'P2')),
          ] else ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white10,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text('RECORD',
                      style: TextStyle(color: Colors.white54, fontSize: 10)),
                  Text(
                    '$highScore',
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _playerCard(PlayerEntity p, String tag) {
    final int prevMilestone = p.nextPowerMilestone - powerInterval;
    final double progress =
        ((p.score - prevMilestone) / powerInterval).clamp(0.0, 1.0);
    final int ghostStep = p.ghostsEaten % ghostsPerExtraLife;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: p.color.withAlpha(30),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: p.powerReady ? Colors.amberAccent : p.color.withAlpha(115),
          width: p.powerReady ? 1.8 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$tag: ${p.score}',
                style: TextStyle(
                  color: p.color,
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                ),
              ),
              Row(
                children: List.generate(
                  max(0, p.lives),
                  (_) => Icon(Icons.circle, color: p.color, size: 11),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'Fantasmas: $ghostStep/$ghostsPerExtraLife para +1 vida',
            style: const TextStyle(color: Colors.white60, fontSize: 10),
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 4,
              backgroundColor: Colors.white12,
              valueColor: AlwaysStoppedAnimation<Color>(
                p.powerReady ? Colors.amberAccent : p.color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlsFooter() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _powerButton(players[0], 'P1 PODER'),
          if (playerCount == 2) ...[
            _miniPad(players[1]),
            _powerButton(players[1], 'P2 PODER'),
          ] else
            Text(
              players[0].powerCharges > 0
                  ? 'Cargas: ${players[0].powerCharges} (Enter)'
                  : '5k em 5k = Poder',
              style: TextStyle(
                color: players[0].powerCharges > 0
                    ? Colors.amberAccent
                    : Colors.white54,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
        ],
      ),
    );
  }

  Widget _powerButton(PlayerEntity p, String label) {
    final bool ready = p.powerReady && !isCountdownActive;
    final String suffix = p.powerCharges > 1 ? ' (x${p.powerCharges})' : '';
    return ElevatedButton.icon(
      onPressed: ready
          ? () {
              _triggerSpecialPower(p);
              _focusNode.requestFocus();
            }
          : null,
      icon: const Icon(Icons.bolt, size: 16),
      label: Text(
        ready ? '$label!$suffix' : label,
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: ready ? Colors.amberAccent : Colors.white12,
        foregroundColor: ready ? Colors.black : Colors.white38,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        visualDensity: VisualDensity.compact,
      ),
    );
  }

  Widget _miniPad(PlayerEntity p) {
    return Row(
      children: [
        _padBtn(Icons.arrow_left, () => _setPlayerDirection(p, Direction.left)),
        Column(
          children: [
            _padBtn(
                Icons.arrow_drop_up, () => _setPlayerDirection(p, Direction.up)),
            _padBtn(Icons.arrow_drop_down,
                () => _setPlayerDirection(p, Direction.down)),
          ],
        ),
        _padBtn(
            Icons.arrow_right, () => _setPlayerDirection(p, Direction.right)),
      ],
    );
  }

  Widget _padBtn(IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: () {
        onTap();
        _focusNode.requestFocus();
      },
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.all(4),
        margin: const EdgeInsets.all(1),
        decoration: BoxDecoration(
          color: Colors.white12,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(icon, size: 18, color: Colors.white70),
      ),
    );
  }

  Widget _buildGameOverOverlay() {
    final p1 = players[0];
    final p2 = players[1];
    String winnerText = 'PONTUAÇÃO P1: ${p1.score}';
    if (playerCount == 2) {
      if (p1.score > p2.score) {
        winnerText = 'JOGADOR 1 VENCEU! (${p1.score} vs ${p2.score})';
      } else if (p2.score > p1.score) {
        winnerText = 'JOGADOR 2 VENCEU! (${p2.score} vs ${p1.score})';
      } else {
        winnerText = 'EMPATE! (${p1.score} pts)';
      }
    }

    return Container(
      color: Colors.black.withAlpha(210),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'GAME OVER',
              style: TextStyle(
                color: Colors.redAccent,
                fontSize: 32,
                fontWeight: FontWeight.w900,
                letterSpacing: 3,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              winnerText,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 22),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.yellow,
                foregroundColor: Colors.black,
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
              ),
              onPressed: _returnToModeSelectionAfterGameOver,
              icon: const Icon(Icons.group),
              label: const Text(
                'REINICIAR (1P / 2P)',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PacManBoardPainter extends CustomPainter {
  final List<List<int>> grid;
  final List<PlayerEntity> players;
  final List<Ghost> ghosts;
  final double frightenedTimer;
  final bool fruitActive;
  final List<_ScorePopup> popups;
  final List<_ShockwaveEffect> shockwaves;

  _PacManBoardPainter({
    required this.grid,
    required this.players,
    required this.ghosts,
    required this.frightenedTimer,
    required this.fruitActive,
    required this.popups,
    required this.shockwaves,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final int rows = grid.length;
    final int cols = grid[0].length;
    final double cellW = size.width / cols;
    final double cellH = size.height / rows;

    final wallPaint = Paint()
      ..color = const Color(0xFF1919A6)
      ..style = PaintingStyle.fill;

    final wallBorderPaint = Paint()
      ..color = const Color(0xFF3B5BFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    final pelletPaint = Paint()..color = const Color(0xFFFFB897);

    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final rect = Rect.fromLTWH(c * cellW, r * cellH, cellW, cellH);
        final int cell = grid[r][c];

        if (cell == 1) {
          final rrect = RRect.fromRectAndRadius(
              rect.deflate(1.2), const Radius.circular(4));
          canvas.drawRRect(rrect, wallPaint);
          canvas.drawRRect(rrect, wallBorderPaint);
        } else if (cell == 4) {
          canvas.drawLine(
            Offset(rect.left, rect.center.dy),
            Offset(rect.right, rect.center.dy),
            Paint()
              ..color = Colors.pinkAccent
              ..strokeWidth = 3,
          );
        } else if (cell == 2) {
          canvas.drawCircle(rect.center, cellW * 0.13, pelletPaint);
        } else if (cell == 3) {
          double pulse = 0.28 + 0.06 * sin(DateTime.now().millisecond / 100);
          canvas.drawCircle(rect.center, cellW * pulse, pelletPaint);
        }
      }
    }

    if (fruitActive) {
      final fruitCenter = Offset((9 + 0.5) * cellW, (12 + 0.5) * cellH);
      canvas.drawCircle(fruitCenter.translate(-3, 2), cellW * 0.2,
          Paint()..color = Colors.red);
      canvas.drawCircle(fruitCenter.translate(4, 3), cellW * 0.2,
          Paint()..color = Colors.red);
      canvas.drawPath(
        Path()
          ..moveTo(fruitCenter.dx - 3, fruitCenter.dy)
          ..quadraticBezierTo(fruitCenter.dx, fruitCenter.dy - 10,
              fruitCenter.dx + 4, fruitCenter.dy - 6)
          ..lineTo(fruitCenter.dx + 4, fruitCenter.dy + 1),
        Paint()
          ..color = Colors.greenAccent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }

    for (var sw in shockwaves) {
      final center = Offset((sw.x + 0.5) * cellW, (sw.y + 0.5) * cellH);
      final int alpha = ((sw.timer / 0.55).clamp(0.0, 1.0) * 255).round();
      canvas.drawCircle(
        center,
        sw.radius * cellW,
        Paint()
          ..color = sw.color.withAlpha(alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5,
      );
    }

    for (var p in players) {
      if (!p.alive) continue;
      final center = Offset((p.x + 0.5) * cellW, (p.y + 0.5) * cellH);
      final radius = cellW * 0.44;
      double baseRotation = 0;
      switch (p.dir) {
        case Direction.right:
        case Direction.none:
          baseRotation = 0;
          break;
        case Direction.down:
          baseRotation = pi / 2;
          break;
        case Direction.left:
          baseRotation = pi;
          break;
        case Direction.up:
          baseRotation = -pi / 2;
          break;
      }

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        baseRotation + p.mouthAngle,
        2 * pi - 2 * p.mouthAngle,
        true,
        Paint()..color = p.color,
      );
    }

    for (var ghost in ghosts) {
      _drawGhost(canvas, ghost, cellW, cellH);
    }

    for (var popup in popups) {
      final tp = TextPainter(
        text: TextSpan(
          text: popup.text,
          style: TextStyle(
            color: popup.color,
            fontSize: 12,
            fontWeight: FontWeight.w900,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset((popup.x + 0.5) * cellW - tp.width / 2,
            (popup.y + 0.5) * cellH - tp.height / 2),
      );
    }
  }

  void _drawGhost(Canvas canvas, Ghost ghost, double cellW, double cellH) {
    final center = Offset((ghost.x + 0.5) * cellW, (ghost.y + 0.5) * cellH);
    final r = cellW * 0.44;

    if (ghost.state != GhostState.eaten) {
      Color bodyColor = ghost.baseColor;
      if (ghost.state == GhostState.frightened) {
        bool blink =
            frightenedTimer < 2.0 && (frightenedTimer * 8).toInt() % 2 == 0;
        bodyColor = blink ? Colors.white : const Color(0xFF2121DE);
      }

      final path = Path()
        ..moveTo(center.dx - r, center.dy + r)
        ..lineTo(center.dx - r, center.dy)
        ..arcToPoint(
          Offset(center.dx + r, center.dy),
          radius: Radius.circular(r),
        )
        ..lineTo(center.dx + r, center.dy + r)
        ..lineTo(center.dx + r * 0.5, center.dy + r * 0.7)
        ..lineTo(center.dx, center.dy + r)
        ..lineTo(center.dx - r * 0.5, center.dy + r * 0.7)
        ..close();

      canvas.drawPath(path, Paint()..color = bodyColor);
    }

    final eyeWhite = Paint()..color = Colors.white;
    final pupilPaint = Paint()..color = const Color(0xFF0033CC);

    double lookX = 0;
    double lookY = 0;
    if (ghost.dir == Direction.left) lookX = -1.5;
    if (ghost.dir == Direction.right) lookX = 1.5;
    if (ghost.dir == Direction.up) lookY = -1.5;
    if (ghost.dir == Direction.down) lookY = 1.5;

    final leftEye = Offset(center.dx - r * 0.35, center.dy - r * 0.15);
    final rightEye = Offset(center.dx + r * 0.35, center.dy - r * 0.15);

    canvas.drawCircle(leftEye, r * 0.25, eyeWhite);
    canvas.drawCircle(rightEye, r * 0.25, eyeWhite);

    if (ghost.state != GhostState.frightened) {
      canvas.drawCircle(leftEye.translate(lookX, lookY), r * 0.13, pupilPaint);
      canvas.drawCircle(rightEye.translate(lookX, lookY), r * 0.13, pupilPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _PacManBoardPainter oldDelegate) => true;
}