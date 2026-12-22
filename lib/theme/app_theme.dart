import 'package:flutter/material.dart';

/// The app runs in two derivations of one system.
///
/// [light] uses cool daylight, white surfaces and blue accents. [dark] is the
/// night rendering with an ink-blue
/// ground, translucent charcoal glass, lifted white type and one blue signal.
/// A dark mode is a second designed rendering, never an inversion: every
/// token is re-derived, never flipped.
enum AppAppearance { light, dark }

/// One complete set of colour tokens. Every screen reads colours through
/// [AppColors], which forwards to the active palette, so switching appearance
/// repaints the whole app without touching call sites.
class AppPalette {
  const AppPalette({
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.hairline,
    required this.scrim,
    required this.textPrimary,
    required this.textSecondary,
    required this.textFaint,
    required this.action,
    required this.onAction,
    required this.accent,
    required this.accentSoft,
    required this.glassFillTop,
    required this.glassFillBottom,
    required this.glassFill,
    required this.glassFillStrong,
    required this.glassBorder,
    required this.glassHighlight,
    required this.glassScrim,
    required this.glassControl,
    required this.star,
    required this.trending,
    required this.like,
    required this.danger,
    required this.success,
    required this.mapBackground,
    required this.catDate,
    required this.catFriends,
    required this.catSunset,
    required this.catPhoto,
    required this.catRelax,
    required this.catNight,
  });

  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color hairline;
  final Color scrim;
  final Color textPrimary;
  final Color textSecondary;
  final Color textFaint;
  final Color action;
  final Color onAction;
  final Color accent;
  final Color accentSoft;
  final Color glassFillTop;
  final Color glassFillBottom;
  final Color glassFill;
  final Color glassFillStrong;
  final Color glassBorder;
  final Color glassHighlight;
  final Color glassScrim;
  final Color glassControl;
  final Color star;
  final Color trending;
  final Color like;
  final Color danger;
  final Color success;
  final Color mapBackground;
  final Color catDate;
  final Color catFriends;
  final Color catSunset;
  final Color catPhoto;
  final Color catRelax;
  final Color catNight;

  /// Cool daylight: pale blue-white ground, white cards, one blue signal. The
  /// daytime rendering of the reference design.
  static const light = AppPalette(
    background: Color(0xFFF4F6FB),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFFBFCFE),
    hairline: Color(0xFFE4E9F1),
    scrim: Color(0xF7FFFFFF),
    textPrimary: Color(0xFF141821),
    textSecondary: Color(0xFF5B6472),
    textFaint: Color(0xFF626B79),
    action: Color(0xFF1B2230),
    onAction: Color(0xFFFFFFFF),
    accent: Color(0xFF2865E3),
    accentSoft: Color(0x1F2865E3),
    glassFillTop: Color(0xF2FFFFFF),
    glassFillBottom: Color(0xD9FFFFFF),
    glassFill: Color(0x14FFFFFF),
    glassFillStrong: Color(0x24FFFFFF),
    glassBorder: Color(0xFFE3E8F1),
    glassHighlight: Color(0xCCFFFFFF),
    glassScrim: Color(0xF2FBFCFF),
    glassControl: Color(0xE6FFFFFF),
    star: Color(0xFFF2B23E),
    trending: Color(0xFFE2542B),
    like: Color(0xFFE03E5C),
    danger: Color(0xFFD92D20),
    success: Color(0xFF12B76A),
    mapBackground: Color(0xFFE8EEF6),
    catDate: Color(0xFFD1495B),
    catFriends: Color(0xFF5B6BE0),
    catSunset: Color(0xFFE08A1E),
    catPhoto: Color(0xFF2F6FED),
    catRelax: Color(0xFF1F9D6B),
    catNight: Color(0xFF7B5BE0),
  );

  /// Ink-blue night. Ground is tinted toward blue, never black; type is tinted
  /// white, never pure white; cards sit lighter than the ground; one blue
  /// signal replaces terracotta so the signal survives on a dark field.
  static const dark = AppPalette(
    background: Color(0xFF0B0F17),
    surface: Color(0xFF151B26),
    surfaceElevated: Color(0xFF1B2331),
    hairline: Color(0x1FFFFFFF),
    scrim: Color(0xF20B0F17),
    textPrimary: Color(0xFFF2F5FA),
    textSecondary: Color(0xFFA9B2C1),
    textFaint: Color(0xFF8E98A8),
    action: Color(0xFF202836),
    onAction: Color(0xFFF2F5FA),
    accent: Color(0xFF4C8DFF),
    accentSoft: Color(0x264C8DFF),
    glassFillTop: Color(0xE6161D29),
    glassFillBottom: Color(0xCC10151F),
    glassFill: Color(0x12FFFFFF),
    glassFillStrong: Color(0x1FFFFFFF),
    glassBorder: Color(0x24FFFFFF),
    glassHighlight: Color(0x40FFFFFF),
    glassScrim: Color(0xF210151F),
    glassControl: Color(0xD91A2130),
    star: Color(0xFFF5C451),
    trending: Color(0xFFFF8A6B),
    like: Color(0xFFFF6B8A),
    danger: Color(0xFFFF7070),
    success: Color(0xFF4ADE80),
    mapBackground: Color(0xFF0D1219),
    catDate: Color(0xFFFF7A8C),
    catFriends: Color(0xFFA99BFF),
    catSunset: Color(0xFFFFAA5C),
    catPhoto: Color(0xFF6FA8FF),
    catRelax: Color(0xFF6ED49A),
    catNight: Color(0xFFC08CFF),
  );

  static AppPalette forAppearance(AppAppearance appearance) =>
      appearance == AppAppearance.dark ? dark : light;
}

