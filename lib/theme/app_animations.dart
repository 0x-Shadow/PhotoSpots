import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

/// Animation system for PhotoSpot — purposeful motion that explains state,
/// relationship, and hierarchy.
class AppMotion {
  AppMotion._();

  static const Duration instant = Duration(milliseconds: 120);
  static const Duration quick = Duration(milliseconds: 220);
  static const Duration layout = Duration(milliseconds: 340);

  static const Curve easeOut = Curves.easeOutCubic;

  static Duration durationOf(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;

  static Widget transition(
    BuildContext context,
    Animation<double> animation,
    Widget child, {
    bool modal = false,
  }) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final curve = animation.drive(CurveTween(curve: easeOut));
    return FadeTransition(
      opacity: curve,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: Offset(0, modal ? 0.08 : 0.025),
          end: Offset.zero,
        ).animate(curve),
        child: child,
      ),
    );
  }

  /// A short transition preserves context when opening a detail page.
  static PageRouteBuilder<T> slideUp<T>(Widget page) {
    return PageRouteBuilder<T>(
      pageBuilder: (_, _, _) => page,
      transitionDuration: quick,
      reverseTransitionDuration: instant,
      transitionsBuilder: (context, animation, _, child) =>
          transition(context, animation, child),
    );
  }

  static PageRouteBuilder<T> slideUpModal<T>(Widget page) {
    return PageRouteBuilder<T>(
      pageBuilder: (_, _, _) => page,
      transitionDuration: layout,
      reverseTransitionDuration: quick,
      transitionsBuilder: (context, animation, _, child) =>
          transition(context, animation, child, modal: true),
    );
  }

  /// Kept for older screens that asked for a stagger delay.
  static Duration staggerDelay(int index) => Duration.zero;

  /// Hard ceiling on [springSettle]: no spring may make the UI wait longer
  /// than this, however slowly it converges.
  static const Duration springSettleCap = Duration(milliseconds: 420);

  /// How long [description] takes to arrive within [epsilon] of its target —
  /// the first `t` where `|x(t) - 1| < epsilon`, stepped in whole
  /// milliseconds, and never longer than [springSettleCap].
  ///
  /// The bar's indicator uses the result as its controller duration, so the
  /// motion the user sees and the duration this function reports cannot drift
  /// apart.
  static Duration springSettle(
    SpringDescription description, {
    double epsilon = 0.001,
  }) {
    const step = Duration(milliseconds: 1);
    final simulation = SpringSimulation(description, 0, 1, 0);
    var elapsed = Duration.zero;
    while (elapsed < springSettleCap) {
      elapsed += step;
      final seconds = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
      if ((simulation.x(seconds) - 1).abs() < epsilon) return elapsed;
    }
    return springSettleCap;
  }
}

/// Shows its child immediately. The staggered fade-up is gone: lists no longer
/// animate in, so content is never briefly invisible or shifting.
class RevealItem extends StatelessWidget {
  const RevealItem({
    super.key,
    required this.index,
    required this.total,
    required this.child,
  });

  final int index;
  final int total;
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// A tappable surface with haptics, semantics and a brief press response.
class PressButton extends StatefulWidget {
  const PressButton({
    super.key,
    required this.child,
    required this.onTap,
    this.semanticLabel,
    this.enabled = true,
  });

  final Widget child;
  final VoidCallback onTap;
  final String? semanticLabel;
  final bool enabled;

  @override
  State<PressButton> createState() => _PressButtonState();
}

class _PressButtonState extends State<PressButton> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value && widget.enabled) setState(() => _pressed = value);
  }

  void _onTap() {
    if (!widget.enabled) return;
    HapticFeedback.selectionClick();
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.semanticLabel,
      child: FocusableActionDetector(
        enabled: widget.enabled,
        includeFocusSemantics: false,
        mouseCursor: widget.enabled
            ? SystemMouseCursors.click
            : MouseCursor.defer,
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: widget.enabled ? (_) => _setPressed(true) : null,
          onTapUp: widget.enabled ? (_) => _setPressed(false) : null,
          onTapCancel: widget.enabled ? () => _setPressed(false) : null,
          onTap: _onTap,
          child: AnimatedScale(
            scale: _pressed ? 0.97 : 1,
            duration: AppMotion.durationOf(context, AppMotion.instant),
            curve: AppMotion.easeOut,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
