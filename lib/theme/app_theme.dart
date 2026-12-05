import 'package:flutter/material.dart';

import 'app_animations.dart';

/// PhotoSpot's visual world — near-black ground, raised dark cards,
/// pure white type, hairline borders, white pill actions.
class AppColors {
  AppColors._();

  static const background = Color(0xFF08090B);
  static const surface = Color(0xFF15171B);
  static const surfaceElevated = Color(0xFF202329);
  static const hairline = Color(0x1AFFFFFF);
  static const scrim = Color(0xF215171B);

  static const textPrimary = Color(0xFFF5F5F7);
  static const textSecondary = Color(0xFF9298A3);

  /// Lowest-emphasis type. Tuned so it still clears WCAG AA (4.5:1) on both
  /// the page ground and raised cards: 5.3:1 on [background], 4.8:1 on
  /// [surface]. Anything dimmer than this must not carry text.
  static const textFaint = Color(0xFF7E8490);

  static const action = Color(0xFFF5F5F7);
  static const onAction = Color(0xFF08090B);
  static const accent = Color(0xFF328AFF);
  static const accentSoft = Color(0x29328AFF);

  /// Frosted surfaces. One material everywhere: nav bar, sheets, map chrome
  /// and auth. Keeping the tint neutral is what makes the glass read as glass
  /// rather than a coloured panel.
  ///
  /// The slab is dark but never black: it is nearly opaque at the top, where
  /// type sits, and clears towards the bottom so the blurred, re-saturated
  /// backdrop still shows through. That transparency gradient — not a white
  /// wash — is what makes it read as glass instead of a painted card.
  static const glassFillTop = Color(0xE6191A1E);
  static const glassFillBottom = Color(0xB00D0E11);
  static const glassFill = Color(0x14FFFFFF);
  static const glassFillStrong = Color(0x24FFFFFF);
  static const glassBorder = Color(0x26FFFFFF);
  static const glassHighlight = Color(0x59FFFFFF);
  static const glassScrim = Color(0xE80B0C0E);

  /// Round controls on top of live content: dark enough for a white glyph
  /// over a bright photo, still translucent enough to be the same material.
  static const glassControl = Color(0x8A16171B);

  static const star = Color(0xFFFFB84D);
  static const trending = Color(0xFFFF6B4A);
  static const like = Color(0xFFFF4D6D);
  static const danger = Color(0xFFFF453A);
  static const success = Color(0xFF34C759);

  static const mapBackground = Color(0xFF08090B);

  static const catDate = Color(0xFFFF4D6D);
  static const catFriends = Color(0xFF7C6CFF);
  static const catSunset = Color(0xFFFF9F0A);
  static const catPhoto = Color(0xFF4DA3FF);
  static const catRelax = Color(0xFF34C759);
  static const catNight = Color(0xFFAF7BFF);
}

class AppTheme {
  AppTheme._();

  static ThemeData get dark {
    final base = ThemeData(brightness: Brightness.dark, useMaterial3: false);

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.background,
      colorScheme: base.colorScheme.copyWith(
        primary: AppColors.action,
        onPrimary: AppColors.onAction,
        secondary: AppColors.star,
        surface: AppColors.surface,
        onSurface: AppColors.textPrimary,
        error: AppColors.danger,
      ),
      textTheme: _textTheme(base.textTheme),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: AppColors.textPrimary),
        titleTextStyle: TextStyle(
          fontFamily: 'Inter',
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
          color: AppColors.textPrimary,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.scrim,
        hintStyle: const TextStyle(
          color: AppColors.textFaint,
          fontSize: 15,
          fontFamily: 'Inter',
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.hairline),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: AppColors.glassBorder),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: AppColors.surfaceElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          side: BorderSide(color: AppColors.glassBorder),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.surfaceElevated,
        contentTextStyle: const TextStyle(
          color: AppColors.textPrimary,
          fontFamily: 'Inter',
          fontSize: 13.5,
        ),
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.glassBorder),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.textPrimary,
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: AppColors.textPrimary,
        selectionColor: Color(0x33FFFFFF),
        selectionHandleColor: AppColors.textPrimary,
      ),
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          TargetPlatform.android: const AppPageTransitionsBuilder(),
          TargetPlatform.iOS: const AppPageTransitionsBuilder(),
          TargetPlatform.macOS: const AppPageTransitionsBuilder(),
          TargetPlatform.windows: const AppPageTransitionsBuilder(),
          TargetPlatform.linux: const AppPageTransitionsBuilder(),
          TargetPlatform.fuchsia: const AppPageTransitionsBuilder(),
        },
      ),
    );
  }

  static TextTheme _textTheme(TextTheme base) {
    return base.copyWith(
      displaySmall: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 44,
        height: 1.04,
        fontWeight: FontWeight.w800,
        letterSpacing: -1.8,
        color: AppColors.textPrimary,
      ),
      headlineMedium: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 34,
        height: 1.06,
        fontWeight: FontWeight.w800,
        letterSpacing: -1.2,
        color: AppColors.textPrimary,
      ),
      titleLarge: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 20,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.5,
        color: AppColors.textPrimary,
      ),
      titleMedium: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 17,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: AppColors.textPrimary,
      ),
      titleSmall: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 14,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: AppColors.textPrimary,
      ),
      bodyLarge: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 15.5,
        height: 1.6,
        color: AppColors.textSecondary,
      ),
      bodyMedium: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 14,
        color: AppColors.textSecondary,
      ),
      bodySmall: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 12.5,
        height: 1.45,
        color: AppColors.textSecondary,
      ),
      labelMedium: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
      ),
      labelLarge: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
      ),
    );
  }
}

