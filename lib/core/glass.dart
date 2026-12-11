import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Black Obsidian Glass + Champagne Gold design tokens.
///
/// Glass is drawn with translucent gradients and a fine champagne-gold
/// outline instead of live blur, so it stays fast on low-end Android and
/// text on top stays fully readable. Light mode keeps the existing plain
/// surfaces. The FΛЯM logo and the classic gold accent are unchanged.
class FarmGlass {
  FarmGlass._();

  /// Deep obsidian base (near black, slight blue-black depth).
  static const obsidian = Color(0xFF07070A);
  static const obsidianRaised = Color(0xFF111116);

  /// Champagne gold, a softer tone of the brand gold for fine outlines and
  /// reflections. Fills and buttons keep [AppTheme.accent].
  static const champagne = Color(0xFFE8D5A6);

  /// Corner radius shared by glass cards, tiles and panels.
  static const radius = 24.0;

  static bool isDark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;

  /// Fine champagne outline: visible but quiet.
  static Color outline(BuildContext c) =>
      isDark(c) ? champagne.withValues(alpha: 0.38) : AppTheme.hairline;

  /// Page background: obsidian with a faint warm glow at the top.
  static BoxDecoration background(BuildContext c, Color fallback) {
    if (!isDark(c)) return BoxDecoration(color: fallback);
    return const BoxDecoration(
      gradient: RadialGradient(
        center: Alignment(-0.6, -1.1),
        radius: 1.4,
        colors: [Color(0xFF1A1710), obsidian],
        stops: [0.0, 0.7],
      ),
    );
  }

  /// Curved glass panel. [fallback] is the plain surface used in light mode.
  static BoxDecoration panel(
    BuildContext c, {
    required Color fallback,
    double r = radius,
    bool emphasis = false,
  }) {
    if (!isDark(c)) {
      return BoxDecoration(
        color: fallback,
        borderRadius: BorderRadius.circular(r),
        border: Border.all(color: AppTheme.hairline),
      );
    }
    return BoxDecoration(
      borderRadius: BorderRadius.circular(r),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: emphasis ? 0.11 : 0.075),
          Colors.white.withValues(alpha: 0.02),
          obsidianRaised.withValues(alpha: 0.92),
        ],
        stops: const [0.0, 0.45, 1.0],
      ),
      border: Border.all(color: outline(c), width: emphasis ? 1.2 : 0.9),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.55),
          blurRadius: 24,
          offset: const Offset(0, 12),
        ),
        BoxShadow(
          color: champagne.withValues(alpha: 0.05),
          blurRadius: 1,
          spreadRadius: 0.5,
        ),
      ],
    );
  }

  /// The glass surface must never sink text below WCAG AA (4.5:1) for white
  /// body text. The darkest-to-lightest blend of [panel] over [obsidian] is
  /// checked by tests through this helper.
  static Color brightestPanelTone() =>
      Color.alphaBlend(Colors.white.withValues(alpha: 0.11), obsidian);
}
