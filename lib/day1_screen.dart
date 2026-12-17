import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'player_sprite.dart';
import 'virtual_joystick.dart';

/// หน้าจอภารกิจเอาชีวิตรอดแบบ Top-Down ที่ใช้ร่วมกันระหว่างวัน 1 ถึงวัน 4
class SurvivalDayScreen extends StatefulWidget {
  const SurvivalDayScreen({
    super.key,
    required this.currentDay,
    this.onEnterDayTwo,
    this.initialWood = 0,
    this.initialStone = 0,
  });

  final int currentDay;
  final VoidCallback? onEnterDayTwo;
  final int initialWood;
  final int initialStone;

  @override
  State<SurvivalDayScreen> createState() => _SurvivalDayScreenState();
}

class Day5Screen extends SurvivalDayScreen {
  const Day5Screen({super.key, super.initialWood}) : super(currentDay: 5);
}

class Day6Screen extends SurvivalDayScreen {
  const Day6Screen({super.key}) : super(currentDay: 6);
}

class Day7Screen extends SurvivalDayScreen {
  const Day7Screen({super.key}) : super(currentDay: 7);
}

class Day1Screen extends SurvivalDayScreen {
  const Day1Screen({super.key, super.onEnterDayTwo}) : super(currentDay: 1);
}

class Day2Screen extends SurvivalDayScreen {
  const Day2Screen({super.key}) : super(currentDay: 2);
}

class Day3Screen extends SurvivalDayScreen {
  const Day3Screen({super.key}) : super(currentDay: 3);
}

class Day4Screen extends SurvivalDayScreen {
  const Day4Screen({super.key, super.initialWood, super.initialStone})
    : super(currentDay: 4);
}

enum _Phase { briefing, day, night, summary, gameOver, victory }

typedef _DailyQuestProgress = ({
  String id,
  String label,
  int value,
  int target,
});

enum _ObjectKind {
  tree,
  rock,
  table,
  radio,
  repair,
  stoneWall,
  well,
  fire,
  fireBarrier,
  fireSeal,
  radioClue,
  wallRepair,
  researchSwitch,
  finalFire,
}

enum _MovementMode { sceneDrag, circularJoystick }

enum _HouseDamageState { intact, damaged }

enum _FurnitureKind { bed, wardrobe, radioStand, rug, plant, lamp }

class _FurnitureModel {
  const _FurnitureModel({
    required this.id,
    required this.kind,
    required this.position,
    required this.size,
  });

  final String id;
  final _FurnitureKind kind;
  final Offset position;
  final Size size;

  Rect get intactHitbox =>
      Rect.fromCenter(center: position, width: size.width, height: size.height);

  Rect get collisionHitbox {
    final collisionSize = switch (kind) {
      _FurnitureKind.bed => const Size(26, 38),
      _FurnitureKind.wardrobe => const Size(28, 48),
      _FurnitureKind.radioStand => const Size(34, 34),
      _FurnitureKind.plant => const Size(22, 28),
      _FurnitureKind.rug || _FurnitureKind.lamp => Size.zero,
    };
    final offset = kind == _FurnitureKind.bed
        ? const Offset(0, 8)
        : Offset.zero;
    return Rect.fromCenter(
      center: position + offset,
      width: collisionSize.width,
      height: collisionSize.height,
    );
  }

  Rect get damagedHitbox {
    if (kind == _FurnitureKind.rug) return Rect.zero;
    if (kind == _FurnitureKind.plant || kind == _FurnitureKind.lamp) {
      return Rect.fromCenter(
        center: position,
        width: size.width * 0.55,
        height: size.height * 0.55,
      );
    }
    return Rect.fromCenter(
      center: position,
      width: size.width * 0.72,
      height: size.height * 0.72,
    );
  }
}

class _WorldObject {
  const _WorldObject({
    required this.id,
    required this.kind,
    required this.position,
  });

  final String id;
  final _ObjectKind kind;
  final Offset position;
}

class _GrassDecoration {
  const _GrassDecoration({
    required this.position,
    required this.sourceRect,
    required this.size,
  });

  final Offset position;
  final Rect sourceRect;
  final Size size;
}

class _FallingDebris {
  const _FallingDebris({
    required this.position,
    required this.speed,
    required this.spriteIndex,
  });

  final Offset position;
  final double speed;
  final int spriteIndex;
}

class _LightningZone {
  _LightningZone({required this.position});

  final Offset position;
  int ticksRemaining = 30;
  bool struck = false;
}

class _RainDrop {
  _RainDrop({
    required this.x,
    required this.y,
    required this.speed,
    required this.length,
    required this.drift,
    required this.opacity,
    required this.phase,
  });

  final double x;
  double y;
  final double speed;
  final double length;
  final double drift;
  final double opacity;
  double phase;
  bool hitChecked = false;
}

class _RainPainter extends CustomPainter {
  const _RainPainter({required this.drops});

  final List<_RainDrop> drops;

  @override
  void paint(Canvas canvas, Size size) {
    final glowPaint = Paint()
      ..color = const Color(0x334ECAF6)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    final rainPaint = Paint()..color = const Color(0xCCB8E6FF);
    final highlightPaint = Paint()..color = const Color(0xDDEAFBFF);

    for (final drop in drops) {
      final renderedX = drop.x + sin(drop.phase) * drop.drift;
      final top = Offset(renderedX * size.width, drop.y * size.height);
      final width = drop.length * 0.42;
      final height = drop.length;
      final path = Path()
        ..moveTo(top.dx, top.dy)
        ..cubicTo(
          top.dx - width * 0.78,
          top.dy + height * 0.42,
          top.dx - width * 0.52,
          top.dy + height,
          top.dx,
          top.dy + height,
        )
        ..cubicTo(
          top.dx + width * 0.52,
          top.dy + height,
          top.dx + width * 0.78,
          top.dy + height * 0.42,
          top.dx,
          top.dy,
        )
        ..close();
      canvas
        ..drawPath(
          path,
          glowPaint
            ..color = Color.fromARGB((drop.opacity * 52).round(), 78, 202, 246),
        )
        ..drawPath(
          path,
          rainPaint
            ..color = Color.fromARGB(
              (drop.opacity * 220).round(),
              184,
              230,
              255,
            ),
        )
        ..drawCircle(
          Offset(top.dx - width * 0.18, top.dy + height * 0.58),
          width * 0.12,
          highlightPaint
            ..color = Color.fromARGB(
              (drop.opacity * 235).round(),
              234,
              251,
              255,
            ),
        );
    }
  }

  @override
  bool shouldRepaint(covariant _RainPainter oldDelegate) => true;
}

void _paintFloodEdges(
  Canvas canvas,
  Size size,
  double progress,
  double elapsed,
) {
  final depth = size.shortestSide * (0.03 + progress * 0.42);
  final waterPaint = Paint()
    ..color = Color.lerp(
      const Color(0x773F9DD0),
      const Color(0xCC167FB3),
      progress,
    )!;
  canvas
    ..drawRect(Rect.fromLTWH(0, 0, size.width, depth), waterPaint)
    ..drawRect(
      Rect.fromLTWH(0, size.height - depth, size.width, depth),
      waterPaint,
    )
    ..drawRect(Rect.fromLTWH(0, 0, depth, size.height), waterPaint)
    ..drawRect(
      Rect.fromLTWH(size.width - depth, 0, depth, size.height),
      waterPaint,
    );
  final wavePaint = Paint()
    ..color = const Color(0xB3C7F0FF)
    ..strokeWidth = 2
    ..style = PaintingStyle.stroke;
  for (final edge in [depth, size.height - depth]) {
    final wave = Path()..moveTo(0, edge);
    for (var x = 0.0; x <= size.width; x += 24) {
      wave.lineTo(x, edge + sin(x / 22 + elapsed * 1.7) * 4);
    }
    canvas.drawPath(wave, wavePaint);
  }
  for (final edge in [depth, size.width - depth]) {
    final wave = Path()..moveTo(edge, 0);
    for (var y = 0.0; y <= size.height; y += 24) {
      wave.lineTo(edge + sin(y / 22 + elapsed * 1.7) * 4, y);
    }
    canvas.drawPath(wave, wavePaint);
  }
}

class _LightningBoltPainter extends CustomPainter {
  const _LightningBoltPainter({required this.ticksRemaining});

  final int ticksRemaining;

  @override
  void paint(Canvas canvas, Size size) {
    final intensity = (ticksRemaining / 12).clamp(0, 1).toDouble();
    final centerX = size.width * 0.52;
    final strikeY = size.height - 18;
    final bolt = Path()
      ..moveTo(centerX + 5, 0)
      ..lineTo(centerX - 12, size.height * 0.18)
      ..lineTo(centerX + 10, size.height * 0.29)
      ..lineTo(centerX - 18, size.height * 0.48)
      ..lineTo(centerX + 9, size.height * 0.58)
      ..lineTo(centerX - 8, size.height * 0.76)
      ..lineTo(centerX + 2, strikeY);
    final glow = Paint()
      ..color = Color.fromARGB((intensity * 150).round(), 102, 207, 255)
      ..strokeWidth = 24
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);
    final core = Paint()
      ..color = Color.fromARGB((intensity * 245).round(), 239, 251, 255)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    canvas
      ..drawPath(bolt, glow)
      ..drawPath(bolt, core)
      ..drawCircle(
        Offset(centerX + 2, strikeY),
        18 + (1 - intensity) * 16,
        Paint()
          ..color = Color.fromARGB((intensity * 130).round(), 255, 242, 165),
      );
  }

  @override
  bool shouldRepaint(covariant _LightningBoltPainter oldDelegate) =>
      oldDelegate.ticksRemaining != ticksRemaining;
}

class _DayTwoSuperLightningPainter extends CustomPainter {
  const _DayTwoSuperLightningPainter({required this.intensity});

  final double intensity;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.shortestSide;
    final centerX = size.width * 0.5;
    final bolt = Path()
      ..moveTo(centerX + unit * 0.08, -12)
      ..lineTo(centerX - unit * 0.04, size.height * 0.16)
      ..lineTo(centerX + unit * 0.06, size.height * 0.28)
      ..lineTo(centerX - unit * 0.11, size.height * 0.46)
      ..lineTo(centerX + unit * 0.03, size.height * 0.57)
      ..lineTo(centerX - unit * 0.07, size.height * 0.76)
      ..lineTo(centerX + unit * 0.02, size.height * 0.91);
    final glowPaint = Paint()
      ..color = Color.fromARGB((intensity * 210).round(), 102, 207, 255)
      ..strokeWidth = unit * 0.13
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, unit * 0.06);
    final corePaint = Paint()
      ..color = Color.fromARGB((intensity * 255).round(), 248, 253, 255)
      ..strokeWidth = unit * 0.035
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    canvas
      ..drawPath(bolt, glowPaint)
      ..drawPath(bolt, corePaint)
      ..drawCircle(
        Offset(centerX + unit * 0.02, size.height * 0.91),
        unit * 0.12,
        Paint()
          ..color = Color.fromARGB((intensity * 180).round(), 255, 242, 165),
      );
  }

  @override
  bool shouldRepaint(covariant _DayTwoSuperLightningPainter oldDelegate) =>
      oldDelegate.intensity != intensity;
}

class _WellPainter extends CustomPainter {
  const _WellPainter({required this.isNight});

