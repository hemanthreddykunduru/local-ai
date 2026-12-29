import 'dart:async';
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// A circular spinning ring with a smooth green → orange → red transition
/// that wraps an icon (e.g., for active Embeddings / KG / LLM tasks).
/// When [alternateChild] is provided and [isActive] is true, it alternates
/// ("flip-flops") between [child] and [alternateChild] with a pinch-and-drop
/// animation.
class ProcessRingIcon extends StatefulWidget {
  const ProcessRingIcon({
    super.key,
    required this.isActive,
    required this.child,
    this.alternateChild,
    this.size = 38.0,
    this.strokeWidth = 2.6,
    this.progress,
    this.tooltip,
    this.onPressed,
  });

  final bool isActive;
  final Widget child;
  final Widget? alternateChild;
  final double size;
  final double strokeWidth;
  final double? progress;
  final String? tooltip;
  final VoidCallback? onPressed;

  @override
  State<ProcessRingIcon> createState() => _ProcessRingIconState();
}

class _ProcessRingIconState extends State<ProcessRingIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _flipTimer;
  bool _showAlternate = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    if (widget.isActive) {
      _controller.repeat();
      _startFlipTimer();
    }
  }

  void _startFlipTimer() {
    _flipTimer?.cancel();
    if (widget.alternateChild == null) return;
    _flipTimer = Timer.periodic(const Duration(milliseconds: 1200), (_) {
      if (!mounted || !widget.isActive) return;
      setState(() => _showAlternate = !_showAlternate);
    });
  }

  void _stopFlipTimer() {
    _flipTimer?.cancel();
    _flipTimer = null;
    if (_showAlternate && mounted) {
      setState(() => _showAlternate = false);
    }
  }

  @override
  void didUpdateWidget(covariant ProcessRingIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !_controller.isAnimating) {
      _controller.repeat();
      _startFlipTimer();
    } else if (!widget.isActive && _controller.isAnimating) {
      _controller.stop();
      _stopFlipTimer();
    } else if (widget.isActive &&
        widget.alternateChild != oldWidget.alternateChild) {
      _startFlipTimer();
    }
  }

  @override
  void dispose() {
    _flipTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final displayedChild =
        (widget.isActive && _showAlternate && widget.alternateChild != null)
        ? KeyedSubtree(
            key: const ValueKey('alt'),
            child: widget.alternateChild!,
          )
        : KeyedSubtree(key: const ValueKey('base'), child: widget.child);

    Widget content = SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (widget.isActive)
            AnimatedBuilder(
              animation: _controller,
              builder: (_, _) => CustomPaint(
                size: Size(widget.size, widget.size),
                painter: _SpinningGradientRingPainter(
                  rotation: _controller.value * 2 * math.pi,
                  strokeWidth: widget.strokeWidth,
                  ringColor: _colorForCycle(_controller.value, widget.progress),
                  progress: widget.progress,
                ),
              ),
            ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 360),
            transitionBuilder: (child, animation) => ScaleTransition(
              scale: CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutBack,
              ),
              child: FadeTransition(opacity: animation, child: child),
            ),
            child: displayedChild,
          ),
        ],
      ),
    );

    if (widget.onPressed != null) {
      content = InkWell(
        customBorder: const CircleBorder(),
        onTap: widget.onPressed,
        child: content,
      );
    }

    if (widget.tooltip != null && widget.tooltip!.isNotEmpty) {
      content = Tooltip(message: widget.tooltip!, child: content);
    }

    return content;
  }
  static Color _colorForCycle(double t, double? progress) {
    // If progress is known, smoothly transition green -> orange -> red.
    final v = (progress ?? t).clamp(0.0, 1.0);
    if (v < 0.5) {
      return Color.lerp(Colors.green, Colors.orange, v / 0.5)!;
    }
    return Color.lerp(Colors.orange, Colors.red, (v - 0.5) / 0.5)!;
  }
}

class _SpinningGradientRingPainter extends CustomPainter {
  _SpinningGradientRingPainter({
    required this.rotation,
    required this.strokeWidth,
    required this.ringColor,
    this.progress,
  });

  final double rotation;
  final double strokeWidth;
  final Color ringColor;
  final double? progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final gradient = SweepGradient(
      transform: GradientRotation(rotation),
      colors: [
        ringColor.withValues(alpha: 0.15),
        ringColor,
      ],
    );

    final paint = Paint()
      ..shader = gradient.createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, paint);

    // Draw progress arc on top when progress is known.
    if (progress != null) {
      final p = progress!.clamp(0.0, 1.0);
      final progressPaint = Paint()
        ..color = ringColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * p,
        false,
        progressPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SpinningGradientRingPainter oldDelegate) =>
      oldDelegate.rotation != rotation ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.ringColor != ringColor ||
      oldDelegate.progress != progress;
}
