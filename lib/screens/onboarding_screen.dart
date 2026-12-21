import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_animations.dart';
import '../theme/app_theme.dart';

/// A short introduction that can also be opened from Settings.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pages = PageController();
  int _index = 0;
  static const _steps = [
    (
      'Explore the map',
      'Find viewpoints near you. Tap a pin to see photos and open the spot.',
    ),
    (
      'Catch the light',
      'Open a spot to see its light forecast and plan your visit around sunrise or sunset.',
    ),
    (
      'Share your view',
      'Add photos, confirm the camera location and describe the spot. Save favorites for later.',
    ),
  ];

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _next() {
    if (_index == _steps.length - 1) {
      widget.onDone();
    } else {
      _pages.animateToPage(
        _index + 1,
        duration: AppMotion.durationOf(context, AppMotion.quick),
        curve: AppMotion.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 12, 0),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: Image.asset(
                        'assets/images/app_icon.png',
                        width: 30,
                        height: 30,
                        cacheWidth: 96,
                        excludeFromSemantics: true,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'photospot.',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: widget.onDone,
                      child: const Text('Skip'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pages,
                  itemCount: _steps.length,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (context, i) => LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(26),
                            child: SizedBox(
                              height: (constraints.maxHeight * 0.53).clamp(
                                120.0,
                                330.0,
                              ),
                              width: double.infinity,
                              child: CustomPaint(
                                painter: _GuideArt(
                                  i,
                                  AppColors.surfaceElevated,
                                  AppColors.hairline,
                                  AppColors.accent,
                                  AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            _steps[i].$1,
                            style: Theme.of(context).textTheme.headlineMedium
                                ?.copyWith(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _steps[i].$2,
                            style: Theme.of(context).textTheme.bodyLarge
                                ?.copyWith(
                                  color: AppColors.textSecondary,
                                  height: 1.45,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 18),
                child: Row(
                  children: [
                    for (var i = 0; i < _steps.length; i++) ...[
                      AnimatedContainer(
                        duration: AppMotion.durationOf(
                          context,
                          AppMotion.instant,
                        ),
                        width: i == _index ? 24 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: i == _index
                              ? AppColors.accent
                              : AppColors.hairline,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    const Spacer(),
                    FilledButton.icon(
                      onPressed: _next,
                      icon: const Icon(Icons.arrow_forward_rounded, size: 19),
                      label: Text(
                        _index == _steps.length - 1 ? 'Explore' : 'Next',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Simple diagrams drawn at the available size, using the active palette.
class _GuideArt extends CustomPainter {
  _GuideArt(this.step, this.surface, this.line, this.accent, this.ink);
  final int step;
  final Color surface, line, accent, ink;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(surface, BlendMode.src);
    canvas.save();
    final scale = math.min(size.width / 320, size.height / 220);
    canvas.translate(
      (size.width - 320 * scale) / 2,
      (size.height - 220 * scale) / 2,
    );
    canvas.scale(scale);
    final stroke = Paint()
      ..color = line
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final color = Paint()..color = accent;
    final dark = Paint()..color = ink;
    if (step == 0) {
      for (var i = 0; i < 7; i++) {
        final x = i * 58.0 - 20;
        canvas.drawPath(
          Path()
            ..moveTo(x, 0)
            ..lineTo(x + 35, 75)
            ..lineTo(x + 10, 145)
            ..lineTo(x + 58, 220),
          stroke,
        );
      }
      for (var i = 0; i < 4; i++) {
        final y = 25.0 + i * 57;
        canvas.drawPath(
          Path()
            ..moveTo(0, y)
            ..lineTo(110, y + 15)
            ..lineTo(220, y - 10)
            ..lineTo(320, y + 8),
          stroke,
        );
      }
      for (final p in [const Offset(91, 83), const Offset(222, 130)]) {
        canvas.drawCircle(p, 18, color);
        canvas.drawCircle(p, 6, Paint()..color = surface);
      }
      canvas.drawCircle(const Offset(157, 155), 8, dark);
    } else if (step == 1) {
      final horizon = Paint()
        ..color = ink
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(const Offset(42, 143), const Offset(278, 143), horizon);
      canvas.drawArc(
        const Rect.fromLTWH(104, 49, 112, 112),
        math.pi,
        math.pi,
        false,
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8,
      );
      for (var i = 1; i < 8; i++) {
        final a = math.pi + i * math.pi / 8;
        canvas.drawLine(
          Offset(160 + 72 * math.cos(a), 105 + 72 * math.sin(a)),
          Offset(160 + 87 * math.cos(a), 105 + 87 * math.sin(a)),
          color,
        );
      }
      canvas.drawPath(
        Path()
          ..moveTo(52, 164)
          ..lineTo(268, 164),
        stroke,
      );
      canvas.drawPath(
        Path()
          ..moveTo(84, 180)
          ..lineTo(236, 180),
        stroke,
      );
    } else {
      final frame = Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(70, 38, 158, 118),
          const Radius.circular(15),
        ),
        stroke,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(89, 55, 158, 118),
          const Radius.circular(15),
        ),
        frame,
      );
      canvas.drawCircle(const Offset(195, 91), 14, color);
      canvas.drawPath(
        Path()
          ..moveTo(101, 151)
          ..lineTo(142, 106)
          ..lineTo(168, 130)
          ..lineTo(190, 113)
          ..lineTo(234, 151),
        frame,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GuideArt old) =>
      old.step != step ||
      old.surface != surface ||
      old.line != line ||
      old.accent != accent ||
      old.ink != ink;
}
