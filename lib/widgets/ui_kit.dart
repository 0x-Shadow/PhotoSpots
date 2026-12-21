import 'package:flutter/material.dart';

import '../theme/app_animations.dart';
import '../theme/app_theme.dart';

/// The app's card surface.
///
/// Day: white glass on warm paper, with one soft shadow. Night: a raised
/// charcoal slab with a hairline rim and no shadow — on a dark ground,
/// elevation is lightness, not shade.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpace.lg),
    this.margin,
    this.radius = AppRadius.xl,
    this.onTap,
    this.color,
    this.borderColor,
    this.clip = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final bool clip;

  @override
  Widget build(BuildContext context) {
    final decoration = BoxDecoration(
      color: color ?? AppColors.surface,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: borderColor ?? AppColors.hairline),
      boxShadow: AppShadows.card,
    );

    final body = Padding(padding: padding, child: child);

    return Container(
      margin: margin,
      decoration: decoration,
      child: clip
          ? ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: onTap == null
                  ? body
                  : Material(
                      color: Colors.transparent,
                      child: InkWell(onTap: onTap, child: body),
                    ),
            )
          : (onTap == null
                ? body
                : Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(radius),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(onTap: onTap, child: body),
                  )),
    );
  }
}

/// A round glass control for photos, maps and page corners.
class AppRoundButton extends StatelessWidget {
  const AppRoundButton({
    super.key,
    required this.icon,
    required this.onTap,
    required this.label,
    this.size = 44,
    this.iconSize = 20,
    this.filled = false,
    this.badge = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String label;
  final double size;
  final double iconSize;

  /// A filled control uses the action treatment; the rest are glass.
  final bool filled;

  /// A quiet accent dot on the rim, for an unread hint.
  final bool badge;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: PressButton(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: filled ? AppColors.action : AppColors.glassControl,
            border: Border.all(
              color: filled ? AppColors.action : AppColors.glassBorder,
              width: 0.9,
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                icon,
                size: iconSize,
                color: filled ? AppColors.onAction : AppColors.textPrimary,
              ),
              if (badge)
                Positioned(
                  top: size * 0.26,
                  right: size * 0.26,
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

enum AppPillTone {
  /// The one strong action on a screen.
  filled,

  /// Glass on a photo or a card.
  glass,

  /// Text-only, for a secondary action.
  quiet,
}

/// A 48 pt pill action.
class AppPill extends StatelessWidget {
  const AppPill({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.tone = AppPillTone.filled,
    this.height = 48,
    this.expand = false,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final AppPillTone tone;
  final double height;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final filled = tone == AppPillTone.filled;
    final quiet = tone == AppPillTone.quiet;
    final fg = filled
        ? AppColors.onAction
        : (quiet ? AppColors.accent : AppColors.textPrimary);

    final pill = PressButton(
      semanticLabel: label,
      onTap: onTap,
      child: Container(
        height: height,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 22),
        decoration: BoxDecoration(
          // A glass pill sits on the page as often as on a photo. The control
          // fill is dense enough to read as a button on paper, while the photo
          // wash stays light enough to read over a photograph.
          color: filled
              ? AppColors.action
              : (quiet ? Colors.transparent : AppColors.glassControl),
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: filled
              ? null
              : Border.all(
                  color: quiet
                      ? Colors.transparent
                      : AppColors.glassBorder,
                  width: 0.9,
                ),
        ),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 17, color: fg),
              const SizedBox(width: 7),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.1,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return expand ? SizedBox(width: double.infinity, child: pill) : pill;
  }
}

/// The page's first line: a large sentence-case title, one line of context,
/// and an optional trailing control. No tracked-capital eyebrows.
class ScreenTitle extends StatelessWidget {
  const ScreenTitle({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onBack,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (onBack != null) ...[
          AppRoundButton(
            icon: Icons.arrow_back_rounded,
            label: 'Back',
            onTap: onBack!,
            size: 42,
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 30,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -1.0,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 5),
                Text(
                  subtitle!,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13.5,
                    height: 1.35,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 12), trailing!],
      ],
    );
  }
}

/// Sentence-case section heading with an optional text action.
class SectionTitle extends StatelessWidget {
  const SectionTitle({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
    this.padding = const EdgeInsets.only(bottom: 12),
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.3,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null)
            PressButton(
              semanticLabel: actionLabel!,
              onTap: onAction!,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Text(
                  actionLabel!,
                  style: TextStyle(
                    color: AppColors.accent,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A menu row inside a card: tinted glyph, label, optional value, chevron.
class MenuRow extends StatelessWidget {
  const MenuRow({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
    this.subtitle,
    this.trailing,
    this.danger = false,
    this.tint,
    this.showChevron = true,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final String? subtitle;
  final Widget? trailing;
  final bool danger;
  final Color? tint;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final color = danger
        ? AppColors.danger
        : (tint ?? AppColors.textSecondary);

    final row = Container(
      constraints: const BoxConstraints(minHeight: 58),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            height: 34,
            child: Icon(icon, color: color, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: danger ? AppColors.danger : AppColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -0.2,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ],
            ),
          ),
          ?trailing,
          if (showChevron) ...[
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textFaint,
              size: 20,
            ),
          ],
        ],
      ),
    );

    if (onTap == null) return row;
    return PressButton(
      semanticLabel: label,
      onTap: onTap!,
      child: row,
    );
  }
}

/// A group of [MenuRow]s on one card, separated by hairlines.
class MenuCard extends StatelessWidget {
  const MenuCard({super.key, required this.children, this.margin});

  final List<Widget> children;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      margin: margin,
      padding: EdgeInsets.zero,
      radius: AppRadius.xl,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 1,
                indent: 60,
                endIndent: 12,
                color: AppColors.hairline,
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// One number over its label. Used for profile and spot facts.
class StatColumn extends StatelessWidget {
  const StatColumn({
    super.key,
    required this.value,
    required this.label,
    this.icon,
  });

  final String value;
  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 16, color: AppColors.textSecondary),
          const SizedBox(height: 5),
        ],
        Text(
          value,
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 19,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w400,
          ),
        ),
      ],
    );
  }
}