/// Corner values in use. Rounding is part of the identity — three sizes and a
/// pill, not fourteen one-off numbers.
class AppRadius {
  AppRadius._();

  /// Chips, small controls, tiny media.
  static const sm = 12.0;

  /// Inputs, thumbnails, compact cards.
  static const md = 16.0;

  /// Standard cards.
  static const lg = 20.0;

  /// Large media, floating panels, the spot card.
  static const xl = 26.0;

  static const pill = 999.0;
}

/// The 4pt spacing ladder. Screens pick from here instead of inventing
/// 13/17/23 pixel gaps that no one can reproduce.
class AppSpace {
  AppSpace._();

  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xxl = 28.0;
  static const section = 32.0;
}

/// Three shadows only: things resting on the page, things floating over it,
/// and small round controls. Floating glass gets a wide ambient shadow plus a
/// tight contact shadow — one blurred blob reads as a drop shadow, the pair
/// reads as an object sitting above the page.
class AppShadows {
  AppShadows._();

  static const card = <BoxShadow>[
    BoxShadow(
      color: Color(0x4D000000),
      blurRadius: 24,
      spreadRadius: -8,
      offset: Offset(0, 10),
    ),
  ];

  /// Floating glass. A wide, very soft ambient shadow plus a tight contact
  /// shadow — the pair is what reads as a slab hovering above the page. Values
  /// stay low-opacity on purpose: a dark, heavy shadow is what makes glass look
  /// like a sticker.
  static const floating = <BoxShadow>[
    BoxShadow(
      color: Color(0x38000000),
      blurRadius: 34,
      spreadRadius: -16,
      offset: Offset(0, 16),
    ),
    BoxShadow(
      color: Color(0x1F000000),
      blurRadius: 6,
      spreadRadius: -2,
      offset: Offset(0, 2),
    ),
  ];

  /// Round floating controls: the same idea at a smaller scale.
  static const control = <BoxShadow>[
    BoxShadow(
      color: Color(0x4D000000),
      blurRadius: 18,
      spreadRadius: -6,
      offset: Offset(0, 7),
    ),
    BoxShadow(
      color: Color(0x1F000000),
      blurRadius: 4,
      spreadRadius: -1,
      offset: Offset(0, 1),
    ),
  ];
}

/// Shared chrome metrics. The tab bar is opaque and lives outside the body,
/// so pages pad for breathing room, never to clear the bar.
class AppLayout {
  AppLayout._();

  static const radiusCard = AppRadius.lg;
  static const pagePad = EdgeInsets.symmetric(horizontal: 20);
  static const minTapTarget = 48.0;

  /// Height of the floating bar's capsule — the glass itself, excluding the
  /// room the raised Add disc needs above it and the system gesture inset.
  static const navBarHeight = 76.0;

  /// Air between the physical bottom and the capsule: the bar floats, so it
  /// never touches an edge.
  static const navBarLift = 10.0;

  /// How far the Add disc rises above the capsule. Doubles as the bar's own
  /// top padding, so the disc breaks the material without ever overflowing the
  /// bar's layout box — and therefore without perturbing the body's inset.
  static const navBarAddOverhang = 10.0;

  /// Air on the left and right of the capsule.
  static const navBarSideMargin = 16.0;

  /// Air above the whole bar, added by the shell so the last row of a
  /// scrollable tab stops clear of the raised disc.
  static const navBarClearance = 16.0;

  /// The selection indicator that slides behind the bar's active icon:
  /// wider and taller than the icon it lights, so it reads as a lit slot
  /// rather than a highlight drawn tight around the glyph.
  static const navIndicatorW = 64.0;
  static const navIndicatorH = 34.0;

  /// Distance from the capsule's top rim to the indicator.
  ///
  /// Derived, not measured: each item centres a 28px icon box, a 3px gap and
  /// its label inside the 76px capsule, putting the icon's centre at 29.9px —
  /// so a 34px pill starting at 13px lands on it (30px), while the icon's own
  /// top edge sits 19px down, clear of the 10px specular.
  static const navIndicatorTop = 13.0;

  /// Diameter of the Add disc.
  static const addButtonSize = 56.0;

  /// Bottom padding for scrollable pages.
  static const pageBottomPad = AppSpace.section;

  /// Distance from the physical bottom to the top of the whole bar widget:
  /// lift + capsule + the room the raised Add disc needs above it, plus the
  /// system gesture inset.
  ///
  /// Reads [MediaQuery.viewPaddingOf], never [MediaQuery.paddingOf]. The shell
  /// runs `extendBody: true`, and Scaffold *replaces* `MediaQuery.padding.bottom`
  /// inside the body with the bar's own height — reading `padding` here would
  /// count the bar twice and park anything positioned from this figure ~96px
  /// too high. `viewPadding` is the raw system inset, and Scaffold does not
  /// rewrite it.
  static double floatingBarTopOf(BuildContext context) =>
      navBarLift +
      navBarHeight +
      navBarAddOverhang +
      MediaQuery.viewPaddingOf(context).bottom;
}

/// The app's one push transition: a small lift and fade, identical on every
/// platform. Replaces FadeUpwards so navigation reads the same on iOS and
/// Android.
class AppPageTransitionsBuilder extends PageTransitionsBuilder {
  const AppPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> page,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.06),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: animation, curve: AppMotion.easeOut)),
        child: child,
      ),
    );
  }
}
