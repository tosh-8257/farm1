import 'dart:io';

import 'package:farm/admin/widgets/admin_ui.dart';
import 'package:farm/core/app_theme.dart';
import 'package:farm/core/glass.dart';
import 'package:farm/pages/dashboard/dashboard_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _nav(ThemeData theme, ValueChanged<int> onTap, {int index = 1}) =>
    MaterialApp(
      theme: theme,
      home: Scaffold(
        bottomNavigationBar: FloatingGlassNavBar(
          items: DashboardWidget.navItems,
          currentIndex: index,
          onTap: onTap,
        ),
      ),
    );

void main() {
  group('Floating curved glass navigation', () {
    testWidgets('dark: floating rounded pill, champagne hairline, gold active item',
        (tester) async {
      final taps = <int>[];
      await tester.pumpWidget(_nav(AppTheme.darkTheme(), taps.add));
      await tester.pumpAndSettle();

      final pill = tester.widget<Container>(find.byKey(const ValueKey('farm-glass-nav')));
      final deco = pill.decoration! as BoxDecoration;
      expect(deco.borderRadius, BorderRadius.circular(FarmGlass.navRadius));
      expect(deco.gradient, isNotNull);
      final edge = (deco.border! as Border).top.color;
      expect(edge.toARGB32() & 0x00FFFFFF, FarmGlass.champagne.toARGB32() & 0x00FFFFFF);
      expect(deco.boxShadow, isNotEmpty);
      // Floats: inset from the screen edges.
      final rect = tester.getRect(find.byKey(const ValueKey('farm-glass-nav')));
      expect(rect.left, greaterThanOrEqualTo(16));

      for (final item in DashboardWidget.navItems) {
        expect(find.text(item.label), findsOneWidget);
      }
      final active = tester.widget<Text>(find.text('Activity'));
      expect(active.style!.color, AppTheme.accent);
      final idle = tester.widget<Text>(find.text('Home'));
      expect(idle.style!.color!.a, greaterThan(0.8));

      await tester.tap(find.text('Escrow'));
      expect(taps, [3]);
    });

    testWidgets('light: pearl pill with solid gold active item (AA on white)',
        (tester) async {
      await tester.pumpWidget(_nav(AppTheme.lightTheme(), (_) {}));
      await tester.pumpAndSettle();
      final active = tester.widget<Text>(find.text('Activity'));
      expect(active.style!.color, AppTheme.onAccent);
      expect(AppTheme.contrastRatio(AppTheme.onAccent, AppTheme.accent), greaterThan(4.5));
    });

    test('gold and white stay readable on the brightest nav tone', () {
      final tone = FarmGlass.brightestNavTone();
      expect(AppTheme.contrastRatio(Colors.white, tone), greaterThan(12));
      expect(AppTheme.contrastRatio(AppTheme.accent, tone), greaterThan(4.5));
    });

    test('personal dashboard and admin shell use the floating glass nav', () {
      final dash = File('lib/pages/dashboard/dashboard_widget.dart').readAsStringSync();
      expect(dash.contains('FloatingGlassNavBar('), isTrue);
      expect(dash.contains("feature: 'send & receive'"), isTrue);
      final shell = File('lib/admin/pages/admin_shell.dart').readAsStringSync();
      expect(shell.contains('FloatingGlassNavBar('), isTrue);
      expect(shell.contains('AppTheme.darkTheme()'), isTrue);
      expect(shell.contains('AppTheme.lightTheme()'), isFalse);
    });
  });

  group('Obsidian glass surfaces', () {
    testWidgets('backdrop paints the obsidian glow in dark, plain colour in light',
        (tester) async {
      Future<BoxDecoration> deco(ThemeData t) async {
        await tester.pumpWidget(MaterialApp(
          key: UniqueKey(),
          theme: t,
          home: const FarmGlassBackdrop(fallback: Colors.white, child: SizedBox()),
        ));
        return tester.widget<DecoratedBox>(find.byType(DecoratedBox).first).decoration as BoxDecoration;
      }

      final dark = await deco(AppTheme.darkTheme());
      expect(dark.gradient, isA<RadialGradient>());
      expect((dark.gradient! as RadialGradient).colors.last, FarmGlass.obsidian);
      final light = await deco(AppTheme.lightTheme());
      expect(light.color, Colors.white);
    });

    testWidgets('scaffolds go clear over the backdrop only in dark mode', (tester) async {
      late Color dark, light;
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.darkTheme(),
        home: Builder(builder: (c) {
          dark = glassScaffoldColor(c, Colors.black);
          return const SizedBox();
        }),
      ));
      await tester.pumpWidget(MaterialApp(
        key: UniqueKey(),
        theme: AppTheme.lightTheme(),
        home: Builder(builder: (c) {
          light = glassScaffoldColor(c, Colors.white);
          return const SizedBox();
        }),
      ));
      expect(dark, Colors.transparent);
      expect(light, Colors.white);
    });

    test('dark theme: 24px glass cards with champagne hairline, obsidian base', () {
      final t = AppTheme.darkTheme();
      final card = t.cardTheme.shape! as RoundedRectangleBorder;
      expect(card.borderRadius, BorderRadius.circular(FarmGlass.radius));
      expect(card.side.color.toARGB32() & 0x00FFFFFF, FarmGlass.champagne.toARGB32() & 0x00FFFFFF);
      expect(t.brightness, Brightness.dark);
    });

    testWidgets('admin console is forced into obsidian glass', (tester) async {
      late Brightness b;
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme(),
        home: AdminGlassTheme(child: Builder(builder: (c) {
          b = Theme.of(c).brightness;
          return const SizedBox();
        })),
      ));
      expect(b, Brightness.dark);
      final card = AdminColors.card();
      expect(card.gradient, isNotNull);
      expect(card.borderRadius, BorderRadius.circular(22));
    });

    test('core personal, merchant, settings and admin screens sit on the glass backdrop', () {
      const files = [
        'lib/pages/dashboard/dashboard_widget.dart',
        'lib/pages/all_transactions/all_transactions_widget.dart',
        'lib/pages/depositpage/depositpage_widget.dart',
        'lib/pages/withdrawpage/withdrawpage_widget.dart',
        'lib/pages/send_receive/send_receive_widget.dart',
        'lib/pages/escrow_hub/escrow_hub_widget.dart',
        'lib/pages/merchant_dashboard/merchant_dashboard_widget.dart',
        'lib/pages/merchant_sales/merchant_sales_widget.dart',
        'lib/pages/profile_settings/profile_settings_widget.dart',
        'lib/pages/settings/notification_settings_page.dart',
      ];
      for (final f in files) {
        final src = File(f).readAsStringSync();
        expect(src.contains('FarmGlassBackdrop('), isTrue, reason: f);
        expect(src.contains('glassScaffoldColor('), isTrue, reason: f);
      }
      for (final f in ['lib/pages/superadmin/superadmin_dashboard_page.dart', 'lib/pages/superadmin/superadmin_wallet_page.dart']) {
        final src = File(f).readAsStringSync();
        expect(src.contains('0xFF0B1320'), isFalse, reason: f);
      }
    });
  });
}
