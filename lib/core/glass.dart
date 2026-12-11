import 'dart:ui' as ui;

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

  static bool isDark(BuildContext c) =>
      Theme.of(c).brightness == Brightness.dark;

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
  /// Light-mode "pearl" glass: white to warm ivory with a champagne edge.
  static const pearl = Color(0xFFF8F5EC);
  static const pearlOutline = Color(0x8CC9AE6A);
  static const pearlShadow = [
    BoxShadow(color: Color(0x14000000), blurRadius: 18, offset: Offset(0, 8)),
  ];

  static const _darkSurfaces = <int>{
    0xFF000000,
    0xFF07070A,
    0xFF0A0A0A,
    0xFF0F0F0F,
    0xFF111111,
    0xFF111116,
    0xFF121212,
    0xFF141414,
    0xFF161616,
    0xFF181818,
    0xFF1A1A1A,
    0xFF1C1C1E,
    0xFF1E1E1E,
    0xFF1F1F1F,
    0xFF212121,
    0xFF222222,
    0xFF242424,
    0xFF262626,
    0xFF2A2A2A,
    0xFF2C2C2E,
    0xFF303030,
    0xFF1E293B,
    0xFF0F172A,
    0xFF263238,
  };
  static const _lightSurfaces = <int>{
    0xFFFFFFFF,
    0xFFFAFAFA,
    0xFFF9FAFB,
    0xFFF8F9FA,
    0xFFF5F5F5,
    0xFFF3F4F6,
    0xFFF7F7F7,
    0xFFFCFCFC,
  };

  /// True for the plain card/panel fills used across the app.
  static bool isSurfaceTone(Color c, {required bool dark}) {
    if (c.a < 0.98) return false;
    return (dark ? _darkSurfaces : _lightSurfaces).contains(c.toARGB32());
  }

  /// Returns [b] when its colour carries meaning (status, gold), else null.
  static BoxBorder? _colouredBorder(BoxBorder? b) {
    if (b is! Border) return null;
    final c = b.top.color;
    if (b.top.style == BorderStyle.none || c.a < 0.2) return null;
    final hsv = HSVColor.fromColor(c);
    return hsv.saturation > 0.35 && hsv.value > 0.25 ? b : null;
  }

  static Color brightestPanelTone() =>
      Color.alphaBlend(Colors.white.withValues(alpha: 0.11), obsidian);

  /// Corner radius of the floating glass navigation pill.
  static const navRadius = 28.0;

  /// Obsidian glass panel that does not depend on the ambient theme (admin
  /// console, superadmin screens and other always-dark surfaces).
  static BoxDecoration darkPanel({double r = radius, bool emphasis = false}) =>
      BoxDecoration(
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
        border: Border.all(
          color: champagne.withValues(alpha: 0.38),
          width: emphasis ? 1.2 : 0.9,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.55),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      );

  /// Decoration of the floating glass navigation pill.
  static BoxDecoration nav(BuildContext c) {
    if (!isDark(c)) {
      return BoxDecoration(
        borderRadius: BorderRadius.circular(navRadius),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xF2FFFFFF), Color(0xF2F8F5EC)],
        ),
        border: Border.all(color: pearlOutline, width: 0.9),
        boxShadow: const [
          BoxShadow(
            color: Color(0x26000000),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      );
    }
    return BoxDecoration(
      borderRadius: BorderRadius.circular(navRadius),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.12),
          Colors.white.withValues(alpha: 0.035),
          obsidianRaised.withValues(alpha: 0.94),
        ],
        stops: const [0.0, 0.4, 1.0],
      ),
      border: Border.all(color: champagne.withValues(alpha: 0.45), width: 0.9),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.6),
          blurRadius: 30,
          offset: const Offset(0, 14),
        ),
      ],
    );
  }

  /// Brightest tone under the navigation pill (for contrast checks).
  static Color brightestNavTone() =>
      Color.alphaBlend(Colors.white.withValues(alpha: 0.12), obsidianRaised);
}

/// Turns an ordinary surface [BoxDecoration] into curved glass, so every
/// screen picks up the Black Obsidian Glass + Champagne Gold style without
/// being rewritten. Only plain rounded surfaces change: decorations with a
/// gradient, image, circle shape, translucent or coloured fill (status chips,
/// gold buttons, avatars) are returned untouched, so meaning and contrast stay
/// the same. A coloured border (status/gold) is kept; a neutral grey border
/// becomes the champagne outline.
BoxDecoration glassify(BuildContext context, BoxDecoration d) {
  final radius = d.borderRadius;
  final color = d.color;
  if (radius == null ||
      color == null ||
      d.gradient != null ||
      d.image != null ||
      d.shape != BoxShape.rectangle) {
    return d;
  }
  final dark = FarmGlass.isDark(context);
  if (!FarmGlass.isSurfaceTone(color, dark: dark)) return d;
  final keptBorder = FarmGlass._colouredBorder(d.border);
  if (dark) {
    final emphasis = color.computeLuminance() < 0.002; // black hero panels
    final glass = FarmGlass.panel(context, fallback: color, emphasis: emphasis);
    return glass.copyWith(
      borderRadius: radius,
      border: keptBorder ?? glass.border,
    );
  }
  return BoxDecoration(
    borderRadius: radius,
    gradient: const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFFFFFFF), FarmGlass.pearl],
    ),
    border: keptBorder ?? Border.all(color: FarmGlass.pearlOutline, width: 0.9),
    boxShadow: d.boxShadow ?? FarmGlass.pearlShadow,
  );
}

