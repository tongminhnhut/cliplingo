import 'package:cliplingo/core/theme/app_palette.dart';
import 'package:cliplingo/core/theme/glass_tokens.dart';
import 'package:flutter/material.dart';

export 'package:cliplingo/core/theme/glass_tokens.dart' show GlassThemeX;

/// Spacing scale. Use these instead of magic numbers.
abstract final class Spacing {
  static const double s4 = 4;
  static const double s8 = 8;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s24 = 24;
  static const double s32 = 32;

  /// Minimum tap target (accessibility).
  static const double minTapTarget = 48;
}

/// Corner radius scale. Glass surfaces default to `GlassTokens.radius`.
abstract final class Radii {
  static const double small = 12;
  static const double medium = 16;
  static const double large = 20;

  /// Fully rounded (pill) ends.
  static const double pill = 999;
}

/// Material 3 theme built from an explicit warm palette (no seed color;
/// TASK-005 FR1, ADR-0006). Registers [GlassTokens].
abstract final class AppTheme {
  static ThemeData get light => _build(_lightScheme, GlassTokens.light);

  static ThemeData get dark => _build(_darkScheme, GlassTokens.dark);

  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppPaletteLight.primary,
    onPrimary: AppPaletteLight.onPrimary,
    primaryContainer: AppPaletteLight.primaryContainer,
    onPrimaryContainer: AppPaletteLight.onPrimaryContainer,
    secondary: AppPaletteLight.secondary,
    onSecondary: AppPaletteLight.onSecondary,
    secondaryContainer: AppPaletteLight.secondaryContainer,
    onSecondaryContainer: AppPaletteLight.onSecondaryContainer,
    error: AppPaletteLight.error,
    onError: AppPaletteLight.onError,
    errorContainer: AppPaletteLight.errorContainer,
    onErrorContainer: AppPaletteLight.onErrorContainer,
    surface: AppPaletteLight.surface,
    onSurface: AppPaletteLight.onSurface,
    onSurfaceVariant: AppPaletteLight.onSurfaceVariant,
    outline: AppPaletteLight.outline,
    outlineVariant: AppPaletteLight.outlineVariant,
    surfaceContainerLowest: AppPaletteLight.surfaceContainerLowest,
    surfaceContainerLow: AppPaletteLight.surfaceContainerLow,
    surfaceContainer: AppPaletteLight.surfaceContainer,
    surfaceContainerHigh: AppPaletteLight.surfaceContainerHigh,
    surfaceContainerHighest: AppPaletteLight.surfaceContainerHighest,
    inverseSurface: AppPaletteLight.inverseSurface,
    onInverseSurface: AppPaletteLight.onInverseSurface,
    inversePrimary: AppPaletteLight.inversePrimary,
    surfaceTint: Colors.transparent,
  );

  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: AppPaletteDark.primary,
    onPrimary: AppPaletteDark.onPrimary,
    primaryContainer: AppPaletteDark.primaryContainer,
    onPrimaryContainer: AppPaletteDark.onPrimaryContainer,
    secondary: AppPaletteDark.secondary,
    onSecondary: AppPaletteDark.onSecondary,
    secondaryContainer: AppPaletteDark.secondaryContainer,
    onSecondaryContainer: AppPaletteDark.onSecondaryContainer,
    error: AppPaletteDark.error,
    onError: AppPaletteDark.onError,
    errorContainer: AppPaletteDark.errorContainer,
    onErrorContainer: AppPaletteDark.onErrorContainer,
    surface: AppPaletteDark.surface,
    onSurface: AppPaletteDark.onSurface,
    onSurfaceVariant: AppPaletteDark.onSurfaceVariant,
    outline: AppPaletteDark.outline,
    outlineVariant: AppPaletteDark.outlineVariant,
    surfaceContainerLowest: AppPaletteDark.surfaceContainerLowest,
    surfaceContainerLow: AppPaletteDark.surfaceContainerLow,
    surfaceContainer: AppPaletteDark.surfaceContainer,
    surfaceContainerHigh: AppPaletteDark.surfaceContainerHigh,
    surfaceContainerHighest: AppPaletteDark.surfaceContainerHighest,
    inverseSurface: AppPaletteDark.inverseSurface,
    onInverseSurface: AppPaletteDark.onInverseSurface,
    inversePrimary: AppPaletteDark.inversePrimary,
    surfaceTint: Colors.transparent,
  );

  static ThemeData _build(ColorScheme scheme, GlassTokens glass) {
    const pill = StadiumBorder();
    const buttonMinSize = Size.fromHeight(Spacing.minTapTarget);
    const buttonPadding = EdgeInsets.symmetric(horizontal: Spacing.s24);
    return ThemeData(
      colorScheme: scheme,
      // Opaque fallback; screens paint `GlassBackground` behind a
      // transparent `Scaffold`.
      scaffoldBackgroundColor: scheme.surface,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      extensions: [glass],
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: buttonMinSize,
          padding: buttonPadding,
          shape: pill,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: buttonMinSize,
          padding: buttonPadding,
          shape: pill,
          // `primary` (not `brand`) keeps the boundary >= 3:1 (NFR1).
          side: BorderSide(color: scheme.primary),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(Spacing.minTapTarget, Spacing.minTapTarget),
          shape: pill,
        ),
      ),
      cardTheme: CardThemeData(
        color: glass.tint,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(glass.radius),
          side: BorderSide(color: glass.border),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.primaryContainer,
      ),
    );
  }
}
