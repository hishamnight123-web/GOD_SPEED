/// The front page's night sky: gradient, drifting pixel snow, and small labels.
/// Used on the landing screen only; the rest of the app stays calm.
library;

import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

const _midnight = Color(0xFF070B1A);
const _skyBlue = Color(0xFF14295F);
const _cobalt = Color(0xFF2F6BFF);
const _ice = Color(0xFF7DB8FF);

/// Gradient sky with a soft cobalt glow; snow drifts over it unless motion is reduced.
class NightSky extends StatefulWidget {
  const NightSky({super.key, required this.child});
  final Widget child;
  @override
  State<NightSky> createState() => _NightSkyState();
}

class _NightSkyState extends State<NightSky> with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(vsync: this, duration: const Duration(seconds: 60));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _clock.stop();
    } else if (!_clock.isAnimating) {
      _clock.repeat();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [_skyBlue, Color(0xFF0D1838), _midnight],
              stops: [0, 0.45, 1],
            ),
          ),
        ),
        Positioned(
          top: -160,
          left: -80,
          right: -80,
          height: 460,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(colors: [_cobalt.withValues(alpha: 0.35), _cobalt.withValues(alpha: 0)]),
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: ExcludeSemantics(child: RepaintBoundary(child: CustomPaint(painter: _SnowPainter(_clock)))),
          ),
        ),
        widget.child,
      ]);
}

class _SnowPainter extends CustomPainter {
  _SnowPainter(this.clock) : super(repaint: clock);
  final Animation<double> clock;

  // x, phase, size, falls per minute, sway, opacity: fixed, so the snow is the same every launch.
  static final _flakes = () {
    final r = math.Random(26);
    return [
      for (var i = 0; i < 64; i++)
        (r.nextDouble(), r.nextDouble(), [3.0, 4.0, 4.0, 6.0][r.nextInt(4)], 2 + r.nextInt(3), r.nextDouble() * 10, 0.3 + r.nextDouble() * 0.4),
    ];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final tick = clock.value;
    final pen = Paint();
    for (final (x, phase, px, falls, sway, alpha) in _flakes) {
      final y = ((phase + tick * falls) % 1) * (size.height + 24) - 12;
      final dx = math.sin((phase + tick * falls) * math.pi * 2) * sway;
      // Snap to a 2 px grid so every flake is a crisp square.
      final fx = ((x * size.width + dx) / 2).floorToDouble() * 2;
      final fy = (y / 2).floorToDouble() * 2;
      canvas.drawRect(Rect.fromLTWH(fx, fy, px, px), pen..color = const Color(0xFFDCEBFF).withValues(alpha: alpha));
    }
  }

  @override
  bool shouldRepaint(_SnowPainter old) => false;
}

/// Small spaced monospace label.
class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key, this.color = _ice});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Text(text.toUpperCase(), style: _eyebrow(color));
}

TextStyle _eyebrow(Color color) => TextStyle(
    inherit: false,
    fontSize: 11.5,
    height: 1.3,
    letterSpacing: 1.6,
    fontWeight: FontWeight.w600,
    fontFamily: 'monospace',
    fontFamilyFallback: const ['Menlo', 'Consolas', 'Roboto Mono', 'DejaVu Sans Mono'],
    color: color);

/// Rounded outline chip.
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.icon});
  final String text;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: _ice.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: _ice.withValues(alpha: 0.4)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 13, color: _ice), const SizedBox(width: 6)],
          Flexible(child: Text(text.toUpperCase(), style: _eyebrow(_ice))),
        ]),
      );
}

/// Night-mode colours for the landing screen, whatever the phone's setting.
Widget nightTheme(BuildContext context, Widget child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(platformBrightness: Brightness.dark),
      child: CupertinoTheme(data: CupertinoTheme.of(context).copyWith(brightness: Brightness.dark), child: child),
    );
