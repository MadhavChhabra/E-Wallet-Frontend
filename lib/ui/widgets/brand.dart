import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_ewallet/utils/theme.dart';

/// The three overlapping discs from the logo: pink, then sky, then indigo in
/// front. They are the app's one recurring motif, so the mark, the loader and
/// the payment confirmation are all drawn from here.
class BrandDiscs extends StatelessWidget {
  const BrandDiscs({super.key, this.size = 40});

  /// Diameter of each disc. The whole mark is 1.6 times as wide.
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return CustomPaint(
      size: Size(size * 1.6, size),
      painter: _DiscsPainter(
        colors: [c.pink, c.sky, c.brand],
        offsets: [
          Offset(-size * 0.3, 0),
          Offset.zero,
          Offset(size * 0.3, 0),
        ],
        radius: size / 2,
      ),
    );
  }
}

/// Discs plus wordmark.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.size = 34});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'E-Wallet',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          BrandDiscs(size: size),
          SizedBox(width: size * 0.32),
          Text(
            'E-Wallet',
            style: context.type.title.copyWith(
              fontSize: size * 0.74,
              letterSpacing: -0.5,
            ),
          ),
        ],
      ),
    );
  }
}

/// The discs in the corner of the wallet card, clear of its text. The front one
/// is a lighter indigo; slivers of sky and pink carry the logo through.
class HeroDiscs extends StatelessWidget {
  const HeroDiscs({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, box) {
          final r = box.maxHeight * 0.62;
          return CustomPaint(
            size: box.biggest,
            painter: _DiscsPainter(
              colors: [
                c.pink,
                c.sky,
                Color.alphaBlend(Colors.white.withOpacity(0.12), c.hero),
              ],
              origin: Offset(box.maxWidth - r * 0.14, r * 0.16),
              offsets: [
                Offset(r * 0.40, r * 0.30),
                Offset(r * 0.21, r * 0.15),
                Offset.zero,
              ],
              radius: r,
            ),
          );
        },
      ),
    );
  }
}

class _DiscsPainter extends CustomPainter {
  const _DiscsPainter({
    required this.colors,
    required this.offsets,
    required this.radius,
    this.origin,
  });

  final List<Color> colors;
  final List<Offset> offsets;
  final double radius;

  /// Defaults to the centre of the canvas.
  final Offset? origin;

  @override
  void paint(Canvas canvas, Size size) {
    final at = origin ?? size.center(Offset.zero);
    for (var i = 0; i < colors.length; i++) {
      canvas.drawCircle(at + offsets[i], radius, Paint()..color = colors[i]);
    }
  }

  @override
  bool shouldRepaint(_DiscsPainter old) =>
      old.radius != radius ||
      old.origin != origin ||
      !_same(old.colors, colors) ||
      !_same(old.offsets, offsets);

