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

  final List<String> words = ['СОП', 'ВКР', 'КУРСЫ ПО ВЫБОРУ', 'СКУЧНЫЕ ПРЕДМЕТЫ', 'ЗАДОЛЖЕННОСТИ', 'ПЛАТА ЗА ОБЩЕЖИТИЕ', 'ЛЕКТОРЫ-СКУФЫ', 'ИНФЛЯЦИЯ', 'ОЧНОЕ ПОСЕЩЕНИЕ'];

  late Bird bird;
  int score = 0;
  bool isGameOver = false;

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    // Загрузка спрайтов
    final birdImage = await images.load('images/bird.png');
    final backgroundImage = await images.load('images/background.png');
    final groundImage = await images.load('images/bed.jpg'); // Убедитесь, что файл есть в assets

    bird = Bird(Sprite(birdImage));

    // Добавляем фон
    await add(BackgroundComponent(Sprite(backgroundImage)));
    
    // Добавляем птицу
    await add(bird..position = Vector2(size.x / 3, size.y / 2));
    
    // Добавляем землю как картинку
    await add(Ground(Sprite(groundImage))..position = Vector2(0, size.y - 60));
    
    await add(ScoreDisplay());
    await add(WordSpawner());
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

// ПТИЦА С ОБВОДКОЙ
class Bird extends SpriteComponent with CollisionCallbacks, HasGameRef<FlappyBirdGame> {
  Vector2 velocity = Vector2.zero();
  Bird(Sprite sprite) : super(sprite: sprite, size: Vector2(80, 80));

  void jump() => velocity.y = FlappyBirdGame.jumpStrength;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    add(CircleHitbox(radius: width / 2));
  }

  @override
  void render(Canvas canvas) {
    final shadowPaint = Paint()
      ..color = Colors.black.withOpacity(0.6)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    super.render(canvas);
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

// ЗЕМЛЯ (ТЕПЕРЬ КАРТИНКА)
class Ground extends SpriteComponent with HasGameRef<FlappyBirdGame> {
  Ground(Sprite sprite) : super(sprite: sprite);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    // Растягиваем картинку по ширине экрана, высоту ставим фиксированную (например, 60)
    size = Vector2(gameRef.size.x, 200);
    add(RectangleHitbox());
  }
}

// НАДПИСЬ С ОБВОДКОЙ
class WordObstacle extends TextComponent with HasGameRef<FlappyBirdGame> {
  bool _scored = false;
  WordObstacle(String text, Vector2 position) : super(
    text: text,
    position: position,
    textRenderer: TextPaint(style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold, color: Colors.white)),
  );

  @override
  void render(Canvas canvas) {
    final strokePaint = TextPaint(
      style: TextStyle(fontSize: 48, fontWeight: FontWeight.bold, 
      foreground: Paint()..style = PaintingStyle.stroke..strokeWidth = 5..color = Colors.black),
    );
    strokePaint.render(canvas, text, Vector2.zero());
    super.render(canvas);
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    add(RectangleHitbox());
  }

  @override
  void update(double dt) {
    if (gameRef.isGameOver) return;
    position.x -= FlappyBirdGame.pipeSpeed * dt;
    if (!_scored && position.x + width < gameRef.bird.position.x) {
      _scored = true;
      gameRef.score++;
    }
    if (position.x + width < 0) removeFromParent();
    super.update(dt);
  }
}

class WordSpawner extends TimerComponent with HasGameRef<FlappyBirdGame> {
  WordSpawner() : super(period: 1.5, repeat: true);
  final _random = Random();
  @override
  void onTick() {
    if (gameRef.isGameOver) return;
    final wordList = gameRef.words;
    final randomWord = wordList[_random.nextInt(wordList.length)];
    final yPos = 100 + _random.nextDouble() * (gameRef.size.y - 250);
    gameRef.add(WordObstacle(randomWord, Vector2(gameRef.size.x, yPos)));
  }
}

class GameOverMessage extends TextComponent with HasGameRef<FlappyBirdGame> {
  GameOverMessage() : super(
    text: 'ВЫ ОСТАЛИСЬ НА ВТОРОЙ ГОД!\nТАПНИТЕ, ЧТОБЫ ПЕРЕПОСТУПИТЬ',
    textRenderer: TextPaint(style: const TextStyle(color: Colors.red, fontSize: 34, fontWeight: FontWeight.bold)),
  );
  @override
  void render(Canvas canvas) {
    final strokePaint = TextPaint(
      style: TextStyle(fontSize: 34, fontWeight: FontWeight.bold,
      foreground: Paint()..style = PaintingStyle.stroke..strokeWidth = 6..color = Colors.black),
    );
    strokePaint.render(canvas, text, Vector2.zero());
    super.render(canvas);
  }
  @override
  void onMount() {
    position = (gameRef.size - size) / 2;
    super.onMount();
  }
}

class ScoreDisplay extends PositionComponent with HasGameRef<FlappyBirdGame> {
  late final TextComponent _text;
  @override
  Future<void> onLoad() async {
    _text = TextComponent(text: 'Кредиты:', textRenderer: TextPaint(
      style: const TextStyle(fontSize: 32, color: Colors.white, fontWeight: FontWeight.bold,
      shadows: [Shadow(blurRadius: 4, color: Colors.black)])
    ));
    add(_text);
  }
  @override
  void update(double dt) {
    _text.text = 'Кредиты: ${gameRef.score}';
    _text.position = Vector2((gameRef.size.x - _text.width) / 2, 30);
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