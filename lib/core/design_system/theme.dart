import 'package:flutter/material.dart';

class PgTheme {
  static const brand = Color(0xff703d70);
  static const brandStrong = Color(0xff793f73);
  static const brandContainer = Color(0xffecddec);
  static const analyticsCanvas = canvas;
  static const positive = Color(0xff13bd88);
  static const negative = Color(0xffed747b);
  static const canvas = Color(0xfff8f4f8);
  static const lightMainHeader = Color(0xfff1f7ff);
  static const lightCollectionAmount = Color(0xff146c43);
  static const lightExpenseAmount = Color(0xff654592);

  // Refined Warm Charcoal-Plum Dark Palette (Material 3 tonal elevation)
  static const darkCanvas = Color(0xff110e14);
  static const darkSurfaceLow = Color(0xff18141c);
  static const darkHeader = Color(0xff1b1620);
  static const darkCard = Color(0xff201b25);
  static const darkSurfaceContainer = Color(0xff26202c);
  static const darkSurfaceHigh = Color(0xff302937);
  static const darkSurfaceHighest = Color(0xff3b3343);
  static const darkOutline = Color(0xff8f7e99);
  static const darkOutlineVariant = Color(0xff43384b);
  static const darkTextPrimary = Color(0xfff2edf5);
  static const darkTextSecondary = Color(0xffbeb3c6);
  static const darkTealAccent = Color(0xff4fd1c5);
  static const lightTealAccent = Color(0xff0d7c66);
  static const darkGoldAccent = Color(0xfff3c969);
  static const lightGoldAccent = Color(0xffb47b09);

  static Color mainHeaderSurface(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return scheme.brightness == Brightness.light
        ? lightMainHeader
        : scheme.surface;
  }

