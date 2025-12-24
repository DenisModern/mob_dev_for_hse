import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flame/components.dart';
import 'package:flame/collisions.dart';
import 'package:flame/events.dart';
import 'dart:math';

// ====== МЕТРИКИ: ГЛОБАЛЬНЫЕ ПЕРЕМЕННЫЕ ======
DateTime? _appStartTime;
int _crashCount = 0;

void main() {
  // Фиксируем момент запуска приложения
  _appStartTime = DateTime.now();

  // Перехват необработанных исключений (для оценки crash rate)
  FlutterError.onError = (details) {
    _crashCount++;
    print('🔥 CRASH DETECTED! Total crashes: $_crashCount');
    print(details.exceptionAsString());
  };

  runApp(
    MaterialApp(
      home: GameWidget(game: FlappyBirdGame()),
    ),
  );

  // Через 2 секунды после запуска выводим время запуска (примерная оценка)
  Future.delayed(const Duration(seconds: 2), () {
    if (_appStartTime != null) {
      final startMs = DateTime.now().difference(_appStartTime!).inMilliseconds;
      print('📊 APP START TIME: ${startMs} ms');
    }
  });
}

class FlappyBirdGame extends FlameGame with HasCollisionDetection, TapCallbacks {
  static const double gravity = 800.0;
  static const double jumpStrength = -300.0;
  static const double pipeSpeed = 200.0;

  final List<String> words = [
    'СОП', 'ВКР', 'КУРСЫ ПО ВЫБОРУ', 'СКУЧНЫЕ ПРЕДМЕТЫ', 'ЗАДОЛЖЕННОСТИ',
    'ПЛАТА ЗА ОБЩЕЖИТИЕ', 'ЛЕКТОРЫ-СКУФЫ', 'ИНФЛЯЦИЯ', 'ОЧНОЕ ПОСЕЩЕНИЕ',
    'ОРВИ', 'ИИ-ПУЗЫРЬ', 'НАЛОГИ'
  ];

  late Bird bird;
  int score = 0;
  bool isGameOver = false;
  int? selectedStars;
  DateTime? _sessionStart;

  @override
  Future<void> onLoad() async {
    _sessionStart = DateTime.now(); // Начало игровой сессии
    await super.onLoad();

    await images.loadAll([
      'images/bird.png',
      'images/background.png',
      'images/bed.jpg',
      'images/star.png',
      'images/empty_star.png',
    ]);

    final birdImage = images.fromCache('images/bird.png');
    final backgroundImage = images.fromCache('images/background.png');
    final groundImage = images.fromCache('images/bed.jpg');

    bird = Bird(Sprite(birdImage));

    await add(BackgroundComponent(Sprite(backgroundImage)));
    await add(bird..position = Vector2(size.x / 3, size.y / 2));
    await add(Ground(Sprite(groundImage))..position = Vector2(0, size.y - 60));
    await add(ScoreDisplay());
    await add(WordSpawner());
  }

  @override
  void onTapDown(TapDownEvent event) {
    if (!isGameOver) {
      bird.jump();
    }
  }

  void _restartGame() {
    // Логируем длительность сессии при перезапуске (после оценки)
    _logSessionEnd();

    score = 0;
    isGameOver = false;

    children.whereType<WordObstacle>().forEach((w) => w.removeFromParent());
    children.whereType<GameOverMessage>().forEach((m) => m.removeFromParent());
    children.whereType<StarRatingComponent>().forEach((s) => s.removeFromParent());

    bird.position = Vector2(size.x / 3, size.y / 2);
    bird.velocity = Vector2.zero();
  }

  void _logSessionEnd() {
    if (_sessionStart != null) {
      final seconds = DateTime.now().difference(_sessionStart!).inSeconds;
      print('📊 SESSION DURATION: $seconds seconds');
      _sessionStart = null;
    }
  }

  void gameOver() {
    if (isGameOver) return;
    isGameOver = true;

    final filled = Sprite(images.fromCache('images/star.png'));
    final empty = Sprite(images.fromCache('images/empty_star.png'));

    add(GameOverMessage()..priority = 100);
    add(StarRatingComponent(filled, empty));
  }
}