  static bool _same<T>(List<T> a, List<T> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

enum DiscStage { working, success, failure }

/// The logo at work. While [stage] is working the discs trade places; on
/// success they slide together into one disc and a tick is drawn; on failure
/// they settle into a red disc with a cross.
///
/// This is the app's one showpiece animation, kept for the moment money moves.
class DiscProgress extends StatefulWidget {
  const DiscProgress({
    super.key,
    this.stage = DiscStage.working,
    this.size = 72,
    this.successColor,
  });

  final DiscStage stage;
  final double size;

  /// Colour the discs settle into. Defaults to indigo; pass the green when
  /// money has arrived.
  final Color? successColor;

  @override
  State<DiscProgress> createState() => _DiscProgressState();
}

class _DiscProgressState extends State<DiscProgress>
    with TickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  late final AnimationController _settle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 760),
  );

  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.maybeDisableAnimationsOf(context) == true;
    _sync();
  }

  @override
  void didUpdateWidget(DiscProgress old) {
    super.didUpdateWidget(old);
    if (old.stage != widget.stage) _sync();
  }

  void _sync() {
    if (widget.stage == DiscStage.working) {
      _settle.value = 0;
      if (_still) {
        _spin.stop();
      } else if (!_spin.isAnimating) {
        _spin.repeat();
      }
      return;
    }
    if (_still) {
      _spin.stop();
      _settle.value = 1;
    } else if (!_settle.isAnimating && _settle.value == 0) {
      _settle.forward().whenComplete(_spin.stop);
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    _settle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final failed = widget.stage == DiscStage.failure;
    final settled =
        failed ? c.danger : (widget.successColor ?? c.brand);

    return Semantics(
      label: switch (widget.stage) {
        DiscStage.working => 'In progress',
        DiscStage.success => 'Done',
        DiscStage.failure => 'Failed',
      },
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: Listenable.merge([_spin, _settle]),
          builder: (context, _) => CustomPaint(
            size: Size(widget.size * 1.6, widget.size * 1.25),
            painter: _ProgressPainter(
              turn: _spin.value,
              settle: _settle.value,
              discs: [c.pink, c.sky, c.brand],
              settledColor: settled,
              markColor: failed || widget.successColor != null
                  ? c.surface
                  : c.onBrand,
              cross: failed,
              diameter: widget.size,
            ),
          ),
        ),
      ),
    );
  }
}

class _ProgressPainter extends CustomPainter {
  _ProgressPainter({
    required this.turn,
    required this.settle,
    required this.discs,
    required this.settledColor,
    required this.markColor,
    required this.cross,
    required this.diameter,
  });

  final double turn;
  final double settle;
  final List<Color> discs;
  final Color settledColor;
  final Color markColor;
  final bool cross;
  final double diameter;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final gather =
        const Interval(0, 0.55, curve: Curves.easeInOutCubic).transform(settle);
    final draw =
        const Interval(0.5, 1, curve: Curves.easeOutCubic).transform(settle);

    final spread = diameter * 0.3 * (1 - gather);
    final small = diameter * 0.36;
    final radius = small + (diameter * 0.5 - small) * gather;

    // Each disc travels a flat ellipse a third of a turn apart, so they pass
    // in front of and behind one another. Paint back to front.
    final placed = <(double depth, Offset at, Color colour)>[
      for (var i = 0; i < 3; i++)
        () {
          final angle = (turn + i / 3) * 2 * math.pi;
          return (
            math.sin(angle),
            centre + Offset(-math.cos(angle) * spread, 0),
            Color.lerp(discs[i], settledColor, gather)!,
          );
        }(),
    ]..sort((a, b) => a.$1.compareTo(b.$1));

    for (final (_, at, colour) in placed) {
      canvas.drawCircle(at, radius, Paint()..color = colour);
    }

    if (draw <= 0) return;
    final pen = Paint()
      ..color = markColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = diameter * 0.085
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final u = diameter / 2;
    final path = Path();
    if (cross) {
      path
        ..moveTo(centre.dx - u * 0.32, centre.dy - u * 0.32)
        ..lineTo(centre.dx + u * 0.32, centre.dy + u * 0.32)
        ..moveTo(centre.dx + u * 0.32, centre.dy - u * 0.32)
        ..lineTo(centre.dx - u * 0.32, centre.dy + u * 0.32);
    } else {
      path
        ..moveTo(centre.dx - u * 0.42, centre.dy + u * 0.03)
        ..lineTo(centre.dx - u * 0.11, centre.dy + u * 0.33)
        ..lineTo(centre.dx + u * 0.43, centre.dy - u * 0.29);
    }
    for (final metric in path.computeMetrics()) {
      canvas.drawPath(metric.extractPath(0, metric.length * draw), pen);
    }
  }

  @override
  bool shouldRepaint(_ProgressPainter old) =>
      old.turn != turn ||
      old.settle != settle ||
      old.settledColor != settledColor;
}
