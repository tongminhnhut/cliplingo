import 'package:flutter/material.dart';

/// Accent color for the hanzi line (FR5) and vocabulary words (FR6), tuned
/// for contrast in both themes (NFR7). A single feature-level constant per
/// [Brightness] rather than a `ThemeExtension`, since only this feature uses
/// it (spec "Design").
Color lessonAccentColor(Brightness brightness) {
  return switch (brightness) {
    Brightness.dark => const Color(0xFFEF9A9A),
    Brightness.light => const Color(0xFFD32F2F),
  };
}