  final bool isNight;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide * 0.46;
    canvas.drawCircle(
      center.translate(0, 7),
      radius * 0.92,
      Paint()
        ..color = const Color(0x4D142428)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    final outer = Paint()
      ..color = isNight ? const Color(0xFF5D6E70) : const Color(0xFF8B9A9A)
      ..style = PaintingStyle.fill;
    final rim = Paint()
      ..color = const Color(0xFFD7D4C6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * 0.13;
    final water = Paint()
      ..shader = ui.Gradient.radial(
        center.translate(-radius * 0.18, -radius * 0.22),
        radius * 0.72,
        [
          const Color(0xFFDDF9FF),
          isNight ? const Color(0xFF42A6C9) : const Color(0xFF55C8EC),
          isNight ? const Color(0xFF236D88) : const Color(0xFF287FA6),
        ],
        [0, 0.48, 1],
      );
    canvas
      ..drawCircle(center, radius, outer)
      ..drawCircle(center, radius * 0.76, rim)
      ..drawCircle(center, radius * 0.64, water)
      ..drawArc(
        Rect.fromCircle(center: center, radius: radius * 0.52),
        -2.9,
        2.2,
        false,
        Paint()
          ..color = const Color(0xFFDDF8FF)
          ..strokeWidth = radius * 0.09
          ..style = PaintingStyle.stroke,
      )
      ..drawArc(
        Rect.fromCircle(center: center, radius: radius * 0.38),
        0.3,
        1.9,
        false,
        Paint()
          ..color = const Color(0x99DDF8FF)
          ..strokeWidth = radius * 0.055
          ..style = PaintingStyle.stroke,
      );
    final stone = Paint()..color = const Color(0xFF6E7B7D);
    for (var index = 0; index < 12; index++) {
      final angle = index * pi / 6;
      canvas.drawCircle(
        center.translate(
          cos(angle) * radius * 0.88,
          sin(angle) * radius * 0.88,
        ),
        radius * 0.16,
        stone,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _WellPainter oldDelegate) =>
      oldDelegate.isNight != isNight;
}

class _ResearchSwitchPainter extends CustomPainter {
  const _ResearchSwitchPainter({
    required this.elapsed,
    required this.activated,
  });

  final double elapsed;
  final bool activated;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final pulse = 4 + sin(elapsed * 6) * 2;
    canvas.drawCircle(
      center,
      34 + pulse,
      Paint()
        ..color = activated ? const Color(0xFF58D68D) : const Color(0x66FF3B30)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas
      ..drawCircle(
        center,
        31,
        Paint()
          ..color = const Color(0xFFBFC7C9)
          ..style = PaintingStyle.fill,
      )
      ..drawCircle(
        center,
        23,
        Paint()
          ..color = activated
              ? const Color(0xFF4ED17E)
              : const Color(0xFFE53935)
          ..style = PaintingStyle.fill,
      )
      ..drawCircle(
        center.translate(-6, -7),
        5,
        Paint()..color = const Color(0xFFFFECE9),
      );
  }

  @override
  bool shouldRepaint(covariant _ResearchSwitchPainter oldDelegate) =>
      oldDelegate.elapsed != elapsed || oldDelegate.activated != activated;
}

class _FirePainter extends CustomPainter {
  const _FirePainter({required this.elapsed, required this.collected});

  final double elapsed;
  final bool collected;

  @override
  void paint(Canvas canvas, Size size) {
    if (collected) {
      canvas.drawCircle(
        Offset(size.width / 2, size.height * 0.72),
        13,
        Paint()..color = const Color(0xFF4B4B45),
      );
      return;
    }
    final centerX = size.width / 2;
    final baseY = size.height * 0.86;
    final flicker = sin(elapsed * 7) * 3;
    final sway = sin(elapsed * 4) * 2.5;
    canvas.drawCircle(
      Offset(centerX, baseY),
      size.width * 0.31,
      Paint()
        ..color = const Color(0x33FF8A45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    for (var index = 0; index < 3; index++) {
      final smokeX = centerX + sin(elapsed * 2 + index * 1.7) * (5 + index * 2);
      canvas.drawCircle(
        Offset(smokeX, size.height * (0.12 - index * 0.07)),
        5 + index * 2.2,
        Paint()
          ..color = Color.fromARGB(70 - index * 12, 110, 116, 112)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
    }
    final outer = Path()
      ..moveTo(centerX + sway, size.height * 0.09 + flicker)
      ..cubicTo(
        centerX + 33,
        size.height * 0.31,
        centerX + 37,
        size.height * 0.61,
        centerX + 16,
        baseY,
      )
      ..cubicTo(
        centerX - 11,
        size.height * 0.98,
        centerX - 40,
        size.height * 0.72,
        centerX - 29,
        size.height * 0.45,
      )
      ..cubicTo(
        centerX - 17,
        size.height * 0.57,
        centerX - 8,
        size.height * 0.35,
        centerX + sway,
        size.height * 0.09 + flicker,
      )
      ..close();
    final inner = Path()
      ..moveTo(centerX, size.height * 0.38)
      ..cubicTo(
        centerX + 20,
        size.height * 0.51,
        centerX + 20,
        size.height * 0.74,
        centerX,
        baseY - 3,
      )
      ..cubicTo(
        centerX - 18,
        size.height * 0.73,
        centerX - 17,
        size.height * 0.53,
        centerX,
        size.height * 0.38,
      )
      ..close();
    canvas
      ..drawPath(
        outer,
        Paint()
          ..color = const Color(0xFFFF4B2B)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      )
      ..drawPath(outer, Paint()..color = const Color(0xFFFF6B35))
      ..drawPath(inner, Paint()..color = const Color(0xFFFFD166))
      ..drawCircle(
        Offset(centerX - 7, baseY - 13),
        4,
        Paint()..color = const Color(0xFFFFF4BC),
      );
    for (var index = 0; index < 4; index++) {
      final emberX =
          centerX + sin(elapsed * 3 + index * 1.4) * (18 + index * 4);
      final emberY = baseY - 25 - ((elapsed * 18 + index * 11) % 50);
      canvas.drawCircle(
        Offset(emberX, emberY),
        1.8,
        Paint()..color = const Color(0xFFFFE9A3),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FirePainter oldDelegate) =>
      oldDelegate.elapsed != elapsed || oldDelegate.collected != collected;
}

void _drawDamageCrack(Canvas canvas, List<Offset> points, Paint paint) {
  if (points.length < 2) return;
  final path = Path()..moveTo(points.first.dx, points.first.dy);
  for (final point in points.skip(1)) {
    path.lineTo(point.dx, point.dy);
  }
  canvas.drawPath(path, paint);
}

class _SurvivalDayScreenState extends State<SurvivalDayScreen> {
  static const double _mapWidth = 1600;
  static const double _mapHeight = 1400;
  static const String _backgroundImageAssetPath =
      'assets/images/Gemini_Generated_Image_65ad9472da8d8dfa.jpeg';
  static const String _grassAssetPath = 'photo/GRASS+.png';
  static const double _grassSourceTileSize = 16;
  static const double _grassPatternTileSize = 32;
  static const int _grassPatternSize = 32;
  static const List<Rect> _grassGroundTileRects = [
    Rect.fromLTWH(0, 0, _grassSourceTileSize, _grassSourceTileSize),
  ];
  static const List<_GrassDecoration> _grassDecorations = [
    _GrassDecoration(
      position: Offset(110, 185),
      sourceRect: Rect.fromLTWH(160, 176, 16, 16),
      size: Size(40, 40),
    ),
    _GrassDecoration(
      position: Offset(380, 185),
      sourceRect: Rect.fromLTWH(224, 176, 16, 16),
      size: Size(32, 38),
    ),
    _GrassDecoration(
      position: Offset(90, 620),
      sourceRect: Rect.fromLTWH(256, 176, 16, 16),
      size: Size(34, 38),
    ),
    _GrassDecoration(
      position: Offset(445, 610),
      sourceRect: Rect.fromLTWH(192, 176, 16, 16),
      size: Size(40, 40),
    ),
    _GrassDecoration(
      position: Offset(90, 1070),
      sourceRect: Rect.fromLTWH(208, 176, 16, 16),
      size: Size(40, 40),
    ),
    _GrassDecoration(
      position: Offset(340, 870),
      sourceRect: Rect.fromLTWH(240, 176, 16, 16),
      size: Size(32, 38),
    ),
    _GrassDecoration(
      position: Offset(640, 1120),
      sourceRect: Rect.fromLTWH(272, 176, 16, 16),
      size: Size(34, 38),
    ),
    _GrassDecoration(
      position: Offset(920, 1110),
      sourceRect: Rect.fromLTWH(176, 176, 16, 16),
      size: Size(40, 40),
    ),
    _GrassDecoration(
      position: Offset(1120, 1130),
      sourceRect: Rect.fromLTWH(224, 176, 16, 16),
      size: Size(32, 38),
    ),
    _GrassDecoration(
      position: Offset(1300, 1130),
      sourceRect: Rect.fromLTWH(192, 176, 16, 16),
      size: Size(40, 40),
    ),
    _GrassDecoration(
      position: Offset(1510, 1160),
      sourceRect: Rect.fromLTWH(256, 176, 16, 16),
      size: Size(34, 38),
    ),
    _GrassDecoration(
      position: Offset(1290, 520),
      sourceRect: Rect.fromLTWH(160, 176, 16, 16),
      size: Size(40, 40),
    ),
    _GrassDecoration(
      position: Offset(1510, 560),
      sourceRect: Rect.fromLTWH(240, 176, 16, 16),
      size: Size(32, 38),
    ),
  ];
  static const String _rockAssetPath = 'photo/rocks/rocks/rocks.png';
  static const String _fallingRockSpritePath =
      'assets/images/day1_falling_rocks.png';
  static const List<Rect> _fallingRockSpriteRects = [
    Rect.fromLTWH(16, 16, 92, 100),
    Rect.fromLTWH(148, 16, 88, 96),
    Rect.fromLTWH(20, 144, 92, 96),
    Rect.fromLTWH(152, 144, 88, 96),
  ];
  static const String _treeAssetPath = 'photo/plant repack.png';
  static const double _treeReferenceWidth = 416;
  static const double _treeReferenceHeight = 416;
  static const Map<String, int> _treeSpriteIndexByObjectId = {
    'tree-1': 0,
    'tree-2': 2,
    'tree-3': 1,
    'tree-4': 0,
    'tree-5': 1,
    'tree-6': 2,
    'tree-7': 0,
  };
  static const Rect _house = Rect.fromLTWH(590, 490, 420, 350);
  static const Size _interiorArtSize = Size(264, 184);
  static const Rect _interiorDoorwayArtRect = Rect.fromLTWH(192, 176, 40, 8);
  static const List<Rect> _interiorWallArtHitboxes = [
    Rect.fromLTWH(172, 0, 8, 80),
    Rect.fromLTWH(172, 80, 39, 46),
    Rect.fromLTWH(240, 80, 24, 46),
    Rect.fromLTWH(0, 96, 22, 16),
    Rect.fromLTWH(46, 96, 22, 16),
    Rect.fromLTWH(64, 112, 6, 64),
  ];
  static const Offset _tablePosition = Offset(786, 707);
  static const Offset _radioPosition = Offset(627, 790);
  static const Rect _doorway = Rect.fromLTWH(860, 826, 80, 28);
  static const double _houseCameraZoom = 1.24;
  static const double _outsideCameraZoom = 1.0;
  static const double _houseExitHysteresis = 34;
  static const int _houseTransitionCooldownDurationTicks = 6;
  static const int _tableReinforcementWoodCost = 3;
  static const int _repairWoodCost = 3;
  static const int _firePreparationMaterialCost = 3;
  static const int _wallRepairStoneCost = 3;
  static const double _cameraTransition = 0.42;
  static const double _darknessTransition = 0.5;
  static const double _outsideDarknessOpacity = 0.88;
  static const double _playerRadius = 16;
  static const double _interactionRadius = 105;
  static const int _hidingToggleCooldownDurationTicks = 8;
  // ปรับเวลาช่วงกลางวันของแต่ละวันได้ที่ตารางนี้; กลางคืนใช้เวลา 25 วินาที
  static const Map<int, double> _dayDurations = {
    1: 60,
    2: 50,
    3: 50,
    4: 40,
    5: 40,
    6: 35,
    7: 40,
  };
  static const double _nightDuration = 25;
  static const double _lightningSpawnInterval = 3;
  static const int _dayTwoSuperLightningStrikeDurationTicks = 12;
  static const double _floodDamageInterval = 2.5;
  static const double _dayOneTableDamageInterval = 2;
  static const int _damageFlashDurationTicks = 50;
  static const String _bedsSpritePath =
      'photo/pixelinterior_BR_v1.1/beds_BR.png';
  static const String _wardrobesSpritePath =
      'photo/pixelinterior_BR_v1.1/wardrobes_BR.png';
  static const String _interiorBackgroundSpritePath =
      'assets/images/day1_interior_background.png';
  static const String _interiorFurnitureSpritePath =
      'assets/images/day1_interior_furniture.png';
  static const String _houseExteriorSpritePath =
      'assets/images/day1_house_exterior.png';
  static const Rect _bedSpriteRect = Rect.fromLTWH(16, 24, 32, 56);
  static const Rect _wardrobeSpriteRect = Rect.fromLTWH(16, 32, 48, 64);

  static const List<_FurnitureModel> _furniture = [
    _FurnitureModel(
      id: 'bed',
      kind: _FurnitureKind.bed,
      position: Offset(720, 583),
      size: Size(44, 58),
    ),
    _FurnitureModel(
      id: 'wardrobe',
      kind: _FurnitureKind.wardrobe,
      position: Offset(842, 580),
      size: Size(36, 64),
    ),
    _FurnitureModel(
      id: 'radio-stand',
      kind: _FurnitureKind.radioStand,
      position: _radioPosition,
      size: Size(46, 54),
    ),
    _FurnitureModel(
      id: 'rug',
      kind: _FurnitureKind.rug,
      position: _tablePosition,
      size: Size(190, 160),
    ),
    _FurnitureModel(
      id: 'plant',
      kind: _FurnitureKind.plant,
      position: Offset(896, 547),
      size: Size(42, 72),
    ),
  ];

  static const List<_WorldObject> _objects = [
    _WorldObject(
      id: 'tree-1',
      kind: _ObjectKind.tree,
      position: Offset(310, 340),
    ),
    _WorldObject(
      id: 'tree-2',
      kind: _ObjectKind.tree,
      position: Offset(430, 1030),
    ),
    _WorldObject(
      id: 'tree-3',
      kind: _ObjectKind.tree,
      position: Offset(1160, 360),
    ),
    _WorldObject(
      id: 'tree-4',
      kind: _ObjectKind.tree,
      position: Offset(1390, 1040),
    ),
    _WorldObject(
      id: 'tree-5',
      kind: _ObjectKind.tree,
      position: Offset(160, 760),
    ),
    _WorldObject(
      id: 'tree-6',
      kind: _ObjectKind.tree,
      position: Offset(520, 1260),
    ),
    _WorldObject(
      id: 'tree-7',
      kind: _ObjectKind.tree,
      position: Offset(1490, 760),
    ),
    _WorldObject(
      id: 'rock-1',
      kind: _ObjectKind.rock,
      position: Offset(740, 930),
    ),
    _WorldObject(
      id: 'rock-2',
      kind: _ObjectKind.rock,
      position: Offset(1110, 870),
    ),
    _WorldObject(
      id: 'rock-3',
      kind: _ObjectKind.rock,
      position: Offset(1290, 670),
    ),
    _WorldObject(
      id: 'rock-4',
      kind: _ObjectKind.rock,
      position: Offset(170, 470),
    ),
    _WorldObject(
      id: 'rock-5',
      kind: _ObjectKind.rock,
      position: Offset(280, 1220),
    ),
    _WorldObject(
      id: 'rock-6',
      kind: _ObjectKind.rock,
      position: Offset(1430, 380),
    ),
    _WorldObject(
      id: 'rock-7',
      kind: _ObjectKind.rock,
      position: Offset(1440, 1260),
    ),
    _WorldObject(
      id: 'table',
      kind: _ObjectKind.table,
      position: _tablePosition,
    ),
    _WorldObject(
      id: 'radio',
      kind: _ObjectKind.radio,
      position: _radioPosition,
    ),
    _WorldObject(
      id: 'house-repair',
      kind: _ObjectKind.repair,
      position: Offset(1055, 790),
    ),
    _WorldObject(
      id: 'stone-wall-build',
      kind: _ObjectKind.stoneWall,
      position: Offset(1040, 915),
    ),
    _WorldObject(
      id: 'well',
      kind: _ObjectKind.well,
      position: Offset(1250, 990),
    ),
    _WorldObject(
      id: 'fire-1',
      kind: _ObjectKind.fire,
      position: Offset(690, 650),
    ),
    _WorldObject(
      id: 'fire-2',
      kind: _ObjectKind.fire,
      position: Offset(885, 680),
    ),
    _WorldObject(
      id: 'fire-3',
      kind: _ObjectKind.fire,
      position: Offset(690, 760),
    ),
    _WorldObject(
      id: 'fire-barrier',
      kind: _ObjectKind.fireBarrier,
      position: Offset(1055, 790),
    ),
    _WorldObject(
      id: 'fire-seal',
      kind: _ObjectKind.fireSeal,
      position: Offset(1135, 790),
    ),
    _WorldObject(
      id: 'radio-clue',
      kind: _ObjectKind.radioClue,
      position: Offset(627, 790),
    ),
    _WorldObject(
      id: 'wall-repair',
      kind: _ObjectKind.wallRepair,
      position: Offset(1055, 790),
    ),
    _WorldObject(
      id: 'research-switch',
      kind: _ObjectKind.researchSwitch,
      position: Offset(800, 175),
    ),
    _WorldObject(
      id: 'final-fire-1',
      kind: _ObjectKind.finalFire,
      position: Offset(650, 260),
    ),
    _WorldObject(
      id: 'final-fire-2',
      kind: _ObjectKind.finalFire,
      position: Offset(950, 260),
    ),
    _WorldObject(
      id: 'final-fire-3',
      kind: _ObjectKind.finalFire,
      position: Offset(800, 330),
    ),
  ];

  final Random _random = Random();
  final Set<String> _collectedObjects = <String>{};
  final Map<String, int> _rockSpriteIndexByObjectId = <String, int>{};
  final Set<LogicalKeyboardKey> _pressedMovementKeys = <LogicalKeyboardKey>{};
  final List<_FallingDebris> _debris = <_FallingDebris>[];
  final List<_LightningZone> _lightningZones = <_LightningZone>[];
  final List<_RainDrop> _rainDrops = <_RainDrop>[];
  Timer? _gameTimer;
  late final FocusNode _movementFocusNode;
  ui.Image? _rockSheetImage;
  Object? _rockSheetError;
  ui.Image? _grassSheetImage;
  ui.Image? _grassPatternImage;
  ui.Image? _fallingRockSpriteSheet;
  ui.Image? _treeSheetImage;
  Object? _treeSheetError;
  ui.Image? _bedsSprite;
  ui.Image? _wardrobesSprite;
  ui.Image? _interiorBackgroundSprite;
  ui.Image? _interiorFurnitureSprite;
  ui.Image? _houseExteriorSprite;

  _Phase _phase = _Phase.briefing;
  Offset _playerPosition = const Offset(800, 750);
  Offset _joystick = Offset.zero;
  _MovementMode _movementMode = _MovementMode.circularJoystick;
  Offset? _sceneDragStart;
  PlayerDirection8 _playerDirection = PlayerDirection8.down;
  double _secondsLeft = 0;
  double _interactionProgress = 0;
  double _interactionSeconds = 0;
  String? _activeObjectId;
  int? _activePointerId;
  int _wood = 0;
  int _stone = 0;
  int _water = 0;
  int _hp = 100;
  int _earthquakeElapsed = 0;
  int _damageFlashTicks = 0;
  double _dayOneTableDamageElapsed = 0;
  double _lightningElapsed = 0;
  double _floodElapsed = 0;
  double _floodDamageElapsed = 0;
  double _floodProgress = 0;
  double _fireDamageElapsed = 0;
  double _fireElapsed = 0;
  double _finalFireDamageElapsed = 0;
  int _knockedDownTicks = 0;
  double _spriteElapsed = 0;
  double _grassElapsed = 0;
  bool _isMoving = false;
  bool _isSheltering = false;
  bool _isHiding = false;
  Offset? _hidingReturnPosition;
  int _hidingToggleCooldownTicks = 0;
  bool _tableReinforced = false;
  int _stoneWallStage = 0;
  bool _fireBarrierBuilt = false;
  bool _fireSealBuilt = false;
  bool _wallRepairBuilt = false;
  bool _radioClueFound = false;
  bool _waterFetchedToday = false;
  bool _secretSkipUnlocked = false;
  bool _boundaryWarningShown = false;
  Offset _shakeOffset = Offset.zero;
  Offset _cameraCenter = const Offset(800, 750);
  double _cameraZoom = _houseCameraZoom;
  double _outsideDarkness = 0;
  bool _isInsideHouse = true;
  int _houseCameraCooldownTicks = 0;
  int _doorwayEntryTicks = 0;
  bool _doorwayTransitionLocked = false;
  bool _dayTwoSuperLightningWarningShown = false;
  bool _dayTwoSuperLightningSurvived = false;
  bool _dayTwoSuperLightningKilled = false;
  int _dayTwoSuperLightningStrikeTicks = 0;
  double _dayTwoStormElapsed = 0;
  int _dayTwoStormFlashTicks = 0;
  _HouseDamageState _houseDamageState = _HouseDamageState.intact;

  @override
  void initState() {
    super.initState();
    _movementFocusNode = FocusNode();
    _wood = widget.initialWood;
    _stone = widget.initialStone;
    _secondsLeft = _dayDurationFor(widget.currentDay);
    if (widget.currentDay == 2) {
      _houseDamageState = _HouseDamageState.damaged;
    } else if (widget.currentDay == 5) {
      _houseDamageState = _HouseDamageState.damaged;
    }
    _isInsideHouse = _house.contains(_playerPosition);
    _cameraCenter = _playerPosition;
    _cameraZoom = _isInsideHouse ? _houseCameraZoom : _outsideCameraZoom;
    for (final object in _objects) {
      if (object.kind == _ObjectKind.rock) {
        _rockSpriteIndexByObjectId[object.id] = _random.nextInt(7);
      }
    }
    _loadRockSheet();
    if (widget.currentDay == 1) _loadFallingRockSpriteSheet();
    _loadGrassSprites();
    _loadTreeSheet();
    _loadInteriorSprites();
    _loadHouseExteriorSprite();
    _resetRainDrops();
    _gameTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      _updateGame();
    });
  }

  Future<ui.Image?> _loadInteriorSprite(String path) async {
    ui.Codec? codec;
    try {
      final data = await rootBundle.load(path);
      codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final image = (await codec.getNextFrame()).image;
      if (!mounted) {
        image.dispose();
        return null;
      }
      return image;
    } catch (error, stackTrace) {
      debugPrint('Failed to load sprite from $path: $error');
      debugPrintStack(stackTrace: stackTrace);
      return null;
    } finally {
      codec?.dispose();
    }
  }

  Future<void> _loadGrassSprites() async {
    ui.Image? sheet = await _loadInteriorSprite(_grassAssetPath);
    if (sheet == null) return;

    ui.Picture? picture;
    try {
      final loadedSheet = sheet;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final paint = Paint()
        ..filterQuality = FilterQuality.none
        ..isAntiAlias = false;

      for (var index = 0; index < _grassGroundTileRects.length; index++) {
        final column = index % 2;
        final row = index ~/ 2;
        canvas.drawImageRect(
          loadedSheet,
          _grassGroundTileRects[index],
          Rect.fromLTWH(
            column * _grassPatternTileSize,
            row * _grassPatternTileSize,
            _grassPatternTileSize,
            _grassPatternTileSize,
          ),
          paint,
        );
      }

      picture = recorder.endRecording();
      final pattern = await picture.toImage(
        _grassPatternSize,
        _grassPatternSize,
      );
      if (!mounted) {
        pattern.dispose();
        return;
      }

      setState(() {
        _grassSheetImage = loadedSheet;
        _grassPatternImage = pattern;
      });
      sheet = null;
    } catch (error, stackTrace) {
      debugPrint('Failed to build grass sprites from $_grassAssetPath: $error');
      debugPrintStack(stackTrace: stackTrace);
    } finally {
      picture?.dispose();
      sheet?.dispose();
    }
  }

  Future<void> _loadInteriorSprites() async {
    final beds = await _loadInteriorSprite(_bedsSpritePath);
    final wardrobes = await _loadInteriorSprite(_wardrobesSpritePath);
    final background = await _loadInteriorSprite(_interiorBackgroundSpritePath);
    final furniture = await _loadInteriorSprite(_interiorFurnitureSpritePath);
    if (!mounted) {
      beds?.dispose();
      wardrobes?.dispose();
      background?.dispose();
      furniture?.dispose();
      return;
    }

    setState(() {
      _bedsSprite = beds;
      _wardrobesSprite = wardrobes;
      _interiorBackgroundSprite = background;
      _interiorFurnitureSprite = furniture;
    });
  }

  Future<void> _loadHouseExteriorSprite() async {
    ui.Codec? codec;
    try {
      final data = await rootBundle.load(_houseExteriorSpritePath);
      codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final image = (await codec.getNextFrame()).image;
      if (!mounted) {
        image.dispose();
        return;
      }
      setState(() => _houseExteriorSprite = image);
    } catch (error, stackTrace) {
      debugPrint(
        'Failed to load house exterior sprite from $_houseExteriorSpritePath: $error',
      );
      debugPrintStack(stackTrace: stackTrace);
    } finally {
      codec?.dispose();
    }
  }

  Future<void> _loadTreeSheet() async {
    ui.Codec? codec;
    try {
      final data = await rootBundle.load(_treeAssetPath);
      codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final image = (await codec.getNextFrame()).image;
      if (!_validateTreeSpriteRects(image)) {
        image.dispose();
        throw StateError('Tree sprite Rects are outside the source image.');
      }
      if (!mounted) {
        image.dispose();
        return;
      }
      setState(() => _treeSheetImage = image);
    } catch (error, stackTrace) {
      debugPrint('Failed to load tree sprites from $_treeAssetPath: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) setState(() => _treeSheetError = error);
    } finally {
      codec?.dispose();
    }
  }

  Future<void> _loadRockSheet() async {
    ui.Codec? codec;
    try {
      final data = await rootBundle.load(_rockAssetPath);
      codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final image = (await codec.getNextFrame()).image;
      if (!_validateRockSpriteRects(image)) {
        image.dispose();
        throw StateError('Rock sprite Rects are outside the source image.');
      }
      if (!mounted) {
        image.dispose();
        return;
      }
      setState(() => _rockSheetImage = image);
    } catch (error, stackTrace) {
      debugPrint('Failed to load rock sprites from $_rockAssetPath: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) setState(() => _rockSheetError = error);
    } finally {
      codec?.dispose();
    }
  }

  Future<void> _loadFallingRockSpriteSheet() async {
    final image = await _loadInteriorSprite(_fallingRockSpritePath);
    if (image == null) return;
    if (_fallingRockSpriteRects.any(
      (rect) => rect.right > image.width || rect.bottom > image.height,
    )) {
      image.dispose();
      debugPrint(
        'Falling-rock sprite Rects are outside $_fallingRockSpritePath.',
      );
      return;
    }
    if (!mounted) {
      image.dispose();
      return;
    }
    setState(() => _fallingRockSpriteSheet = image);
  }

  @override
  void dispose() {
    _gameTimer?.cancel();
    _movementFocusNode.dispose();
    _rockSheetImage?.dispose();
    _grassSheetImage?.dispose();
    _grassPatternImage?.dispose();
    _fallingRockSpriteSheet?.dispose();
    _treeSheetImage?.dispose();
    _bedsSprite?.dispose();
    _wardrobesSprite?.dispose();
    _interiorBackgroundSprite?.dispose();
    _interiorFurnitureSprite?.dispose();
    _houseExteriorSprite?.dispose();
    super.dispose();
  }

  List<Rect> _treeSpriteRectsForImage(ui.Image image) {
    final scaleX = image.width / _treeReferenceWidth;
    final scaleY = image.height / _treeReferenceHeight;
    return [
      Rect.fromLTWH(0, 0, 68 * scaleX, 158 * scaleY),
      Rect.fromLTWH(201 * scaleX, 143 * scaleY, 84 * scaleX, 145 * scaleY),
      Rect.fromLTWH(130 * scaleX, 290 * scaleY, 90 * scaleX, 125 * scaleY),
    ];
  }

  bool _validateTreeSpriteRects(ui.Image image) {
    final imgW = image.width.toDouble();
    final imgH = image.height.toDouble();
    final rects = _treeSpriteRectsForImage(image);
    if (rects.length != 3) return false;
    for (final rect in rects) {
      if (rect.width <= 0 ||
          rect.height <= 0 ||
          rect.left < 0 ||
          rect.top < 0 ||
          rect.right > imgW ||
          rect.bottom > imgH) {
        return false;
      }
    }
    return true;
  }

  List<Rect> _rockSpriteRectsForImage(ui.Image image) {
    final imgW = image.width.toDouble();
    final imgH = image.height.toDouble();
    final bandTop = imgH * (1 / 4);
    final bandHeight = imgH * (1 / 4);
    final cellWidth = imgW / 16;
    final cellHeight = imgH / 16;
    final lowerRowTop = bandTop + cellHeight;

    return [
      Rect.fromLTWH(0, bandTop, cellWidth, cellHeight),
      Rect.fromLTWH(cellWidth, bandTop, cellWidth, cellHeight),
      Rect.fromLTWH(cellWidth * 2, bandTop, cellWidth, cellHeight),
      Rect.fromLTWH(0, lowerRowTop, cellWidth, cellHeight),
      Rect.fromLTWH(cellWidth, lowerRowTop, cellWidth, cellHeight),
      Rect.fromLTWH(cellWidth * 2, lowerRowTop, cellWidth, cellHeight),
      Rect.fromLTWH(cellWidth * 3, lowerRowTop, cellWidth, cellHeight),
    ].where((rect) => rect.bottom <= bandTop + bandHeight).toList();
  }

  bool _validateRockSpriteRects(ui.Image image) {
    final imgW = image.width.toDouble();
    final imgH = image.height.toDouble();
    final bandTop = imgH * (1 / 4);
    final bandBottom = bandTop + imgH * (1 / 4);
    final rects = _rockSpriteRectsForImage(image);
    if (rects.length != 7) return false;
    for (final rect in rects) {
      if (rect.width <= 0 ||
          rect.height <= 0 ||
          rect.left < 0 ||
          rect.top < 0 ||
          rect.right > imgW ||
          rect.bottom > imgH ||
          rect.top < bandTop ||
          rect.bottom > bandBottom ||
          rect.right > imgW / 2) {
        return false;
      }
    }
    return true;
  }

  bool get _isShaking =>
      (widget.currentDay == 1 || widget.currentDay == 5) &&
      _phase == _Phase.night &&
      _earthquakeElapsed % 7 < 4;

  bool get _stoneWallBuilt => _stoneWallStage >= 3;

  bool get _houseFirePrepared => _fireBarrierBuilt && _fireSealBuilt;

  bool get _hasWallRepair => _wallRepairBuilt;

  List<_DailyQuestProgress> get _dailyPreparationProgress {
    final woodCollected = _collectedResourceCount(_ObjectKind.tree);
    final stoneCollected = _collectedResourceCount(_ObjectKind.rock);

    return switch (widget.currentDay) {
      1 => [
        _dailyQuestItem(
          'wood',
          'ไม้',
          woodCollected,
          _tableReinforcementWoodCost,
        ),
      ],
      2 => [_dailyQuestItem('wood', 'ไม้', woodCollected, _repairWoodCost)],
      3 => [_dailyQuestItem('stone', 'หิน', stoneCollected, 3)],
      4 => [
        _dailyQuestItem(
          'wood',
          'ไม้',
          woodCollected,
          _firePreparationMaterialCost,
        ),
        _dailyQuestItem(
          'stone',
          'หิน',
          stoneCollected,
          _firePreparationMaterialCost,
        ),
      ],
      5 => [_dailyQuestItem('wood', 'ไม้', woodCollected, _repairWoodCost)],
      6 => [
        _dailyQuestItem('stone', 'หิน', stoneCollected, _wallRepairStoneCost),
      ],
      7 => [_dailyQuestItem('none', 'ไม่ต้องเก็บ', 0, 0)],
      _ => throw ArgumentError.value(
        widget.currentDay,
        'currentDay',
        'No daily quest configured',
      ),
    };
  }

  List<_DailyQuestProgress> get _dailyActionProgress {
    return switch (widget.currentDay) {
      1 => [
        _dailyQuestItem('table', 'โต๊ะ', _tableReinforced ? 1 : 0, 1),
        _dailyQuestItem('shelter', 'หลบภัย', _isSheltering ? 1 : 0, 1),
      ],
      2 => [
        _dailyQuestItem(
          'repair',
          'ซ่อมบ้าน',
          _houseDamageState == _HouseDamageState.intact ? 1 : 0,
          1,
        ),
      ],
      3 => [_dailyQuestItem('wall', 'กำแพง', _stoneWallStage, 3)],
      4 => [
        _dailyQuestItem(
          'fire-preparation',
          'กันไฟ',
          (_fireBarrierBuilt ? 1 : 0) + (_fireSealBuilt ? 1 : 0),
          2,
        ),
        _dailyQuestItem('water', 'น้ำ', _waterFetchedToday ? 1 : 0, 1),
        _dailyQuestItem('extinguish', 'ดับไฟ', _extinguishedFireCount, 3),
      ],
      5 => [
        _dailyQuestItem(
          'repair',
          'ซ่อมผนัง',
          _houseDamageState == _HouseDamageState.intact ? 1 : 0,
          1,
        ),
        _dailyQuestItem('shelter', 'หลบภัย', _isSheltering ? 1 : 0, 1),
      ],
      6 => [
        _dailyQuestItem('repair', 'ซ่อมกำแพง', _wallRepairBuilt ? 1 : 0, 1),
        _dailyQuestItem('clue', 'เบาะแส', _radioClueFound ? 1 : 0, 1),
        _dailyQuestItem('water', 'น้ำ', _waterFetchedToday ? 1 : 0, 1),
        _dailyQuestItem('extinguish', 'ดับไฟ', _extinguishedFireCount, 2),
      ],
      7 => [
        _dailyQuestItem(
          'switch',
          'สวิตช์',
          _collectedObjects.contains('research-switch') ? 1 : 0,
          1,
        ),
      ],
      _ => throw ArgumentError.value(
        widget.currentDay,
        'currentDay',
        'No daily quest configured',
      ),
    };
  }

  int _collectedResourceCount(_ObjectKind kind) => _objects
      .where(
        (object) =>
            object.kind == kind && _collectedObjects.contains(object.id),
      )
      .length;

  _DailyQuestProgress _dailyQuestItem(
    String id,
    String label,
    int value,
    int target,
  ) => (id: id, label: label, value: value, target: target);

  static double _dayDurationFor(int day) =>
      _dayDurations[day] ??
      (throw ArgumentError.value(day, 'day', 'No daytime duration configured'));

  _ObjectKind? get _activeToolKind {
    final activeObjectId = _activeObjectId;
    if (activeObjectId == null) return null;
    return _objects.firstWhere((object) => object.id == activeObjectId).kind;
  }

  _WorldObject? get _nearbyToolObject {
    if (_isHiding || _phase != _Phase.day || _activeObjectId != null) {
      return null;
    }

    _WorldObject? nearestObject;
    var nearestDistance = _interactionRadius;
    for (final object in _objects) {
      if ((object.kind != _ObjectKind.tree &&
              object.kind != _ObjectKind.rock) ||
          _collectedObjects.contains(object.id)) {
        continue;
      }

      final distance = (object.position - _playerPosition).distance;
      if (distance <= nearestDistance) {
        nearestObject = object;
        nearestDistance = distance;
      }
    }
    return nearestObject;
  }

  void _updateGame() {
    if (!mounted || (_phase != _Phase.day && _phase != _Phase.night)) return;

    setState(() {
      if (_dayTwoSuperLightningStrikeTicks > 0) {
        _dayTwoSuperLightningStrikeTicks--;
        if (_dayTwoSuperLightningStrikeTicks == 0) {
          _phase = _Phase.gameOver;
        }
        return;
      }

      _grassElapsed += 0.05;
      if (_damageFlashTicks > 0) _damageFlashTicks--;
      if (_hidingToggleCooldownTicks > 0) _hidingToggleCooldownTicks--;
      final movement = _isHiding ? Offset.zero : _movementDirection;
      final movementSample = resolvePlayerMovement(movement, _playerDirection);
      _playerDirection = movementSample.direction;
      final nextIsMoving =
          !_isHiding && movementSample.isMoving && _knockedDownTicks == 0;
      if (nextIsMoving) {
        final transitionSpeedScale = _houseCameraCooldownTicks > 0 ? 0.7 : 1.0;
        _movePlayer(movement, transitionSpeedScale);
      }
      if (nextIsMoving != _isMoving) _spriteElapsed = 0;
      _isMoving = nextIsMoving;
      _spriteElapsed = _isMoving ? _spriteElapsed + 0.05 : 0;
      if (_houseCameraCooldownTicks > 0) {
        _houseCameraCooldownTicks--;
      }
      _updateHouseCamera();

      if (_knockedDownTicks > 0) _knockedDownTicks--;

      if (_activeObjectId != null) {
        _interactionSeconds += 0.05;
        final activeObject = _objects.firstWhere(
          (object) => object.id == _activeObjectId,
        );
        final holdDuration = activeObject.kind == _ObjectKind.researchSwitch
            ? 3.0
            : 2.0;
        _interactionProgress = (_interactionSeconds / holdDuration).clamp(0, 1);
        if (_interactionSeconds >= holdDuration) {
          _completeInteraction(_activeObjectId!);
          _activeObjectId = null;
          _interactionSeconds = 0;
          _interactionProgress = 0;
        }
      }

      if (_phase == _Phase.day) {
        _secondsLeft -= 0.05;
        if (widget.currentDay == 2 && _dayTwoSuperLightningWarningShown) {
          _dayTwoStormElapsed += 0.05;
          if (_dayTwoStormFlashTicks > 0) _dayTwoStormFlashTicks--;
          if (_dayTwoStormElapsed >= 2.5) {
            _dayTwoStormElapsed = 0;
            _dayTwoStormFlashTicks = 4;
          }
        }
        if (widget.currentDay == 2 &&
            !_dayTwoSuperLightningWarningShown &&
            _secondsLeft <= 10) {
          _dayTwoSuperLightningWarningShown = true;
          _showMessage(
            'วิทยุฉุกเฉิน: อีก 10 วินาที สายฟ้าลูกใหญ่จะถล่ม รีบซ่อมบ้านให้เสร็จ!',
            duration: const Duration(seconds: 10),
          );
        }
        if (_secondsLeft <= 0) {
          if (widget.currentDay == 2) {
            _resolveDayTwoSuperLightning();
          } else {
            _startNight();
          }
        }
      } else {
        _updateNight();
      }
    });
  }

  void _movePlayer(Offset movement, double speedScale) {
    final speed = 5.0 * speedScale;
    final delta = movement * speed;

    _tryMoveTo(Offset(_playerPosition.dx + delta.dx, _playerPosition.dy));
    _tryMoveTo(Offset(_playerPosition.dx, _playerPosition.dy + delta.dy));

    if ((_playerPosition - _tablePosition).distance > _interactionRadius) {
      _isSheltering = false;
    }

    if (_playerPosition.dx > _playerRadius + 10 &&
        _playerPosition.dx < _mapWidth - _playerRadius - 10 &&
        _playerPosition.dy > _playerRadius + 10 &&
        _playerPosition.dy < _mapHeight - _playerRadius - 10) {
      _boundaryWarningShown = false;
    }
  }

  void _updateHouseCamera() {
    final transitionDoorway = _isInsideHouse
        ? _interiorArtRect(_interiorDoorwayArtRect)
        : _doorway;
    final doorwayTransitionZone = transitionDoorway.inflate(_playerRadius);
    if (_houseCameraCooldownTicks > 0) {
      _doorwayEntryTicks = 0;
    } else if (_doorwayTransitionLocked) {
      if (!doorwayTransitionZone.contains(_playerPosition)) {
        _doorwayTransitionLocked = false;
      }
      _doorwayEntryTicks = 0;
    } else if (_isInsideHouse) {
      final exitBounds = _house.inflate(_houseExitHysteresis);
      final crossedDoorway =
          doorwayTransitionZone.contains(_playerPosition) &&
          _playerPosition.dy > _house.bottom;
      if (crossedDoorway || !exitBounds.contains(_playerPosition)) {
        _transitionHouse(entering: false);
      }
    } else if (_doorway.contains(_playerPosition)) {
      _doorwayEntryTicks++;
      if (_doorwayEntryTicks >= 2) {
        _transitionHouse(entering: true);
      }
    } else {
      _doorwayEntryTicks = 0;
    }

    final targetCenter = _isHiding ? _tablePosition : _playerPosition;
    final targetZoom = _isInsideHouse ? _houseCameraZoom : _outsideCameraZoom;
    _cameraCenter = Offset(
      _lerp(_cameraCenter.dx, targetCenter.dx, _cameraTransition),
      _lerp(_cameraCenter.dy, targetCenter.dy, _cameraTransition),
    );
    _cameraZoom = _lerp(
      _cameraZoom,
      targetZoom,
      _cameraTransition,
    ).clamp(_outsideCameraZoom, _houseCameraZoom);

    final targetDarkness = _isInsideHouse && _cameraZoom >= 1.18
        ? _outsideDarknessOpacity
        : 0.0;
    _outsideDarkness = _lerp(
      _outsideDarkness,
      targetDarkness,
      _darknessTransition,
    );
    if (_outsideDarkness < 0.005) _outsideDarkness = 0;
  }

  void _transitionHouse({required bool entering}) {
    _isInsideHouse = entering;
    _playerPosition = Offset(
      entering
          ? _interiorArtRect(_interiorDoorwayArtRect).center.dx
          : _doorway.center.dx,
      entering
          ? _house.bottom - _playerRadius
          : _doorway.bottom + _playerRadius + 2,
    );
    _cameraCenter = _playerPosition;
    _houseCameraCooldownTicks = _houseTransitionCooldownDurationTicks;
    _doorwayEntryTicks = 0;
    _doorwayTransitionLocked = true;
  }

  double _lerp(double from, double to, double amount) {
    return from + (to - from) * amount;
  }

  Offset get _keyboardDirection {
    final left =
        _pressedMovementKeys.contains(LogicalKeyboardKey.arrowLeft) ||
        _pressedMovementKeys.contains(LogicalKeyboardKey.keyA);
    final right =
        _pressedMovementKeys.contains(LogicalKeyboardKey.arrowRight) ||
        _pressedMovementKeys.contains(LogicalKeyboardKey.keyD);
    final up =
        _pressedMovementKeys.contains(LogicalKeyboardKey.arrowUp) ||
        _pressedMovementKeys.contains(LogicalKeyboardKey.keyW);
    final down =
        _pressedMovementKeys.contains(LogicalKeyboardKey.arrowDown) ||
        _pressedMovementKeys.contains(LogicalKeyboardKey.keyS);
    var direction = Offset(
      (right ? 1 : 0) - (left ? 1 : 0),
      (down ? 1 : 0) - (up ? 1 : 0),
    );
    if (direction.distance > 1) direction /= direction.distance;
    return direction;
  }

  Offset get _movementDirection {
    final direction = _joystick + _keyboardDirection;
    if (direction.distance > 1) return direction / direction.distance;
    return direction;
  }

  KeyEventResult _handleMovementKey(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    const movementKeys = [
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.keyW,
      LogicalKeyboardKey.keyA,
      LogicalKeyboardKey.keyS,
      LogicalKeyboardKey.keyD,
    ];
    if (!movementKeys.contains(key)) {
      return KeyEventResult.ignored;
    }
    if (_isHiding) {
      if (event is KeyUpEvent) _pressedMovementKeys.remove(key);
      return KeyEventResult.handled;
    }
    if (_phase != _Phase.day && _phase != _Phase.night) {
      if (event is KeyUpEvent) _pressedMovementKeys.remove(key);
      return KeyEventResult.ignored;
    }

    final previousDirection = _keyboardDirection;
    if (event is KeyUpEvent) {
      _pressedMovementKeys.remove(key);
    } else {
      _pressedMovementKeys.add(key);
    }
    if (_keyboardDirection != previousDirection) {
      setState(() {});
    }
    return KeyEventResult.handled;
  }

  void _handleMovementFocusChanged(bool hasFocus) {
    if (hasFocus || _pressedMovementKeys.isEmpty) return;
    _pressedMovementKeys.clear();
  }

  void _tryMoveTo(Offset next) {
    final minY = widget.currentDay == 7 ? _playerRadius : _playerRadius + 10;
    final bounded = Offset(
      next.dx.clamp(_playerRadius + 10, _mapWidth - _playerRadius - 10),
      next.dy.clamp(minY, _mapHeight - _playerRadius - 10),
    );
    if (bounded != next) {
      _showBoundaryWarning();
      return;
    }
    if (!_canPlayerOccupy(bounded)) return;
    _playerPosition = bounded;
  }

  bool _canPlayerOccupy(Offset position) {
    final playerRect = Rect.fromCircle(
      center: position,
      radius: _playerRadius - 2,
    );
    final bottomDoorway = _isInsideHouse
        ? _interiorArtRect(_interiorDoorwayArtRect)
        : _doorway;

    final wallRects = <Rect>[
      Rect.fromLTWH(_house.left - 10, _house.top - 10, _house.width, 20),
      Rect.fromLTWH(_house.left - 10, _house.top - 10, 20, _house.height + 20),
      Rect.fromLTWH(_house.right - 10, _house.top - 10, 20, _house.height + 20),
      Rect.fromLTWH(
        _house.left - 10,
        _house.bottom - 10,
        bottomDoorway.left - _house.left,
        20,
      ),
      Rect.fromLTWH(
        bottomDoorway.right,
        _house.bottom - 10,
        _house.right - bottomDoorway.right + 10,
        20,
      ),
    ];

    if (_isInsideHouse) {
      wallRects.addAll(_interiorWallArtHitboxes.map(_interiorArtRect));
    }

    for (final wall in wallRects) {
      if (wall.overlaps(playerRect)) {
        return false;
      }
    }
    for (final furniture in _furniture) {
      if (furniture.kind == _FurnitureKind.rug) continue;
      final hitbox = _houseDamageState == _HouseDamageState.damaged
          ? furniture.damagedHitbox
          : furniture.collisionHitbox;
      if (hitbox.inflate(2).overlaps(playerRect)) {
        return false;
      }
    }
    return true;
  }

  Rect _interiorArtRect(Rect artRect) => Rect.fromLTWH(
    _house.left + artRect.left / _interiorArtSize.width * _house.width,
    _house.top + artRect.top / _interiorArtSize.height * _house.height,
    artRect.width / _interiorArtSize.width * _house.width,
    artRect.height / _interiorArtSize.height * _house.height,
  );

  void _showBoundaryWarning() {
    if (_boundaryWarningShown) return;
    _boundaryWarningShown = true;
    _showMessage('พื้นที่นี้ห่างไกลเกินไป อันตรายเกินกว่าที่จะสำรวจ');
  }

  void _beginInteraction(_WorldObject object) {
    if (_isHiding) return;
    if (_phase != _Phase.day && _phase != _Phase.night) return;
    if (object.kind == _ObjectKind.table &&
        widget.currentDay == 1 &&
        _phase == _Phase.night &&
        !_tableReinforced) {
      _showMessage('ต้องซ่อมโต๊ะก่อน จึงจะแอบได้');
      return;
    }
    if (object.kind == _ObjectKind.radio) {
      _showMessage(switch (widget.currentDay) {
        1 => 'วิทยุแจ้งเตือนแผ่นดินไหวในคืนนี้',
        2 => 'วิทยุแจ้งเตือนพายุฟ้าผ่ารุนแรงในคืนนี้',
        3 => 'วิทยุแจ้งเตือนน้ำท่วมในคืนนี้',
        4 => 'วิทยุแจ้งเตือนไฟไหม้บ้านในคืนนี้',
        _ => 'วิทยุแจ้งเตือนแผ่นดินไหวและฟ้าผ่าพร้อมกัน',
      });
      return;
    }
    if (object.kind == _ObjectKind.radioClue &&
        (widget.currentDay != 6 || _phase != _Phase.day)) {
      return;
    }
    if (object.kind == _ObjectKind.wallRepair &&
        (widget.currentDay != 6 || _phase != _Phase.day)) {
      return;
    }
    if (object.kind == _ObjectKind.researchSwitch &&
        (widget.currentDay != 7 || _phase != _Phase.night)) {
      return;
    }
    if (object.kind == _ObjectKind.table &&
        widget.currentDay != 1 &&
        widget.currentDay != 5 &&
        widget.currentDay != 6) {
      return;
    }
    if (object.kind == _ObjectKind.repair &&
        (widget.currentDay != 2 && widget.currentDay != 5 ||
            _phase != _Phase.day)) {
      return;
    }
    if (object.kind == _ObjectKind.stoneWall &&
        (widget.currentDay != 3 || _phase != _Phase.day || _stoneWallBuilt)) {
      return;
    }
    if ((object.kind == _ObjectKind.fireBarrier ||
            object.kind == _ObjectKind.fireSeal) &&
        (widget.currentDay != 4 || _phase != _Phase.day)) {
      return;
    }
    final isDayFourWell =
        widget.currentDay == 4 &&
        object.kind == _ObjectKind.well &&
        (_phase == _Phase.day || _phase == _Phase.night);
    final isDayFourFire =
        widget.currentDay == 4 &&
        object.kind == _ObjectKind.fire &&
        _phase == _Phase.night;
    final isDaySixWell =
        widget.currentDay == 6 &&
        object.kind == _ObjectKind.well &&
        _phase == _Phase.night;
    final isDaySixFire =
        widget.currentDay == 6 &&
        object.kind == _ObjectKind.fire &&
        _phase == _Phase.night &&
        (object.id == 'fire-1' || object.id == 'fire-2');
    if ((object.kind == _ObjectKind.well || object.kind == _ObjectKind.fire) &&
        !isDayFourWell &&
        !isDayFourFire &&
        !isDaySixWell &&
        !isDaySixFire) {
      return;
    }
    if ((object.position - _playerPosition).distance > _interactionRadius) {
      _showMessage('เข้าใกล้วัตถุก่อน จึงจะโต้ตอบได้');
      return;
    }
    if (_phase == _Phase.day &&
        object.kind != _ObjectKind.table &&
        _collectedObjects.contains(object.id)) {
      _showMessage('เก็บทรัพยากรจากจุดนี้แล้ว');
      return;
    }
    final isDayFiveTable =
        widget.currentDay == 5 &&
        object.kind == _ObjectKind.table &&
        _phase == _Phase.night;
    final isDaySevenSwitch =
        widget.currentDay == 7 &&
        object.kind == _ObjectKind.researchSwitch &&
        _phase == _Phase.night;
    if (_phase == _Phase.night &&
        widget.currentDay != 1 &&
        !isDayFiveTable &&
        !isDaySevenSwitch &&
        !(isDayFourWell ||
            isDayFourFire &&
                (object.kind == _ObjectKind.well ||
                    object.kind == _ObjectKind.fire)) &&
        !(isDaySixWell || isDaySixFire)) {
      return;
    }

    setState(() {
      _activeObjectId = object.id;
      _interactionSeconds = 0;
      _interactionProgress = 0;
      _playerDirection = resolvePlayerMovement(
        object.position - _playerPosition,
        _playerDirection,
      ).direction;
    });
  }

  void _endInteraction(String objectId) {
    if (_activeObjectId != objectId) return;
    setState(() {
      _activeObjectId = null;
      _interactionSeconds = 0;
      _interactionProgress = 0;
    });
  }

  void _completeInteraction(String objectId) {
    final object = _objects.firstWhere((entry) => entry.id == objectId);

    if (object.kind == _ObjectKind.tree) {
      _collectedObjects.add(object.id);
      _wood++;
      _showMessage('เก็บไม้ได้ 1 ชิ้น');
      return;
    }
    if (object.kind == _ObjectKind.rock) {
      _collectedObjects.add(object.id);
      _stone++;
      _showMessage('เก็บหินได้ 1 ก้อน');
      return;
    }
    if (object.kind == _ObjectKind.repair) {
      if (_wood < _repairWoodCost) {
        _showMessage('ต้องใช้ไม้ $_repairWoodCost ชิ้นเพื่อซ่อมจุดที่บ้านพัง');
      } else {
        _wood -= _repairWoodCost;
        _collectedObjects.add(object.id);
        _houseDamageState = _HouseDamageState.intact;
        _showMessage('ซ่อมจุดที่บ้านพังสำเร็จ');
      }
      return;
    }
    if (object.kind == _ObjectKind.stoneWall) {
      if (_stone < 1) {
        _showMessage('ต้องใช้หิน 1 ก้อนต่อช่วงเพื่อสร้างกำแพง');
      } else {
        _stone--;
        _stoneWallStage++;
        _showMessage(
          _stoneWallBuilt
              ? 'สร้างกำแพงหินรอบบ้านสำเร็จ กลับเข้าไปหลบในบ้าน'
              : 'สร้างกำแพงหินแล้ว $_stoneWallStage/3 ช่วง',
        );
      }
      return;
    }
    if (object.kind == _ObjectKind.well) {
      if (_water >= 3) {
        _showMessage('ถังน้ำเต็มแล้ว ใช้ดับไฟ 3 จุด');
      } else {
        _water = 3;
        _waterFetchedToday = true;
        _showMessage('ตักน้ำเต็มถังแล้ว รีบกลับเข้าไปดับไฟ');
      }
      return;
    }
    if (object.kind == _ObjectKind.fire) {
      if (_water <= 0) {
        _showMessage('ต้องไปตักน้ำที่บ่อน้ำก่อน');
      } else {
        _water--;
        _collectedObjects.add(object.id);
        _showMessage(
          _extinguishedFireCount == (widget.currentDay == 6 ? 2 : 3)
              ? (widget.currentDay == 6
                    ? 'ดับไฟครบ 2 จุดแล้ว'
                    : 'ดับไฟครบ 3 จุดแล้ว')
              : 'ดับไฟสำเร็จ $_extinguishedFireCount/${widget.currentDay == 6 ? 2 : 3} จุด',
        );
      }
      return;
    }
    if (object.kind == _ObjectKind.fireBarrier) {
      if (_wood < _firePreparationMaterialCost) {
        _showMessage(
          'ต้องใช้ไม้ $_firePreparationMaterialCost ชิ้นสร้างไม้กั้นไฟ',
        );
      } else {
        _wood -= _firePreparationMaterialCost;
        _fireBarrierBuilt = true;
        _collectedObjects.add(object.id);
        _showMessage('สร้างไม้กั้นไฟสำเร็จ');
      }
      return;
    }
    if (object.kind == _ObjectKind.fireSeal) {
      if (_stone < _firePreparationMaterialCost) {
        _showMessage(
          'ต้องใช้หิน $_firePreparationMaterialCost ก้อนอุดรอยรั่วผนัง',
        );
      } else {
        _stone -= _firePreparationMaterialCost;
        _fireSealBuilt = true;
        _collectedObjects.add(object.id);
        _showMessage('อุดรอยรั่วผนังสำเร็จ');
      }
      return;
    }
    if (object.kind == _ObjectKind.researchSwitch) {
      _collectedObjects.add(object.id);
      _phase = _Phase.victory;
      _joystick = Offset.zero;
      _pressedMovementKeys.clear();
      _showMessage('หยุดเครื่องกำเนิดภัยพิบัติสำเร็จ!');
      return;
    }
    if (object.kind == _ObjectKind.radioClue) {
      _radioClueFound = true;
      _collectedObjects.add(object.id);
      _showMessage('พบเบาะแสศูนย์วิจัยลับ จากวิทยุระบุพิกัดทางเหนือ');
      return;
    }
    if (object.kind == _ObjectKind.wallRepair) {
      if (_stone < _wallRepairStoneCost) {
        _showMessage('ต้องใช้หิน $_wallRepairStoneCost ก้อนซ่อมกำแพงหิน');
      } else {
        _stone -= _wallRepairStoneCost;
        _wallRepairBuilt = true;
        _collectedObjects.add(object.id);
        _showMessage('ซ่อมกำแพงหินสำเร็จ');
      }
      return;
    }

    if (_phase == _Phase.day) {
      if (_tableReinforced) {
        _showMessage('โต๊ะอาหารเสริมความแข็งแรงแล้ว');
      } else if (_wood < _tableReinforcementWoodCost) {
        _showMessage(
          'ต้องใช้ไม้ $_tableReinforcementWoodCost ชิ้นเพื่อเสริมโต๊ะอาหาร',
        );
      } else {
        _wood -= _tableReinforcementWoodCost;
        _tableReinforced = true;
        _showMessage('สำเร็จ! โต๊ะกลายเป็นจุดหลบภัยเสริมความแข็งแรง');
      }
    } else {
      _enterHiding();
    }
  }

  void _enterHiding() {
    if (widget.currentDay == 1 && !_tableReinforced) {
      _showMessage('ต้องซ่อมโต๊ะก่อน จึงจะแอบได้');
      return;
    }
    _hidingReturnPosition = _playerPosition;
    _isHiding = true;
    _isSheltering = true;
    _hidingToggleCooldownTicks = _hidingToggleCooldownDurationTicks;
    _joystick = Offset.zero;
    _sceneDragStart = null;
    _pressedMovementKeys.clear();
    _activeObjectId = null;
    _activePointerId = null;
    _interactionProgress = 0;
    _interactionSeconds = 0;
    _isMoving = false;
    _spriteElapsed = 0;
  }

  void _exitHiding() {
    final returnPosition = _hidingReturnPosition;
    if (!_isHiding || _hidingToggleCooldownTicks > 0) return;
    if (returnPosition == null) {
      throw StateError('A hiding player must have a saved return position.');
    }

    setState(() {
      _playerPosition = returnPosition;
      _cameraCenter = returnPosition;
      _hidingReturnPosition = null;
      _isHiding = false;
      _hidingToggleCooldownTicks = _hidingToggleCooldownDurationTicks;
      _joystick = Offset.zero;
      _sceneDragStart = null;
      _pressedMovementKeys.clear();
      _isMoving = false;
      _spriteElapsed = 0;
    });
  }

  void _resolveDayTwoSuperLightning() {
    if (_houseDamageState == _HouseDamageState.intact) {
      _dayTwoSuperLightningSurvived = true;
      _startNight();
      return;
    }

    _dayTwoSuperLightningKilled = true;
    _hp = 0;
    _dayTwoSuperLightningStrikeTicks = _dayTwoSuperLightningStrikeDurationTicks;
    _dayTwoStormFlashTicks = 0;
    _activeObjectId = null;
    _activePointerId = null;
    _interactionProgress = 0;
    _interactionSeconds = 0;
    _isMoving = false;
    _joystick = Offset.zero;
    _sceneDragStart = null;
    _pressedMovementKeys.clear();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
  }

  void _startNight() {
    _phase = _Phase.night;
    _secondsLeft = _nightDuration;
    _earthquakeElapsed = 0;
    _dayOneTableDamageElapsed = 0;
    _lightningElapsed = 0;
    _dayTwoStormElapsed = 0;
    _dayTwoStormFlashTicks = 0;
    _isSheltering = false;
    _isHiding = false;
    _hidingReturnPosition = null;
    _hidingToggleCooldownTicks = 0;
    _debris.clear();
    _lightningZones.clear();
    _resetRainDrops();
    if (widget.currentDay == 1) {
      _showMessage('แผ่นดินไหวกำลังเริ่ม! รีบหลบใต้โต๊ะอาหาร');
    } else if (widget.currentDay == 2) {
      _spawnLightningZone();
      _showMessage(
        _dayTwoSuperLightningSurvived
            ? 'รอดจากสายฟ้าลูกใหญ่แล้ว! คืนนี้หลบวงเตือนฟ้าผ่า'
            : 'พายุฟ้าผ่ากำลังเริ่ม! หลบวงเตือนสีแดงบนพื้น',
      );
    } else if (widget.currentDay == 3) {
      _floodElapsed = 0;
      _floodDamageElapsed = 0;
      _floodProgress = 0;
      _showMessage('น้ำกำลังเอ่อเข้าจากขอบแผนที่! รีบหลบในบ้านหลังกำแพงหิน');
    } else if (widget.currentDay == 5) {
      _spawnLightningZone();
      _showMessage('แผ่นดินไหวและฟ้าผ่าพร้อมกัน! มุดใต้โต๊ะและหลบวงแดง');
    } else if (widget.currentDay == 6) {
      _floodElapsed = 0;
      _floodDamageElapsed = 0;
      _floodProgress = 0;
      _fireDamageElapsed = 0;
      _showMessage('น้ำท่วมและไฟลุกพร้อมกัน! ตักน้ำดับไฟ 2 จุดและหลบในบ้าน');
    } else if (widget.currentDay == 7) {
      _finalFireDamageElapsed = 0;
      _spawnLightningZone();
      _showMessage('บุกศูนย์วิจัย! หลบฟ้าผ่าและไฟ กดสวิตช์แดงค้าง 3 วินาที');
    } else {
      _fireDamageElapsed = 0;
      _fireElapsed = 0;
      _showMessage('ไฟลุกในบ้าน! ไปตักน้ำที่บ่อน้ำแล้วดับไฟ 3 จุด');
    }
  }

  void _updateNight() {
    _secondsLeft -= 0.05;
    if (_secondsLeft <= 0) {
      if (widget.currentDay == 1 && !_tableReinforced && !_isSheltering) {
        _takeDamage(_hp);
        if (_phase == _Phase.gameOver) return;
      }
      _finishDay();
      return;
    }
    if (widget.currentDay == 2) {
      _updateLightningNight();
      return;
    }
    if (widget.currentDay == 3) {
      _updateFloodNight();
      return;
    }
    if (widget.currentDay == 4) {
      _updateFireNight();
      return;
    }
    if (widget.currentDay == 5) {
      _updateCombinedNight();
      return;
    }
    if (widget.currentDay == 6) {
      _updateCombinedFloodFireNight();
      return;
    }
    if (widget.currentDay == 7) {
      _updateFinalNight();
      return;
    }
    if (widget.currentDay == 7) {
      _updateFinalNight();
      return;
    }

    if (widget.currentDay == 1 && !_tableReinforced && !_isSheltering) {
      _dayOneTableDamageElapsed += 0.05;
      if (_dayOneTableDamageElapsed >= _dayOneTableDamageInterval) {
        _dayOneTableDamageElapsed -= _dayOneTableDamageInterval;
        _takeDamage(1);
        if (_phase == _Phase.gameOver) return;
      }
    } else {
      _dayOneTableDamageElapsed = 0;
    }

    _shakeOffset = _isShaking
        ? Offset(
            (_random.nextDouble() - 0.5) * 8,
            (_random.nextDouble() - 0.5) * 8,
          )
        : Offset.zero;

    final wholeSeconds = (_nightDuration - _secondsLeft).floor();
    if (wholeSeconds != _earthquakeElapsed) {
      _earthquakeElapsed = wholeSeconds;
      if (_isShaking) {
        _spawnDebris();
        if (!_isSheltering && wholeSeconds % 2 == 0) {
          _takeDamage(12);
        }
      }
    }

    for (var index = _debris.length - 1; index >= 0; index--) {
      final item = _debris[index];
      final next = item.position.translate(0, item.speed);
      if ((next - _playerPosition).distance < 27) {
        if (!_isSheltering) {
          _takeDamage(18);
        }
        _debris.removeAt(index);
      } else if (next.dy > _playerPosition.dy + 300) {
        _debris.removeAt(index);
      } else {
        _debris[index] = _FallingDebris(
          position: next,
          speed: item.speed,
          spriteIndex: item.spriteIndex,
        );
      }
    }
    if (_hp <= 0) _phase = _Phase.gameOver;
  }

  void _updateCombinedNight() {
    _shakeOffset = _isShaking
        ? Offset(
            (_random.nextDouble() - 0.5) * 8,
            (_random.nextDouble() - 0.5) * 8,
          )
        : Offset.zero;

    final wholeSeconds = (_nightDuration - _secondsLeft).floor();
    if (wholeSeconds != _earthquakeElapsed) {
      _earthquakeElapsed = wholeSeconds;
      if (_isShaking) {
        _spawnDebris();
        if (!_isSheltering && wholeSeconds % 2 == 0) {
          _takeDamage(12);
        }
      }
    }

    for (var index = _debris.length - 1; index >= 0; index--) {
      final item = _debris[index];
      final next = item.position.translate(0, item.speed);
      if ((next - _playerPosition).distance < 27) {
        if (!_isSheltering) {
          _takeDamage(18);
        }
        _debris.removeAt(index);
      } else if (next.dy > _playerPosition.dy + 300) {
        _debris.removeAt(index);
      } else {
        _debris[index] = _FallingDebris(
          position: next,
          speed: item.speed,
          spriteIndex: item.spriteIndex,
        );
      }
    }

    _updateLightningNight();
  }

  void _updateCombinedFloodFireNight() {
    _floodElapsed += 0.05;
    _floodDamageElapsed += 0.05;
    _floodProgress = (_floodElapsed / _nightDuration).clamp(0, 1);
    _updateRainNight();
    if (_floodDamageElapsed >= _floodDamageInterval) {
      _floodDamageElapsed -= _floodDamageInterval;
      if (!_hasWallRepair || !_isInsideHouse) {
        _takeDamage(20);
      }
    }
    _fireDamageElapsed += 0.05;
    if (_fireDamageElapsed >= 2.5) {
      _fireDamageElapsed -= 2.5;
      if (_extinguishedFireCount < 2) {
        _takeDamage(10);
      }
    }
    if (_hp <= 0) _phase = _Phase.gameOver;
  }

  void _updateFinalNight() {
    _finalFireDamageElapsed += 0.05;
    _updateLightningNight();
    if (_finalFireDamageElapsed >= 2.5) {
      _finalFireDamageElapsed -= 2.5;
      for (final fireId in ['final-fire-1', 'final-fire-2', 'final-fire-3']) {
        final fire = _objects.firstWhere((object) => object.id == fireId);
        if ((fire.position - _playerPosition).distance <= 60) {
          _takeDamage(10);
          break;
        }
      }
    }
  }

  void _updateRainNight() {
    for (final drop in _rainDrops) {
      drop.phase += 0.055;
      if (!drop.hitChecked) {
        final renderedX = drop.x + sin(drop.phase) * drop.drift;
        final dropTop = Offset(renderedX * _mapWidth, drop.y * _mapHeight);
        final dropBottom = dropTop.translate(0, drop.length);
        final nearestPoint = _nearestPointOnSegment(
          dropTop,
          dropBottom,
          _playerPosition,
        );
        final hitRadius = _playerRadius + drop.length * 0.21;
        if ((nearestPoint - _playerPosition).distance <= hitRadius) {
          drop.hitChecked = true;
          _takeDamage(5);
        } else if (dropBottom.dy > _playerPosition.dy + 45) {
          drop.hitChecked = true;
        }
      }

      drop.y += drop.speed;
      if (drop.y > 1.12) {
        drop.y = -0.12;
        drop.hitChecked = false;
      }
    }
  }

  Offset _nearestPointOnSegment(Offset start, Offset end, Offset point) {
    final segment = end - start;
    final segmentLengthSquared = segment.distanceSquared;
    if (segmentLengthSquared == 0) return start;
    final projection =
        ((point - start).dx * segment.dx + (point - start).dy * segment.dy) /
        segmentLengthSquared;
    final clampedProjection = projection.clamp(0, 1).toDouble();
    return start + segment * clampedProjection;
  }

  void _resetRainDrops() {
    _rainDrops.clear();
    for (var index = 0; index < 28; index++) {
      final isTestDrop = index == 0;
      _rainDrops.add(
        _RainDrop(
          x: isTestDrop ? 0.579545 : _random.nextDouble(),
          y: isTestDrop ? 0.531428 : _random.nextDouble(),
          speed: isTestDrop ? 0.0005 : 0.006 + _random.nextDouble() * 0.008,
          length: 13 + _random.nextDouble() * 18,
          drift: isTestDrop ? 0 : 0.001 + _random.nextDouble() * 0.002,
          opacity: isTestDrop ? 1 : 0.48 + _random.nextDouble() * 0.52,
          phase: isTestDrop ? 0 : _random.nextDouble() * pi * 2,
        ),
      );
    }
  }

  void _updateLightningNight() {
    _lightningElapsed += 0.05;
    if (_lightningElapsed >= _lightningSpawnInterval) {
      _lightningElapsed -= _lightningSpawnInterval;
      _spawnLightningZone();
    }

    for (var index = _lightningZones.length - 1; index >= 0; index--) {
      final zone = _lightningZones[index];
      zone.ticksRemaining--;
      if (!zone.struck && zone.ticksRemaining <= 0) {
        zone.struck = true;
        zone.ticksRemaining = 12;
        if ((zone.position - _playerPosition).distance <= 58) {
          _takeDamage(35);
        }
      } else if (zone.struck && zone.ticksRemaining <= 0) {
        _lightningZones.removeAt(index);
      }
    }
    if (_hp <= 0) _phase = _Phase.gameOver;
  }

  void _updateFloodNight() {
    _floodElapsed += 0.05;
    _floodDamageElapsed += 0.05;
    _floodProgress = (_floodElapsed / _nightDuration).clamp(0, 1);
    _updateRainNight();
    if (_floodDamageElapsed >= _floodDamageInterval) {
      _floodDamageElapsed -= _floodDamageInterval;
      if (!_stoneWallBuilt || !_isInsideHouse) {
        _takeDamage(20);
      }
    }
    if (_hp <= 0) _phase = _Phase.gameOver;
  }

  void _updateFireNight() {
    _fireElapsed += 0.05;
    _fireDamageElapsed += 0.05;
    if (_fireDamageElapsed >= 2.5) {
      _fireDamageElapsed -= 2.5;
      if (_extinguishedFireCount < 3) {
        _takeDamage(_houseFirePrepared ? 5 : 10);
      }
    }
    if (_hp <= 0) _phase = _Phase.gameOver;
  }

  int get _extinguishedFireCount {
    return _objects
        .where(
          (object) =>
              object.kind == _ObjectKind.fire &&
              (widget.currentDay != 6 ||
                  object.id == 'fire-1' ||
                  object.id == 'fire-2') &&
              _collectedObjects.contains(object.id),
        )
        .length;
  }

  void _spawnLightningZone() {
    final angle = _random.nextDouble() * pi * 2;
    final distance = 25 + _random.nextDouble() * 115;
    final position = _playerPosition.translate(
      cos(angle) * distance,
      sin(angle) * distance,
    );
    _lightningZones.add(
      _LightningZone(
        position: Offset(
          position.dx.clamp(60, _mapWidth - 60).toDouble(),
          position.dy.clamp(60, _mapHeight - 60).toDouble(),
        ),
      ),
    );
  }

  void _spawnDebris() {
    final viewX = _playerPosition.dx + (_random.nextDouble() - 0.5) * 460;
    final viewY = _playerPosition.dy - 260;
    _debris.add(
      _FallingDebris(
        position: Offset(
          viewX.clamp(40, _mapWidth - 40),
          viewY.clamp(40, _mapHeight - 40),
        ),
        speed: 5 + _random.nextDouble() * 3,
        spriteIndex: _earthquakeElapsed % _fallingRockSpriteRects.length,
      ),
    );
  }

  void _takeDamage(int damage) {
    if (_isSheltering) return;
    _hp = max(0, _hp - damage);
    _damageFlashTicks = _damageFlashDurationTicks;
    _knockedDownTicks = 12;
    if (_hp == 0) _phase = _Phase.gameOver;
  }

  void _finishDay() {
    _phase = _Phase.summary;
    _secondsLeft = 0;
    if (widget.currentDay == 1) {
      _houseDamageState = _HouseDamageState.damaged;
    } else if (widget.currentDay == 4) {
      _houseDamageState = _HouseDamageState.damaged;
    }
    _isSheltering = false;
    _isHiding = false;
    _hidingReturnPosition = null;
    _hidingToggleCooldownTicks = 0;
    _joystick = Offset.zero;
    _pressedMovementKeys.clear();
  }

  void _skipCurrentDay() {
    if (_phase != _Phase.day && _phase != _Phase.night) return;
    setState(() {
      _activeObjectId = null;
      _activePointerId = null;
      _interactionProgress = 0;
      _interactionSeconds = 0;
      _isMoving = false;
      _shakeOffset = Offset.zero;
      _debris.clear();
      _lightningZones.clear();
      _finishDay();
    });
  }

  void _acknowledgeRadio() {
    setState(() {
      _phase = _Phase.day;
      _secondsLeft = _dayDurationFor(widget.currentDay);
    });
  }

  void _restartDay() {
    setState(() {
      _phase = _Phase.briefing;
      _playerPosition = const Offset(800, 750);
      _joystick = Offset.zero;
      _pressedMovementKeys.clear();
      _isMoving = false;
      _spriteElapsed = 0;
      _playerDirection = PlayerDirection8.down;
      _cameraCenter = const Offset(800, 750);
      _cameraZoom = _houseCameraZoom;
      _outsideDarkness = 0;
      _isInsideHouse = true;
      _houseCameraCooldownTicks = 0;
      _doorwayEntryTicks = 0;
      _doorwayTransitionLocked = false;
      _houseDamageState = widget.currentDay == 2
          ? _HouseDamageState.damaged
          : widget.currentDay == 5
          ? _HouseDamageState.damaged
          : _HouseDamageState.intact;
      _stoneWallStage = 0;
      _fireBarrierBuilt = false;
      _fireSealBuilt = false;
      _wallRepairBuilt = false;
      _radioClueFound = false;
      _waterFetchedToday = false;
      _floodElapsed = 0;
      _floodDamageElapsed = 0;
      _floodProgress = 0;
      _fireDamageElapsed = 0;
      _fireElapsed = 0;
      _floodElapsed = 0;
      _floodDamageElapsed = 0;
      _floodProgress = 0;
      _secondsLeft = _dayDurationFor(widget.currentDay);
      _interactionProgress = 0;
      _interactionSeconds = 0;
      _activeObjectId = null;
      _activePointerId = null;
      _wood = widget.initialWood;
      _stone = widget.initialStone;
      _water = 0;
      _hp = 100;
      _earthquakeElapsed = 0;
      _damageFlashTicks = 0;
      _dayOneTableDamageElapsed = 0;
      _lightningElapsed = 0;
      _knockedDownTicks = 0;
      _isSheltering = false;
      _isHiding = false;
      _hidingReturnPosition = null;
      _hidingToggleCooldownTicks = 0;
      _dayTwoSuperLightningWarningShown = false;
      _dayTwoSuperLightningSurvived = false;
      _dayTwoSuperLightningKilled = false;
      _dayTwoSuperLightningStrikeTicks = 0;
      _dayTwoStormElapsed = 0;
      _dayTwoStormFlashTicks = 0;
      _tableReinforced = false;
      _boundaryWarningShown = false;
      _shakeOffset = Offset.zero;
      _collectedObjects.clear();
      _debris.clear();
      _lightningZones.clear();
      _resetRainDrops();
    });
  }

  void _showMessage(
    String message, {
    Duration duration = const Duration(seconds: 2),
  }) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), duration: duration));
  }

  @override
  Widget build(BuildContext context) {
    final isDayOneBriefing =
        widget.currentDay == 1 && _phase == _Phase.briefing;
    final isDayOneBleeding =
        widget.currentDay == 1 &&
        _phase == _Phase.night &&
        !_tableReinforced &&
        !_isSheltering &&
        _hp > 0;
    final damageFlashOpacity = _damageFlashTicks / _damageFlashDurationTicks;
    final damageVignetteOpacity = isDayOneBleeding
        ? max(0.82, damageFlashOpacity).toDouble()
        : damageFlashOpacity;

    return Scaffold(
      backgroundColor: const Color(0xFF18252A),
      body: Stack(
        children: [
          if (isDayOneBriefing) ...[
            Positioned.fill(
              child: IgnorePointer(
                child: Image.asset(
                  _backgroundImageAssetPath,
                  key: const Key('day1-background-image'),
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.none,
                  errorBuilder: (context, error, stackTrace) {
                    debugPrint(
                      'Failed to load $_backgroundImageAssetPath: $error',
                    );
                    return const ColoredBox(color: Color(0xFF6EAA62));
                  },
                ),
              ),
            ),
            const Positioned.fill(
              child: IgnorePointer(child: ColoredBox(color: Color(0x26081218))),
            ),
          ],
          SafeArea(
            child: Column(
              children: [
                if (!isDayOneBriefing) _buildStatusBar(),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      return Focus(
                        focusNode: _movementFocusNode,
                        autofocus: true,
                        onKeyEvent: _handleMovementKey,
                        onFocusChange: _handleMovementFocusChanged,
                        child: Listener(
                          onPointerDown: (_) =>
                              _movementFocusNode.requestFocus(),
                          child: Stack(
                            key: const Key('day1-topdown-scene'),
                            clipBehavior: Clip.hardEdge,
                            children: [
                              Positioned.fill(
                                child: _movementMode == _MovementMode.sceneDrag
                                    ? Listener(
                                        key: const Key('day1-virtual-joystick'),
                                        onPointerDown: (event) {
                                          if (_isHiding ||
                                              _phase != _Phase.day &&
                                                  _phase != _Phase.night) {
                                            return;
                                          }
                                          setState(() {
                                            _sceneDragStart =
                                                event.localPosition;
                                            _updateSceneDrag(
                                              event.localPosition,
                                            );
                                          });
                                        },
                                        onPointerMove: (event) {
                                          if (!_isHiding &&
                                              _sceneDragStart != null &&
                                              (_phase == _Phase.day ||
                                                  _phase == _Phase.night)) {
                                            setState(
                                              () => _updateSceneDrag(
                                                event.localPosition,
                                              ),
                                            );
                                          }
                                        },
                                        onPointerUp: (_) => setState(() {
                                          _sceneDragStart = null;
                                          _joystick = Offset.zero;
                                        }),
                                        onPointerCancel: (_) => setState(() {
                                          _sceneDragStart = null;
                                          _joystick = Offset.zero;
                                        }),
                                        child: _buildCameraMap(
                                          constraints.biggest,
                                        ),
                                      )
                                    : _buildCameraMap(constraints.biggest),
                              ),
                              Positioned(
                                left: 0,
                                top: 0,
                                child: Semantics(
                                  label: _isInsideHouse
                                      ? 'camera-inside-house-day-${widget.currentDay}'
                                      : 'camera-outside-house-day-${widget.currentDay}',
                                  child: SizedBox(
                                    key: Key(
                                      _isInsideHouse
                                          ? 'day${widget.currentDay}-camera-inside-house'
                                          : 'day${widget.currentDay}-camera-outside-house',
                                    ),
                                    width: 1,
                                    height: 1,
                                  ),
                                ),
                              ),
                              if (_phase == _Phase.night)
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: ColoredBox(
                                      color: const Color(0x88081225),
                                    ),
                                  ),
                                ),
                              if (_phase == _Phase.night &&
                                  widget.currentDay == 2 &&
                                  _lightningZones.any((zone) => zone.struck))
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: ColoredBox(
                                      key: const Key('day2-lightning-flash'),
                                      color: const Color(0x33D6F4FF),
                                    ),
                                  ),
                                ),
                              if (_phase == _Phase.day &&
                                  widget.currentDay == 2 &&
                                  _dayTwoSuperLightningWarningShown)
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: Stack(
                                      children: [
                                        const ColoredBox(
                                          color: Color(0x1A101E34),
                                        ),
                                        if (_dayTwoStormFlashTicks > 0)
                                          ColoredBox(
                                            key: const Key('day2-storm-flash'),
                                            color: Color.fromARGB(
                                              45 * _dayTwoStormFlashTicks ~/ 4,
                                              219,
                                              237,
                                              255,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              if (_hp > 0 &&
                                  (_phase == _Phase.day ||
                                      _phase == _Phase.night) &&
                                  damageVignetteOpacity > 0)
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: CustomPaint(
                                      key: const Key('day1-damage-vignette'),
                                      painter: _DamageVignettePainter(
                                        opacity: damageVignetteOpacity,
                                      ),
                                    ),
                                  ),
                                ),
                              if (!_isHiding &&
                                  (_phase == _Phase.day ||
                                      _phase == _Phase.night))
                                _movementMode == _MovementMode.circularJoystick
                                    ? _buildCircularJoystick()
                                    : Positioned(
                                        left: 14,
                                        right: 14,
                                        bottom: 14,
                                        child: IgnorePointer(
                                          child: Align(
                                            alignment: Alignment.bottomLeft,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 12,
                                                    vertical: 8,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: const Color(0xCC142326),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: const Text(
                                                'กดและลากเมาส์ในฉากเพื่อเดิน',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                              if (!_isHiding && _phase == _Phase.night)
                                Positioned(
                                  top: 12,
                                  left: 12,
                                  child: _nightStatus(),
                                ),
                              if (_phase == _Phase.briefing) _buildBriefing(),
                              if (_phase == _Phase.summary) _buildSummary(),
                              if (_phase == _Phase.gameOver) _buildGameOver(),
                              if (_phase == _Phase.victory) _buildVictory(),
                              if (_phase == _Phase.day ||
                                  _phase == _Phase.night ||
                                  _phase == _Phase.victory)
                                Positioned(
                                  top: 12,
                                  right: 12,
                                  child: IgnorePointer(
                                    child: _buildDailyQuestCard(
                                      width: min(
                                        220.0,
                                        constraints.maxWidth - 24,
                                      ),
                                    ),
                                  ),
                                ),
                              if (_isHiding)
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: Center(
                                      child: Container(
                                        key: const Key('day1-hiding-message'),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xCC142326),
                                          borderRadius: BorderRadius.circular(
                                            9,
                                          ),
                                          border: Border.all(
                                            color: const Color(0x667F918A),
                                          ),
                                        ),
                                        child: const Text(
                                          'หลบใต้โต๊ะแล้ว',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          if (_dayTwoSuperLightningStrikeTicks > 0)
            Positioned.fill(
              child: AbsorbPointer(
                child: Stack(
                  children: [
                    ColoredBox(
                      color: Color.fromARGB(
                        72 *
                            _dayTwoSuperLightningStrikeTicks ~/
                            _dayTwoSuperLightningStrikeDurationTicks,
                        220,
                        237,
                        255,
                      ),
                    ),
                    Positioned.fill(
                      child: CustomPaint(
                        key: const Key('day2-super-lightning-strike'),
                        painter: _DayTwoSuperLightningPainter(
                          intensity:
                              _dayTwoSuperLightningStrikeTicks /
                              _dayTwoSuperLightningStrikeDurationTicks,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStatusBar() {
    final isWide = MediaQuery.sizeOf(context).width > 650;
    final phase = switch (_phase) {
      _Phase.briefing => 'เช้า',
      _Phase.day => 'กลางวัน',
      _Phase.night => 'กลางคืน',
      _Phase.summary => 'สรุปผล',
      _Phase.gameOver => 'จบเกม',
      _Phase.victory => 'ชัยชนะ',
    };

    return Container(
      key: const Key('day1-status-bar'),
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: isWide ? 14 : 8, vertical: 8),
      color: const Color(0xFF18252A),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 7,
        spacing: 8,
        children: [
          GestureDetector(
            key: Key('day${widget.currentDay}-secret-skip-trigger'),
            behavior: HitTestBehavior.opaque,
            onLongPress: () => setState(() => _secretSkipUnlocked = true),
            child: _statusChip(
              'DAY ${widget.currentDay}/7 · $phase',
              const Color(0xFF315D4A),
            ),
          ),
          _statusChip(
            'เวลา ${_secondsLeft.ceil().toString().padLeft(2, '0')} วิ',
            const Color(0xFF715039),
          ),
          _statusChip('🪵 $_wood   🪨 $_stone', const Color(0xFF354D59)),
          _statusChip('💧 $_water', const Color(0xFF315D67)),
          if (_secretSkipUnlocked &&
              (_phase == _Phase.day || _phase == _Phase.night))
            IconButton(
              key: Key('day${widget.currentDay}-secret-skip-button'),
              onPressed: _skipCurrentDay,
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints.tightFor(width: 34, height: 34),
              padding: EdgeInsets.zero,
              style: IconButton.styleFrom(
                backgroundColor: const Color(0xFF354047),
                foregroundColor: const Color(0xFFBBC5C2),
              ),
              icon: const Icon(Icons.skip_next_rounded, size: 19),
            ),
        ],
      ),
    );
  }

  Widget _buildDailyQuestCard({required double width}) {
    return Container(
      key: Key('day${widget.currentDay}-daily-quest'),
      width: width,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xE61A292D),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: const Color(0x665D7770)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'เควสวันนี้',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'วันที่ ${widget.currentDay}/7',
                style: const TextStyle(
                  color: Color(0xFFB7C7C0),
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          _dailyQuestProgressRow(
            'เตรียม',
            'preparation',
            _dailyPreparationProgress,
          ),
          const SizedBox(height: 4),
          _dailyQuestProgressRow('ภารกิจ', 'action', _dailyActionProgress),
        ],
      ),
    );
  }

  Widget _dailyQuestProgressRow(
    String title,
    String rowId,
    List<_DailyQuestProgress> progress,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 48,
          child: Text(
            '$title:',
            style: const TextStyle(
              color: Color(0xFFB7C7C0),
              fontSize: 10,
              height: 1.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(
          child: Wrap(
            spacing: 8,
            runSpacing: 2,
            children: [
              for (final item in progress) _dailyQuestProgressText(item, rowId),
            ],
          ),
        ),
      ],
    );
  }

  Widget _dailyQuestProgressText(_DailyQuestProgress progress, String rowId) {
    final isComplete =
        progress.target == 0 || progress.value >= progress.target;
    final current = progress.value > progress.target
        ? progress.target
        : progress.value;
    final text = progress.target == 0
        ? progress.label
        : '${progress.label} $current/${progress.target}';

    return Text(
      text,
      key: Key('day${widget.currentDay}-daily-quest-$rowId-${progress.id}'),
      style: TextStyle(
        color: isComplete ? const Color(0xFF9BAAA3) : const Color(0xFFF2F5EF),
        fontSize: 11,
        height: 1.35,
        decoration: isComplete
            ? TextDecoration.lineThrough
            : TextDecoration.none,
        decorationColor: const Color(0xFF9BAAA3),
      ),
    );
  }

  Widget _statusChip(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  Widget _buildCameraMap(Size viewport) {
    final cameraZoom = _cameraZoom.clamp(_outsideCameraZoom, _houseCameraZoom);
    var cameraWorldCenter = _cameraCenter;
    if (_isInsideHouse) {
      final visibleWidth = viewport.width / cameraZoom;
      final visibleHeight = viewport.height / cameraZoom;
      var cameraX = cameraWorldCenter.dx;
      var cameraY = cameraWorldCenter.dy;
      if (visibleWidth + 80 <= _house.width) {
        cameraX = cameraX
            .clamp(
              _house.left + visibleWidth / 2,
              _house.right - visibleWidth / 2,
            )
            .toDouble();
      }
      if (visibleHeight + 80 <= _house.height) {
        cameraY = cameraY
            .clamp(
              _house.top + visibleHeight / 2,
              _house.bottom - visibleHeight / 2,
            )
            .toDouble();
      }
      cameraWorldCenter = Offset(cameraX, cameraY);
    }

    final cameraLeft =
        viewport.width / 2 -
        cameraWorldCenter.dx * cameraZoom +
        _shakeOffset.dx;
    final cameraTop =
        viewport.height / 2 -
        cameraWorldCenter.dy * cameraZoom +
        _shakeOffset.dy;
    final scaledMapWidth = _mapWidth * cameraZoom;
    final scaledMapHeight = _mapHeight * cameraZoom;
    final horizontalLimit = viewport.width - scaledMapWidth;
    final verticalLimit = viewport.height - scaledMapHeight;
    final clampedLeft = horizontalLimit > 0
        ? horizontalLimit / 2
        : cameraLeft.clamp(horizontalLimit, 0).toDouble();
    final clampedTop = verticalLimit > 0
        ? verticalLimit / 2
        : cameraTop.clamp(verticalLimit, 0).toDouble();
    final isNight = _phase == _Phase.night;
    final playerPosition = _playerPosition;
    final nearbyToolObject = _nearbyToolObject;

    return ColoredBox(
      key: const Key('day1-camera-map-outer-darkness'),
      color: widget.currentDay == 1 && _phase == _Phase.briefing
          ? Colors.transparent
          : Colors.black,
      child: ClipRect(
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(
              left: clampedLeft,
              top: clampedTop,
              width: scaledMapWidth,
              height: scaledMapHeight,
              child: Transform.scale(
                alignment: Alignment.topLeft,
                scale: cameraZoom,
                child: SizedBox(
                  key: const Key('day1-camera-map'),
                  width: _mapWidth,
                  height: _mapHeight,
                  child: Stack(
                    children: [
                      if (_phase == _Phase.briefing &&
                          widget.currentDay != 1) ...[
                        Positioned.fill(
                          child: IgnorePointer(
                            child: Image.asset(
                              _backgroundImageAssetPath,
                              key: const Key('day1-background-image'),
                              fit: BoxFit.cover,
                              filterQuality: FilterQuality.none,
                              errorBuilder: (context, error, stackTrace) {
                                debugPrint(
                                  'Failed to load $_backgroundImageAssetPath: $error',
                                );
                                return const ColoredBox(
                                  color: Color(0xFF6EAA62),
                                );
                              },
                            ),
                          ),
                        ),
                        const Positioned.fill(
                          child: IgnorePointer(
                            child: ColoredBox(color: Color(0x26081218)),
                          ),
                        ),
                      ],
                      if (_phase != _Phase.briefing) ...[
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _GrassGroundPainter(
                              pattern: _grassPatternImage,
                              isExterior: !_isInsideHouse,
                            ),
                          ),
                        ),
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _MapPainter(
                              house: _house,
                              doorway: _doorway,
                              tablePosition: _tablePosition,
                              showExteriorHouse: !_isInsideHouse,
                              interiorSprite: _interiorBackgroundSprite,
                              grassPattern: _grassPatternImage,
                              stoneWallStage: _stoneWallStage,
                              northBoundaryOpen: widget.currentDay == 7,
                              floodProgress:
                                  _phase == _Phase.night &&
                                      (widget.currentDay == 3 ||
                                          widget.currentDay == 6)
                                  ? _floodProgress
                                  : 0,
                              floodElapsed:
                                  _phase == _Phase.night &&
                                      (widget.currentDay == 3 ||
                                          widget.currentDay == 6)
                                  ? _floodElapsed
                                  : 0,
                            ),
                            key:
                                _phase == _Phase.night &&
                                    (widget.currentDay == 3 ||
                                        widget.currentDay == 6)
                                ? const Key('day3-flood-water')
                                : null,
                          ),
                        ),
                        if (!_isInsideHouse && _grassSheetImage != null)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                key: const Key('day1-grass-sway-layer'),
                                painter: _GrassDecorationPainter(
                                  sheet: _grassSheetImage!,
                                  elapsed: _grassElapsed,
                                ),
                              ),
                            ),
                          ),
                        if (_isInsideHouse)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                key: const Key('day1-furniture-models'),
                                painter: _FurniturePainter(
                                  furniture: _furniture,
                                  state: _houseDamageState,
                                  bedsSprite: _bedsSprite,
                                  wardrobesSprite: _wardrobesSprite,
                                  house: _house,
                                  interiorSprite: _interiorFurnitureSprite,
                                ),
                              ),
                            ),
                          ),
                        if (!_isInsideHouse)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                key: const Key('day1-exterior-house-sprite'),
                                painter: _OutsideHouseSpritePainter(
                                  house: _house,
                                  sprite: _houseExteriorSprite,
                                  state: _houseDamageState,
                                ),
                              ),
                            ),
                          ),
                        if (_phase == _Phase.night && widget.currentDay == 3)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                key: const Key('day3-rain-overlay'),
                                painter: _RainPainter(drops: _rainDrops),
                              ),
                            ),
                          ),
                        if (_isInsideHouse)
                          for (final furniture in _furniture)
                            if (furniture.kind == _FurnitureKind.bed ||
                                furniture.kind == _FurnitureKind.wardrobe)
                              Positioned(
                                left:
                                    furniture.position.dx -
                                    furniture.size.width / 2,
                                top:
                                    furniture.position.dy -
                                    furniture.size.height / 2,
                                width: furniture.size.width,
                                height: furniture.size.height,
                                child: GestureDetector(
                                  key: Key('day1-furniture-${furniture.id}'),
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    final damaged =
                                        _houseDamageState ==
                                        _HouseDamageState.damaged;
                                    _showMessage(
                                      damaged
                                          ? '${furniture.kind == _FurnitureKind.bed ? "เตียง" : "ตู้เก็บของ"}พังชำรุด ไม่สามารถใช้งานได้'
                                          : furniture.kind == _FurnitureKind.bed
                                          ? 'เตียงนอนอยู่ในสภาพเรียบร้อย'
                                          : 'ตู้เก็บของพร้อมใช้งาน',
                                    );
                                  },
                                ),
                              ),
                        for (final object in _objects)
                          if (object.kind == _ObjectKind.repair
                              ? (widget.currentDay == 2 ||
                                        widget.currentDay == 5) &&
                                    !_isInsideHouse &&
                                    _phase == _Phase.day &&
                                    !_collectedObjects.contains(object.id)
                              : object.kind == _ObjectKind.stoneWall
                              ? widget.currentDay == 3 &&
                                    !_isInsideHouse &&
                                    _phase == _Phase.day &&
                                    !_stoneWallBuilt
                              : object.kind == _ObjectKind.well
                              ? widget.currentDay == 4 &&
                                    !_isInsideHouse &&
                                    (_phase == _Phase.day ||
                                        _phase == _Phase.night)
                              : object.kind == _ObjectKind.well
                              ? widget.currentDay == 6 &&
                                    !_isInsideHouse &&
                                    _phase == _Phase.night
                              : object.kind == _ObjectKind.fire
                              ? widget.currentDay == 4 &&
                                    _isInsideHouse &&
                                    _phase == _Phase.night
                              : object.kind == _ObjectKind.fire
                              ? widget.currentDay == 6 &&
                                    _isInsideHouse &&
                                    _phase == _Phase.night &&
                                    (object.id == 'fire-1' ||
                                        object.id == 'fire-2')
                              : object.kind == _ObjectKind.fireBarrier ||
                                    object.kind == _ObjectKind.fireSeal
                              ? widget.currentDay == 4 &&
                                    !_isInsideHouse &&
                                    _phase == _Phase.day &&
                                    !_collectedObjects.contains(object.id)
                              : object.kind == _ObjectKind.radioClue
                              ? widget.currentDay == 6 &&
                                    _isInsideHouse &&
                                    _phase == _Phase.day
                              : object.kind == _ObjectKind.wallRepair
                              ? widget.currentDay == 6 &&
                                    !_isInsideHouse &&
                                    _phase == _Phase.day &&
                                    !_wallRepairBuilt
                              : object.kind == _ObjectKind.researchSwitch
                              ? widget.currentDay == 7 && _phase == _Phase.night
                              : object.kind == _ObjectKind.finalFire
                              ? widget.currentDay == 7 &&
                                    !_isInsideHouse &&
                                    _phase == _Phase.night
                              : _isInsideHouse ||
                                    (object.kind != _ObjectKind.table &&
                                        object.kind != _ObjectKind.radio))
                            _buildWorldObject(object, isNight),
                        for (var index = 0; index < _debris.length; index++)
                          Positioned(
                            left: _debris[index].position.dx - 14,
                            top: _debris[index].position.dy - 14,
                            child: _DebrisToken(
                              spriteSheet: widget.currentDay == 1
                                  ? _fallingRockSpriteSheet
                                  : null,
                              spriteIndex: _debris[index].spriteIndex,
                            ),
                          ),
                        for (
                          var index = 0;
                          index < _lightningZones.length;
                          index++
                        ) ...[
                          if (_lightningZones[index].struck)
                            Positioned(
                              left: _lightningZones[index].position.dx - 70,
                              top: _lightningZones[index].position.dy - 360,
                              width: 140,
                              height: 360,
                              child: IgnorePointer(
                                child: CustomPaint(
                                  key: Key('day2-lightning-bolt-$index'),
                                  painter: _LightningBoltPainter(
                                    ticksRemaining:
                                        _lightningZones[index].ticksRemaining,
                                  ),
                                ),
                              ),
                            ),
                          Positioned(
                            left: _lightningZones[index].position.dx - 58,
                            top: _lightningZones[index].position.dy - 58,
                            child: IgnorePointer(
                              child: Container(
                                key: Key('day2-lightning-zone-$index'),
                                width: 116,
                                height: 116,
                                decoration: BoxDecoration(
                                  color: _lightningZones[index].struck
                                      ? const Color(0x99FFD54F)
                                      : const Color(0x66F44336),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: _lightningZones[index].struck
                                        ? const Color(0xFFFFF176)
                                        : const Color(0xFFFF5252),
                                    width: 4,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x66F44336),
                                      blurRadius: 16,
                                    ),
                                  ],
                                ),
                                child: Center(
                                  child: Text(
                                    _lightningZones[index].struck
                                        ? 'ฟ้าผ่า!'
                                        : '${(_lightningZones[index].ticksRemaining * 0.05).toStringAsFixed(1)} วิ',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w900,
                                      shadows: [
                                        Shadow(
                                          color: Colors.black,
                                          blurRadius: 5,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                        if (!_isHiding)
                          Positioned(
                            left: playerPosition.dx - 22,
                            top: playerPosition.dy - 22,
                            child: _PlayerToken(
                              key: const Key('day1-player'),
                              direction: _playerDirection,
                              motion: _isMoving
                                  ? PlayerMotionState.run
                                  : PlayerMotionState.idle,
                              elapsed: _spriteElapsed,
                              toolKind: _activeToolKind,
                              toolElapsed: _interactionSeconds,
                            ),
                          ),
                        if (nearbyToolObject != null)
                          Positioned(
                            left: nearbyToolObject.position.dx - 15,
                            top:
                                nearbyToolObject.position.dy -
                                (nearbyToolObject.kind == _ObjectKind.tree
                                    ? 96
                                    : 80),
                            child: IgnorePointer(
                              child: Container(
                                key: Key(
                                  'day1-tool-prompt-${nearbyToolObject.kind.name}',
                                ),
                                width: 30,
                                height: 30,
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: const Color(0xE61B2926),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white70,
                                    width: 1,
                                  ),
                                ),
                                child: _toolIcon(nearbyToolObject.kind),
                              ),
                            ),
                          ),
                        if (_isInsideHouse)
                          Positioned.fill(
                            key: const Key(
                              'day1-interior-wall-foreground-layer',
                            ),
                            child: IgnorePointer(
                              child: CustomPaint(
                                painter: _InteriorWallForegroundPainter(
                                  house: _house,
                                  sprite: _interiorBackgroundSprite,
                                ),
                              ),
                            ),
                          ),
                        Positioned.fill(
                          child: IgnorePointer(
                            child: CustomPaint(
                              key: const Key('day1-outside-house-darkness'),
                              painter: _OutsideHouseDimPainter(
                                house: _house,
                                opacity: _outsideDarkness,
                              ),
                            ),
                          ),
                        ),
                        if (_isHiding)
                          Positioned(
                            left: _tablePosition.dx - 50,
                            top: _tablePosition.dy - 50,
                            width: 100,
                            height: 100,
                            child: GestureDetector(
                              key: const Key('day1-exit-hiding-target'),
                              behavior: HitTestBehavior.opaque,
                              onTap: _exitHiding,
                              child: const SizedBox.expand(),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWorldObject(_WorldObject object, bool isNight) {
    final isCollected = _collectedObjects.contains(object.id);
    final isTable = object.kind == _ObjectKind.table;
    final isRepair = object.kind == _ObjectKind.repair;
    final isStoneWall = object.kind == _ObjectKind.stoneWall;
    final objectSize = object.kind == _ObjectKind.tree
        ? 136.0
        : object.kind == _ObjectKind.rock
        ? 112.0
        : object.kind == _ObjectKind.well ||
              object.kind == _ObjectKind.fire ||
              object.kind == _ObjectKind.researchSwitch ||
              object.kind == _ObjectKind.finalFire
        ? 144.0
        : 100.0;
    final isTiledInteriorObject = isTable || object.kind == _ObjectKind.radio;
    final canInteract = (isTable && widget.currentDay == 1) || !isCollected;
    final active = _activeObjectId == object.id;
    final showLabel =
        active ||
        isStoneWall ||
        (!isNight &&
            (object.position - _playerPosition).distance <= _interactionRadius);
    return Positioned(
      left: object.position.dx - objectSize / 2,
      top: object.position.dy - objectSize / 2,
      child: Listener(
        key: Key('day${widget.currentDay}-object-${object.id}'),
        behavior: HitTestBehavior.opaque,
        onPointerDown: canInteract
            ? (event) {
                if (_isHiding) {
                  if (isTable) _exitHiding();
                  return;
                }
                final allowDayFourNight =
                    widget.currentDay == 4 &&
                    isNight &&
                    (object.kind == _ObjectKind.well ||
                        object.kind == _ObjectKind.fire);
                final allowDaySevenNight =
                    widget.currentDay == 7 &&
                    isNight &&
                    object.kind == _ObjectKind.researchSwitch;
                if (_activePointerId != null ||
                    (isNight &&
                        !isTable &&
                        !allowDayFourNight &&
                        !allowDaySevenNight)) {
                  return;
                }
                _beginInteraction(object);
                if (_activeObjectId == object.id) {
                  _activePointerId = event.pointer;
                }
              }
            : null,
        onPointerUp: (event) {
          if (_activePointerId != event.pointer) return;
          _activePointerId = null;
          _endInteraction(object.id);
        },
        onPointerCancel: (event) {
          if (_activePointerId != event.pointer) return;
          _activePointerId = null;
          _endInteraction(object.id);
        },
        child: SizedBox(
          width: objectSize,
          height: objectSize,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (isTiledInteriorObject && showLabel)
                Positioned(
                  top: isTable ? null : 0,
                  bottom: isTable ? 0 : null,
                  child: Text(
                    _objectLabel(object, isCollected),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      height: 1.1,
                      fontWeight: FontWeight.w900,
                      shadows: [Shadow(color: Colors.black, blurRadius: 4)],
                    ),
                  ),
                )
              else if (!isTiledInteriorObject || isRepair)
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _objectShape(object, isCollected, isNight),
                    if (showLabel) ...[
                      const SizedBox(height: 2),
                      Text(
                        _objectLabel(object, isCollected),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          height: 1.1,
                          fontWeight: FontWeight.w900,
                          shadows: [Shadow(color: Colors.black, blurRadius: 4)],
                        ),
                      ),
                    ],
                  ],
                ),
              if (active)
                SizedBox(
                  width: 72,
                  height: 72,
                  child: CircularProgressIndicator(
                    key: const Key('day1-interaction-progress'),
                    value: _interactionProgress,
                    strokeWidth: 5,
                    backgroundColor: Colors.white38,
                    valueColor: const AlwaysStoppedAnimation(Color(0xFFFFD166)),
                  ),
                ),
              if (isTable && _tableReinforced)
                const Positioned(
                  right: 3,
                  top: 8,
                  child: Icon(
                    Icons.verified,
                    color: Color(0xFF9FE870),
                    size: 19,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _toolIconPath(_ObjectKind kind) => switch (kind) {
    _ObjectKind.tree => 'photo/sAxe.png',
    _ObjectKind.rock => 'photo/sPickAxe.png',
    _ObjectKind.table ||
    _ObjectKind.radio ||
    _ObjectKind.repair ||
    _ObjectKind.stoneWall ||
    _ObjectKind.well ||
    _ObjectKind.fire ||
    _ObjectKind.fireBarrier ||
    _ObjectKind.fireSeal ||
    _ObjectKind.radioClue ||
    _ObjectKind.wallRepair ||
    _ObjectKind.researchSwitch ||
    _ObjectKind.finalFire => throw StateError(
      'Tool prompts are only available for resource objects.',
    ),
  };

  Widget _toolIcon(_ObjectKind kind) {
    if (kind == _ObjectKind.tree) {
      return SizedBox(
        key: const Key('day1-tool-icon-axe'),
        width: 28,
        height: 28,
        child: ClipRect(
          child: Transform.translate(
            offset: const Offset(4, 0),
            child: Image.asset(
              _toolIconPath(kind),
              width: 56,
              height: 28,
              fit: BoxFit.fill,
              filterQuality: FilterQuality.none,
            ),
          ),
        ),
      );
    }

    return Image.asset(
      _toolIconPath(kind),
      fit: BoxFit.contain,
      filterQuality: FilterQuality.none,
    );
  }

  Widget _objectShape(_WorldObject object, bool collected, bool isNight) {
    if (object.kind == _ObjectKind.researchSwitch) {
      return SizedBox(
        key: const Key('day7-research-switch'),
        width: 82,
        height: 82,
        child: CustomPaint(
          painter: _ResearchSwitchPainter(
            elapsed: _spriteElapsed,
            activated: collected,
          ),
        ),
      );
    }

    if (object.kind == _ObjectKind.finalFire) {
      return SizedBox(
        key: Key('day7-fire-${object.id}'),
        width: 96,
        height: 96,
        child: CustomPaint(
          painter: _FirePainter(elapsed: _fireElapsed, collected: false),
        ),
      );
    }

    if (object.kind == _ObjectKind.well) {
      return SizedBox(
        key: Key('day4-well-${object.id}'),
        width: 116,
        height: 116,
        child: CustomPaint(painter: _WellPainter(isNight: isNight)),
      );
    }

    if (object.kind == _ObjectKind.fire) {
      return SizedBox(
        key: Key('day4-fire-${object.id}'),
        width: 96,
        height: 96,
        child: CustomPaint(
          painter: _FirePainter(elapsed: _fireElapsed, collected: collected),
        ),
      );
    }

    if (object.kind == _ObjectKind.tree) {
      final image = _treeSheetImage;
      if (image == null) {
        return SizedBox(
          key: Key('day1-tree-image-fallback-${object.id}'),
          width: 82,
          height: 112,
          child: Tooltip(
            message: _treeSheetError == null
                ? 'กำลังโหลดรูปต้นไม้'
                : 'โหลด $_treeAssetPath ไม่สำเร็จ: $_treeSheetError',
            child: const Icon(
              Icons.broken_image,
              color: Colors.white,
              size: 30,
            ),
          ),
        );
      }

      final rects = _treeSpriteRectsForImage(image);
      final index = _treeSpriteIndexByObjectId[object.id] ?? 0;
      final rect = rects[index];
      const displayHeight = 112.0;
      final displayWidth = displayHeight * rect.width / rect.height;
      return SizedBox(
        width: displayWidth,
        height: displayHeight,
        child: CustomPaint(
          key: Key('day1-tree-sprite-${object.id}'),
          painter: _SpriteCropPainter(
            image: image,
            sourceRect: rect,
            opacity: collected ? 0.62 : (isNight ? 0.78 : 1),
          ),
        ),
      );
    }

    if (object.kind == _ObjectKind.rock) {
      final image = _rockSheetImage;
      if (image == null) {
        return SizedBox(
          key: Key('day1-rock-image-fallback-${object.id}'),
          width: 88,
          height: 78,
          child: Tooltip(
            message: _rockSheetError == null
                ? 'กำลังโหลดรูปก้อนหิน'
                : 'โหลด $_rockAssetPath ไม่สำเร็จ: $_rockSheetError',
            child: const Icon(
              Icons.broken_image,
              color: Colors.white,
              size: 30,
            ),
          ),
        );
      }

      final rects = _rockSpriteRectsForImage(image);
      final index = _rockSpriteIndexByObjectId[object.id] ?? 0;
      return SizedBox(
        width: 88,
        height: 78,
        child: CustomPaint(
          key: Key('day1-rock-sprite-${object.id}'),
          painter: _SpriteCropPainter(
            image: image,
            sourceRect: rects[index],
            opacity: collected ? 0.62 : (isNight ? 0.78 : 1),
          ),
        ),
      );
    }

    final color = switch (object.kind) {
      _ObjectKind.tree =>
        collected ? const Color(0xFF53624A) : const Color(0xFF278448),
      _ObjectKind.rock =>
        collected ? const Color(0xFF646B6D) : const Color(0xFF929A9D),
      _ObjectKind.table =>
        _tableReinforced ? const Color(0xFF9B7139) : const Color(0xFF81552F),
      _ObjectKind.radio => const Color(0xFF4E6268),
      _ObjectKind.repair => const Color(0xFFCC553D),
      _ObjectKind.stoneWall => const Color(0xFF627F86),
      _ObjectKind.well => const Color(0xFF3A91A8),
      _ObjectKind.fire => const Color(0xFFE46A38),
      _ObjectKind.fireBarrier => const Color(0xFF8C5A35),
      _ObjectKind.fireSeal => const Color(0xFF748188),
      _ObjectKind.radioClue => const Color(0xFF4E6268),
      _ObjectKind.wallRepair => const Color(0xFF627F86),
      _ObjectKind.researchSwitch => const Color(0xFFE53935),
      _ObjectKind.finalFire => const Color(0xFFE46A38),
    };
    final icon = switch (object.kind) {
      _ObjectKind.tree => Icons.park,
      _ObjectKind.rock => Icons.landscape,
      _ObjectKind.table => Icons.table_restaurant,
      _ObjectKind.radio => Icons.radio,
      _ObjectKind.repair => Icons.handyman_rounded,
      _ObjectKind.stoneWall => Icons.shield_rounded,
      _ObjectKind.well => Icons.water_drop_rounded,
      _ObjectKind.fire => Icons.local_fire_department_rounded,
      _ObjectKind.fireBarrier => Icons.fence_rounded,
      _ObjectKind.fireSeal => Icons.construction_rounded,
      _ObjectKind.radioClue => Icons.radio,
      _ObjectKind.wallRepair => Icons.shield_rounded,
      _ObjectKind.researchSwitch => Icons.power_settings_new,
      _ObjectKind.finalFire => Icons.local_fire_department_rounded,
    };
    final enabled = !collected || object.kind == _ObjectKind.table;

    return Container(
      width: 46,
      height: 40,
      decoration: BoxDecoration(
        color: isNight ? Color.lerp(color, Colors.black, 0.28) : color,
        borderRadius: BorderRadius.circular(
          object.kind == _ObjectKind.tree ? 24 : 9,
        ),
        border: Border.all(
          color: enabled ? Colors.white70 : Colors.white24,
          width: 2,
        ),
        boxShadow: const [
          BoxShadow(color: Colors.black38, blurRadius: 4, offset: Offset(1, 3)),
        ],
      ),
      child: Icon(icon, color: Colors.white, size: 27),
    );
  }

  String _objectLabel(_WorldObject object, bool collected) {
    if (collected) {
      return object.kind == _ObjectKind.fire ? 'ดับแล้ว' : 'เก็บแล้ว';
    }
    return switch (object.kind) {
      _ObjectKind.tree => 'ต้นไม้ · แตะค้าง',
      _ObjectKind.rock => 'ก้อนหิน · แตะค้าง',
      _ObjectKind.table =>
        widget.currentDay != 1
            ? 'โต๊ะอาหาร'
            : _phase == _Phase.night
            ? 'โต๊ะ · แตะค้างเพื่อหลบ'
            : _tableReinforced
            ? 'จุดหลบภัยเสริมแรง'
            : 'โต๊ะอาหาร · แตะค้าง',
      _ObjectKind.radio => 'วิทยุ',
      _ObjectKind.repair => 'ซ่อมบ้าน · แตะค้าง',
      _ObjectKind.stoneWall => 'กำแพงหิน $_stoneWallStage/3 · แตะค้าง',
      _ObjectKind.well => 'บ่อน้ำ · แตะค้างตักน้ำ',
      _ObjectKind.fire => 'จุดไฟ · แตะค้างดับไฟ',
      _ObjectKind.fireBarrier => 'ไม้กั้นไฟ · แตะค้าง',
      _ObjectKind.fireSeal => 'อุดรอยรั่ว · แตะค้าง',
      _ObjectKind.radioClue => 'วิทยุ · แตะค้างรับเบาะแส',
      _ObjectKind.wallRepair => 'ซ่อมกำแพง · แตะค้าง',
      _ObjectKind.researchSwitch => 'สวิตช์ปิดเครื่อง · แตะค้าง 3 วิ',
      _ObjectKind.finalFire => 'ไฟนอกเขต · หลบ',
    };
  }

  void _updateSceneDrag(Offset currentPosition) {
    if (_sceneDragStart == null) return;
    final delta = currentPosition - _sceneDragStart!;
    if (delta.distance < 8) {
      _joystick = Offset.zero;
      return;
    }
    const maxDistance = 90.0;
    final limited = delta.distance > maxDistance
        ? delta / delta.distance * maxDistance
        : delta;
    _joystick = limited / maxDistance;
  }

  Widget _buildCircularJoystick() {
    return Positioned(
      left: 14,
      bottom: 14,
      child: Container(
        key: const Key('day1-virtual-joystick'),
        width: 152,
        height: 152,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Color(0xE018252A),
        ),
        child: VirtualJoystick(
          onDirectionChanged: (direction) {
            setState(() => _joystick = direction);
          },
        ),
      ),
    );
  }

  Widget _nightStatus() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color:
            _isShaking ||
                widget.currentDay == 2 ||
                widget.currentDay == 3 && !_stoneWallBuilt ||
                widget.currentDay == 4
            ? const Color(0xFF9A3834)
            : const Color(0xFF315D4A),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        widget.currentDay == 2
            ? 'พายุฟ้าผ่า · ${_secondsLeft.ceil()} วิ · หลบวงแดง'
            : widget.currentDay == 3
            ? 'น้ำท่วม · ${_secondsLeft.ceil()} วิ · '
                  '${_stoneWallBuilt ? (_isInsideHouse ? 'หลบในบ้าน' : 'เข้าบ้านด่วน') : 'ยังไม่มีกำแพง'}'
            : widget.currentDay == 4
            ? 'ไฟไหม้บ้าน · ${_secondsLeft.ceil()} วิ · '
                  'ดับไฟ $_extinguishedFireCount/3 · '
                  '${_houseFirePrepared ? 'เตรียมบ้านแล้ว' : 'ยังเตรียมบ้านไม่ครบ'}'
            : widget.currentDay == 5
            ? 'แผ่นดินไหว+ฟ้าผ่า · ${_secondsLeft.ceil()} วิ · '
                  'มุดใต้โต๊ะและหลบวงแดง'
            : widget.currentDay == 6
            ? 'น้ำท่วม+ไฟ · ${_secondsLeft.ceil()} วิ · '
                  'ตักน้ำดับไฟ 2 จุด'
            : widget.currentDay == 7
            ? 'บุกศูนย์วิจัย · ${_secondsLeft.ceil()} วิ · '
                  'กดสวิตช์แดง 3 วิ'
            : _isShaking
            ? 'แผ่นดินไหว! ${_secondsLeft.ceil()} วิ'
            : 'ช่วงพัก · ${_secondsLeft.ceil()} วิ'
                  '${_isSheltering ? ' · หลบอยู่' : ''}',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  Widget _movementOption({
    required Key key,
    required String title,
    required String subtitle,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Ink(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF315D4A) : const Color(0xFFE1E4DA),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? const Color(0xFFB9CB8A) : const Color(0xFFCDD3C5),
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 22,
              color: selected ? Colors.white : const Color(0xFF4D5F53),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: selected ? Colors.white : const Color(0xFF26392E),
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: selected
                          ? const Color(0xFFE8EDDE)
                          : const Color(0xFF718078),
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBriefing() {
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black54,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Material(
                color: const Color(0xFFF2F0E7),
                borderRadius: BorderRadius.circular(18),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.radio, color: Color(0xFF9B3E36)),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'ประกาศเตือนภัยวันที่ ${widget.currentDay}',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(switch (widget.currentDay) {
                        1 =>
                          'คืนนี้จะเกิดแผ่นดินไหว รีบเก็บไม้อย่างน้อย 3 ชิ้น '
                              'แล้วแตะค้างที่โต๊ะอาหารเพื่อเสริมความแข็งแรงก่อนมืด '
                              'ตอนกลางคืนให้แตะค้างที่โต๊ะเพื่อหลบภัย',
                        2 =>
                          'คืนนี้จะเกิดพายุฟ้าผ่า ใช้ช่วงกลางวันเก็บไม้ 3 ชิ้น '
                              'แล้วออกไปแตะค้างซ่อมจุดที่บ้านพัง '
                              'ตอนกลางคืนให้รีบหลบวงเตือนสีแดง',
                        3 =>
                          'คืนนี้จะเกิดน้ำท่วม พร้อมฝนตกหนัก เก็บหิน 3 ก้อน '
                              'และสร้างกำแพงหินทีละช่วงก่อนหมดวัน '
                              'จากนั้นอยู่ในบ้านหลังกำแพงจนรุ่งเช้า',
                        4 =>
                          'คืนนี้บ้านจะเกิดไฟไหม้ เก็บไม้ 3 ชิ้นและหิน 3 ก้อน '
                              'จากนั้นไปตักน้ำที่บ่อน้ำและรีบดับไฟ 3 จุดในบ้าน',
                        5 =>
                          'คืนนี้จะเกิดแผ่นดินไหวและฟ้าผ่าพร้อมกัน '
                              'เก็บไม้ 3 ชิ้นแล้วซ่อมผนังบ้านที่ไหม้ '
                              'กลางคืนให้มุดใต้โต๊ะและหลบวงเตือนฟ้าผ่า',
                        6 =>
                          'คืนนี้จะเกิดน้ำท่วมพร้อมไฟลุกในบ้าน '
                              'เก็บหิน 3 ก้อนซ่อมกำแพงและรับเบาะแสจากวิทยุ '
                              'แล้วตักน้ำดับไฟ 2 จุดในบ้าน',
                        _ =>
                          'เส้นทางทิศเหนือปลดล็อกแล้ว บุกเข้าศูนย์วิจัย '
                              'หลบฟ้าผ่าและไฟนอกเขต แล้วแตะค้างสวิตช์แดง 3 วินาที',
                      }, style: const TextStyle(height: 1.55)),
                      const SizedBox(height: 16),
                      _buildMissionGuide(),
                      const SizedBox(height: 16),
                      const Text(
                        'เลือกวิธีควบคุมการเดิน',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _movementOption(
                              key: const Key('day1-mode-click-drag'),
                              title: 'ลากในฉาก',
                              subtitle: 'กดและลากเมาส์',
                              icon: Icons.mouse_rounded,
                              selected:
                                  _movementMode == _MovementMode.sceneDrag,
                              onTap: () => setState(
                                () => _movementMode = _MovementMode.sceneDrag,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _movementOption(
                              key: const Key('day1-mode-circular-joystick'),
                              title: 'จอยสติ๊กกลม',
                              subtitle: 'ลาก 360°',
                              icon: Icons.control_camera_rounded,
                              selected:
                                  _movementMode ==
                                  _MovementMode.circularJoystick,
                              onTap: () => setState(
                                () => _movementMode =
                                    _MovementMode.circularJoystick,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          key: Key(
                            'day${widget.currentDay}-acknowledge-button',
                          ),
                          onPressed: _acknowledgeRadio,
                          child: const Text('รับทราบ'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMissionGuide() {
    final isDayOne = widget.currentDay == 1;
    final isDayTwo = widget.currentDay == 2;
    final isDayThree = widget.currentDay == 3;
    final isDayFour = widget.currentDay == 4;
    final isDayFive = widget.currentDay == 5;
    final isDaySix = widget.currentDay == 6;
    final isDaySeven = widget.currentDay == 7;
    return Container(
      key: Key('day${widget.currentDay}-mission-guide'),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFE5E9DE),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFC9D2C3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _missionGuideRow(
            icon: Icons.inventory_2_rounded,
            title: 'ของที่ต้องหา',
            description: isDayOne
                ? 'ไม้ 3 ชิ้นจากต้นไม้นอกบ้าน แตะค้างที่ต้นไม้ 2 วินาทีต่อต้น ได้ไม้ 1 ชิ้น'
                : isDayTwo
                ? 'ไม้ 3 ชิ้นจากต้นไม้นอกบ้าน แตะค้างที่ต้นไม้ 2 วินาทีต่อต้นเพื่อเก็บ'
                : isDayThree
                ? 'หิน 3 ก้อนจากก้อนหินนอกบ้าน แตะค้างที่หิน 2 วินาทีต่อลูก ได้หิน 1 ก้อน'
                : isDayFour
                ? 'ไม้ 3 ชิ้นและหิน 3 ก้อนสำรอง จากต้นไม้และก้อนหินนอกบ้าน '
                      'แล้วใช้ไม้ 3 ชิ้นทำไม้กั้นไฟ และหิน 3 ก้อนอุดรอยรั่ว'
                : isDayFive
                ? 'ไม้ 3 ชิ้นจากต้นไม้นอกบ้าน เพื่อซ่อมผนังบ้านที่ไหม้'
                : isDaySix
                ? 'หิน 3 ก้อนจากก้อนหินนอกบ้าน เพื่อซ่อมกำแพงหิน'
                : 'ไม่ต้องเก็บทรัพยากรเพิ่มเติม',
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 9),
            child: Divider(height: 1, color: Color(0xFFC9D2C3)),
          ),
          _missionGuideRow(
            icon: isDayOne
                ? Icons.table_restaurant_rounded
                : isDayTwo
                ? Icons.home_repair_service_rounded
                : isDayThree
                ? Icons.shield_rounded
                : isDayFour
                ? Icons.water_drop_rounded
                : isDayFive
                ? Icons.home_repair_service_rounded
                : isDaySix
                ? Icons.shield_rounded
                : Icons.power_settings_new,
            title: isDayOne
                ? 'เตรียมจุดหลบภัย'
                : isDayTwo
                ? 'ซ่อมบ้านตรงไหนและอย่างไร'
                : isDayThree
                ? 'สร้างกำแพงตรงไหนและอย่างไร'
                : isDayFour
                ? 'เตรียมน้ำดับไฟตรงไหน'
                : isDayFive
                ? 'ซ่อมผนังที่ไหม้ตรงไหน'
                : isDaySix
                ? 'ซ่อมกำแพงหินตรงไหน'
                : 'กดสวิตช์ปิดเครื่องตรงไหน',
            description: isDayOne
                ? 'กลับเข้าบ้าน แตะค้างที่โต๊ะอาหาร 2 วินาที ใช้ไม้ 3 ชิ้นเสริมโต๊ะ จุดหลบภัยอยู่ใต้โต๊ะ'
                : isDayTwo
                ? 'ออกทางประตูด้านใต้ แล้วเดินอ้อมไปด้านขวาของบ้าน '
                      'หาไอคอนประแจสีแดงที่ผนังด้านนอกและแตะค้าง 2 วินาที ใช้ไม้ 3 ชิ้น'
                : isDayThree
                ? 'ออกทางประตูด้านใต้ ไปยังสัญลักษณ์โล่ด้านนอกมุมตะวันออกเฉียงใต้ของบ้าน '
                      'แล้วแตะค้าง 2 วินาทีต่อครั้ง ใช้หิน 1 ก้อนต่อช่วง '
                      'สร้างกำแพง 3 ช่วงให้ครบก่อนหมดเวลา'
                : isDayFour
                ? 'ออกทางประตูด้านใต้ ไปยังบ่อน้ำด้านขวานอกบ้าน '
                      'แตะค้าง 2 วินาทีเพื่อตักน้ำเต็มถัง แล้วกลับเข้าไปในบ้าน'
                : isDayFive
                ? 'ออกทางประตูด้านใต้ ไปยังจุดซ่อมผนังด้านขวาของบ้าน '
                      'แตะค้าง 2 วินาที ใช้ไม้ 3 ชิ้นซ่อมผนังที่ไหม้'
                : isDaySix
                ? 'ออกทางประตูด้านใต้ ไปยังจุดซ่อมกำแพงด้านขวาของบ้าน '
                      'แตะค้าง 2 วินาที ใช้หิน 3 ก้อนซ่อมกำแพง'
                : 'ออกทางประตูด้านใต้แล้วไปทางทิศเหนือ '
                      'เข้าศูนย์วิจัยและหาสวิตช์ปิดเครื่องสีแดง',
          ),
          if (isDayThree) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 9),
              child: Divider(height: 1, color: Color(0xFFC9D2C3)),
            ),
            _missionGuideRow(
              icon: Icons.water_rounded,
              title: 'เอาตัวรอดตอนกลางคืน',
              description:
                  'กลับเข้าบ้านหลังสร้างกำแพง ยืนอยู่ภายในบ้านหลังกำแพง '
                  'จนหมดเวลา 25 วินาที อย่าออกไปยืนกลางน้ำ',
            ),
          ],
          if (isDayFour) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 9),
              child: Divider(height: 1, color: Color(0xFFC9D2C3)),
            ),
            _missionGuideRow(
              icon: Icons.local_fire_department_rounded,
              title: 'ดับไฟตอนกลางคืน',
              description: 'กลับเข้าไปในบ้าน แตะค้างที่จุดไฟ 3 จุด เพื่อใช้ถังน้ำดับไฟให้ครบ',
            ),
          ],
          if (isDayFive) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 9),
              child: Divider(height: 1, color: Color(0xFFC9D2C3)),
            ),
            _missionGuideRow(
              icon: Icons.warning_amber_rounded,
              title: 'เอาตัวรอดตอนกลางคืน',
              description:
                  'เมื่อแผ่นดินไหวเริ่มให้แตะค้างใต้โต๊ะเพื่อหลบ '
                  'พร้อมหลบวงเตือนฟ้าผ่าสีแดงบนพื้นจนหมดเวลา',
            ),
          ],
          if (isDaySix) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 9),
              child: Divider(height: 1, color: Color(0xFFC9D2C3)),
            ),
            _missionGuideRow(
              icon: Icons.radio,
              title: 'รับเบาะแสศูนย์วิจัย',
              description: 'กลับเข้าไปในบ้าน แตะค้างวิทยุเพื่อรับเบาะแสพิกัดศูนย์วิจัยลับ',
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 9),
              child: Divider(height: 1, color: Color(0xFFC9D2C3)),
            ),
            _missionGuideRow(
              icon: Icons.water_rounded,
              title: 'เอาตัวรอดตอนกลางคืน',
              description:
                  'ตักน้ำที่บ่อน้ำแล้วกลับเข้าไปในบ้าน ดับไฟ 2 จุด '
                  'และอยู่ในบ้านหลังกำแพงจนหมดเวลา',
            ),
          ],
          if (isDaySeven) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 9),
              child: Divider(height: 1, color: Color(0xFFC9D2C3)),
            ),
            _missionGuideRow(
              icon: Icons.power_settings_new,
              title: 'ปิดเครื่องกำเนิดภัยพิบัติ',
              description:
                  'หลบวงฟ้าผ่าและไฟนอกเขตบ้าน จากนั้นแตะค้างสวิตช์สีแดง '
                  'ภายในศูนย์วิจัยเป็นเวลา 3 วินาที',
            ),
          ],
          if (isDayFour) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 9),
              child: Divider(height: 1, color: Color(0xFFC9D2C3)),
            ),
            _missionGuideRow(
              icon: Icons.home_repair_service_rounded,
              title: 'เตรียมบ้านกันไฟ',
              description:
                  'หลังเก็บของครบ ให้แตะค้างที่ไม้กั้นไฟด้านขวาของบ้าน '
                  'ใช้ไม้ 3 ชิ้น และแตะค้างจุดอุดรอยรั่วใช้หิน 3 ก้อน '
                  'ถ้าเตรียมครบไฟกลางคืนจะลดดาเมจเหลือ 5 HP',
            ),
          ],
        ],
      ),
    );
  }

  Widget _missionGuideRow({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 19, color: const Color(0xFF315D4A)),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Color(0xFF26392E),
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                description,
                style: const TextStyle(
                  color: Color(0xFF47564C),
                  fontSize: 11,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSummary() {
    final isDayOne = widget.currentDay == 1;
    final isDayTwo = widget.currentDay == 2;
    final isDayThree = widget.currentDay == 3;
    final isDayFour = widget.currentDay == 4;
    final isDayFive = widget.currentDay == 5;
    final isDaySix = widget.currentDay == 6;
    return _resultOverlay(
      title: 'จบวันที่ ${widget.currentDay}',
      message: isDayOne
          ? 'HP คงเหลือ $_hp%\nไม้ $_wood ชิ้น · หิน $_stone ก้อน\n'
                'บ้านพังจากอาฟเตอร์ช็อก'
          : isDayTwo
          ? 'HP คงเหลือ $_hp%\nไม้ $_wood ชิ้น · หิน $_stone ก้อน\n'
                '${_houseDamageState == _HouseDamageState.intact ? 'ซ่อมบ้านสำเร็จ' : 'จุดที่บ้านยังไม่ได้ซ่อม'}'
          : isDayThree
          ? 'HP คงเหลือ $_hp%\nไม้ $_wood ชิ้น · หิน $_stone ก้อน\n'
                '${_stoneWallBuilt ? 'สร้างกำแพงหินกันน้ำสำเร็จ' : 'ยังไม่ได้สร้างกำแพงหิน'}'
          : isDayFour
          ? 'HP คงเหลือ $_hp%\nไม้ $_wood ชิ้น · หิน $_stone ก้อน · น้ำ $_water ถัง\n'
                'ดับไฟ $_extinguishedFireCount/3 จุด\n'
                '${_houseFirePrepared ? 'เตรียมบ้านกันไฟสำเร็จ' : 'ยังเตรียมบ้านกันไฟไม่ครบ'}\n'
                '${_houseDamageState == _HouseDamageState.damaged ? 'ผนังบ้านไหม้เสียหาย' : 'บ้านยังไม่เสียหาย'}'
          : isDayFive
          ? 'HP คงเหลือ $_hp%\nไม้ $_wood ชิ้น · หิน $_stone ก้อน\n'
                '${_houseDamageState == _HouseDamageState.intact ? 'ซ่อมผนังบ้านสำเร็จ' : 'ผนังบ้านยังไม่ได้ซ่อม'}'
          : isDaySix
          ? 'HP คงเหลือ $_hp%\nไม้ $_wood ชิ้น · หิน $_stone ก้อน\n'
                '${_wallRepairBuilt ? 'ซ่อมกำแพงหินสำเร็จ' : 'กำแพงหินยังไม่ได้ซ่อม'}\n'
                '${_radioClueFound ? 'รับเบาะแสศูนย์วิจัยแล้ว' : 'ยังไม่ได้รับเบาะแส'}'
          : 'HP คงเหลือ $_hp%\nไม้ $_wood ชิ้น · หิน $_stone ก้อน\n'
                'ด่านสุดท้ายศูนย์วิจัย',
      buttonKey: Key(
        isDayOne
            ? 'day1-enter-day-two-button'
            : isDayTwo
            ? 'day2-enter-day-three-button'
            : isDayThree
            ? 'day3-enter-day-four-button'
            : isDayFour
            ? 'day4-enter-day-five-button'
            : isDayFive
            ? 'day5-enter-day-six-button'
            : isDaySix
            ? 'day6-enter-day-seven-button'
            : 'day7-summary-button',
      ),
      buttonLabel: isDayOne
          ? 'เข้าสู่วันที่ 2'
          : isDayTwo
          ? 'เข้าสู่วันที่ 3'
          : isDayThree
          ? 'เข้าสู่วันที่ 4'
          : isDayFour
          ? 'เข้าสู่วันที่ 5'
          : isDayFive
          ? 'เข้าสู่วันที่ 6'
          : isDaySix
          ? 'เข้าสู่วันที่ 7'
          : 'กลับไปหน้าเริ่มต้น',
      onPressed: () {
        if (isDayOne) {
          widget.onEnterDayTwo?.call();
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(builder: (context) => const Day2Screen()),
          );
        } else if (isDayTwo) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(builder: (context) => const Day3Screen()),
          );
        } else if (isDayThree) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(builder: (context) => const Day4Screen()),
          );
        } else if (isDayFour) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(builder: (context) => const Day5Screen()),
          );
        } else if (isDayFive) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(builder: (context) => const Day6Screen()),
          );
        } else if (isDaySix) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(builder: (context) => const Day7Screen()),
          );
        } else {
          Navigator.of(context).maybePop();
        }
      },
    );
  }

  Widget _buildVictory() {
    return _resultOverlay(
      title: 'Victory',
      message:
          'หยุดเครื่องกำเนิดภัยพิบัติสำเร็จ\n'
          'พลังชีวิตคงเหลือ $_hp%\n'
          'ผู้เล่นปลดล็อกศูนย์วิจัยและหยุดภัยพิบัติได้',
      buttonKey: const Key('day7-victory-button'),
      buttonLabel: 'จบการผจญภัย',
      onPressed: () => Navigator.of(context).maybePop(),
    );
  }

  Widget _buildGameOver() {
    return _resultOverlay(
      title: 'Game Over',
      message: switch (widget.currentDay) {
        1 => 'พลังชีวิตหมดลงระหว่างแผ่นดินไหว',
        2 =>
          _dayTwoSuperLightningKilled
              ? 'สายฟ้าลูกใหญ่ถล่ม! ซ่อมบ้านไม่ทันก่อนหมดวัน'
              : 'พลังชีวิตหมดลงจากพายุฟ้าผ่า',
        3 => 'พลังชีวิตหมดลงจากน้ำท่วม เพราะไม่ได้อยู่ในบ้านหลังกำแพงหิน',
        4 => 'พลังชีวิตหมดลงจากไฟไหม้บ้าน เพราะดับไฟไม่ทัน',
        5 => 'พลังชีวิตหมดลงจากแผ่นดินไหวและฟ้าผ่า',
        _ => 'พลังชีวิตหมดลงจากน้ำท่วมและไฟลุก',
      },
      buttonKey: Key('day${widget.currentDay}-restart-button'),
      buttonLabel: 'เริ่มวันที่ ${widget.currentDay} ใหม่',
      onPressed: _restartDay,
    );
  }

  Widget _resultOverlay({
    required String title,
    required String message,
    required Key buttonKey,
    required String buttonLabel,
    required VoidCallback onPressed,
  }) {
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black87,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Material(
                color: const Color(0xFFF2F0E7),
                borderRadius: BorderRadius.circular(18),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(message, style: const TextStyle(height: 1.5)),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          key: buttonKey,
                          onPressed: onPressed,
                          child: Text(buttonLabel),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// แผนที่พื้นหญ้า บ้าน ประตู และขอบเขตสีดำ
class _GrassGroundPainter extends CustomPainter {
  const _GrassGroundPainter({required this.pattern, required this.isExterior});

  final ui.Image? pattern;
  final bool isExterior;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(const Color(0xFF6EAA62), BlendMode.src);

    final grassPattern = pattern;
    if (!isExterior || grassPattern == null) return;

    final matrix = Float64List.fromList([
      1,
      0,
      0,
      0,
      0,
      1,
      0,
      0,
      0,
      0,
      1,
      0,
      0,
      0,
      0,
      1,
    ]);
    final paint = Paint()
      ..shader = ui.ImageShader(
        grassPattern,
        ui.TileMode.repeated,
        ui.TileMode.repeated,
        matrix,
        filterQuality: FilterQuality.none,
      )
      ..color = const Color(0x4DFFFFFF)
      ..filterQuality = FilterQuality.none
      ..isAntiAlias = false;

    canvas.drawRect(Offset.zero & size, paint);
  }

  @override
  bool shouldRepaint(covariant _GrassGroundPainter oldDelegate) =>
      oldDelegate.pattern != pattern || oldDelegate.isExterior != isExterior;
}

class _GrassDecorationPainter extends CustomPainter {
  _GrassDecorationPainter({required this.sheet, required this.elapsed});

  final ui.Image sheet;
  final double elapsed;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..filterQuality = FilterQuality.none
      ..isAntiAlias = false;
    final phase = elapsed * 2 * pi / 4;
    final decorations = _SurvivalDayScreenState._grassDecorations;

    for (var index = 0; index < decorations.length; index++) {
      final decoration = decorations[index];
      final sway = sin(phase + index * 1.7);
      final angle = sway * 0.1;
      final anchor = Offset(
        decoration.position.dx,
        decoration.position.dy + decoration.size.height / 2,
      );
      final destination = Rect.fromLTWH(
        -decoration.size.width / 2,
        -decoration.size.height,
        decoration.size.width,
        decoration.size.height,
      );

      canvas
        ..save()
        ..translate(anchor.dx, anchor.dy)
        ..rotate(angle)
        ..drawImageRect(sheet, decoration.sourceRect, destination, paint)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(covariant _GrassDecorationPainter oldDelegate) =>
      oldDelegate.sheet != sheet || oldDelegate.elapsed != elapsed;
}

class _MapPainter extends CustomPainter {
  const _MapPainter({
    required this.house,
    required this.doorway,
    required this.tablePosition,
    required this.showExteriorHouse,
    required this.interiorSprite,
    required this.grassPattern,
    required this.stoneWallStage,
    required this.floodProgress,
    required this.floodElapsed,
    required this.northBoundaryOpen,
  });

  final Rect house;
  final Rect doorway;
  final Offset tablePosition;
  final bool showExteriorHouse;
  final ui.Image? interiorSprite;
  final ui.Image? grassPattern;
  final int stoneWallStage;
  final double floodProgress;
  final double floodElapsed;
  final bool northBoundaryOpen;

  @override
  void paint(Canvas canvas, Size size) {
    final pattern = grassPattern;
    if (showExteriorHouse && pattern == null) {
      final grassPaint = Paint()..color = const Color(0x3371CE6A);
      for (var y = 30.0; y < size.height; y += 86) {
        for (var x = 26.0 + (y % 2) * 18; x < size.width; x += 94) {
          canvas.drawCircle(Offset(x, y), 2.2, grassPaint);
        }
      }
    }

    if (floodProgress > 0) {
      _paintFloodEdges(canvas, size, floodProgress, floodElapsed);
    }

    if (showExteriorHouse && stoneWallStage > 0) {
      final wall = Paint()
        ..color = const Color(0xFF718A8E)
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.square;
      final outer = house.inflate(25);
      if (stoneWallStage >= 1) {
        canvas.drawLine(outer.topLeft, outer.topRight, wall);
      }

      if (northBoundaryOpen) {
        final research = Rect.fromCenter(
          center: const Offset(800, 175),
          width: 280,
          height: 190,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(research, const Radius.circular(18)),
          Paint()..color = const Color(0xFF455A63),
        );
        canvas.drawRect(
          Rect.fromLTWH(research.left + 24, research.top + 30, 232, 100),
          Paint()..color = const Color(0xFF6F8791),
        );
        canvas.drawCircle(
          research.center,
          26,
          Paint()..color = const Color(0xFF9FB9C2),
        );
        final signPaint = Paint()
          ..color = const Color(0xFFE6F1F4)
          ..strokeWidth = 6;
        canvas.drawLine(
          Offset(research.left + 68, research.bottom - 22),
          Offset(research.right - 68, research.bottom - 22),
          signPaint,
        );
      }
      if (stoneWallStage >= 2) {
        canvas
          ..drawLine(outer.topLeft, outer.bottomLeft, wall)
          ..drawLine(outer.topRight, outer.bottomRight, wall);
      }
      if (stoneWallStage >= 3) {
        canvas
          ..drawLine(outer.bottomLeft, Offset(doorway.left, outer.bottom), wall)
          ..drawLine(
            Offset(doorway.right, outer.bottom),
            outer.bottomRight,
            wall,
          );
      }
    }

    if (!showExteriorHouse) {
      final interior = interiorSprite;
      if (interior != null) {
        canvas.drawImageRect(
          interior,
          Rect.fromLTWH(
            0,
            0,
            interior.width.toDouble(),
            interior.height.toDouble(),
          ),
          house,
          Paint()
            ..filterQuality = FilterQuality.none
            ..isAntiAlias = false,
        );
      } else {
        canvas.drawRect(house, Paint()..color = const Color(0xFFD8C99D));
        canvas.drawRect(
          Rect.fromLTWH(
            house.left + 18,
            house.top + 18,
            house.width - 36,
            house.height - 36,
          ),
          Paint()..color = const Color(0xFFE5D9B6),
        );

        final wall = Paint()
          ..color = const Color(0xFF4A3A2D)
          ..strokeWidth = 20
          ..strokeCap = StrokeCap.square;
        canvas.drawLine(
          Offset(house.left, house.top),
          Offset(house.right, house.top),
          wall,
        );
        canvas.drawLine(
          Offset(house.left, house.top),
          Offset(house.left, house.bottom),
          wall,
        );
        canvas.drawLine(
          Offset(house.right, house.top),
          Offset(house.right, house.bottom),
          wall,
        );
        canvas.drawLine(
          Offset(house.left, house.bottom),
          Offset(doorway.left, house.bottom),
          wall,
        );
        canvas.drawLine(
          Offset(doorway.right, house.bottom),
          Offset(house.right, house.bottom),
          wall,
        );

        final rug = Paint()..color = const Color(0xFF88A978);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: tablePosition, width: 150, height: 110),
            const Radius.circular(12),
          ),
          rug,
        );
      }
    }

    final border = Paint()
      ..color = Colors.black
      ..style = PaintingStyle.stroke
      ..strokeWidth = 34;
    if (northBoundaryOpen) {
      canvas.drawLine(Offset(0, 0), Offset(size.width * 0.42, 0), border);
      canvas.drawLine(
        Offset(size.width * 0.58, 0),
        Offset(size.width, 0),
        border,
      );
      canvas.drawLine(Offset(0, 0), Offset(0, size.height), border);
      canvas.drawLine(
        Offset(size.width, 0),
        Offset(size.width, size.height),
        border,
      );
      canvas.drawLine(
        Offset(0, size.height),
        Offset(size.width, size.height),
        border,
      );
    } else {
      canvas.drawRect(Offset.zero & size, border);
    }
  }

  @override
  bool shouldRepaint(covariant _MapPainter oldDelegate) =>
      oldDelegate.showExteriorHouse != showExteriorHouse ||
      oldDelegate.interiorSprite != interiorSprite ||
      oldDelegate.grassPattern != grassPattern ||
      oldDelegate.stoneWallStage != stoneWallStage ||
      oldDelegate.floodProgress != floodProgress ||
      oldDelegate.floodElapsed != floodElapsed ||
      oldDelegate.northBoundaryOpen != northBoundaryOpen;
}