  static LinearGradient headerGradient(BuildContext context) => LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: Theme.of(context).brightness == Brightness.dark
        ? const [Color(0xff201923), Color(0xff372538), Color(0xff27243c)]
        : const [Color(0xff4a2d4b), Color(0xff704170), Color(0xff514372)],
  );

  static Color availableBedBg(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xff112e24)
      : const Color(0xffe8f7e8);

  static Color availableBedFg(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xff4ade80)
      : const Color(0xff14733b);

  static Color occupiedBedBg(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xff3b1820)
      : const Color(0xffffe9e9);

  static Color occupiedBedFg(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xffff8a95)
      : const Color(0xffa4233d);

  static Color warningBg(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xff3a2a12)
      : const Color(0xfffff4e5);

  static Color warningFg(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xfffbbf24)
      : const Color(0xffb45309);

  static Color infoBg(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xff18283e)
      : const Color(0xffdbe8f7);

  static Color infoFg(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xff7dd3fc)
      : const Color(0xff1d4ed8);

  static Color goldAccent(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? darkGoldAccent
      : lightGoldAccent;

  static Color subtleHeaderBg(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? darkHeader
      : brandContainer;

  static Color cardBg(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? darkCard : Colors.white;

  static Color secondaryBg(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? darkCanvas : canvas;

  static Color skeletonBase(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xff1d1822)
      : const Color(0xffeee4ee);

  static Color skeletonHighlight(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xff2a2331)
      : const Color(0xfff7f1f7);

  static Color tealAccent(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? darkTealAccent
      : lightTealAccent;

  static final _light = _build(Brightness.light);
  static final _dark = _build(Brightness.dark);
  static ThemeData build(Brightness brightness) =>
      brightness == Brightness.dark ? _dark : _light;

  static ThemeData _build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final scheme = dark
        ? const ColorScheme(
            brightness: Brightness.dark,
            primary: Color(0xffe6b8e0),
            onPrimary: Color(0xff240b24),
            primaryContainer: Color(0xff4a2b4a),
            onPrimaryContainer: Color(0xfffce4fa),
            secondary: darkTealAccent,
            onSecondary: Color(0xff042b28),
            secondaryContainer: Color(0xff133633),
            onSecondaryContainer: Color(0xff99f6e4),
            tertiary: darkGoldAccent,
            onTertiary: Color(0xff382800),
            tertiaryContainer: Color(0xff4d3806),
            onTertiaryContainer: Color(0xfffde68a),
            error: Color(0xffff7b89),
            onError: Color(0xff2b070c),
            errorContainer: Color(0xff451821),
            onErrorContainer: Color(0xffffd9dd),
            surface: darkCard,
            onSurface: darkTextPrimary,
            surfaceDim: darkCanvas,
            surfaceBright: darkSurfaceHighest,
            surfaceContainerLowest: darkCanvas,
            surfaceContainerLow: darkSurfaceLow,
            surfaceContainer: darkSurfaceContainer,
            surfaceContainerHigh: darkSurfaceHigh,
            surfaceContainerHighest: darkSurfaceHighest,
            onSurfaceVariant: darkTextSecondary,
            outline: darkOutline,
            outlineVariant: darkOutlineVariant,
            shadow: Colors.black,
            scrim: Colors.black,
            inverseSurface: darkTextPrimary,
            onInverseSurface: darkCanvas,
            inversePrimary: Color(0xff623062),
          )
        : ColorScheme.fromSeed(
            seedColor: brand,
            brightness: Brightness.light,
            primary: brand,
            onPrimary: Colors.white,
            primaryContainer: brandContainer,
            onPrimaryContainer: const Color(0xff623062),
            surface: Colors.white,
            surfaceDim: canvas,
            surfaceBright: Colors.white,
            surfaceContainerLowest: Colors.white,
            surfaceContainerLow: canvas,
            surfaceContainer: const Color(0xfff2eaf2),
            surfaceContainerHigh: const Color(0xffeee4ee),
            surfaceContainerHighest: brandContainer,
            onSurface: const Color(0xff291d2c),
            onSurfaceVariant: const Color(0xff685565),
            outline: const Color(0xff957f94),
            outlineVariant: const Color(0xffe2d6e2),
            error: const Color(0xffa52548),
          );
    final fieldRadius = BorderRadius.circular(12);
    OutlineInputBorder fieldBorder(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: color, width: width),
        );
    const transitions = PageTransitionsTheme(
      builders: {
        TargetPlatform.android: PgSmoothPageTransitionsBuilder(),
        TargetPlatform.iOS: PgSmoothPageTransitionsBuilder(),
        TargetPlatform.macOS: PgSmoothPageTransitionsBuilder(),
        TargetPlatform.linux: PgSmoothPageTransitionsBuilder(),
        TargetPlatform.windows: PgSmoothPageTransitionsBuilder(),
      },
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: dark ? darkCanvas : canvas,
      pageTransitionsTheme: transitions,
      appBarTheme: AppBarTheme(
        backgroundColor: dark ? darkHeader : brand,
        foregroundColor: dark ? darkTextPrimary : scheme.onPrimary,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: dark ? scheme.primary : Colors.white,
        unselectedLabelColor: dark
            ? darkTextSecondary
            : Colors.white.withValues(alpha: 0.78),
        indicatorColor: dark ? scheme.primary : Colors.white,
        dividerColor: dark
            ? darkOutlineVariant.withValues(alpha: 0.6)
            : Colors.white.withValues(alpha: 0.2),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: dark ? darkHeader : null,
        indicatorColor: dark
            ? scheme.primaryContainer
            : scheme.primaryContainer,
        surfaceTintColor: Colors.transparent,
        iconTheme: dark
            ? WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return IconThemeData(color: scheme.onPrimaryContainer);
                }
                return const IconThemeData(color: darkTextSecondary);
              })
            : null,
        labelTextStyle: dark
            ? WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return TextStyle(
                    color: scheme.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  );
                }
                return const TextStyle(
                  color: darkTextSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                );
              })
            : null,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: dark ? darkCard : scheme.surface,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: dark ? darkOutline : null,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: dark ? darkCard : scheme.surface,
        surfaceTintColor: Colors.transparent,
      ),
      snackBarTheme: dark
          ? SnackBarThemeData(
              backgroundColor: darkSurfaceHighest,
              contentTextStyle: const TextStyle(color: darkTextPrimary),
              actionTextColor: scheme.primary,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            )
          : const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant.withValues(alpha: dark ? 0.75 : 1),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: scheme.primary,
        selectionColor: scheme.primary.withValues(alpha: .28),
        selectionHandleColor: scheme.primary,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: dark
              ? BorderSide(color: darkOutlineVariant.withValues(alpha: 0.65))
              : BorderSide.none,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? darkSurfaceLow : const Color(0xfffcf9fc),
        border: fieldBorder(scheme.outlineVariant),
        enabledBorder: fieldBorder(dark ? darkOutlineVariant : scheme.outline),
        focusedBorder: fieldBorder(scheme.primary, 1.8),
        errorBorder: fieldBorder(scheme.error),
        focusedErrorBorder: fieldBorder(scheme.error, 2),
        disabledBorder: fieldBorder(scheme.outlineVariant),
        labelStyle: TextStyle(color: scheme.onSurfaceVariant),
        hintStyle: TextStyle(color: scheme.onSurfaceVariant),
        prefixIconColor: scheme.onSurfaceVariant,
        suffixIconColor: scheme.onSurfaceVariant,
        errorMaxLines: 3,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          minimumSize: const Size(0, 48),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: dark ? darkOutline : scheme.outline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          minimumSize: const Size(0, 48),
        ),
      ),
      chipTheme: dark
          ? ChipThemeData(
              backgroundColor: darkSurfaceContainer,
              selectedColor: scheme.primaryContainer,
              labelStyle: const TextStyle(color: darkTextPrimary),
              secondaryLabelStyle: TextStyle(
                color: scheme.onPrimaryContainer,
                fontWeight: FontWeight.w600,
              ),
              side: const BorderSide(color: darkOutlineVariant),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            )
          : null,
    );
  }
}

