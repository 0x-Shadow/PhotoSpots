import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/light_state.dart';
import '../utils/solar.dart';

/// A small sun dial for a spot: the sun's arc today, the horizon, and where the
/// sun is right now. Azimuth runs across the dial, elevation up it.
class SunPathDial extends StatelessWidget {
  const SunPathDial({
    super.key,
    required this.latitude,
    required this.longitude,
    this.size = 96,
    this.at,
  });

  final double latitude;
  final double longitude;
  final double size;
  final DateTime? at;

  @override
  Widget build(BuildContext context) {
    final moment = at ?? DateTime.now();
    final light = SolarCalculator.forLocation(
      latitude: latitude,
      longitude: longitude,
      date: moment,
    );
    final status = LightEngine.now(
      latitude: latitude,
      longitude: longitude,
      at: moment,
    );

    return Semantics(
      label:
          'Sun path. ${status.phaseLabel}. '
          '${status.untilLabel == 'now' ? 'Changing now' : '${status.nextLabel} in ${status.untilLabel}'}.',
      child: SizedBox(
        width: size,
        height: size * 0.62,
        child: CustomPaint(
          painter: _SunPathPainter(
            azimuth: LightEngine.sunAzimuth(
              latitude: latitude,
              longitude: longitude,
              at: moment,
            ),
            elevation: LightEngine.sunElevation(
              latitude: latitude,
              longitude: longitude,
              at: moment,
            ),
            isDay: light.sunrise != null && light.sunset != null,
            goldenStart: light.eveningGoldenStart,
            sunset: light.sunset,
          ),
        ),
      ),
    );
  }
}

class _SunPathPainter extends CustomPainter {
  _SunPathPainter({
    required this.azimuth,
    required this.elevation,
    required this.isDay,
    this.goldenStart,
    this.sunset,
  });

  final double azimuth;
  final double elevation;
  final bool isDay;
  final DateTime? goldenStart;
  final DateTime? sunset;

  @override
  void paint(Canvas canvas, Size size) {
    final horizonY = size.height * 0.94;
    final arc = Rect.fromLTRB(
      size.width * 0.06,
      size.height * 0.08,
      size.width * 0.94,
      horizonY * 2 - size.height * 0.08,
    );

    // Horizon.
    final horizonPaint = Paint()
      ..color = AppColors.textFaint.withValues(alpha: 0.45)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(0, horizonY),
      Offset(size.width, horizonY),
      horizonPaint,
    );

    // The arc the sun travels today, east to west over the horizon.
    final arcPaint = Paint()
      ..color = AppColors.star.withValues(alpha: 0.6)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(arc, math.pi, math.pi, false, arcPaint);

    if (!isDay) return;

    // Sun position: azimuth across the dial, elevation lifts it off the arc.
    final x = size.width * (0.08 + 0.84 * (azimuth / 360));
    final arcHeight = arc.height / 2;
    final lift = (elevation.clamp(0.0, 70.0) / 70.0) * arcHeight;
    final baseY = horizonY - 4;
    final y = baseY - lift;

    final glowPaint = Paint()
      ..color = AppColors.star.withValues(alpha: 0.22)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    canvas.drawCircle(Offset(x, y), 7, glowPaint);
    canvas.drawCircle(
      Offset(x, y),
      3.6,
      Paint()..color = elevation > 0 ? AppColors.star : AppColors.textFaint,
    );
  }

  @override
  bool shouldRepaint(covariant _SunPathPainter oldDelegate) =>
      oldDelegate.azimuth != azimuth ||
      oldDelegate.elevation != elevation ||
      oldDelegate.isDay != isDay;
}
