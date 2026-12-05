import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/app_animations.dart';
import '../theme/app_theme.dart';

/// How much contrast a glass surface guarantees to whatever sits on it.
enum GlassTone {
  /// The historical material: a white gradient over live content. Only for
  /// text that sits on its own opaque child fill.
  subtle,

  /// A flat dark scrim with no white on top, so `textPrimary` and
  /// `textSecondary` clear WCAG AA even when pure white scrolls underneath.
  /// Used by any surface that carries text without its own fill.
  strong,
}

/// Whether the surface pays for a backdrop blur.
enum GlassForm {
  /// Blurs the live content behind the surface. Only worth its cost when
  /// content actually scrolls behind it.
  blur,

  /// Same fill, rim, specular edge and shadow with no `BackdropFilter`,
  /// for a surface over a static background or a live map, where the blur
  /// would sample one colour and only cost a frame.
  flat,
}

/// The app's one frosted material, modelled on Apple's Liquid Glass: the
/// backdrop is blurred, the rim is denser than the middle so the surface reads
/// as a solid slab with thickness, a gradient ring catches light strongest at
/// the upper-left, a specular band runs under the top edge, and a wide soft
/// shadow lifts the whole thing off the page.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.borderRadius = 26,
    this.blur = 28,
    this.padding,
    this.margin,
    this.tint,
    this.borderColor,
    this.shadows,
    this.tone = GlassTone.subtle,
    this.form = GlassForm.blur,
  });

  /// Height of the specular edge, in logical pixels, measured down from the
  /// top rim. `strong` tone must keep at least this much clearance above its
  /// first line of text: the falloff adds white, and `textSecondary` has
  /// almost no headroom over the scrim.
  static const double specularHeight = 10.0;

  /// Opacity of the specular edge [y] px below the rim.
  ///
  /// Single source of truth for the edge: the widget samples this to build
  /// its gradient, so the widget and its documented falloff cannot drift.
  static double specularOpacityAt(double y) {
    if (y >= specularHeight) return 0;
    if (y <= 0) return 1;
    final t = 1 - y / specularHeight;
    return t * t;
  }

  final Widget child;
  final double borderRadius;
  final double blur;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;

  /// Optional colour wash blended into the glass. Defaults to none.
  final Color? tint;
  final Color? borderColor;
  final List<BoxShadow>? shadows;
  final GlassTone tone;
  final GlassForm form;

  /// The top rim light, sampled from [specularOpacityAt] so the falloff the
  /// docs promise is the falloff that ships.
  Gradient get _specular {
    const steps = 4;
    final colors = <Color>[];
    final stops = <double>[];
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      stops.add(t);
      colors.add(
        AppColors.glassHighlight.withValues(
          alpha: specularOpacityAt(t * specularHeight),
        ),
      );
    }
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: colors,
      stops: stops,
    );
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    final body = _body(radius);
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: shadows ?? AppShadows.floating,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: form == GlassForm.blur
            ? BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
                child: body,
              )
            : body,
      ),
    );
  }

  /// Fill, rim, specular and child — the part that is identical in both forms.
  Widget _body(BorderRadius radius) {
    final fill = tone == GlassTone.strong
        ? BoxDecoration(
            borderRadius: radius,
            color: tint ?? AppColors.glassScrim,
            border: Border.all(
              color: borderColor ?? AppColors.glassBorder,
              width: 1,
            ),
          )
        : BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                tint ?? AppColors.glassFillStrong,
                tint?.withValues(alpha: 0.03) ?? const Color(0x08FFFFFF),
              ],
            ),
            border: Border.all(
              color: borderColor ?? AppColors.glassBorder,
              width: 1,
            ),
          );

    // `passthrough` keeps the child on exactly the constraints it has today:
    // the split exists only to order the paints (fill → rim → specular →
    // child), never to change layout.
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(child: Container(decoration: fill)),
        // Edge lightening: the material is denser along its perimeter and
        // clearer in the middle, the single most recognisable glass cue.
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: tone == GlassTone.strong
                      ? const [
                          Color(0x0AFFFFFF),
                          Color(0x00000000),
                          Color(0x1A000000),
                        ]
                      : const [
                          Color(0x1CFFFFFF),
                          Color(0x00FFFFFF),
                          Color(0x14FFFFFF),
                        ],
                  stops: const [0.0, 0.55, 1.0],
                ),
              ),
            ),
          ),
        ),
        // The rim: a 1px ring, brightest where the light hits it (upper-left),
        // faint along the sides and lifting again at the lower-right. A flat
        // white border reads as a sticker; this reads as a bevelled edge.
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _GlassRimPainter(
                radius: borderRadius,
                tone: tone,
                color: borderColor,
              ),
            ),
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: specularHeight,
          child: DecoratedBox(decoration: BoxDecoration(gradient: _specular)),
        ),
        Container(padding: padding, child: child),
      ],
    );
  }
}

/// Paints the hairline rim with a directional gradient so the edge catches
/// light instead of reading as a uniform outline.
class _GlassRimPainter extends CustomPainter {
  _GlassRimPainter({required this.radius, required this.tone, this.color});

  final double radius;
  final GlassTone tone;
  final Color? color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = (Offset.zero & size).deflate(0.5);
    final rrect = RRect.fromRectAndRadius(
      rect,
      Radius.circular(radius <= 0.5 ? 0 : radius - 0.5),
    );
    final base = color ?? AppColors.glassHighlight;
    final strength = tone == GlassTone.strong ? 0.5 : 1.0;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          base.withValues(alpha: 0.52 * strength),
          base.withValues(alpha: 0.10 * strength),
          base.withValues(alpha: 0.06 * strength),
          base.withValues(alpha: 0.30 * strength),
        ],
        stops: const [0.0, 0.42, 0.68, 1.0],
      ).createShader(rect);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _GlassRimPainter oldDelegate) =>
      oldDelegate.radius != radius ||
      oldDelegate.tone != tone ||
      oldDelegate.color != color;
}

/// A circular glass control that stays legible over photos and map tiles.
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
    this.size = 44,
    this.iconSize = 20,
    this.filled = false,
    this.loading = false,
    this.shadows,
    this.form = GlassForm.blur,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback onTap;
  final double size;
  final double iconSize;

  /// Filled controls use the app's white action treatment (one per screen).
  final bool filled;

  /// Renders a determinate-free spinner in place of the icon, for controls
  /// whose work has already started (the map's "go to my location").
  final bool loading;

  /// Drop shadow painted outside the blur, so a control that needs one keeps
  /// it when it migrates onto this class.
  final List<BoxShadow>? shadows;

  /// `flat` skips the backdrop blur for controls that sit on a live map,
  /// where blurring every frame is what makes panning stutter.
  final GlassForm form;

  @override
  Widget build(BuildContext context) {
    final button = PressButton(
      semanticLabel: semanticLabel,
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: filled ? AppColors.action : const Color(0x3D0A0A0B),
          border: Border.all(
            color: filled ? AppColors.action : AppColors.glassBorder,
          ),
        ),
        child: loading
            ? const Padding(
                padding: EdgeInsets.all(14),
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(
                icon,
                size: iconSize,
                color: filled ? AppColors.onAction : AppColors.textPrimary,
              ),
      ),
    );

    final Widget control = filled || form == GlassForm.flat
        ? button
        : ClipOval(
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: button,
            ),
          );

    if (shadows == null && filled) return control;
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: shadows ?? AppShadows.control,
      ),
      child: control,
    );
  }
}
