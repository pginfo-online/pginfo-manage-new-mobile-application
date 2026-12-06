import 'package:flutter/material.dart';

class PgTheme {
  static const brand = Color(0xff703d70);
  static const brandStrong = Color(0xff793f73);
  static const brandContainer = Color(0xffecddec);
  static const analyticsCanvas = canvas;
  static const positive = Color(0xff13bd88);
  static const negative = Color(0xffed747b);
  static const canvas = Color(0xfff8f4f8);

  // Dark theme palette derived from the reference Mobile OTP Login (matte carbon
  // black canvas, elevated charcoal surfaces, crisp white high-contrast CTAs,
  // and muted slate secondary text). Light theme retains the existing palette.
  static const darkCanvas = Color(0xff0b0b0d);
  static const darkCard = Color(0xff151519);
  static const darkHeader = Color(0xff101014);
  static const darkSurfaceLow = Color(0xff111114);
  static const darkSurfaceContainer = Color(0xff1c1c21);
  static const darkSurfaceHigh = Color(0xff232329);
  static const darkSurfaceHighest = Color(0xff2c2c34);
  static const darkOutline = Color(0xff3a3a42);
  static const darkOutlineVariant = Color(0xff25252c);
  static const darkTextPrimary = Color(0xfff5f5f7);
  static const darkTextSecondary = Color(0xff8e8e93);
  static const darkTealAccent = Color(0xff14b8a6);
  static const lightTealAccent = Color(0xff0d7c66);

  static Color availableBedBg(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xff102b20)
      : const Color(0xffe8f7e8);

  static Color availableBedFg(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xff4ade80)
      : const Color(0xff14733b);

  static Color occupiedBedBg(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xff331518)
      : const Color(0xffffe9e9);

  static Color occupiedBedFg(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xfff87171)
      : const Color(0xffa4233d);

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
      ? const Color(0xff1b1b20)
      : const Color(0xffeee4ee);

  static Color skeletonHighlight(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xff282830)
      : const Color(0xfff7f1f7);

  static Color tealAccent(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? darkTealAccent
      : lightTealAccent;

  static ThemeData build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final scheme = dark
        ? const ColorScheme(
            brightness: Brightness.dark,
            primary: Colors.white,
            onPrimary: Color(0xff0b0b0d),
            primaryContainer: darkSurfaceHigh,
            onPrimaryContainer: darkTextPrimary,
            secondary: darkTealAccent,
            onSecondary: Color(0xff042f2e),
            secondaryContainer: Color(0xff122b28),
            onSecondaryContainer: Color(0xff5eead4),
            tertiary: Color(0xff34d399),
            onTertiary: Color(0xff052e16),
            tertiaryContainer: Color(0xff132a21),
            onTertiaryContainer: Color(0xffa7f3d0),
            error: Color(0xffff6b7a),
            onError: Color(0xff2b070c),
            errorContainer: Color(0xff3d141b),
            onErrorContainer: Color(0xffffd6da),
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
            inversePrimary: Color(0xff0b0b0d),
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
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: dark ? darkHeader : null,
        indicatorColor: dark ? darkSurfaceHigh : scheme.primaryContainer,
        surfaceTintColor: Colors.transparent,
        iconTheme: dark
            ? WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return const IconThemeData(color: Colors.white);
                }
                return const IconThemeData(color: darkTextSecondary);
              })
            : null,
        labelTextStyle: dark
            ? WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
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
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: dark ? darkCard : scheme.surface,
        surfaceTintColor: Colors.transparent,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant.withValues(alpha: dark ? 0.85 : 1),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: dark ? Colors.white : scheme.primary,
        selectionColor: scheme.primary.withValues(alpha: .28),
        selectionHandleColor: dark ? Colors.white : scheme.primary,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: dark
              ? BorderSide(color: darkOutlineVariant.withValues(alpha: 0.7))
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
              selectedColor: Colors.white,
              labelStyle: const TextStyle(color: darkTextPrimary),
              secondaryLabelStyle: const TextStyle(
                color: darkCanvas,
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
      beginOffset: const Offset(1.0, 0.0),
      parallaxOffset: const Offset(-0.22, 0.0),
    );
  }
}

Widget buildSmoothSlideTransition({
  required BuildContext context,
  required Animation<double> animation,
  required Animation<double> secondaryAnimation,
  required Widget child,
  required Offset beginOffset,
  Offset parallaxOffset = const Offset(-0.20, 0.0),
  bool fade = false,
}) {
  final primaryCurve = CurvedAnimation(
    parent: animation,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeOutCubic,
  );
  final secondaryCurve = CurvedAnimation(
    parent: secondaryAnimation,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeOutCubic,
  );

  final incoming = SlideTransition(
    position: Tween<Offset>(begin: beginOffset, end: Offset.zero).animate(
      primaryCurve,
    ),
    textDirection: TextDirection.ltr,
    child: fade
        ? FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: const Interval(0.0, 0.75, curve: Curves.easeOut),
              reverseCurve: Curves.easeIn,
            ),
            child: child,
          )
        : child,
  );

  return RepaintBoundary(
    child: SlideTransition(
      position: Tween<Offset>(begin: Offset.zero, end: parallaxOffset).animate(
        secondaryCurve,
      ),
      textDirection: TextDirection.ltr,
      child: incoming,
    ),
  );
}
