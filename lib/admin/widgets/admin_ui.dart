import 'package:flutter/material.dart';
import 'package:farm/core/glass.dart';
import 'package:google_fonts/google_fonts.dart';

import '/components/farm_coin_icon.dart';
import '/core/app_theme.dart';

/// High-contrast palette for the admin and super admin consoles
/// (Black Obsidian Glass). Text colours meet WCAG AA on obsidian glass.
class AdminColors {
  // Black Obsidian Glass console. Ratios are against obsidian #07070A and
  // stay above AA on the brightest glass tone too (see admin_ui_test).
  static const text = Color(0xFFF5F5F7); // 18.6:1 on obsidian
  static const textSecondary = Color(0xFFB8BAC4); // 10.4:1 on obsidian
  static const border = Color(0x73E8D5A6); // champagne hairline
  static const iconTile = Color(0xFF1C1C24);
  static const success = Color(0xFF4ADE80); // 11.3:1 on obsidian
  static const error = Color(0xFFF87171); // 7.0:1 on obsidian
  static const warning = Color(0xFFFBBF24); // 11.4:1 on obsidian
  static const info = Color(0xFF60A5FA); // 7.6:1 on obsidian
  static const surface = Color(0xFF15151B); // solid glass fill (fields, sheets)
  static Color get accent => AppTheme.accent;

  static List<BoxShadow> get shadow => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.55),
          blurRadius: 24,
          offset: const Offset(0, 12),
        ),
      ];

  /// Obsidian curved glass card with a champagne hairline.
  static BoxDecoration card({double radius = 22}) =>
      FarmGlass.darkPanel(r: radius);
}

/// Shortens long identifiers (UUIDs, references) to `052a9…9c92`.
String shortId(Object? id, {int head = 5, int tail = 4}) {
  final s = (id ?? '').toString().trim();
  if (s.length <= head + tail + 1) return s;
  return '${s.substring(0, head)}…${s.substring(s.length - tail)}';
}

/// Consistent FARM amount: `1,234.50` (no K/M abbreviations), optional sign.
String formatFarmAmount(Object? value, {String sign = ''}) {
  final n = double.tryParse('${value ?? 0}') ?? 0;
  final fixed = n.abs().toStringAsFixed(2);
  final parts = fixed.split('.');
  final whole = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  return '$sign$whole.${parts[1]}';
}

/// FARM coin icon followed by an amount, on one line.
class FarmAmount extends StatelessWidget {
  const FarmAmount(this.value, {super.key, this.sign = '', this.color = AdminColors.text, this.size = 14});
  final Object? value;
  final String sign;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        FarmCoinIcon(size: size, color: color),
        const SizedBox(width: 6),
        Flexible(
          child: Text('${formatFarmAmount(value, sign: sign)} FARM',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(color: color, fontSize: size, fontWeight: FontWeight.w800)),
        ),
      ]);
}

/// One row of recent activity: type, short reference, amount.
class AdminActivityTile extends StatelessWidget {
  const AdminActivityTile({super.key, required this.tx, this.onTap});
  final Map<String, dynamic> tx;
  final VoidCallback? onTap;

  static const _credit = {'deposit', 'escrow_release', 'roi_payout'};

  @override
  Widget build(BuildContext context) {
    final type = '${tx['transaction_type'] ?? ''}';
    final isCredit = _credit.contains(type);
    final ref = tx['transaction_reference'] ?? tx['id'];
    final tone = isCredit ? AdminColors.success : AdminColors.error;
    return Material(
      color: AdminColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: glassify(context, BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AdminColors.border),
          )),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: glassify(context, BoxDecoration(color: tone.withValues(alpha: 0.12), shape: BoxShape.circle)),
              child: Icon(isCredit ? Icons.south_west_rounded : Icons.north_east_rounded, color: tone, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(type.replaceAll('_', ' ').toUpperCase(),
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                        color: AdminColors.text, fontWeight: FontWeight.w800, fontSize: 14, letterSpacing: 0.3)),
                const SizedBox(height: 2),
                Text(shortId(ref),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(color: AdminColors.textSecondary, fontSize: 12, fontWeight: FontWeight.w500)),
              ]),
            ),
            const SizedBox(width: 8),
            FarmAmount(tx['amount'], sign: isCredit ? '+' : '−', color: tone, size: 14),
          ]),
        ),
      ),
    );
  }
}

/// Quick action tile for a 2-column grid: solid icon tile + label.
class AdminQuickActionTile extends StatelessWidget {
  const AdminQuickActionTile({super.key, required this.label, required this.icon, required this.onTap});
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: AdminColors.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Ink(
            decoration: AdminColors.card(radius: 16),
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Container(
                width: 40,
                height: 40,
                decoration: glassify(context, BoxDecoration(color: AdminColors.iconTile, borderRadius: BorderRadius.circular(12))),
                child: Icon(icon, color: AppTheme.accent, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                        color: AdminColors.text, fontSize: 14, fontWeight: FontWeight.w700, height: 1.2)),
              ),
            ]),
          ),
        ),
      );
}

/// Quick actions laid out as an even 2-column grid (1 column when narrow).
class AdminQuickActionGrid extends StatelessWidget {
  const AdminQuickActionGrid({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final cols = c.maxWidth < 300 ? 1 : (c.maxWidth > 700 ? 3 : 2);
        return GridView.count(
          crossAxisCount: cols,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: cols == 1 ? 5 : 2.6,
          children: children,
        );
      });
}

/// Pill for a status/KYC value with a solid, readable colour.
class AdminStatusTag extends StatelessWidget {
  const AdminStatusTag(this.text, this.color, {super.key});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: glassify(context, BoxDecoration(
          color: color.withValues(alpha: 0.10),
          border: Border.all(color: color.withValues(alpha: 0.55)),
          borderRadius: BorderRadius.circular(999),
        )),
        child: Text(text.toUpperCase(),
            style: GoogleFonts.plusJakartaSans(
                color: color, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.4)),
      );
}

/// Maps a KYC status to an AA-contrast colour.
Color adminKycColor(Object? s) {
  switch ('$s') {
    case 'verified':
      return AdminColors.success;
    case 'pending':
      return AdminColors.warning;
    case 'rejected':
      return AdminColors.error;
    default:
      return AdminColors.textSecondary;
  }
}

/// Search field decoration with a dark glass fill, solid border and readable hint,
/// independent of the ambient theme.
InputDecoration adminSearchDecoration(String hint) => InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: AdminColors.textSecondary, fontSize: 14),
      prefixIcon: const Icon(Icons.search_rounded, color: AdminColors.text),
      filled: true,
      fillColor: AdminColors.surface,
      contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AdminColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AdminColors.text, width: 1.4),
      ),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    );

/// Forces the admin / super admin console into the Black Obsidian Glass
/// theme with the obsidian glow backdrop, whatever the app's theme mode.
/// Screens inside keep a transparent scaffold so the glow shows through.
class AdminGlassTheme extends StatelessWidget {
  const AdminGlassTheme({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Theme(
        data: AppTheme.darkTheme(),
        child: Builder(
          builder: (c) =>
              FarmGlassBackdrop(fallback: FarmGlass.obsidian, child: child),
        ),
      );
}
