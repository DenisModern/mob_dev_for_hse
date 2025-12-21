import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flame/components.dart';
import 'package:flame/collisions.dart';
import 'package:flame/events.dart';
import 'dart:math';

void main() {
  runApp(
    MaterialApp(
      home: GameWidget(game: FlappyBirdGame()),
    ),
  );
}

class FlappyBirdGame extends FlameGame with HasCollisionDetection, TapCallbacks {
  static const double gravity = 800.0;
  static const double jumpStrength = -300.0;
  static const double pipeGap = 200.0;
  static const double pipeSpeed = 200.0;

  late Bird bird;
  int score = 0;
  bool isGameOver = false;

  @override
  Future<void> onLoad() async {
    await super.onLoad(); // ← для полноты (не обязательно, но безопасно)
    bird = Bird();
    await add(bird..position = Vector2(size.x / 3, size.y / 2));
    await add(Ground(size: Vector2(size.x, 50))..position = Vector2(0, size.y - 50));
    await add(ScoreDisplay());
    await add(PipeSpawner());
  }

  @override
  void onTapDown(TapDownEvent event) {
    if (!isGameOver) {
      bird.jump();
    } else {
      _restartGame();
    }
  }

void _restartGame() {
  score = 0;
  isGameOver = false;

  // Удаляем ВСЕ компоненты, связанные с окончанием игры
  final gameOverComponents = children.whereType<GameOverMessage>().toList();
  for (final comp in gameOverComponents) {
    comp.removeFromParent();
  }

  // Удаляем все трубы
  final pipes = children.whereType<Pipe>().toList();
  for (final pipe in pipes) {
    pipe.removeFromParent();
  }

  // Сбрасываем птицу
  bird.position = Vector2(size.x / 3, size.y / 2);
  bird.velocity = Vector2.zero();

  resumeEngine();
}

  void gameOver() {
    if (isGameOver) return;
    isGameOver = true;
    add(GameOverMessage());
    pauseEngine();
  }
}

class Bird extends CircleComponent with CollisionCallbacks, HasGameRef<FlappyBirdGame> {
  Vector2 velocity = Vector2.zero();

  Bird() : super(radius: 20);

  @override
  Future<void> onLoad() async {
    await super.onLoad(); // ✅ ОБЯЗАТЕЛЬНО
    paint = Paint()..color = Colors.yellow;
    add(CircleHitbox());
  }

  void jump() {
    velocity.y = FlappyBirdGame.jumpStrength;
  }

  @override
  void update(double dt) {
    super.update(dt);
    velocity.y += FlappyBirdGame.gravity * dt;
    position += velocity * dt;
    if (position.y < 0 || position.y > gameRef.size.y) {
      gameRef.gameOver();
    }
  }

  @override
  void onCollisionStart(Set<Vector2> points, PositionComponent other) {
    super.onCollisionStart(points, other);
    gameRef.gameOver();
  }
}

class Ground extends RectangleComponent with HasGameRef<FlappyBirdGame> {
  Ground({required Vector2 size}) : super(size: size);

  @override
  Future<void> onLoad() async {
    await super.onLoad(); // ✅
    paint = Paint()..color = Colors.brown;
    add(RectangleHitbox());
  }
}

class Pipe extends RectangleComponent with HasGameRef<FlappyBirdGame> {
  final bool isTop;
  bool _scored = false;

  Pipe({
    required this.isTop,
    required double height,
    required double xPos,
  }) : super(
          size: Vector2(60, height),
          position: Vector2(xPos, 0),
        );

  @override
  Future<void> onLoad() async {
    await super.onLoad(); // ✅
    paint = Paint()..color = Colors.green;
    add(RectangleHitbox());
  }

  @override
  void update(double dt) {
    super.update(dt);
    position.x -= FlappyBirdGame.pipeSpeed * dt;
    if (!_scored && !isTop && position.x + width < gameRef.bird.position.x) {
      _scored = true;
      gameRef.score++;
    }
    if (position.x + width < 0) {
      removeFromParent();
    }
  }
}

class PipeSpawner extends TimerComponent with HasGameRef<FlappyBirdGame> {
  PipeSpawner() : super(period: 2.0, repeat: true);

  @override
  Future<void> onLoad() async {
    await super.onLoad(); // ✅ (даже для TimerComponent)
  }

  @override
  void onTick() {
    final double screenHeight = gameRef.size.y;
    final random = Random();
    final double offset = (random.nextDouble() * 200) - 100;
    final double center = screenHeight / 2 + offset;
    gameRef.add(
      Pipe(
        isTop: true,
        height: center - (FlappyBirdGame.pipeGap / 2),
        xPos: gameRef.size.x,
      )..position.y = 0,
    );
    gameRef.add(
      Pipe(
        isTop: false,
        height: screenHeight - (center + FlappyBirdGame.pipeGap / 2),
        xPos: gameRef.size.x,
      )..position.y = center + (FlappyBirdGame.pipeGap / 2),
    );
  }
}

class ScoreDisplay extends Component with HasGameRef<FlappyBirdGame> {
  late final TextPainter _textPainter;

  @override
  Future<void> onLoad() async {
    await super.onLoad(); // ✅
    _textPainter = TextPainter(
      text: null,
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    );
  }

  @override
  void render(Canvas canvas) {
    final textSpan = TextSpan(
      text: 'Score: ${gameRef.score}',
      style: const TextStyle(
        color: Colors.white,
        fontSize: 32,
        fontFamily: 'Arial',
      ),
    );
    _textPainter.text = textSpan;
    _textPainter.layout();
    final x = (gameRef.size.x - _textPainter.width) / 2;
    _textPainter.paint(canvas, Offset(x, 30));
  }
}

class GameOverMessage extends Component with HasGameRef<FlappyBirdGame> {
  late final TextPainter _textPainter;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _textPainter = TextPainter(
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    );
  }

  @override
  void render(Canvas canvas) {
    // 🔒 Не рисуем, если игра уже не в состоянии "game over"
    if (!gameRef.isGameOver) {
      removeFromParent(); // удаляем себя, если уже не нужен
      return;
    }

    final textSpan = TextSpan(
      text: 'GAME OVER\nTap to Restart',
      style: const TextStyle(
        color: Colors.red,
        fontSize: 40,
        fontWeight: FontWeight.bold,
        fontFamily: 'Arial',
      ),
    );
    _textPainter.text = textSpan;
    _textPainter.layout(maxWidth: gameRef.size.x - 40);
    final x = (gameRef.size.x - _textPainter.width) / 2;
    final y = gameRef.size.y / 2 - _textPainter.height / 2;
    _textPainter.paint(canvas, Offset(x, y));
  }
}