// ПТИЦА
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

// ЗЕМЛЯ
class Ground extends SpriteComponent with HasGameRef<FlappyBirdGame> {
  Ground(Sprite sprite) : super(sprite: sprite);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    size = Vector2(gameRef.size.x, 200);
    add(RectangleHitbox());
  }
}

// ПРЕПЯТСТВИЯ-НАДПИСИ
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

// СПАВНЕР СЛОВ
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

// СООБЩЕНИЕ ОБ ИГРЕ
class GameOverMessage extends TextComponent with HasGameRef<FlappyBirdGame> {
  GameOverMessage() : super(
    text: 'ВЫ ОСТАЛИСЬ НА ВТОРОЙ ГОД!\nОЦЕНИТЕ РЕАЛИСТИЧНОСТЬ ИГРЫ:',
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

// СЧЁТЧИК
class ScoreDisplay extends PositionComponent with HasGameRef<FlappyBirdGame> {
  late final TextComponent _text;
  @override
  Future<void> onLoad() async {
    _text = TextComponent(
      text: 'Кредиты:',
      textRenderer: TextPaint(
        style: const TextStyle(
          fontSize: 32,
          color: Colors.white,
          fontWeight: FontWeight.bold,
          shadows: [Shadow(blurRadius: 4, color: Colors.black)]
        )
      )
    );
    add(_text);
  }
  @override
  void update(double dt) {
    _text.text = 'Кредиты: ${gameRef.score}';
    _text.position = Vector2((gameRef.size.x - _text.width) / 2, 30);
  }
}

// ФОН
class BackgroundComponent extends SpriteComponent with HasGameRef<FlappyBirdGame> {
  BackgroundComponent(Sprite sprite) : super(sprite: sprite);
  @override
  Future<void> onLoad() async {
    size = gameRef.size;
    priority = -100;
  }
}

// КОМПОНЕНТ РЕЙТИНГА (РОДИТЕЛЬ)
class StarRatingComponent extends PositionComponent with HasGameRef<FlappyBirdGame> {
  final Sprite filledStar;
  final Sprite emptyStar;
  final List<StarButton> stars = [];

  StarRatingComponent(this.filledStar, this.emptyStar) : super(priority: 200);

  @override
  Future<void> onLoad() async {
    final spacing = 20.0;
    final totalWidth = 5 * 80 + 4 * spacing;
    final startX = (gameRef.size.x - totalWidth) / 2;
    final y = (gameRef.size.y / 2) + 120;

    for (int i = 0; i < 5; i++) {
      final starButton = StarButton(
        i + 1,
        filledStar,
        emptyStar,
        Vector2(startX + i * (80 + spacing), y),
        gameRef,
      );
      stars.add(starButton);
      await add(starButton);
    }

    for (final star in stars) {
      star.setEmpty();
    }
  }
}

// ОДНА ЗВЕЗДА — КЛИКАБЕЛЬНАЯ
class StarButton extends SpriteComponent with TapCallbacks, HasGameRef<FlappyBirdGame> {
  final int rating;
  final Sprite filled;
  final Sprite empty;
  final FlappyBirdGame gameRef;

  StarButton(this.rating, this.filled, this.empty, Vector2 position, this.gameRef)
      : super(position: position, size: Vector2(80, 80)) {
    sprite = empty;
  }

  void setFilled() => sprite = filled;
  void setEmpty() => sprite = empty;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    add(RectangleHitbox());
  }

  @override
  void onTapDown(TapDownEvent event) {
    if (!gameRef.isGameOver) return;

    final parentRating = parent as StarRatingComponent?;
    if (parentRating == null) return;

    for (int i = 0; i < parentRating.stars.length; i++) {
      if (i < rating) {
        parentRating.stars[i].setFilled();
      } else {
        parentRating.stars[i].setEmpty();
      }
    }

    gameRef.selectedStars = rating;

    Future.delayed(const Duration(milliseconds: 1000), () {
      gameRef._restartGame();
    });
  }
}