class _FurniturePainter extends CustomPainter {
  const _FurniturePainter({
    required this.furniture,
    required this.state,
    required this.bedsSprite,
    required this.wardrobesSprite,
    required this.house,
    required this.interiorSprite,
  });

  final List<_FurnitureModel> furniture;
  final _HouseDamageState state;
  final ui.Image? bedsSprite;
  final ui.Image? wardrobesSprite;
  final Rect house;
  final ui.Image? interiorSprite;

  @override
  void paint(Canvas canvas, Size size) {
    final interior = interiorSprite;
    if (interior != null) {
      canvas.drawImageRect(
        interior,
        Rect.fromLTWH(
          0,
          0,
          interior.width.toDouble(),
          interior.height.toDouble(),
        ),
        house,
        Paint()
          ..filterQuality = FilterQuality.none
          ..isAntiAlias = false,
      );
      if (state == _HouseDamageState.intact) return;
      _paintInteriorDamage(canvas);
      return;
    }

    for (final item in furniture) {
      final damaged = state == _HouseDamageState.damaged;
      final center = item.position;
      final rect = item.intactHitbox;

      switch (item.kind) {
        case _FurnitureKind.bed:
          if (!damaged && bedsSprite != null) {
            canvas.drawImageRect(
              bedsSprite!,
              _SurvivalDayScreenState._bedSpriteRect,
              rect,
              Paint()
                ..filterQuality = FilterQuality.none
                ..isAntiAlias = false,
            );
            break;
          }
          canvas.save();
          if (damaged) canvas.rotate(-0.10);
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, const Radius.circular(10)),
            Paint()
              ..color = damaged
                  ? const Color(0xFF9A765F)
                  : const Color(0xFFB8A48B),
          );
          canvas.drawRect(
            Rect.fromCenter(
              center: Offset(center.dx - rect.width * 0.08, center.dy),
              width: rect.width * 0.72,
              height: rect.height * 0.55,
            ),
            Paint()
              ..color = damaged
                  ? const Color(0xFF9A4D48)
                  : const Color(0xFFE8E1CF),
          );
          if (damaged) _drawCrack(canvas, center, rect.width * 0.28);
          canvas.restore();
          break;
        case _FurnitureKind.wardrobe:
          if (!damaged && wardrobesSprite != null) {
            canvas.drawImageRect(
              wardrobesSprite!,
              _SurvivalDayScreenState._wardrobeSpriteRect,
              rect,
              Paint()
                ..filterQuality = FilterQuality.none
                ..isAntiAlias = false,
            );
            break;
          }
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, const Radius.circular(6)),
            Paint()
              ..color = damaged
                  ? const Color(0xFF75513B)
                  : const Color(0xFF7D5A3A),
          );
          canvas.drawLine(
            Offset(center.dx, rect.top + 8),
            Offset(center.dx, rect.bottom - 8),
            Paint()
              ..color = damaged
                  ? const Color(0xFFBE8B65)
                  : const Color(0xFFC29A6B)
              ..strokeWidth = 2,
          );
          if (damaged) _drawCrack(canvas, center, rect.width * 0.34);
          break;
        case _FurnitureKind.radioStand:
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, const Radius.circular(7)),
            Paint()
              ..color = damaged
                  ? const Color(0xFF786149)
                  : const Color(0xFFA07952),
          );
          canvas.drawRect(
            Rect.fromCenter(
              center: Offset(center.dx, center.dy - 4),
              width: rect.width * 0.62,
              height: rect.height * 0.44,
            ),
            Paint()
              ..color = damaged
                  ? const Color(0xFF4A4642)
                  : const Color(0xFF4E6268),
          );
          break;
        case _FurnitureKind.rug:
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, const Radius.circular(12)),
            Paint()
              ..color = damaged
                  ? const Color(0xFF68805E)
                  : const Color(0xFF88A978),
          );
          if (damaged) {
            canvas.drawLine(
              Offset(rect.left + 18, rect.bottom - 20),
              Offset(rect.right - 18, rect.top + 18),
              Paint()
                ..color = const Color(0xFF4C6248)
                ..strokeWidth = 4,
            );
          }
          break;
        case _FurnitureKind.plant:
          canvas.drawCircle(
            center,
            rect.width * (damaged ? 0.18 : 0.24),
            Paint()
              ..color = damaged
                  ? const Color(0xFF76594A)
                  : const Color(0xFFB98556),
          );
          canvas.drawCircle(
            Offset(center.dx, center.dy - (damaged ? 8 : 14)),
            rect.width * (damaged ? 0.15 : 0.22),
            Paint()
              ..color = damaged
                  ? const Color(0xFF5E7A50)
                  : const Color(0xFF568B50),
          );
          break;
        case _FurnitureKind.lamp:
          canvas.drawRect(
            Rect.fromCenter(
              center: center,
              width: rect.width * 0.22,
              height: rect.height,
            ),
            Paint()
              ..color = damaged
                  ? const Color(0xFF665A50)
                  : const Color(0xFF806B55),
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset(center.dx, center.dy - rect.height * 0.32),
                width: rect.width,
                height: rect.height * 0.42,
              ),
              const Radius.circular(8),
            ),
            Paint()
              ..color = damaged
                  ? const Color(0xFF73706A)
                  : const Color(0xFFD9C58A),
          );
          break;
      }
    }
  }

  void _paintInteriorDamage(Canvas canvas) {
    const artBounds = Rect.fromLTWH(0, 0, 264, 184);
    canvas.save();
    canvas.translate(house.left, house.top);
    canvas.scale(
      house.width / _SurvivalDayScreenState._interiorArtSize.width,
      house.height / _SurvivalDayScreenState._interiorArtSize.height,
    );
    canvas.clipRect(artBounds);
    canvas.drawRect(artBounds, Paint()..color = const Color(0x183A3029));

    final crackPaint = Paint()
      ..color = const Color(0xFF53443A)
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.square
      ..isAntiAlias = false;
    _drawDamageCrack(canvas, const [
      Offset(13, 84),
      Offset(17, 88),
      Offset(15, 92),
      Offset(19, 96),
    ], crackPaint);
    _drawDamageCrack(canvas, const [
      Offset(165, 18),
      Offset(161, 22),
      Offset(164, 26),
      Offset(160, 30),
    ], crackPaint);
    _drawDamageCrack(canvas, const [
      Offset(252, 107),
      Offset(248, 111),
      Offset(251, 115),
    ], crackPaint);
    _drawDamageCrack(canvas, const [
      Offset(154, 151),
      Offset(158, 154),
      Offset(155, 158),
      Offset(159, 162),
    ], crackPaint);

    final debris = Paint()..color = const Color(0xFF786755);
    final debrisShade = Paint()..color = const Color(0xFF51473D);
    for (final point in const [
      Offset(44, 166),
      Offset(165, 168),
      Offset(250, 132),
    ]) {
      canvas.drawRect(Rect.fromLTWH(point.dx, point.dy, 3, 2), debris);
      canvas.drawRect(
        Rect.fromLTWH(point.dx + 3, point.dy + 1, 2, 1),
        debrisShade,
      );
    }
    canvas.restore();
  }

  void _drawCrack(Canvas canvas, Offset center, double radius) {
    final crack = Paint()
      ..color = const Color(0xFF4C2E28)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.square;
    canvas.drawLine(
      Offset(center.dx - radius * 0.5, center.dy - radius * 0.25),
      Offset(center.dx, center.dy),
      crack,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy),
      Offset(center.dx + radius * 0.55, center.dy + radius * 0.35),
      crack,
    );
  }

  @override
  bool shouldRepaint(covariant _FurniturePainter oldDelegate) {
    return oldDelegate.state != state ||
        oldDelegate.furniture != furniture ||
        oldDelegate.bedsSprite != bedsSprite ||
        oldDelegate.wardrobesSprite != wardrobesSprite ||
        oldDelegate.house != house ||
        oldDelegate.interiorSprite != interiorSprite;
  }
}

