import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../theme/season.dart';

/// 겨울 시즌 장식 모음. [isChristmasSeason] 이 false 면 아무것도 그리지 않는다.
/// 모두 터치를 통과시키므로 화면 위에 그대로 얹어도 된다.

/// 천천히 내리는 눈. 부모 크기를 채운다.
class SnowFall extends StatefulWidget {
  const SnowFall({super.key, this.count = 28, this.color = Colors.white});

  final int count;
  final Color color;

  @override
  State<SnowFall> createState() => _SnowFallState();
}

class _SnowFallState extends State<SnowFall>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: const Duration(seconds: 14));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // '동작 줄이기'를 켠 사용자에게는 멈춘 눈만 보여준다.
    final still = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (!isChristmasSeason || still) {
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
    if (!isChristmasSeason) return const SizedBox.shrink();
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
  _SnowPainter(this.progress, this.count, this.color)
      : super(repaint: progress);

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
      final y =
          ((start + progress.value * speed) % 1.0) * (size.height + 12) - 6;
      final sway = math.sin((progress.value * speed + start) * math.pi * 4) * 7;
      paint.color = color.withValues(alpha: 0.45 + random.nextDouble() * 0.45);
      if (i % 5 == 0) {
        _flake(canvas, Offset(x + sway, y), radius * 2.1, paint.color);
      } else {
        canvas.drawCircle(Offset(x + sway, y), radius, paint);
      }
    }
  }

  /// 여섯 갈래 눈 결정.
  void _flake(Canvas canvas, Offset center, double arm, Color color) {
    final stroke = Paint()
      ..color = color
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 3; i++) {
      final angle = i * math.pi / 3;
      final d = Offset(math.cos(angle), math.sin(angle)) * arm;
      canvas.drawLine(center - d, center + d, stroke);
    }
  }

  @override
  bool shouldRepaint(_SnowPainter old) =>
      old.count != count || old.color != color;
}

/// 늘어진 전선에 달린 색전구 한 줄.
class StringLights extends StatelessWidget {
  const StringLights({super.key, this.height = 30});

  final double height;

  @override
  Widget build(BuildContext context) {
    if (!isChristmasSeason) return const SizedBox.shrink();
    return IgnorePointer(
      child: CustomPaint(
          size: Size(double.infinity, height), painter: _LightsPainter()),
    );
  }
}

class _LightsPainter extends CustomPainter {
  static const _bulbs = [
    Color(0xFFFFD166),
    Color(0xFFFF6B6B),
    Color(0xFF5FD39A),
    Color(0xFF7FC4FF)
  ];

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
        canvas.drawCircle(
            center, 7, Paint()..color = color.withValues(alpha: 0.22));
        canvas.drawOval(Rect.fromCenter(center: center, width: 6, height: 8.5),
            Paint()..color = color);
        canvas.drawRect(
          Rect.fromCenter(
              center: center.translate(0, -5), width: 3.5, height: 2.5),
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
    if (!isChristmasSeason) return const SizedBox.shrink();
    return IgnorePointer(
      child: CustomPaint(
          size: Size(double.infinity, height), painter: _DriftPainter(color)),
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
      path.quadraticBezierTo(
          x + width / 2, crest, x + width, size.height * 0.55);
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
    if (!isChristmasSeason) return const SizedBox.shrink();
    return IgnorePointer(
      child: CustomPaint(
          size: Size(double.infinity, height), painter: _HillsPainter()),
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

    _tree(
        canvas, Offset(w * 0.08, h * 0.72), h * 0.42, const Color(0xFF2F6B52));
    _tree(
        canvas, Offset(w * 0.17, h * 0.76), h * 0.30, const Color(0xFF47876A));
    _tree(
        canvas, Offset(w * 0.90, h * 0.70), h * 0.46, const Color(0xFF2F6B52));
    _tree(
        canvas, Offset(w * 0.80, h * 0.76), h * 0.28, const Color(0xFF47876A));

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
      Rect.fromLTWH(base.dx - height * 0.035, base.dy - height * 0.12,
          height * 0.07, height * 0.14),
      Paint()..color = const Color(0xFF7A5543),
    );
  }

  @override
  bool shouldRepaint(_HillsPainter old) => false;
}

const bool _showTitleFlake = false;

/// 화면 제목 옆의 작은 눈송이.
class TitleSnowflake extends StatelessWidget {
  const TitleSnowflake({super.key, this.color = const Color(0xFF8FBBE0)});

  final Color color;

  @override
  Widget build(BuildContext context) {
    // 2.6.0 디자인 정리 — 제목마다 붙던 눈송이는 화면을 산만하게 해서 그리지 않는다.
    if (!isChristmasSeason || !_showTitleFlake) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Icon(Icons.ac_unit_rounded, size: 15, color: color),
    );
  }
}