/// Colour names every screen already uses. Reading one returns the value from
/// the active palette; [use] swaps the palette when the appearance changes.
class AppColors {
  AppColors._();

  static AppAppearance _appearance = AppAppearance.dark;
  static AppPalette _palette = AppPalette.dark;

  static AppAppearance get appearance => _appearance;
  static bool get isDark => _appearance == AppAppearance.dark;

  /// Switches the active palette. The app rebuilds from the settings screen,
  /// which watches [SettingsState], so no manual repaint is needed.
  static void use(AppAppearance appearance) {
    _appearance = appearance;
    _palette = AppPalette.forAppearance(appearance);
  }

  // Ground and surface.
  static Color get background => _palette.background;
  static Color get surface => _palette.surface;
  static Color get surfaceElevated => _palette.surfaceElevated;
  static Color get hairline => _palette.hairline;
  static Color get scrim => _palette.scrim;

  // Type.
  static Color get textPrimary => _palette.textPrimary;
  static Color get textSecondary => _palette.textSecondary;
  static Color get textFaint => _palette.textFaint;

  // Actions and signals.
  static Color get action => _palette.action;
  static Color get onAction => _palette.onAction;
  static Color get accent => _palette.accent;

  /// The navigation add action keeps the daylight blue in both appearances.
  static Color get navAdd => AppPalette.light.accent;
  static Color get onNavAdd => AppPalette.light.onAction;
  static Color get accentSoft => _palette.accentSoft;

  // Frosted material.
  static Color get glassFillTop => _palette.glassFillTop;
  static Color get glassFillBottom => _palette.glassFillBottom;
  static Color get glassFill => _palette.glassFill;
  static Color get glassFillStrong => _palette.glassFillStrong;
  static Color get glassBorder => _palette.glassBorder;
  static Color get glassHighlight => _palette.glassHighlight;
  static Color get glassScrim => _palette.glassScrim;
  static Color get glassControl => _palette.glassControl;

  // Fixed signals, re-derived per mode.
  static Color get star => _palette.star;
  static Color get trending => _palette.trending;
  static Color get like => _palette.like;
  static Color get danger => _palette.danger;
  static Color get success => _palette.success;
  static Color get mapBackground => _palette.mapBackground;

  // Topic colours.
  static Color get catDate => _palette.catDate;
  static Color get catFriends => _palette.catFriends;
  static Color get catSunset => _palette.catSunset;
  static Color get catPhoto => _palette.catPhoto;
  static Color get catRelax => _palette.catRelax;
  static Color get catNight => _palette.catNight;

