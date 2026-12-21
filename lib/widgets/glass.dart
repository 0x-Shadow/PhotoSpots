import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/app_animations.dart';
import '../theme/app_theme.dart';

/// How much contrast a glass surface guarantees to whatever sits on it.
enum GlassTone {
  /// The historical material: a dark slab that clears towards its bottom edge,
  /// so the colour behind it still reads through. Used where the child carries
  /// its own solid fill (photos, control icons).
  subtle,

  /// An almost-opaque scrim with no see-through gradient, so `textPrimary` and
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
  /// would sample every frame and only cost frames.
  flat,
}

/// The backdrop filter a material is made of.
///
/// Apple's materials also push the colour of the blurred backdrop back up
/// (CSS's `saturate()`). Flutter's `BackdropFilter` only takes an
/// `ImageFilter`, and the only saturation available there is a `ColorFilter`
/// applied to the whole subtree — text included — so this material gets its
/// vibrancy from the fill instead: a neutral dark slab that keeps the colours
/// behind it legible rather than greying them under a white wash.
class GlassMaterial {
  GlassMaterial._();

  static ui.ImageFilter filter(double blur) {
    return ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur);
  }
}

/// The app's one frosted material, modelled on Apple's Liquid Glass: the
/// backdrop is blurred and re-saturated, the rim is a hairline that catches
/// light strongest at the upper-left, a specular band runs under the top edge,
/// and a soft two-layer shadow lifts the slab off the page.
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
    final blurBehind = form == GlassForm.blur && !AppColors.isDark;
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: shadows ?? (AppColors.isDark ? const [] : AppShadows.floating),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: blurBehind
            ? BackdropFilter(filter: GlassMaterial.filter(blur), child: body)
            : body,
      ),
    );
  }

  /// Fill, rim, specular and child — the part that is identical in both forms.
  Widget _body(BorderRadius radius) {
    // Night mode is a solid surface, not glass: translucent slabs on a dark
    // ground turn grey and wash out the content behind them.
    if (AppColors.isDark) {
      return Container(
        padding: padding,
        decoration: BoxDecoration(
          borderRadius: radius,
          color: tint ??
              (tone == GlassTone.strong
                  ? AppColors.surfaceElevated
                  : AppColors.surface),
          border: Border.all(
            color: borderColor ?? AppColors.hairline,
            width: 0.8,
          ),
        ),
        child: child,
      );
    }

    // The hairline is 0.8, not 1: at 2x-3x density a 1px ring reads as a drawn
    // outline, while anything under a device pixel disappears on some panels.
    final fill = tone == GlassTone.strong
        ? BoxDecoration(
            borderRadius: radius,
            color: tint ?? AppColors.glassScrim,
            border: Border.all(
              color: borderColor ?? AppColors.glassBorder,
              width: 0.8,
            ),
          )
        : BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                tint ?? AppColors.glassFillTop,
                tint?.withValues(alpha: 0.62) ?? AppColors.glassFillBottom,
              ],
            ),
            border: Border.all(
              color: borderColor ?? AppColors.glassBorder,
              width: 0.8,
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
                          Color(0x14000000),
                        ]
                      : const [
                          Color(0x12FFFFFF),
                          Color(0x00FFFFFF),
                          Color(0x0CFFFFFF),
                        ],
                  stops: const [0.0, 0.55, 1.0],
                ),
              ),
            ),
          ),
        ),
        // The rim: a hairline ring, brightest where the light hits it
        // (upper-left), faint along the sides and lifting again at the
        // lower-right. A flat white border reads as a sticker; this reads as a
        // bevelled edge.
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
      ..strokeWidth = 0.9
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          base.withValues(alpha: 0.46 * strength),
          base.withValues(alpha: 0.09 * strength),
          base.withValues(alpha: 0.05 * strength),
          base.withValues(alpha: 0.26 * strength),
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
          color: filled ? AppColors.action : AppColors.glassControl,
          border: Border.all(
            color: filled ? AppColors.action : AppColors.glassBorder,
            width: 0.8,
          ),
        ),
        child: loading
            ? Padding(
                padding: EdgeInsets.all(size * 0.29),
                child: const CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(
                icon,
                size: iconSize,
                color: filled ? AppColors.onAction : AppColors.textPrimary,
              ),
      ),
    );

    final Widget control = filled ||
            form == GlassForm.flat ||
            AppColors.isDark
        ? button
        : ClipOval(
            child: BackdropFilter(
              filter: GlassMaterial.filter(20),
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