/// 화면 본문 위에 전구 줄과 옅은 눈을 두른 [SafeArea].
/// [hills] 를 켜면 바닥에 설원이 깔린다. 비어 있는 자리가 많은 화면에 쓴다.
class WinterSafeArea extends StatelessWidget {
  const WinterSafeArea({super.key, required this.child, this.hills = false});

  final Widget child;
  final bool hills;

  @override
  Widget build(BuildContext context) {
    if (!isChristmasSeason) return SafeArea(child: child);
    return SafeArea(
      child: Stack(
        children: [
          if (hills)
            const Positioned(
                left: 0, right: 0, bottom: 0, child: WinterHills(height: 170)),
          Column(
            children: [
              const StringLights(height: 22),
              Expanded(child: child),
            ],
          ),
          // 눈은 상단 띠에만 옅게 — 목록·카드 위로 날리면 글자가 지저분해 보인다.
          const Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 150,
            child: SnowFall(count: 9, color: Color(0xFFBFD8EE)),
          ),
        ],
      ),
    );
  }
}

/// 산타 모자. 카드나 버튼 모서리에 걸쳐 씌운다.
class SantaHat extends StatelessWidget {
  const SantaHat({super.key, this.size = 30, this.angle = -0.35});

  final double size;
  final double angle;

  @override
  Widget build(BuildContext context) {
    if (!isChristmasSeason) return const SizedBox.shrink();
    return IgnorePointer(
      child: Transform.rotate(
        angle: angle,
        child: CustomPaint(size: Size.square(size), painter: _HatPainter()),
      ),
    );
  }
}

class _HatPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cone = Path()
      ..moveTo(w * 0.12, h * 0.74)
      ..quadraticBezierTo(w * 0.28, h * 0.08, w * 0.62, h * 0.14)
      ..quadraticBezierTo(w * 0.90, h * 0.20, w * 0.94, h * 0.52)
      ..quadraticBezierTo(w * 0.78, h * 0.36, w * 0.74, h * 0.74)
      ..close();
    canvas.drawPath(cone, Paint()..color = const Color(0xFFD7263D));
    final white = Paint()..color = const Color(0xFFFFF7EC);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.04, h * 0.68, w * 0.80, h * 0.22),
        Radius.circular(h * 0.11),
      ),
      white,
    );
    canvas.drawCircle(Offset(w * 0.92, h * 0.56), w * 0.12, white);
  }

  @override
  bool shouldRepaint(_HatPainter old) => false;
}

/// 12월 25일까지 남은 날. 그 밖의 날에는 보이지 않는다.
class ChristmasBadge extends StatelessWidget {
  const ChristmasBadge({super.key, this.today});

  /// 테스트에서 날짜를 고정할 때만 넣는다.
  final DateTime? today;