class _OutsideHouseSpritePainter extends CustomPainter {
  const _OutsideHouseSpritePainter({
    required this.house,
    required this.sprite,
    required this.state,
  });

  final Rect house;
  final ui.Image? sprite;
  final _HouseDamageState state;

  @override
  void paint(Canvas canvas, Size size) {
    if (sprite == null) return;

    final source = Rect.fromLTWH(
      0,
      0,
      sprite!.width.toDouble(),
      sprite!.height.toDouble(),
    );
    canvas.drawImageRect(
      sprite!,
      source,
      house,
      Paint()
        ..filterQuality = FilterQuality.none
        ..isAntiAlias = false,
    );
    if (state == _HouseDamageState.damaged) {
      _paintExteriorDamage(canvas, sprite!);
    }
  }

  void _paintExteriorDamage(Canvas canvas, ui.Image image) {
    final bounds = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    canvas.save();
    canvas.translate(house.left, house.top);
    canvas.scale(house.width / bounds.width, house.height / bounds.height);
    canvas.clipRect(bounds);
    canvas.drawRect(bounds, Paint()..color = const Color(0x14372A24));

    final crackPaint = Paint()
      ..color = const Color(0xFF493A34)
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.square
      ..isAntiAlias = false;
    _drawDamageCrack(canvas, const [
      Offset(30, 106),
      Offset(34, 110),
      Offset(32, 114),
      Offset(36, 118),
    ], crackPaint);
    _drawDamageCrack(canvas, const [
      Offset(73, 105),
      Offset(69, 109),
      Offset(72, 113),
      Offset(68, 117),
    ], crackPaint);
    _drawDamageCrack(canvas, const [
      Offset(119, 96),
      Offset(115, 100),
      Offset(118, 104),
      Offset(114, 108),
    ], crackPaint);

    final wornTile = Paint()..color = const Color(0xFF71382D);
    canvas.drawRect(const Rect.fromLTWH(85, 51, 4, 2), wornTile);
    canvas.drawRect(const Rect.fromLTWH(89, 53, 3, 2), wornTile);
    final rubble = Paint()..color = const Color(0xFF746451);
    canvas.drawRect(const Rect.fromLTWH(8, 121, 3, 2), rubble);
    canvas.drawRect(const Rect.fromLTWH(119, 120, 3, 2), rubble);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _OutsideHouseSpritePainter oldDelegate) {
    return oldDelegate.house != house ||
        oldDelegate.sprite != sprite ||
        oldDelegate.state != state;
  }
}