/// Smooth horizontal slide + subtle parallax + fade transition used across all
/// pushed/popped routes so both forward navigation and returning feel fluid.
class PgSmoothPageTransitionsBuilder extends PageTransitionsBuilder {
  const PgSmoothPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return buildSmoothSlideTransition(
      context: context,
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      child: child,
      beginOffset: const Offset(0.12, 0.0),
      parallaxOffset: const Offset(-0.05, 0.0),
      fade: true,
    );
  }
}

Widget buildSmoothSlideTransition({
  required BuildContext context,
  required Animation<double> animation,
  required Animation<double> secondaryAnimation,
  required Widget child,
  required Offset beginOffset,
  Offset parallaxOffset = const Offset(-0.22, 0.0),
  bool fade = false,
}) {
  final primaryCurve = animation.drive(
    CurveTween(curve: Curves.easeInOutCubic),
  );
  final secondaryCurve = secondaryAnimation.drive(
    CurveTween(curve: Curves.easeInOutCubic),
  );

  final incoming = SlideTransition(
    position: Tween<Offset>(
      begin: beginOffset,
      end: Offset.zero,
    ).animate(primaryCurve),
    textDirection: TextDirection.ltr,
    child: fade
        ? FadeTransition(
            opacity: animation.drive(
              CurveTween(
                curve: const Interval(0.0, 0.65, curve: Curves.easeOut),
              ),
            ),
            child: child,
          )
        : child,
  );

  return RepaintBoundary(
    child: SlideTransition(
      position: Tween<Offset>(
        begin: Offset.zero,
        end: parallaxOffset,
      ).animate(secondaryCurve),
      textDirection: TextDirection.ltr,
      child: incoming,
    ),
  );
}
