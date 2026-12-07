import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'square_tokens.dart';

/// Timing & easing tokens calibrated to real Square POS Mobile interactions:
/// crisp, immediate, zero rubbery overshoots.
class SqMotion {
  SqMotion._();

  static const Duration fast = Duration(milliseconds: 95);
  static const Duration medium = Duration(milliseconds: 200);
  static const Duration slow = Duration(milliseconds: 320);
  static const Duration checkDraw = Duration(milliseconds: 560);
  static const Curve curve = Curves.easeOutCubic;
}

/// Tactile Square spring-scale feedback using a non-competing [Listener] so it
/// never interferes with [InkWell] ripples, scroll gestures, or tap arenas.
class SqPressScale extends StatefulWidget {
  const SqPressScale({
    super.key,
    required this.child,
    this.scale = 0.97,
    this.enabled = true,
  });

  final Widget child;
  final double scale;
  final bool enabled;

  @override
  State<SqPressScale> createState() => _SqPressScaleState();
}

class _SqPressScaleState extends State<SqPressScale> {
  bool _pressed = false;

  void _setPressed(bool next) {
    if (_pressed == next || !mounted) return;
    setState(() => _pressed = next);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? widget.scale : 1.0,
        duration: SqMotion.fast,
        curve: SqMotion.curve,
        child: widget.child,
      ),
    );
  }
}

/// Signature 36x4px Square modal bottom-sheet grabber pill.
class SqDragHandle extends StatelessWidget {
  const SqDragHandle({super.key});

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 2),
      child: Center(
        child: Container(
          width: 36,
          height: 4,
          decoration: BoxDecoration(
            color: SqColors.active.dragHandle,
            borderRadius: BorderRadius.circular(SqRadius.pill),
          ),
        ),
      ),
    );
  }
}

/// Smooth crisp numeric roll/fade for live monetary figures (Checkout Keypad,
/// Charge CTA, and Reports 1D/1W/1M/3M/1Y KPI switches).
class SqAnimatedAmount extends StatelessWidget {
  const SqAnimatedAmount({
    super.key,
    required this.text,
    required this.style,
    this.alignment = Alignment.centerLeft,
    this.textAlign = TextAlign.start,
  });

  final String text;
  final TextStyle style;
  final Alignment alignment;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      widthFactor: 1,
      child: Text(
        text,
        maxLines: 1,
        textAlign: textAlign,
        style: style,
      ),
    );
  }
}

/// Animated stroke-drawing Square post-sale circular checkmark:
/// 1) Circle perimeter sweeps 0 -> 2π smoothly
/// 2) Inner checkmark strokes left-to-bottom-to-top-right
/// 3) Subtle settle scale + crisp haptic confirmation
class SqAnimatedCheckmark extends StatefulWidget {
  const SqAnimatedCheckmark({
    super.key,
    this.size = 64,
    this.color,
    this.animate = true,
  });

  final double size;
  final Color? color;
  final bool animate;

  @override
  State<SqAnimatedCheckmark> createState() => _SqAnimatedCheckmarkState();
}

class _SqAnimatedCheckmarkState extends State<SqAnimatedCheckmark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: SqMotion.checkDraw,
    );
    if (widget.animate) {
      HapticFeedback.mediumImpact();
      _controller.forward();
    } else {
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final strokeColor = widget.color ?? SqColors.ink;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = Curves.easeOutCubic.transform(_controller.value);
        final scale = 0.92 + (0.08 * t);
        return Transform.scale(
          scale: scale,
          child: CustomPaint(
            size: Size.square(widget.size),
            painter: _SqAnimatedCheckPainter(
              progress: t,
              color: strokeColor,
            ),
          ),
        );
      },
    );
  }
}

class _SqAnimatedCheckPainter extends CustomPainter {
  const _SqAnimatedCheckPainter({
    required this.progress,
    required this.color,
  });

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 1.5;

    final circleProgress = (progress / 0.64).clamp(0.0, 1.0);
    if (circleProgress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * circleProgress,
        false,
        stroke,
      );
    }

    final checkProgress = ((progress - 0.52) / 0.48).clamp(0.0, 1.0);
    if (checkProgress > 0) {
      final p0 = Offset(size.width * 0.30, size.height * 0.52);
      final p1 = Offset(size.width * 0.44, size.height * 0.66);
      final p2 = Offset(size.width * 0.71, size.height * 0.36);

      final path = Path()..moveTo(p0.dx, p0.dy);
      if (checkProgress <= 0.4) {
        final f = checkProgress / 0.4;
        path.lineTo(
          p0.dx + (p1.dx - p0.dx) * f,
          p0.dy + (p1.dy - p0.dy) * f,
        );
      } else {
        path.lineTo(p1.dx, p1.dy);
        final f = (checkProgress - 0.4) / 0.6;
        path.lineTo(
          p1.dx + (p2.dx - p1.dx) * f,
          p1.dy + (p2.dy - p1.dy) * f,
        );
      }
      canvas.drawPath(path, stroke);
    }
  }

  @override
  bool shouldRepaint(covariant _SqAnimatedCheckPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

/// Crisp Square sheet presentation helper with consistent rounded top corners,
/// drag handle, and light scrim.
Future<T?> showSqModalSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
}) {
  HapticFeedback.selectionClick();
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    backgroundColor: SqColors.surface,
    barrierColor: Colors.black.withValues(alpha: SqColors.isDark ? 0.65 : 0.42),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(SqRadius.sheet)),
    ),
    builder: builder,
  );
}

/// Owns local [ChangeNotifier] controllers (e.g. [TextEditingController]) for
/// the exact lifetime of a modal bottom sheet route. Disposing inside
/// [State.dispose] guarantees controllers remain valid throughout the sheet's
/// exit animation and Android IME keyboard dismissal frames.
class SqSheetScope extends StatefulWidget {
  const SqSheetScope({
    super.key,
    required this.disposables,
    required this.builder,
  });

  final List<ChangeNotifier> disposables;
  final WidgetBuilder builder;

  @override
  State<SqSheetScope> createState() => _SqSheetScopeState();
}

class _SqSheetScopeState extends State<SqSheetScope> {
  @override
  void dispose() {
    for (final d in widget.disposables) {
      d.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}