class _InteriorWallForegroundPainter extends CustomPainter {
  const _InteriorWallForegroundPainter({
    required this.house,
    required this.sprite,
  });

  static const Rect _wallCapSource = Rect.fromLTWH(172, 82, 92, 17);

  final Rect house;
  final ui.Image? sprite;

  @override
  void paint(Canvas canvas, Size size) {
    final image = sprite;
    if (image == null) return;
    final imageWidth = image.width.toDouble();
    final imageHeight = image.height.toDouble();
    if (imageWidth <= _wallCapSource.left ||
        imageHeight <= _wallCapSource.top) {
      return;
    }

    final source = Rect.fromLTWH(
      _wallCapSource.left,
      _wallCapSource.top,
      min(_wallCapSource.width, imageWidth - _wallCapSource.left),
      min(_wallCapSource.height, imageHeight - _wallCapSource.top),
    );
    if (source.isEmpty) return;

    final destination = Rect.fromLTWH(
      house.left + source.left / imageWidth * house.width,
      house.top + source.top / imageHeight * house.height,
      source.width / imageWidth * house.width,
      source.height / imageHeight * house.height,
    );
    canvas.drawImageRect(
      image,
      source,
      destination,
      Paint()
        ..filterQuality = FilterQuality.none
        ..isAntiAlias = false,
    );
  }

