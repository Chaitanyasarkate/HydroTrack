import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// Interactive animated water bottle showing dual-wave liquid fill,
/// glass highlights, and subtle volume graduations.
class AnimatedWaterBottle extends StatefulWidget {
  const AnimatedWaterBottle({
    super.key,
    required this.progress,
    required this.currentMl,
    required this.goalMl,
    this.width = 190,
    this.height = 310,
  });

  final double progress;
  final int currentMl;
  final int goalMl;
  final double width;
  final double height;

  @override
  State<AnimatedWaterBottle> createState() => _AnimatedWaterBottleState();
}

class _AnimatedWaterBottleState extends State<AnimatedWaterBottle>
    with TickerProviderStateMixin {
  late final AnimationController _waveController;
  late final AnimationController _levelController;
  late Animation<double> _levelAnimation;
  double _currentLevel = 0.0;

  @override
  void initState() {
    super.initState();
    _currentLevel = widget.progress.clamp(0.0, 1.0);

    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();

    _levelController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    _levelAnimation = AlwaysStoppedAnimation<double>(_currentLevel);
  }

  @override
  void didUpdateWidget(covariant AnimatedWaterBottle oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextProgress = widget.progress.clamp(0.0, 1.0);
    if ((nextProgress - _currentLevel).abs() > 0.001) {
      final begin = _levelAnimation.value;
      _levelAnimation = Tween<double>(begin: begin, end: nextProgress).animate(
        CurvedAnimation(
          parent: _levelController,
          curve: Curves.easeOutCubic,
        ),
      );
      _currentLevel = nextProgress;
      _levelController.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _waveController.dispose();
    _levelController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hydro = context.hydroColors;
    final theme = Theme.of(context);
    final percentage = (widget.progress * 100).round().clamp(0, 999);
    final isGoalReached = widget.currentMl >= widget.goalMl && widget.goalMl > 0;

    return Semantics(
      label:
          'Water bottle ${widget.currentMl} of ${widget.goalMl} milliliters, $percentage percent',
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: AnimatedBuilder(
          animation: Listenable.merge([_waveController, _levelController]),
          builder: (context, _) {
            final level = _levelAnimation.value;
            return Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: Size(widget.width, widget.height),
                  painter: _WaterBottlePainter(
                    fillLevel: level,
                    wavePhase: _waveController.value * 2 * math.pi,
                    waterTop: hydro.waterTop,
                    waterBottom: hydro.waterBottom,
                    waterFoam: hydro.waterFoam,
                    glassColor: hydro.bottleGlass,
                    outlineColor: isGoalReached
                        ? hydro.success
                        : hydro.bottleOutline,
                    tickColor: theme.colorScheme.onSurfaceVariant
                        .withValues(alpha: 0.45),
                  ),
                ),
                Positioned(
                  bottom: widget.height * 0.22,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface.withValues(alpha: 0.86),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: hydro.cardBorder,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.06),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$percentage%',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: isGoalReached
                                ? hydro.success
                                : theme.colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${widget.currentMl} / ${widget.goalMl} ml',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _WaterBottlePainter extends CustomPainter {
  _WaterBottlePainter({
    required this.fillLevel,
    required this.wavePhase,
    required this.waterTop,
    required this.waterBottom,
    required this.waterFoam,
    required this.glassColor,
    required this.outlineColor,
    required this.tickColor,
  });

  final double fillLevel;
  final double wavePhase;
  final Color waterTop;
  final Color waterBottom;
  final Color waterFoam;
  final Color glassColor;
  final Color outlineColor;
  final Color tickColor;

  Path _buildBottleBodyPath(Size size) {
    final w = size.width;
    final h = size.height;

    final neckLeft = w * 0.34;
    final neckRight = w * 0.66;
    final neckTop = h * 0.11;
    final shoulderTop = h * 0.21;
    final bodyTop = h * 0.28;
    final bodyLeft = w * 0.14;
    final bodyRight = w * 0.86;
    final bottom = h * 0.95;
    final cornerRadius = w * 0.12;

    return Path()
      ..moveTo(neckLeft, neckTop)
      ..lineTo(neckRight, neckTop)
      ..lineTo(neckRight, shoulderTop)
      ..cubicTo(
        neckRight,
        h * 0.245,
        bodyRight,
        h * 0.235,
        bodyRight,
        bodyTop,
      )
      ..lineTo(bodyRight, bottom - cornerRadius)
      ..quadraticBezierTo(bodyRight, bottom, bodyRight - cornerRadius, bottom)
      ..lineTo(bodyLeft + cornerRadius, bottom)
      ..quadraticBezierTo(bodyLeft, bottom, bodyLeft, bottom - cornerRadius)
      ..lineTo(bodyLeft, bodyTop)
      ..cubicTo(
        bodyLeft,
        h * 0.235,
        neckLeft,
        h * 0.245,
        neckLeft,
        shoulderTop,
      )
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final capRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(w * 0.31, h * 0.03, w * 0.69, h * 0.115),
      Radius.circular(w * 0.045),
    );
    final capPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [waterTop, waterBottom],
      ).createShader(capRect.outerRect);
    canvas.drawRRect(capRect, capPaint);

    final ridgePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.28)
      ..strokeWidth = 1.5;
    canvas.drawLine(
      Offset(w * 0.35, h * 0.065),
      Offset(w * 0.65, h * 0.065),
      ridgePaint,
    );

    final bodyPath = _buildBottleBodyPath(size);
    final glassPaint = Paint()..color = glassColor;
    canvas.drawPath(bodyPath, glassPaint);

    if (fillLevel > 0.002) {
      canvas.save();
      canvas.clipPath(bodyPath);

      final fillableTop = h * 0.22;
      final fillableBottom = h * 0.95;
      final baseWaterY =
          fillableBottom - (fillableBottom - fillableTop) * fillLevel;

      final amplitude = (fillLevel > 0.97 || fillLevel < 0.03) ? 2.5 : 6.0;

      final backWavePath = Path()..moveTo(0, h);
      for (double x = 0; x <= w; x += 2) {
        final y = baseWaterY +
            math.sin((x / w * 2 * math.pi) - wavePhase + 1.1) *
                (amplitude * 0.75);
        backWavePath.lineTo(x, y);
      }
      backWavePath
        ..lineTo(w, h)
        ..close();

      final backWavePaint = Paint()
        ..color = waterTop.withValues(alpha: 0.42);
      canvas.drawPath(backWavePath, backWavePaint);

      final frontWavePath = Path()..moveTo(0, h);
      for (double x = 0; x <= w; x += 2) {
        final y = baseWaterY +
            math.sin((x / w * 2 * math.pi) + wavePhase) * amplitude;
        frontWavePath.lineTo(x, y);
      }
      frontWavePath
        ..lineTo(w, h)
        ..close();

      final frontWavePaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [waterTop, waterBottom],
        ).createShader(Rect.fromLTRB(0, baseWaterY - 8, w, fillableBottom));
      canvas.drawPath(frontWavePath, frontWavePaint);

      final crestPath = Path();
      for (double x = 0; x <= w; x += 2) {
        final y = baseWaterY +
            math.sin((x / w * 2 * math.pi) + wavePhase) * amplitude;
        if (x == 0) {
          crestPath.moveTo(x, y);
        } else {
          crestPath.lineTo(x, y);
        }
      }
      final crestPaint = Paint()
        ..color = waterFoam.withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2;
      canvas.drawPath(crestPath, crestPaint);

      final bubblePaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.35);
      for (int i = 0; i < 4; i++) {
        final t = ((wavePhase / (2 * math.pi)) + i * 0.25) % 1.0;
        final bx = w * (0.28 + i * 0.14) + math.sin(wavePhase + i) * 3;
        final by = fillableBottom - (fillableBottom - baseWaterY) * t;
        if (by > baseWaterY + 8) {
          canvas.drawCircle(Offset(bx, by), 2.2 + (i % 2), bubblePaint);
        }
      }

      canvas.restore();
    }

    final sheenPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 4.0;
    canvas.drawLine(
      Offset(w * 0.21, h * 0.33),
      Offset(w * 0.21, h * 0.85),
      sheenPaint,
    );

    final tickPaint = Paint()
      ..color = tickColor
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (final fraction in const [0.25, 0.50, 0.75]) {
      final y = h * 0.95 - (h * 0.95 - h * 0.28) * fraction;
      canvas.drawLine(
        Offset(w * 0.74, y),
        Offset(w * 0.83, y),
        tickPaint,
      );
    }

    final outlinePaint = Paint()
      ..color = outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(bodyPath, outlinePaint);
  }

  @override
  bool shouldRepaint(covariant _WaterBottlePainter oldDelegate) {
    return oldDelegate.fillLevel != fillLevel ||
        oldDelegate.wavePhase != wavePhase ||
        oldDelegate.outlineColor != outlineColor ||
        oldDelegate.waterTop != waterTop;
  }
}
