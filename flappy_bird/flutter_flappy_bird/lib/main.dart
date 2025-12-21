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
  late Sprite birdSprite;
  late Sprite pipeTopSprite;
  late Sprite pipeBottomSprite;

  int score = 0;
  bool isGameOver = false;

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    // Загружаем спрайты
    final birdImage = await images.load('images/bird.png');
    final pipeTopImage = await images.load('images/pipe_up.jpg');
    final pipeBottomImage = await images.load('images/pipe_down.jpg');

    birdSprite = Sprite(birdImage);
    pipeTopSprite = Sprite(pipeTopImage);
    pipeBottomSprite = Sprite(pipeBottomImage);

    bird = Bird(birdSprite);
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
    for (final msg in children.whereType<GameOverMessage>().toList()) {
      msg.removeFromParent();
    }
    bird.position = Vector2(size.x / 3, size.y / 2);
    bird.velocity = Vector2.zero();
  }

  void gameOver() {
    if (isGameOver) return;
    isGameOver = true;
    add(GameOverMessage()..priority = 100);
  }
}

// ПТИЦА — теперь SpriteComponent
class Bird extends SpriteComponent with CollisionCallbacks, HasGameRef<FlappyBirdGame> {
  Vector2 velocity = Vector2.zero();

  Bird(Sprite sprite) : super(
          sprite: sprite,
          size: Vector2(40, 40), // подстрой под своё изображение
        );

  void jump() {
    if (!gameRef.isGameOver) {
      velocity.y = FlappyBirdGame.jumpStrength;
    }
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    // Хитбокс — круг по центру птицы
    add(CircleHitbox(radius: width / 2));
  }

  @override
  void update(double dt) {
    if (gameRef.isGameOver) return;
    velocity.y += FlappyBirdGame.gravity * dt;
    position += velocity * dt;
    if (position.y < 0 || position.y > gameRef.size.y) {
      gameRef.gameOver();
    }
    super.update(dt);
  }

  @override
  void onCollisionStart(Set<Vector2> points, PositionComponent other) {
    gameRef.gameOver();
  }
}

// ЗЕМЛЯ остаётся без изменений (можно оставить цветной)
class Ground extends RectangleComponent with HasGameRef<FlappyBirdGame> {
  Ground({required Vector2 size}) : super(size: size);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    paint = Paint()..color = Colors.brown;
    add(RectangleHitbox());
  }
}

// ТРУБА — теперь SpriteComponent
class Pipe extends SpriteComponent with HasGameRef<FlappyBirdGame> {
  final bool isTop;
  bool _scored = false;

  Pipe({
    required Sprite sprite,
    required this.isTop,
    required double height,
    required double xPos,
  }) : super(
          sprite: sprite,
          size: Vector2(60, height),
          position: Vector2(xPos, 0),
        );

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    add(RectangleHitbox());
  }

  @override
  void update(double dt) {
    if (gameRef.isGameOver) return;
    position.x -= FlappyBirdGame.pipeSpeed * dt;
    if (!_scored && !isTop && position.x + width < gameRef.bird.position.x) {
      _scored = true;
      gameRef.score++;
    }
    if (position.x + width < 0) {
      removeFromParent();
    }
    super.update(dt);
  }
}

class PipeSpawner extends TimerComponent with HasGameRef<FlappyBirdGame> {
  PipeSpawner() : super(period: 2.0, repeat: true);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
  }

  @override
  void update(double dt) {
    if (gameRef.isGameOver) return;
    super.update(dt);
  }

  @override
  void onTick() {
    final screenHeight = gameRef.size.y;
    final center = screenHeight / 2 + (Random().nextDouble() * 200 - 100);

    gameRef.add(
      Pipe(
        sprite: gameRef.pipeTopSprite,
        isTop: true,
        height: center - FlappyBirdGame.pipeGap / 2,
        xPos: gameRef.size.x,
      )..position.y = 0,
    );

    gameRef.add(
      Pipe(
        sprite: gameRef.pipeBottomSprite,
        isTop: false,
        height: screenHeight - (center + FlappyBirdGame.pipeGap / 2),
        xPos: gameRef.size.x,
      )..position.y = center + FlappyBirdGame.pipeGap / 2,
    );
  }
}

// ОСТАЛЬНЫЕ КОМПОНЕНТЫ БЕЗ ИЗМЕНЕНИЙ
class ScoreDisplay extends Component with HasGameRef<FlappyBirdGame> {
  late final TextPainter _textPainter;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _textPainter = TextPainter(textDirection: TextDirection.ltr);
  }

  @override
  void render(Canvas canvas) {
    _textPainter.text = TextSpan(
      text: 'Score: ${gameRef.score}',
      style: const TextStyle(color: Colors.white, fontSize: 32),
    );
    _textPainter.layout();
    final x = (gameRef.size.x - _textPainter.width) / 2;
    _textPainter.paint(canvas, Offset(x, 30));
  }
}

class GameOverMessage extends PositionComponent with HasGameRef<FlappyBirdGame> {
  late final TextPainter _textPainter;

  GameOverMessage() {
    _textPainter = TextPainter(
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    );
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();
  }

  @override
  void render(Canvas canvas) {
    _textPainter.text = const TextSpan(
      text: 'GAME OVER\nTap to Restart',
      style: TextStyle(
        color: Colors.red,
        fontSize: 40,
        fontWeight: FontWeight.bold,
      ),
    );
    _textPainter.layout(maxWidth: gameRef.size.x - 40);
    final x = (gameRef.size.x - _textPainter.width) / 2;
    final y = (gameRef.size.y - _textPainter.height) / 2;
    _textPainter.paint(canvas, Offset(x, y));
  }
}