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

  /// Same fill, border, specular edge and shadow with no `BackdropFilter`,
  /// for a surface over a static background where a blur would sample one
  /// colour and change no pixel.
  flat,
}

/// The app's one frosted material: a real backdrop blur under a neutral white
/// tint with a hairline rim, a specular edge along the top and a soft drop
/// shadow so the surface floats above the page instead of sitting in it.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.borderRadius = 24,
    this.blur = 26,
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
                child: _body(radius),
              )
            : _body(radius),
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
    // the split exists only to order the paints (fill → specular → child),
    // never to change layout.
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(child: Container(decoration: fill)),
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

    final Widget control = filled
        ? button
        : ClipOval(
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: button,
            ),
          );

    if (shadows == null) return control;
    return DecoratedBox(
      decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: shadows!),
      child: control,
    );
  }
}