  @override
  bool shouldRepaint(covariant _InteriorWallForegroundPainter oldDelegate) =>
      oldDelegate.house != house || oldDelegate.sprite != sprite;
}

class _DamageVignettePainter extends CustomPainter {
  const _DamageVignettePainter({required this.opacity});

  final double opacity;
  static const double _bandSize = 125;

  @override
  void paint(Canvas canvas, Size size) {
    final edgeColor = Color.fromARGB((120 * opacity).round(), 190, 0, 0);
    final transparent = Colors.transparent;

    void drawBand(Rect rect, Offset begin, Offset end) {
      final paint = Paint()
        ..shader = ui.Gradient.linear(begin, end, [edgeColor, transparent]);
      canvas.drawRect(rect, paint);
    }

    drawBand(
      Rect.fromLTWH(0, 0, size.width, _bandSize),
      Offset.zero,
      const Offset(0, _bandSize),
    );
    drawBand(
      Rect.fromLTWH(0, size.height - _bandSize, size.width, _bandSize),
      Offset(0, size.height),
      Offset(0, size.height - _bandSize),
    );
    drawBand(
      Rect.fromLTWH(0, 0, _bandSize, size.height),
      Offset.zero,
      const Offset(_bandSize, 0),
    );
    drawBand(
      Rect.fromLTWH(size.width - _bandSize, 0, _bandSize, size.height),
      Offset(size.width, 0),
      Offset(size.width - _bandSize, 0),
    );
  }

