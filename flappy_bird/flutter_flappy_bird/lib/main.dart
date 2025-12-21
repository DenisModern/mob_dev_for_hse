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
  static const double pipeSpeed = 200.0;

  // --- СПИСОК ВАШИХ НАДПИСЕЙ ---
  final List<String> words = ['FLUTTER', 'DART', 'FLAME', 'MOBILE', 'GAME', 'CODE'];

  late Bird bird;
  int score = 0;
  bool isGameOver = false;

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    final birdImage = await images.load('images/bird.png');
    bird = Bird(Sprite(birdImage));

    await add(bird..position = Vector2(size.x / 3, size.y / 2));
    await add(Ground(size: Vector2(size.x, 50))..position = Vector2(0, size.y - 50));
    await add(ScoreDisplay());
    await add(WordSpawner()); // Новый спавнер
    
    final background = await images.load('images/background.png');
    await add(BackgroundComponent(Sprite(background)));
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
    children.whereType<WordObstacle>().forEach((w) => w.removeFromParent());
    children.whereType<GameOverMessage>().forEach((m) => m.removeFromParent());
    bird.position = Vector2(size.x / 3, size.y / 2);
    bird.velocity = Vector2.zero();
  }

  void gameOver() {
    if (isGameOver) return;
    isGameOver = true;
    add(GameOverMessage()..priority = 100);
  }
}

// ПТИЦА
class Bird extends SpriteComponent with CollisionCallbacks, HasGameRef<FlappyBirdGame> {
  Vector2 velocity = Vector2.zero();

  Bird(Sprite sprite) : super(sprite: sprite, size: Vector2(40, 40));

  void jump() => velocity.y = FlappyBirdGame.jumpStrength;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    add(CircleHitbox(radius: width / 2));
  }

  @override
  void update(double dt) {
    if (gameRef.isGameOver) return;
    velocity.y += FlappyBirdGame.gravity * dt;
    position += velocity * dt;
    if (position.y < 0 || position.y > gameRef.size.y) gameRef.gameOver();
    super.update(dt);
  }

  @override
  void onCollisionStart(Set<Vector2> points, PositionComponent other) {
    gameRef.gameOver();
  }
}

// КОМПОНЕНТ-НАДПИСЬ (ВМЕСТО ТРУБЫ)
class WordObstacle extends TextComponent with HasGameRef<FlappyBirdGame> {
  bool _scored = false;

  WordObstacle(String text, Vector2 position)
      : super(
          text: text,
          position: position,
          textRenderer: TextPaint(
            style: const TextStyle(
              fontSize: 48,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              backgroundColor: Colors.black45, // Чтобы текст был виден на любом фоне
            ),
          ),
        );

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    // Добавляем хитбокс точно по размеру текста
    add(RectangleHitbox());
  }

  @override
  void update(double dt) {
    if (gameRef.isGameOver) return;
    
    position.x -= FlappyBirdGame.pipeSpeed * dt;

    // Считаем очки, когда птица пролетела мимо начала слова
    if (!_scored && position.x + width < gameRef.bird.position.x) {
      _scored = true;
      gameRef.score++;
    }

    if (position.x + width < 0) removeFromParent();
    super.update(dt);
  }
}

// СПАВНЕР НАДПИСЕЙ
class WordSpawner extends TimerComponent with HasGameRef<FlappyBirdGame> {
  WordSpawner() : super(period: 1.5, repeat: true);

  final _random = Random();

  @override
  void onTick() {
    if (gameRef.isGameOver) return;

    // Выбираем случайное слово из списка в игре
    final wordList = gameRef.words;
    final randomWord = wordList[_random.nextInt(wordList.length)];

    // Случайная высота (от 100 до конца экрана - 150)
    final yPos = 100 + _random.nextDouble() * (gameRef.size.y - 250);

    gameRef.add(
      WordObstacle(
        randomWord,
        Vector2(gameRef.size.x, yPos),
      ),
    );
  }
}

// --- ВСПОМОГАТЕЛЬНЫЕ КОМПОНЕНТЫ ---

class Ground extends RectangleComponent with HasGameRef<FlappyBirdGame> {
  Ground({required Vector2 size}) : super(size: size);
  @override
  Future<void> onLoad() async {
    paint = Paint()..color = Colors.lightBlue;
    add(RectangleHitbox());
  }
}

class ScoreDisplay extends PositionComponent with HasGameRef<FlappyBirdGame> {
  late final TextComponent _text;
  @override
  Future<void> onLoad() async {
    _text = TextComponent(text: 'Score: 0', textRenderer: TextPaint(style: const TextStyle(fontSize: 32)));
    add(_text);
  }
  @override
  void update(double dt) {
    _text.text = 'Score: ${gameRef.score}';
    _text.position = Vector2((gameRef.size.x - _text.width) / 2, 30);
  }
}

class GameOverMessage extends TextComponent with HasGameRef<FlappyBirdGame> {
  GameOverMessage() : super(
    text: 'ИГРА ВСЕ!\nТАПНИТЕ ДЛЯ ПОВТОРА',
    textRenderer: TextPaint(style: const TextStyle(color: Colors.red, fontSize: 30, fontWeight: FontWeight.bold)),
  );
  @override
  void onMount() {
    position = (gameRef.size - size) / 2;
    super.onMount();
  }
}

class BackgroundComponent extends SpriteComponent with HasGameRef<FlappyBirdGame> {
  BackgroundComponent(Sprite sprite) : super(sprite: sprite);
  @override
  Future<void> onLoad() async {
    size = gameRef.size;
    priority = -100;
  }
}