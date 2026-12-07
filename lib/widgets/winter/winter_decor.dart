import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/season.dart';

/// 겨울 시즌 장식 모음. [kWinterSeason] 이 false 면 아무것도 그리지 않는다.
/// 모두 터치를 통과시키므로 화면 위에 그대로 얹어도 된다.

/// 천천히 내리는 눈. 부모 크기를 채운다.
class SnowFall extends StatefulWidget {
  const SnowFall({super.key, this.count = 28, this.color = Colors.white});

  final int count;
  final Color color;

  @override
  State<SnowFall> createState() => _SnowFallState();
}

class _SnowFallState extends State<SnowFall> with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: const Duration(seconds: 14));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // '동작 줄이기'를 켠 사용자에게는 멈춘 눈만 보여준다.
    final still = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (!kWinterSeason || still) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!kWinterSeason) return const SizedBox.shrink();
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _SnowPainter(_controller, widget.count, widget.color),
        ),
      ),
    );
  }
}

class _SnowPainter extends CustomPainter {
  _SnowPainter(this.progress, this.count, this.color) : super(repaint: progress);

  final Animation<double> progress;
  final int count;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(7); // 고정 시드 — 눈송이 배치가 프레임마다 같아야 한다.
    final paint = Paint();
    for (var i = 0; i < count; i++) {
      final x = random.nextDouble() * size.width;
      final start = random.nextDouble();
      final radius = 1.2 + random.nextDouble() * 2.4;
      // 속도를 정수 배로 둬야 반복 지점에서 튀지 않는다.
      final speed = 1 + random.nextInt(2);
      final y = ((start + progress.value * speed) % 1.0) * (size.height + 12) - 6;
      final sway = math.sin((progress.value * speed + start) * math.pi * 4) * 7;
      paint.color = color.withValues(alpha: 0.45 + random.nextDouble() * 0.45);
      canvas.drawCircle(Offset(x + sway, y), radius, paint);
    }
  }

  @override
  bool shouldRepaint(_SnowPainter old) => old.count != count || old.color != color;
}

/// 늘어진 전선에 달린 색전구 한 줄.
class StringLights extends StatelessWidget {
  const StringLights({super.key, this.height = 30});

  final double height;

  @override
  Widget build(BuildContext context) {
    if (!kWinterSeason) return const SizedBox.shrink();
    return IgnorePointer(
      child: CustomPaint(size: Size(double.infinity, height), painter: _LightsPainter()),
    );
  }
}

class _LightsPainter extends CustomPainter {
  static const _bulbs = [Color(0xFFFFD166), Color(0xFFFF6B6B), Color(0xFF5FD39A), Color(0xFF7FC4FF)];

  @override
  void paint(Canvas canvas, Size size) {
    const span = 96.0;
    final sag = size.height * 0.5;
    final wire = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0xFF2E5E4A);
    final path = Path()..moveTo(0, 2);
    for (var x = 0.0; x < size.width; x += span) {
      path.quadraticBezierTo(x + span / 2, 2 + sag, x + span, 2);
    }
    canvas.drawPath(path, wire);

    var index = 0;
    for (var x = 0.0; x < size.width; x += span) {
      for (final t in const [0.2, 0.5, 0.8]) {
        // 2차 베지어 위의 점 — 전구가 전선에 붙어 보이게.
        final y = 2 + 2 * (1 - t) * t * sag;
        final center = Offset(x + span * t, y + 6);
        final color = _bulbs[index++ % _bulbs.length];
        canvas.drawCircle(center, 7, Paint()..color = color.withValues(alpha: 0.22));
        canvas.drawOval(Rect.fromCenter(center: center, width: 6, height: 8.5), Paint()..color = color);
        canvas.drawRect(
          Rect.fromCenter(center: center.translate(0, -5), width: 3.5, height: 2.5),
          Paint()..color = const Color(0xFF2E5E4A),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_LightsPainter old) => false;
}

/// 몽글몽글 쌓인 눈. 아래쪽이 [color] 로 꽉 차서 카드나 바의 윗면에 붙인다.
class SnowDrift extends StatelessWidget {
  const SnowDrift({super.key, this.height = 10, this.color = Colors.white});

  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (!kWinterSeason) return const SizedBox.shrink();
    return IgnorePointer(
      child: CustomPaint(size: Size(double.infinity, height), painter: _DriftPainter(color)),
    );
  }
}

class _DriftPainter extends CustomPainter {
  _DriftPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(3);
    final path = Path()..moveTo(0, size.height);
    path.lineTo(0, size.height * 0.55);
    var x = 0.0;
    while (x < size.width) {
      final width = 34 + random.nextDouble() * 44;
      final crest = size.height * (random.nextDouble() * 0.5 - 0.25);
      path.quadraticBezierTo(x + width / 2, crest, x + width, size.height * 0.55);
      x += width;
    }
    path.lineTo(x, size.height);
    path.close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_DriftPainter old) => old.color != color;
}

/// 화면 바닥용 설원 + 전나무.
class WinterHills extends StatelessWidget {
  const WinterHills({super.key, this.height = 120});

  final double height;

  @override
  Widget build(BuildContext context) {
    if (!kWinterSeason) return const SizedBox.shrink();
    return IgnorePointer(
      child: CustomPaint(size: Size(double.infinity, height), painter: _HillsPainter()),
    );
  }
}

class _HillsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final back = Path()
      ..moveTo(0, h * 0.62)
      ..quadraticBezierTo(w * 0.28, h * 0.30, w * 0.58, h * 0.62)
      ..quadraticBezierTo(w * 0.82, h * 0.84, w, h * 0.52)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(back, Paint()..color = const Color(0xFFE4EEF7));

    _tree(canvas, Offset(w * 0.08, h * 0.72), h * 0.42, const Color(0xFF2F6B52));
    _tree(canvas, Offset(w * 0.17, h * 0.76), h * 0.30, const Color(0xFF47876A));
    _tree(canvas, Offset(w * 0.90, h * 0.70), h * 0.46, const Color(0xFF2F6B52));
    _tree(canvas, Offset(w * 0.80, h * 0.76), h * 0.28, const Color(0xFF47876A));

    final front = Path()
      ..moveTo(0, h * 0.70)
      ..quadraticBezierTo(w * 0.22, h * 0.62, w * 0.46, h * 0.80)
      ..quadraticBezierTo(w * 0.72, h * 0.96, w, h * 0.68)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(front, Paint()..color = const Color(0xFFF3F8FD));
  }

  void _tree(Canvas canvas, Offset base, double height, Color color) {
    final paint = Paint()..color = color;
    for (var i = 0; i < 3; i++) {
      final top = base.dy - height + i * height * 0.22;
      final half = height * (0.17 + i * 0.07);
      canvas.drawPath(
        Path()
          ..moveTo(base.dx, top)
          ..lineTo(base.dx + half, top + height * 0.46)
          ..lineTo(base.dx - half, top + height * 0.46)
          ..close(),
        paint,
      );
    }
    canvas.drawRect(
      Rect.fromLTWH(base.dx - height * 0.035, base.dy - height * 0.12, height * 0.07, height * 0.14),
      Paint()..color = const Color(0xFF7A5543),
    );
  }

  @override
  bool shouldRepaint(_HillsPainter old) => false;
}

/// 화면 제목 옆의 작은 눈송이.
class TitleSnowflake extends StatelessWidget {
  const TitleSnowflake({super.key, this.color = const Color(0xFF8FBBE0)});

  final Color color;

  @override
  Widget build(BuildContext context) {
    if (!kWinterSeason) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Icon(Icons.ac_unit_rounded, size: 15, color: color),
    );
  }
}