  @override
  Widget build(BuildContext context) {
    final now = today ?? DateTime.now();
    // 12/1~25 크리스마스, 12/26~31 새해까지 센다. 그 밖엔 숨김.
    if (!isChristmasSeason || now.month != 12) return const SizedBox.shrink();
    final today0 = DateTime(now.year, now.month, now.day);
    final xmas = now.day <= 25;
    final left = (xmas ? DateTime(now.year, 12, 25) : DateTime(now.year + 1, 1, 1))
        .difference(today0)
        .inDays;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFF1F5240),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFFD166), width: 1.2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.park_rounded, size: 16, color: Color(0xFF9BE3B5)),
          const SizedBox(width: 6),
          Text(
            xmas
                ? (left == 0 ? '메리 크리스마스!' : '크리스마스 D-$left')
                : '새해 D-$left',
            style: const TextStyle(
              fontFamily: 'Pretendard',
              fontWeight: FontWeight.w700,
              fontSize: 12,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

/// 하단 바 윗면의 눈밭 — 작은 전나무와 눈사람이 서 있다.
class SnowGround extends StatelessWidget {
  const SnowGround({super.key, this.height = 28});

  final double height;

  @override
  Widget build(BuildContext context) {
    if (!isChristmasSeason) return const SizedBox.shrink();
    return IgnorePointer(
      child: CustomPaint(
          size: Size(double.infinity, height), painter: _GroundPainter()),
    );
  }
}

class _GroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    // 탭 아이콘(1/8·3/8·5/8·7/8 지점)을 가리지 않게 장식은 양 끝에만 둔다.
    _tree(canvas, Offset(w * 0.025, h * 0.82), h * 0.78);
    _tree(canvas, Offset(w * 0.06, h * 0.86), h * 0.5);
    _tree(canvas, Offset(w * 0.975, h * 0.82), h * 0.66);
    _snowman(canvas, Offset(w * 0.94, h * 0.8), h * 0.24);

    final snow = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.74);
    const waves = 6;
    for (var i = 0; i < waves; i++) {
      final from = w * i / waves;
      snow.quadraticBezierTo(from + w / waves / 2, h * (i.isEven ? 0.52 : 0.64),
          from + w / waves, h * 0.74);
    }
    snow
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(snow, Paint()..color = const Color(0xFFE6F0FA));
  }

  void _tree(Canvas canvas, Offset base, double height) {
    final green = Paint()..color = const Color(0xFF2F6B52);
    for (var i = 0; i < 3; i++) {
      final top = base.dy - height + i * height * 0.22;
      final half = height * (0.18 + i * 0.08);
      canvas.drawPath(
        Path()
          ..moveTo(base.dx, top)
          ..lineTo(base.dx + half, top + height * 0.46)
          ..lineTo(base.dx - half, top + height * 0.46)
          ..close(),
        green,
      );
    }
    canvas.drawCircle(Offset(base.dx, base.dy - height), height * 0.09,
        Paint()..color = const Color(0xFFFFD166));
  }

  void _snowman(Canvas canvas, Offset base, double r) {
    final body = Paint()..color = Colors.white;
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0xFFB9D2E8);
    final head = base.translate(0, -r * 1.55);
    for (final (center, radius) in [(base, r), (head, r * 0.72)]) {
      canvas.drawCircle(center, radius, body);
      canvas.drawCircle(center, radius, edge);
    }
    final eye = Paint()..color = const Color(0xFF3A2A2E);
    canvas.drawCircle(head.translate(-r * 0.24, -r * 0.1), 0.9, eye);
    canvas.drawCircle(head.translate(r * 0.24, -r * 0.1), 0.9, eye);
    canvas.drawRect(
      Rect.fromCenter(
          center: base.translate(0, -r * 0.88),
          width: r * 1.2,
          height: r * 0.28),
      Paint()..color = const Color(0xFFD7263D),
    );
  }

  @override
  bool shouldRepaint(_GroundPainter old) => false;
}

/// 플로팅 + 버튼 같은 둥근 버튼 왼쪽 위에 산타 모자를 얹는다.
/// [isChristmasSeason] 이 false 면 [child] 만 그대로 돌려준다.
class SantaHatOn extends StatelessWidget {
  const SantaHatOn({super.key, required this.child, this.hatSize = 30});

  final Widget child;
  final double hatSize;

  @override
  Widget build(BuildContext context) {
    if (!isChristmasSeason) return child;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned(left: -hatSize * 0.2, top: -hatSize * 0.42, child: SantaHat(size: hatSize)),
      ],
    );
  }
}

/// 모찌 머리에 딱 맞게 씌우는 산타 모자.
///
/// [MochiCharacterView] 와 **같은 크기·같은 자리**에 겹쳐 놓으면 된다. 모찌 SVG 좌표계
/// (200×200, 본체 중심 (100,124) 반지름 50×44 → 정수리 y=80)에 그대로 그리므로
/// 모찌 크기가 바뀌어도 모자가 어긋나거나 기울지 않는다. 챙은 정수리 위에 수평으로 앉는다.
class MochiSantaHat extends StatelessWidget {
  const MochiSantaHat({super.key, required this.size});

  /// 겹칠 [MochiCharacterView] 의 size 와 같아야 한다.
  final double size;

  static const _svg = '''
<svg width="200" height="200" viewBox="0 0 200 200" xmlns="http://www.w3.org/2000/svg">
  <defs>
    <linearGradient id="hatRed" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0" stop-color="#E8394D"/>
      <stop offset="1" stop-color="#B81E33"/>
    </linearGradient>
  </defs>
  <path d="M66 86 C 66 56, 88 32, 118 32 C 140 32, 154 46, 152 64 C 142 56, 132 62, 134 86 Z" fill="url(#hatRed)"/>
  <path d="M84 50 C 92 40, 104 36, 114 36" stroke="#FFFFFF" stroke-opacity="0.35" stroke-width="4" stroke-linecap="round" fill="none"/>
  <ellipse cx="100" cy="95" rx="40" ry="5" fill="#000000" fill-opacity="0.10"/>
  <rect x="58" y="78" width="84" height="18" rx="9" fill="#FFF7EC"/>
  <rect x="62" y="80" width="76" height="5" rx="2.5" fill="#FFFFFF" fill-opacity="0.9"/>
  <circle cx="152" cy="66" r="10" fill="#FFF7EC"/>
  <circle cx="149" cy="63" r="3.5" fill="#FFFFFF"/>
</svg>''';

  @override
  Widget build(BuildContext context) {
    if (!isChristmasSeason) return SizedBox(width: size, height: size);
    return IgnorePointer(
      child: SvgPicture.string(_svg, width: size, height: size),
    );
  }
}
