import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Compact dual concentric radial gauge for live RAM (outer ring) and CPU
/// (inner ring) usage, designed to fit cleanly inside an AppBar.
///
/// Color thresholds:
/// - Green:  < 50%
/// - Orange: 50% – 75%
/// - Red:    > 75%
class SystemUsageGauge extends StatefulWidget {
  const SystemUsageGauge({super.key});

  @override
  State<SystemUsageGauge> createState() => _SystemUsageGaugeState();
}

class _SystemUsageGaugeState extends State<SystemUsageGauge> {
  static const MethodChannel _channel = MethodChannel(
    'agent_local/system_stats',
  );

  Timer? _timer;
  double _ramPercent = 0;
  double _cpuPercent = 0;
  int _ramUsedMb = 0;
  int _ramTotalMb = 0;

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    if (_isAndroid) {
      _poll();
      _timer = Timer.periodic(const Duration(seconds: 2), (_) => _poll());
    }
  }

  Future<void> _poll() async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'getUsage',
      );
      if (result == null || !mounted) return;
      setState(() {
        _ramPercent = ((result['ramPercent'] as num?)?.toDouble() ?? 0).clamp(
          0,
          100,
        );
        _cpuPercent = ((result['cpuPercent'] as num?)?.toDouble() ?? 0).clamp(
          0,
          100,
        );
        _ramUsedMb = (result['ramUsedMb'] as num?)?.toInt() ?? 0;
        _ramTotalMb = (result['ramTotalMb'] as num?)?.toInt() ?? 0;
      });
    } on PlatformException {
      // Ignore quietly if platform channel unavailable.
    } on MissingPluginException {
      // Ignore quietly in tests / non-Android builds.
    }
  }

  static Color _colorForPercent(double percent) {
    if (percent > 75) return const Color(0xFFE53935); // Red
    if (percent >= 50) return const Color(0xFFFB8C00); // Orange
    return const Color(0xFF43A047); // Green
  }

  void _showDetails() {
    final ramColor = _colorForPercent(_ramPercent);
    final cpuColor = _colorForPercent(_cpuPercent);
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('System Usage'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.memory, color: ramColor, size: 18),
                const SizedBox(width: 8),
                Text(
                  'RAM: ${_ramPercent.round()}%'
                  '${_ramTotalMb > 0 ? ' ($_ramUsedMb / $_ramTotalMb MB)' : ''}',
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.speed, color: cpuColor, size: 18),
                const SizedBox(width: 8),
                Text('CPU: ${_cpuPercent.round()}%'),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'Green < 50%  •  Orange 50–75%  •  Red > 75%',
              style: TextStyle(fontSize: 11, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isAndroid) return const SizedBox.shrink();

    final ramColor = _colorForPercent(_ramPercent);
    final cpuColor = _colorForPercent(_cpuPercent);

    return Tooltip(
      message: 'RAM ${_ramPercent.round()}% • CPU ${_cpuPercent.round()}%',
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: _showDetails,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 30,
                height: 30,
                child: CustomPaint(
                  painter: _DualRadialGaugePainter(
                    outerPercent: _ramPercent,
                    innerPercent: _cpuPercent,
                    outerColor: ramColor,
                    innerColor: cpuColor,
                    trackColor: Theme.of(
                      context,
                    ).colorScheme.outlineVariant.withValues(alpha: 0.45),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'R:${_ramPercent.round()}%',
                    style: TextStyle(
                      fontSize: 9.5,
                      height: 1.05,
                      fontWeight: FontWeight.w600,
                      color: ramColor,
                    ),
                  ),
                  Text(
                    'C:${_cpuPercent.round()}%',
                    style: TextStyle(
                      fontSize: 9.5,
                      height: 1.05,
                      fontWeight: FontWeight.w600,
                      color: cpuColor,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DualRadialGaugePainter extends CustomPainter {
  _DualRadialGaugePainter({
    required this.outerPercent,
    required this.innerPercent,
    required this.outerColor,
    required this.innerColor,
    required this.trackColor,
  });

  final double outerPercent;
  final double innerPercent;
  final Color outerColor;
  final Color innerColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const startAngle = -math.pi / 2; // 12 o'clock
    const maxSweep = 1.5 * math.pi; // 270° radial gauge like reference image

    final outerRadius = (size.width / 2) - 2.5;
    final innerRadius = outerRadius - 5.2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.6
      ..strokeCap = StrokeCap.round;

    final outerPaint = Paint()
      ..color = outerColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.6
      ..strokeCap = StrokeCap.round;

    final innerPaint = Paint()
      ..color = innerColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.6
      ..strokeCap = StrokeCap.round;

    final outerRect = Rect.fromCircle(center: center, radius: outerRadius);
    final innerRect = Rect.fromCircle(center: center, radius: innerRadius);

    // Background tracks.
    canvas.drawArc(outerRect, startAngle, maxSweep, false, trackPaint);
    canvas.drawArc(innerRect, startAngle, maxSweep, false, trackPaint);

    // Active usage arcs.
    final outerSweep = maxSweep * (outerPercent / 100.0).clamp(0.02, 1.0);
    final innerSweep = maxSweep * (innerPercent / 100.0).clamp(0.02, 1.0);

    canvas.drawArc(outerRect, startAngle, outerSweep, false, outerPaint);
    canvas.drawArc(innerRect, startAngle, innerSweep, false, innerPaint);
  }

  @override
  bool shouldRepaint(covariant _DualRadialGaugePainter oldDelegate) =>
      oldDelegate.outerPercent != outerPercent ||
      oldDelegate.innerPercent != innerPercent ||
      oldDelegate.outerColor != outerColor ||
      oldDelegate.innerColor != innerColor;
}
