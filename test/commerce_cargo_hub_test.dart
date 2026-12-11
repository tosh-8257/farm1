import 'package:farm/core/app_theme.dart';
import 'package:farm/core/glass.dart';
import 'package:farm/pages/business/ops/ops_ui.dart';
import 'package:farm/pages/ecosystem/ecosystem_logic.dart';
import 'package:farm/pages/ecosystem/ecosystem_pages.dart';
import 'package:farm/pages/merchant_portal/merchant_portal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _all = EcosystemFlags(
  dropship: true,
  catalogue: true,
  orders: true,
  stores: true,
  cargo: true,
  cargoList: true,
  partnerApply: true,
  settlement: true,
);

Future<void> _pump(WidgetTester tester, Widget home, {bool dark = true}) async {
  await tester.binding.setSurfaceSize(const Size(420, 1800));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.lightTheme(),
    darkTheme: AppTheme.darkTheme(),
    themeMode: dark ? ThemeMode.dark : ThemeMode.light,
    home: home,
  ));
  await tester.pump();
}

void main() {
  group('logic', () {
    test('list query suffix', () {
      expect(listSuffix(), '');
      expect(listSuffix(page: 2, status: 'in_transit'), '?page=2&status=in_transit');
    });
    test('status tones and labels', () {
      expect(statusTone('approved'), StatusTone.good);
      expect(statusTone('pending'), StatusTone.warn);
      expect(statusTone('suspended'), StatusTone.bad);
      expect(statusTone('rejected'), StatusTone.bad);
      expect(statusLabel('in_transit'), 'In transit');
    });
    test('reconciliation counts only what the server sent', () {
      final r = reconcileOrders([
        {'status': 'paid', 'payment_transaction_id': 'tx1'},
        {'status': 'forwarded', 'payment_transaction_id': null},
        {'status': 'placed'},
      ]);
      expect([r.linked, r.missing, r.unpaid], [1, 1, 1]);
      expect(sumField(const [], const ['x']), isNull);
      expect(statValue(null), '—');
    });
  });

  testWidgets('Merchant Portal: Tools grouping gone, QR Collection inside Commerce and Cargo', (tester) async {
    await _pump(tester, const MerchantPortalPage(previewFlags: _all));
    expect(find.text('Tools'), findsNothing);
    expect(find.text('New tools'), findsNothing);
    expect(find.text('Commerce and Cargo'), findsOneWidget);
    expect(find.text('Business Intelligence'), findsOneWidget);
    // QR Collection is a Commerce and Cargo module, not a loose item.
    final commerce = find.ancestor(of: find.text('Commerce and Cargo'), matching: find.byType(EcosystemTools));
    expect(find.descendant(of: commerce, matching: find.text('QR Collection')), findsOneWidget);
    expect(find.text('QR collection'), findsNothing);
  });

  testWidgets('Business hub entry has no QR Collection', (tester) async {
    await _pump(tester, const Scaffold(body: SingleChildScrollView(child: EcosystemTools(preview: _all))));
    expect(find.text('QR Collection'), findsNothing);
    expect(find.text('Dropshipping'), findsOneWidget);
  });

  testWidgets('hub shows all modules with stats on glass', (tester) async {
    await _pump(tester, const CommerceCargoHubPage(includeQrCollection: true, preview: _all));
    for (final t in ['QR Collection', 'Dropshipping', 'Supplier Management', 'Store Integrations', 'Logistics', 'Financial Operations']) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
    expect(find.text('Dropship orders'), findsOneWidget);
    expect(find.text('—'), findsWidgets); // no fake numbers
    expect(find.byType(BizCard), findsWidgets);
    final deco = tester.widget<Container>(find.descendant(of: find.byType(BizCard).first, matching: find.byType(Container)).first).decoration! as BoxDecoration;
    expect(deco.gradient, isNotNull);
    expect((deco.borderRadius! as BorderRadius).topLeft.x, FarmGlass.radius);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dropshipping: catalogue search, order filters, detail sheet', (tester) async {
    await _pump(
      tester,
      const DropshippingModulePage(
        previewCatalogue: [
          {
            'id': 'p1',
            'name': 'Maize flour 2kg',
            'category': 'Food',
            'supplier': {'id': 's1', 'legal_name': 'Unga Ltd', 'region': 'Nairobi'},
            'variants': [
              {'id': 'v1', 'sku': 'MF2', 'wholesale_price': 150, 'stock': 10, 'reserved': 2},
            ],
          },
          {'id': 'p2', 'name': 'Cooking oil', 'category': 'Food', 'variants': []},
        ],
        previewOrders: [
          {'id': 'order-0001', 'status': 'paid', 'retail_total': 200, 'supplier_total': 150, 'commission_farm': 5},
          {'id': 'order-0002', 'status': 'placed', 'retail_total': 100, 'supplier_total': 80, 'commission_farm': 2},
        ],
        previewEarnings: [],
      ),
    );
    expect(find.text('Products'), findsOneWidget);
    expect(find.text('Maize flour 2kg'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'oil');
    await tester.pump();
    expect(find.text('Maize flour 2kg'), findsNothing);
    expect(find.text('Cooking oil'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '');
    await tester.pump();
    await tester.tap(find.text('Maize flour 2kg'));
    await tester.pumpAndSettle();
    expect(find.text('8 in stock'), findsOneWidget);
    expect(find.text('Import'), findsOneWidget);
    Navigator.of(tester.element(find.text('Import'))).pop();
    await tester.pumpAndSettle();
    DefaultTabController.of(tester.element(find.byType(TabBar))).animateTo(2);
    await tester.pumpAndSettle();
    expect(find.text('Order order-00'), findsNWidgets(2));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Paid'));
    await tester.pumpAndSettle();
    expect(find.text('Order order-00'), findsOneWidget);
    expect(find.byType(StatusPill), findsWidgets);
  });

  testWidgets('supplier, logistics, finance modules render dashboards', (tester) async {
    await _pump(
      tester,
      const SupplierModulePage(
        previewProfile: {'legal_name': 'Unga Ltd', 'status': 'approved', 'kind': 'business'},
        previewAssignments: [
          {'id': 'f1', 'order_id': 'o1', 'status': 'pending'},
        ],
      ),
    );
    expect(find.text('Unga Ltd'), findsOneWidget);
    expect(find.text('Approved'), findsOneWidget);
    expect(find.text('Add a verification document'), findsOneWidget);

    await _pump(
      tester,
      const LogisticsModulePage(
        flags: _all,
        admin: false,
        previewShipments: [
          {'id': 'sh1', 'from_zone': 'Nairobi', 'to_zone': 'Mombasa', 'status': 'in_transit', 'price_farm': 40, 'weight_kg': 2},
        ],
      ),
    );
    expect(find.text('Book a shipment'), findsOneWidget);
    expect(find.text('Nairobi → Mombasa'), findsOneWidget);
    expect(find.text('In transit'), findsWidgets);
    expect(find.text('Dispatch'), findsNothing);

    await _pump(
      tester,
      const FinancialOpsModulePage(
        admin: false,
        previewEarnings: [
          {'order_id': 'o1', 'retail': 200, 'supplier': 150, 'commission': 5, 'net': 45},
        ],
        previewOrders: [
          {'id': 'o1', 'status': 'paid', 'payment_transaction_id': 'tx'},
        ],
      ),
    );
    expect(find.text('Supplier payables'), findsOneWidget);
    expect(find.text('150.00 FARM'), findsOneWidget);
    expect(find.text('45.00 FARM'), findsOneWidget);
    expect(find.text('Order payment reconciliation'), findsOneWidget);
    expect(find.textContaining('PIN'), findsWidgets);
  });

  testWidgets('cargo booking is a guided flow', (tester) async {
    await _pump(tester, const CargoBookingFlow(), dark: false);
    expect(find.text('Route'), findsOneWidget);
    expect(find.text('Parcel'), findsOneWidget);
    expect(find.text('Review fees'), findsOneWidget);
  });
}
