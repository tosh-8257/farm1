import 'package:farm/pages/business/ops/ops_ui.dart';
import 'package:farm/pages/ecosystem/ecosystem_logic.dart';
import 'package:farm/pages/ecosystem/ecosystem_pages.dart';
import 'package:farm/pages/merchant_portal/merchant_portal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Merchant Portal tools are Business tool boxes', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: MerchantPortalPage(
        previewFlags: const EcosystemFlags(
          dropship: true,
          cargo: true,
          orders: true,
          catalogue: true,
        ),
      ),
    ));
    await tester.pump();
    // No list rows: every tool is a box in a three-column grid.
    expect(find.byType(BizTile), findsNothing);
    // Sales, Commerce and Cargo modules, Account.
    expect(find.byType(BizToolGrid), findsNWidgets(3));
    expect(find.text('Tools'), findsNothing);
    for (final label in [
      'Dashboard',
      'Sales history',
      'Business Intelligence',
      'QR Collection',
      'Dropshipping',
      'Supplier Management',
      'Logistics',
      'Financial Operations',
    ]) {
      expect(
        find.descendant(of: find.byType(BizToolTile), matching: find.text(label)),
        findsWidgets,
        reason: label,
      );
    }
  });

  testWidgets('new commerce and cargo tools use the same box', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: EcosystemTools(
            preview: EcosystemFlags(
              dropship: true,
              cargo: true,
              partnerPortal: true,
              settlement: true,
            ),
          ),
        ),
      ),
    ));
    await tester.pump();
    expect(find.byType(BizTile), findsNothing);
    expect(find.byType(BizToolTile), findsWidgets);
    expect(find.text('Logistics'), findsOneWidget);
    expect(find.text('Financial Operations'), findsOneWidget);
    expect(find.text('QR Collection'), findsNothing);
    expect(find.text('New tools'), findsNothing);
  });

  testWidgets('a long tool label does not overflow its box', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 320,
          child: BizToolGrid(tiles: [
            BizToolTile(
              icon: Icons.local_shipping_outlined,
              label: 'A very long tool name that wraps over several lines',
              onTap: () {},
            ),
          ]),
        ),
      ),
    ));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