  @override
  bool shouldRepaint(_DamageVignettePainter oldDelegate) =>
      opacity != oldDelegate.opacity;
}

class _OutsideHouseDimPainter extends CustomPainter {
  const _OutsideHouseDimPainter({required this.house, required this.opacity});

  final Rect house;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0) return;

    final outsideHousePath = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRect(house);
    canvas.drawPath(
      outsideHousePath,
      Paint()
        ..style = PaintingStyle.fill
        ..color = Color.fromARGB((opacity * 255).round(), 8, 11, 18),
    );
  }

  @override
  bool shouldRepaint(covariant _OutsideHouseDimPainter oldDelegate) {
    return oldDelegate.house != house || oldDelegate.opacity != opacity;
  }
}

class _SpriteCropPainter extends CustomPainter {
  const _SpriteCropPainter({
    required this.image,
    required this.sourceRect,
    required this.opacity,
  });

  final ui.Image image;
  final Rect sourceRect;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = min(
      size.width / sourceRect.width,
      size.height / sourceRect.height,
    );
    final width = sourceRect.width * scale;
    final height = sourceRect.height * scale;
    final destination = Rect.fromLTWH(
      (size.width - width) / 2,
      (size.height - height) / 2,
      width,
      height,
    );
    canvas.drawImageRect(
      image,
      sourceRect,
      destination,
      Paint()
        ..filterQuality = FilterQuality.none
        ..color = Color.fromARGB((opacity * 255).round(), 255, 255, 255),
    );
  }

  @override
  bool shouldRepaint(covariant _SpriteCropPainter oldDelegate) =>
      image != oldDelegate.image ||
      sourceRect != oldDelegate.sourceRect ||
      opacity != oldDelegate.opacity;
}

