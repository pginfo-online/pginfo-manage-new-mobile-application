import 'package:flutter/material.dart';

class PgTheme {
  static const brand = Color(0xff703d70);
  static const brandStrong = Color(0xff793f73);
  static const brandContainer = Color(0xffecddec);
  static const analyticsCanvas = canvas;
  static const positive = Color(0xff13bd88);
  static const negative = Color(0xffed747b);
  static const canvas = Color(0xfff8f4f8);
  static const darkCanvas = Color(0xff141218);
  static const darkCard = Color(0xff201d26);
  static const darkHeader = Color(0xff272330);

  static Color availableBedBg(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xff143521)
      : const Color(0xffe8f7e8);

  static Color availableBedFg(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xff4ade80)
      : const Color(0xff14733b);

  static Color occupiedBedBg(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xff3f1a1d)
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
      ? const Color(0xff2d2935)
      : const Color(0xffeee4ee);

  static Color skeletonHighlight(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xff393444)
      : const Color(0xfff7f1f7);

  static ThemeData build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: brand,
      brightness: brightness,
      primary: dark ? const Color(0xffe6b7e0) : brand,
      onPrimary: dark ? const Color(0xff301c32) : Colors.white,
      primaryContainer: dark ? const Color(0xff3c2b40) : brandContainer,
      onPrimaryContainer: dark
          ? const Color(0xfff2c9e9)
          : const Color(0xff623062),
      surface: dark ? darkCard : Colors.white,
      surfaceDim: dark ? darkCanvas : canvas,
      surfaceBright: dark ? const Color(0xff37313e) : Colors.white,
      surfaceContainerLowest: dark ? darkCanvas : Colors.white,
      surfaceContainerLow: dark ? const Color(0xff1a171f) : canvas,
      surfaceContainer: dark
          ? const Color(0xff25212c)
          : const Color(0xfff2eaf2),
      surfaceContainerHigh: dark
          ? const Color(0xff2c2634)
          : const Color(0xffeee4ee),
      surfaceContainerHighest: dark ? const Color(0xff342d3d) : brandContainer,
      onSurface: dark ? const Color(0xfff4edf5) : const Color(0xff291d2c),
      onSurfaceVariant: dark
          ? const Color(0xffc3b8c8)
          : const Color(0xff685565),
      outline: dark ? const Color(0xff817487) : const Color(0xff957f94),
      outlineVariant: dark ? const Color(0xff413848) : const Color(0xffe2d6e2),
      error: dark ? const Color(0xffffa5b7) : const Color(0xffa52548),
    );
    final fieldRadius = BorderRadius.circular(12);
    OutlineInputBorder fieldBorder(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: color, width: width),
        );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: dark ? darkCanvas : canvas,
      appBarTheme: AppBarTheme(
        backgroundColor: dark ? darkHeader : brand,
        foregroundColor: dark ? scheme.onSurface : scheme.onPrimary,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: dark ? scheme.surface : null,
        indicatorColor: scheme.primaryContainer,
        surfaceTintColor: Colors.transparent,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: dark ? scheme.surfaceContainer : scheme.surface,
        surfaceTintColor: Colors.transparent,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: scheme.primary,
        selectionColor: scheme.primary.withValues(alpha: .30),
        selectionHandleColor: scheme.primary,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? scheme.surfaceContainerLow : const Color(0xfffcf9fc),
        border: fieldBorder(scheme.outline),
        enabledBorder: fieldBorder(scheme.outline),
        focusedBorder: fieldBorder(scheme.primary, 2),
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
    );
  }
}
