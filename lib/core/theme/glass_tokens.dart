import 'dart:ui' show lerpDouble;

import 'package:cliplingo/core/theme/app_palette.dart';
import 'package:flutter/material.dart';

/// Liquid-glass design tokens (TASK-005, ADR-0006), registered on both
/// themes by `AppTheme`. Read them with `Theme.of(context).glass`.
@immutable
final class GlassTokens extends ThemeExtension<GlassTokens> {
  const GlassTokens({
    required this.tint,
    required this.border,
    required this.highlight,
    required this.blurSigma,
    required this.radius,
    required this.shadow,
    required this.brand,
    required this.accent,
    required this.videoBackdrop,
    required this.backgroundGradient,
  });

  /// Glass surface fill, alpha included (about 60%).
  final Color tint;

  /// 1 dp glass border, alpha included.
  final Color border;

  /// Soft top highlight painted over [tint].
  final Gradient highlight;

  /// Blur sigma for `GlassSurface` (NFR2). Lower it here to cut GPU cost
  /// globally.
  final double blurSigma;

  /// Default corner radius of glass surfaces and cards.
  final double radius;

  /// Soft depth under glass surfaces and cards.
  final List<BoxShadow> shadow;

  /// Reference terracotta. **Decorative only** (NFR1): never text and never
  /// a control's only boundary.
  final Color brand;

  /// Hanzi line and vocabulary word color (replaces `lessonAccentColor`).
  final Color accent;

  /// Letterbox/pillarbox fill around a fitted video (FR10).
  final Color videoBackdrop;

  /// Gradient painted by `GlassBackground` behind every screen.
  final Gradient backgroundGradient;

  static const light = GlassTokens(
    tint: Color(0x99FFFFFF),
    border: Color(0x80FFFFFF),
    highlight: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.center,
      colors: [Color(0x66FFFFFF), Color(0x00FFFFFF)],
    ),
    blurSigma: 22,
    radius: 20,
    shadow: [
      BoxShadow(color: Color(0x145A1E14), blurRadius: 24, offset: Offset(0, 8)),
    ],
    brand: AppPalette.brand,
    accent: AppPaletteLight.accent,
    videoBackdrop: AppPalette.videoBackdropLight,
    backgroundGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [AppPaletteLight.backgroundStart, AppPaletteLight.backgroundEnd],
    ),
  );

  static const dark = GlassTokens(
    tint: Color(0x992A201D),
    border: Color(0x1FFFFFFF),
    highlight: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.center,
      colors: [Color(0x14FFFFFF), Color(0x00FFFFFF)],
    ),
    blurSigma: 22,
    radius: 20,
    shadow: [
      BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 8)),
    ],
    brand: AppPalette.brand,
    accent: AppPaletteDark.accent,
    videoBackdrop: AppPalette.videoBackdropDark,
    backgroundGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [AppPaletteDark.backgroundStart, AppPaletteDark.backgroundEnd],
    ),
  );

  @override
  GlassTokens copyWith({
    Color? tint,
    Color? border,
    Gradient? highlight,
    double? blurSigma,
    double? radius,
    List<BoxShadow>? shadow,
    Color? brand,
    Color? accent,
    Color? videoBackdrop,
    Gradient? backgroundGradient,
  }) {
    return GlassTokens(
      tint: tint ?? this.tint,
      border: border ?? this.border,
      highlight: highlight ?? this.highlight,
      blurSigma: blurSigma ?? this.blurSigma,
      radius: radius ?? this.radius,
      shadow: shadow ?? this.shadow,
      brand: brand ?? this.brand,
      accent: accent ?? this.accent,
      videoBackdrop: videoBackdrop ?? this.videoBackdrop,
      backgroundGradient: backgroundGradient ?? this.backgroundGradient,
    );
  }

  @override
  GlassTokens lerp(covariant GlassTokens? other, double t) {
    if (other == null) return this;
    return GlassTokens(
      tint: Color.lerp(tint, other.tint, t) ?? other.tint,
      border: Color.lerp(border, other.border, t) ?? other.border,
      highlight:
          Gradient.lerp(highlight, other.highlight, t) ?? other.highlight,
      blurSigma: lerpDouble(blurSigma, other.blurSigma, t) ?? other.blurSigma,
      radius: lerpDouble(radius, other.radius, t) ?? other.radius,
      shadow: BoxShadow.lerpList(shadow, other.shadow, t) ?? other.shadow,
      brand: Color.lerp(brand, other.brand, t) ?? other.brand,
      accent: Color.lerp(accent, other.accent, t) ?? other.accent,
      videoBackdrop:
          Color.lerp(videoBackdrop, other.videoBackdrop, t) ??
          other.videoBackdrop,
      backgroundGradient:
          Gradient.lerp(backgroundGradient, other.backgroundGradient, t) ??
          other.backgroundGradient,
    );
  }
}

/// Null-safe access to [GlassTokens]. Falls back to the built-in tokens for
/// the theme's brightness when the extension is not registered (e.g. a test
/// `MaterialApp` without `AppTheme`).
extension GlassThemeX on ThemeData {
  GlassTokens get glass =>
      extension<GlassTokens>() ??
      (brightness == Brightness.dark ? GlassTokens.dark : GlassTokens.light);
}