/// Shared curved glass card. Use instead of a plain Container/Card.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.radius = FarmGlass.radius,
    this.emphasis = false,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final bool emphasis;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final deco = FarmGlass.isDark(context)
        ? FarmGlass.panel(
            context,
            fallback: AppTheme.darkSurface,
            r: radius,
            emphasis: emphasis,
          )
        : glassify(
            context,
            BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(radius),
            ),
          );
    final body = Padding(padding: padding, child: child);
    return Container(
      margin: margin,
      decoration: deco,
      child: onTap == null
          ? body
          : Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(radius),
                onTap: onTap,
                child: body,
              ),
            ),
    );
  }
}

/// Backgrounds a customer screen paints itself, made theme-aware: dark mode
/// gets the obsidian base, light mode keeps the screen's own light colour.
Color themedPageColor(BuildContext c, Color light) =>
    FarmGlass.isDark(c) ? FarmGlass.obsidian : light;

/// Hard-coded near-black text/icon colour made theme-aware (white in dark).
Color themedInk(BuildContext c, [Color light = Colors.black]) =>
    FarmGlass.isDark(c) ? Colors.white : light;

/// Hard-coded grey secondary text made theme-aware.
Color themedMutedInk(BuildContext c, [Color light = const Color(0xFF6B6B6B)]) =>
    FarmGlass.isDark(c) ? AppTheme.darkTextSecondary : light;

/// Hard-coded light grey fill (tracks, tiles, fields) made theme-aware.
Color themedSoftFill(BuildContext c, [Color light = const Color(0xFFF2F2F2)]) =>
    FarmGlass.isDark(c) ? const Color(0xFF1C1C24) : light;

/// Obsidian page backdrop with the faint warm glow. Wrap a [Scaffold] whose
/// background is [glassScaffoldColor] so the glow shows behind glass cards.
/// Light mode keeps [fallback] (or the theme's scaffold colour).
class FarmGlassBackdrop extends StatelessWidget {
  const FarmGlassBackdrop({super.key, required this.child, this.fallback});

  final Widget child;
  final Color? fallback;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: FarmGlass.background(
          context,
          fallback ?? Theme.of(context).scaffoldBackgroundColor,
        ),
        child: child,
      );
}

/// Scaffold / app bar colour for a screen inside [FarmGlassBackdrop]: clear
/// in dark mode so the obsidian glow shows, the screen's own colour in light.
Color glassScaffoldColor(BuildContext c, Color light) =>
    FarmGlass.isDark(c) ? Colors.transparent : light;

/// One destination of a [FloatingGlassNavBar].
class FarmNavItem {
  const FarmNavItem({
    required this.icon,
    required this.label,
    IconData? activeIcon,
  }) : activeIcon = activeIcon ?? icon;

  final IconData icon;
  final IconData activeIcon;
  final String label;
}

/// Floating curved glass navigation: a rounded pill that hovers above the
/// bottom edge, dark glass with a champagne hairline in dark mode (pearl
/// glass in light mode), gold active item and crisp white inactive items.
/// With [scrollable] the items scroll sideways (long admin menus).
class FloatingGlassNavBar extends StatelessWidget {
  const FloatingGlassNavBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    this.scrollable = false,
  });

  final List<FarmNavItem> items;

  /// Selected item, or -1 when none is selected.
  final int currentIndex;
  final ValueChanged<int> onTap;
  final bool scrollable;

  static const activeKey = ValueKey('farm-glass-nav-active');

  @override
  Widget build(BuildContext context) {
    final dark = FarmGlass.isDark(context);
    final tiles = <Widget>[
      for (var i = 0; i < items.length; i++)
        _NavTile(
          item: items[i],
          selected: i == currentIndex,
          dark: dark,
          width: scrollable ? 84 : null,
          onTap: () => onTap(i),
        ),
    ];
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(FarmGlass.navRadius),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            key: const ValueKey('farm-glass-nav'),
            decoration: FarmGlass.nav(context),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: scrollable
                ? SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: tiles),
                  )
                : Row(
                    children: [for (final t in tiles) Expanded(child: t)],
                  ),
          ),
        ),
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.item,
    required this.selected,
    required this.dark,
    required this.onTap,
    this.width,
  });

  final FarmNavItem item;
  final bool selected;
  final bool dark;
  final VoidCallback onTap;
  final double? width;

  @override
  Widget build(BuildContext context) {
    // Dark: gold icon and label on a faint gold-tinted pill.
    // Light: solid gold pill with dark text (gold text on white fails AA).
    final Color fg;
    final BoxDecoration? pill;
    if (selected) {
      fg = dark ? AppTheme.accent : AppTheme.onAccent;
      pill = BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: dark
            ? AppTheme.accent.withValues(alpha: 0.14)
            : AppTheme.accent,
        border: Border.all(
          color: dark
              ? FarmGlass.champagne.withValues(alpha: 0.55)
              : Colors.transparent,
          width: 0.8,
        ),
      );
    } else {
      fg = dark ? Colors.white.withValues(alpha: 0.86) : const Color(0xFF374151);
      pill = null;
    }
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: AnimatedContainer(
            key: selected ? FloatingGlassNavBar.activeKey : null,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            width: width,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            decoration: pill,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(selected ? item.activeIcon : item.icon,
                    size: 22, color: fg),
                const SizedBox(height: 3),
                Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: fg,
                    fontSize: 11,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    letterSpacing: 0.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
