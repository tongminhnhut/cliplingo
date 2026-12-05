import 'package:flutter/painting.dart';

/// Raw warm palette (TASK-005, ADR-0006). Only `AppTheme` and `GlassTokens`
/// read these constants; widgets use `Theme.of(context).colorScheme` or
/// `Theme.of(context).glass` instead.
///
/// Every text/background pair is checked against WCAG 2.1 AA in ADR-0006.
/// [brand] fails AA as text and is decorative only.
abstract final class AppPalette {
  /// Reference terracotta (`design/color-reference.jpg`). Decorative only:
  /// gradients and glows, never text or a control's only boundary.
  static const brand = Color(0xFFC4695A);

  /// Video letterbox/pillarbox fill, light theme.
  static const videoBackdropLight = Color(0xFF1F1715);

  /// Video letterbox/pillarbox fill, dark theme.
  static const videoBackdropDark = Color(0xFF000000);
}

/// Light theme colors.
abstract final class AppPaletteLight {
  // Tuned from the spec's #9E4A3A so primary text passes 4.5:1 on every
  // background it can sit on, including the brand glow and the active-line
  // tint (ADR-0006).
  static const primary = Color(0xFF984536);
  static const onPrimary = Color(0xFFFFFFFF);
  static const primaryContainer = Color(0xFFF3D3C9);
  static const onPrimaryContainer = Color(0xFF5A1E14);
  static const secondary = Color(0xFF7D5A50);
  static const onSecondary = Color(0xFFFFFFFF);
  static const secondaryContainer = Color(0xFFF0DDD5);
  static const onSecondaryContainer = Color(0xFF3B2A26);
  static const error = Color(0xFFB3261E);
  static const onError = Color(0xFFFFFFFF);
  static const errorContainer = Color(0xFFF9DEDC);
  static const onErrorContainer = Color(0xFF410E0B);

  static const surface = Color(0xFFF7EFE8);
  static const onSurface = Color(0xFF3B2A26);
  static const onSurfaceVariant = Color(0xFF6E5B55);
  static const outline = Color(0xFF8A736B);
  static const outlineVariant = Color(0xFFD8C2B8);
  static const surfaceContainerLowest = Color(0xFFFFFFFF);
  static const surfaceContainerLow = Color(0xFFFBF5F0);
  static const surfaceContainer = Color(0xFFF5EBE3);
  static const surfaceContainerHigh = Color(0xFFF0E3D9);
  static const surfaceContainerHighest = Color(0xFFEADBD0);
  static const inverseSurface = Color(0xFF3B2A26);
  static const onInverseSurface = Color(0xFFF7EFE8);
  static const inversePrimary = Color(0xFFE8A595);

  /// Background gradient: surface -> reference cream.
  static const backgroundStart = Color(0xFFF7EFE8);
  static const backgroundEnd = Color(0xFFEEDFD3);

  /// Hanzi / vocabulary word accent (replaces red #D32F2F).
  static const Color accent = primary;
}

/// Dark theme colors.
abstract final class AppPaletteDark {
  static const primary = Color(0xFFE8A595);
  static const onPrimary = Color(0xFF5A1E14);
  // Darkened from the spec's #7A3426 so the accent on the active-line tint
  // passes 4.5:1 as normal text (ADR-0006).
  static const primaryContainer = Color(0xFF6E2E22);
  static const onPrimaryContainer = Color(0xFFFFDAD3);
  static const secondary = Color(0xFFE7BDB2);
  static const onSecondary = Color(0xFF442A22);
  static const secondaryContainer = Color(0xFF5D4038);
  static const onSecondaryContainer = Color(0xFFFFDAD3);
  static const error = Color(0xFFF2B8B5);
  static const onError = Color(0xFF601410);
  static const errorContainer = Color(0xFF8C1D18);
  static const onErrorContainer = Color(0xFFF9DEDC);

  static const surface = Color(0xFF2A201D);
  static const onSurface = Color(0xFFF2E6DF);
  static const onSurfaceVariant = Color(0xFFC9B5AD);
  static const outline = Color(0xFFA08C85);
  static const outlineVariant = Color(0xFF52433E);
  static const surfaceContainerLowest = Color(0xFF1A1311);
  static const surfaceContainerLow = Color(0xFF261D1A);
  static const surfaceContainer = Color(0xFF2E2421);
  static const surfaceContainerHigh = Color(0xFF392E2A);
  static const surfaceContainerHighest = Color(0xFF443834);
  static const inverseSurface = Color(0xFFF2E6DF);
  static const onInverseSurface = Color(0xFF3B2A26);
  static const inversePrimary = Color(0xFF984536);

  /// Background gradient: warm near-black -> surface.
  static const backgroundStart = Color(0xFF1F1715);
  static const backgroundEnd = Color(0xFF2A201D);

  /// Hanzi / vocabulary word accent (replaces red #EF9A9A).
  static const Color accent = primary;
}