  /// The page ground as a gradient. In light mode both stops are the same
  /// paper, so every screen that paints it stays flat; in dark mode the top
  /// lifts a little, which is what stops a full-bleed photo from ending on a
  /// hard edge.
  static LinearGradient get groundGradient => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: isDark
        ? const [Color(0xFF121A29), Color(0xFF0B0F17)]
        : const [Color(0xFFF7F9FD), Color(0xFFF1F4FA)],
  );
}

class AppTheme {
  AppTheme._();

  /// Kept for existing call sites and tests; the app now asks for a theme by
  /// appearance so both modes come from the same builder.
  static ThemeData get dark => forAppearance(AppAppearance.dark);
  static ThemeData get light => forAppearance(AppAppearance.light);

  static ThemeData forAppearance(AppAppearance appearance) {
    final isDark = appearance == AppAppearance.dark;
    final palette = AppPalette.forAppearance(appearance);
    final base = ThemeData(
      brightness: isDark ? Brightness.dark : Brightness.light,
      useMaterial3: false,
    );

    return base.copyWith(
      scaffoldBackgroundColor: palette.background,
      canvasColor: palette.background,
      dividerColor: palette.hairline,
      colorScheme: base.colorScheme.copyWith(
        brightness: isDark ? Brightness.dark : Brightness.light,
        primary: palette.action,
        onPrimary: palette.onAction,
        secondary: palette.accent,
        surface: palette.surface,
        onSurface: palette.textPrimary,
        error: palette.danger,
      ),
      textTheme: _textTheme(base.textTheme, palette),
      // Text buttons carry the one signal colour, not the strong action fill.
      // `primary` is the near-black action, which made "View on map" and other
      // text buttons read dimmer in dark mode than in light mode.
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.accent,
          textStyle: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: palette.textPrimary),
        titleTextStyle: TextStyle(
          fontFamily: 'Inter',
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
          color: palette.textPrimary,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surface,
        labelStyle: TextStyle(
          color: palette.textSecondary,
          fontSize: 14,
          fontFamily: 'Inter',
        ),
        hintStyle: TextStyle(
          color: palette.textFaint,
          fontSize: 15,
          fontFamily: 'Inter',
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: palette.hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: palette.hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: palette.accent, width: 1.4),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: palette.glassBorder),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: palette.surfaceElevated,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadius.card),
          ),
          side: BorderSide(color: palette.glassBorder),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: palette.action,
        contentTextStyle: TextStyle(
          color: palette.onAction,
          fontFamily: 'Inter',
          fontSize: 13.5,
        ),
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: palette.glassBorder),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: palette.textPrimary,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: palette.textPrimary,
        selectionColor: palette.accentSoft,
        selectionHandleColor: palette.accent,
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
}

TextTheme _textTheme(TextTheme base, AppPalette palette) {
  return base.copyWith(
    displaySmall: TextStyle(
      fontFamily: 'Inter',
      fontSize: 40,
      height: 1.05,
      fontWeight: FontWeight.w700,
      letterSpacing: -1.2,
      color: palette.textPrimary,
    ),
    headlineMedium: TextStyle(
      fontFamily: 'Inter',
      fontSize: 28,
      height: 1.15,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.8,
      color: palette.textPrimary,
    ),
    titleLarge: TextStyle(
      fontFamily: 'Inter',
      fontSize: 20,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.4,
      color: palette.textPrimary,
    ),
    titleMedium: TextStyle(
      fontFamily: 'Inter',
      fontSize: 17,
      height: 1.3,
      fontWeight: FontWeight.w600,
      color: palette.textPrimary,
    ),
    titleSmall: TextStyle(
      fontFamily: 'Inter',
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: palette.textPrimary,
    ),
    bodyLarge: TextStyle(
      fontFamily: 'Inter',
      fontSize: 15,
      height: 1.5,
      fontWeight: FontWeight.w400,
      color: palette.textSecondary,
    ),
    bodyMedium: TextStyle(
      fontFamily: 'Inter',
      fontSize: 14,
      height: 1.45,
      color: palette.textSecondary,
    ),
    bodySmall: TextStyle(
      fontFamily: 'Inter',
      fontSize: 12.5,
      height: 1.4,
      fontWeight: FontWeight.w400,
      color: palette.textSecondary,
    ),
    labelMedium: TextStyle(
      fontFamily: 'Inter',
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: palette.textPrimary,
    ),
    labelLarge: TextStyle(
      fontFamily: 'Inter',
      fontSize: 13,
      height: 1.3,
      fontWeight: FontWeight.w600,
      color: palette.textPrimary,
    ),
  );
}