/// ตัวละครวงกลมสีฟ้าที่มีขีดแสดงทิศทางการเดิน
class _PlayerToken extends StatelessWidget {
  const _PlayerToken({
    super.key,
    required this.direction,
    required this.motion,
    required this.elapsed,
    required this.toolKind,
    required this.toolElapsed,
  });

  final PlayerDirection8 direction;
  final PlayerMotionState motion;
  final double elapsed;
  final _ObjectKind? toolKind;
  final double toolElapsed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 44,
      child: IgnorePointer(
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            PlayerSpriteSheet(
              direction: direction,
              motion: motion,
              elapsed: elapsed,
              size: 40,
            ),
            if (toolKind == _ObjectKind.tree || toolKind == _ObjectKind.rock)
              Positioned(
                left: -12,
                top: -19,
                child: _ToolSpriteSheet(
                  kind: toolKind!,
                  elapsed: toolElapsed,
                  width: 68,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ToolSpriteSheet extends StatelessWidget {
  const _ToolSpriteSheet({
    required this.kind,
    required this.elapsed,
    required this.width,
  });

  static const int _columns = 7;

  final _ObjectKind kind;
  final double elapsed;
  final double width;

  @override
  Widget build(BuildContext context) {
    final assetPath = kind == _ObjectKind.tree
        ? 'photo/axeSwing.png'
        : 'photo/pickAxe.png';
    final frameWidth = kind == _ObjectKind.tree ? 68.0 : 71.0;
    final frameHeight = kind == _ObjectKind.tree ? 88.0 : 35.0;
    final rowCount = kind == _ObjectKind.tree ? 7 : 11;
    final frameCount = _columns * rowCount;
    final frame = (elapsed / 2 * frameCount).floor().clamp(0, frameCount - 1);
    final column = frame % _columns;
    final row = frame ~/ _columns;
    final scale = width / frameWidth;

    return SizedBox(
      key: Key('day1-tool-animation-${kind.name}'),
      width: width,
      height: frameHeight * scale,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment(
            -1 + column * 2 / (_columns - 1),
            -1 + row * 2 / (rowCount - 1),
          ),
          minWidth: frameWidth * _columns * scale,
          maxWidth: frameWidth * _columns * scale,
          minHeight: frameHeight * rowCount * scale,
          maxHeight: frameHeight * rowCount * scale,
          child: Image.asset(
            assetPath,
            key: ValueKey<int>(frame),
            width: frameWidth * _columns * scale,
            height: frameHeight * rowCount * scale,
            fit: BoxFit.fill,
            filterQuality: FilterQuality.none,
            gaplessPlayback: true,
          ),
        ),
      ),
    );
  }
}

class _DebrisToken extends StatelessWidget {
  const _DebrisToken({required this.spriteSheet, required this.spriteIndex});

  final ui.Image? spriteSheet;
  final int spriteIndex;

  @override
  Widget build(BuildContext context) {
    final image = spriteSheet;
    if (image != null) {
      return CustomPaint(
        size: const Size.square(28),
        painter: _FallingRockSpritePainter(
          spriteSheet: image,
          source: _SurvivalDayScreenState._fallingRockSpriteRects[spriteIndex],
        ),
      );
    }
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: const Color(0xFFCAC3B4),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFF615D56), width: 2),
        boxShadow: const [
          BoxShadow(color: Colors.black38, blurRadius: 5, offset: Offset(2, 3)),
        ],
      ),
      child: const Icon(Icons.broken_image, size: 18, color: Color(0xFF5F5B55)),
    );
  }
}

class _FallingRockSpritePainter extends CustomPainter {
  const _FallingRockSpritePainter({
    required this.spriteSheet,
    required this.source,
  });

  final ui.Image spriteSheet;
  final Rect source;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = min(size.width / source.width, size.height / source.height);
    final destination = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: source.width * scale,
      height: source.height * scale,
    );
    canvas.drawImageRect(
      spriteSheet,
      source,
      destination,
      Paint()
        ..filterQuality = FilterQuality.none
        ..isAntiAlias = false,
    );
  }

  @override
  bool shouldRepaint(covariant _FallingRockSpritePainter oldDelegate) =>
      oldDelegate.spriteSheet != spriteSheet || oldDelegate.source != source;
}