/// Corner values in use. Rounding is part of the identity — three sizes and a
/// pill, not fourteen one-off numbers.
class AppRadius {
  AppRadius._();

  static const card = 20.0;
  static const control = 14.0;
  static const sm = 12.0;
  static const md = control;
  static const lg = card;
  static const xl = card;
  static const pill = 999.0;
}

/// The 4pt spacing ladder.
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

/// Shared elevation geometry with palette-appropriate shadow opacity.
class AppShadows {
  AppShadows._();

  static Color _ink(int light, int dark) =>
      Color(AppColors.isDark ? dark : light);

  static List<BoxShadow> get card => [
    BoxShadow(
      color: _ink(0x14101822, 0x30000000),
      blurRadius: 26,
      spreadRadius: -10,
      offset: const Offset(0, 10),
    ),
  ];

  static List<BoxShadow> get floating => [
    BoxShadow(
      color: _ink(0x1A101822, 0x33000000),
      blurRadius: 34,
      spreadRadius: -16,
      offset: const Offset(0, 16),
    ),
    BoxShadow(
      color: _ink(0x0F101822, 0x24000000),
      blurRadius: 6,
      spreadRadius: -2,
      offset: const Offset(0, 2),
    ),
  ];

  static List<BoxShadow> get control => [
    BoxShadow(
      color: _ink(0x1F101822, 0x40000000),
      blurRadius: 18,
      spreadRadius: -6,
      offset: const Offset(0, 7),
    ),
    BoxShadow(
      color: _ink(0x0F101822, 0x24000000),
      blurRadius: 4,
      spreadRadius: -1,
      offset: const Offset(0, 1),
    ),
  ];
}

/// Shared chrome metrics. The tab bar is a floating glass capsule that lives
/// outside the body, so pages pad for breathing room, never to clear the bar.
class AppLayout {
  AppLayout._();

  static const radiusCard = AppRadius.card;
  static const pagePad = EdgeInsets.symmetric(horizontal: 20);
  static const minTapTarget = 48.0;

  /// Height of the floating bar's capsule.
  static const navBarHeight = 68.0;

  /// Air between the physical bottom and the capsule.
  static const navBarLift = 8.0;

  /// Air on the left and right of the capsule.
  static const navBarSideMargin = 14.0;

  /// Air above the whole bar, added by the shell so the last row of a
  /// scrollable tab stops clear of the capsule.
  static const navBarClearance = 12.0;

  /// The publish action sits inside the dock.
  static const navBarAddLift = 0.0;

  /// The thin lit bar over the active destination.
  static const navIndicatorW = 18.0;
  static const navIndicatorH = 3.0;

  /// Kept so older layouts and tests still compile.
  static const navBarAddOverhang = 0.0;
  static const addButtonSize = 52.0;
  static const navIndicatorTop = 8.0;

  static const pageBottomPad = AppSpace.section;

  /// Distance from the physical bottom to the top of the whole bar widget,
  /// including the round add control that rises above the capsule.
  static double floatingBarTopOf(BuildContext context) =>
      navBarLift +
      navBarHeight +
      navBarAddLift +
      MediaQuery.viewPaddingOf(context).bottom;
}

/// The app's one push transition. The redesign removes decorative motion:
/// screens appear immediately, and only motion the user asked for (a drag,
/// a map pan) moves.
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
    return child;
  }
}
