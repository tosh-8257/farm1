import 'package:farm/admin/pages/commerce_admin_page.dart';
import 'package:farm/core/app_theme.dart';
import 'package:farm/core/glass.dart';
import 'package:farm/pages/business/ops/ops_ui.dart';
import 'package:farm/pages/business_intelligence/business_intelligence_page.dart';
import 'package:farm/pages/ecosystem/ecosystem_logic.dart';
import 'package:farm/pages/ecosystem/ecosystem_pages.dart';
import 'package:farm/pages/lipa_na_farm/lipa_na_farm_logic.dart';
import 'package:farm/pages/merchant_portal/merchant_portal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Black Obsidian Glass', () {
    test('white text stays readable on the brightest glass tone', () {
      expect(AppTheme.contrastRatio(Colors.white, FarmGlass.brightestPanelTone()), greaterThan(12));
      expect(AppTheme.contrastRatio(AppTheme.accent, FarmGlass.brightestPanelTone()), greaterThan(4.5));
    });
    test('brand gold and logo accent are unchanged', () {
      expect(kBrandAccent, const Color(0xFFD4AF37));
      expect(AppTheme.hairline, kBrandAccent);
    });
    testWidgets('cards are glass in dark mode and plain in light mode', (tester) async {
      Future<BoxDecoration> deco(ThemeData theme) async {
        await tester.pumpWidget(MaterialApp(key: UniqueKey(), theme: theme, home: const Scaffold(body: BizCard(child: Text('x')))));
        await tester.pumpAndSettle();
        final box = tester.widget<Container>(find.descendant(of: find.byType(BizCard), matching: find.byType(Container)).first);
        return box.decoration! as BoxDecoration;
      }
      expect((await deco(AppTheme.darkTheme())).gradient, isNotNull);
      expect((await deco(AppTheme.lightTheme())).gradient, isNull);
    });
  });

  group('Commerce and Cargo structure', () {
    test('modules follow the spec order and hide empty ones', () {
      const flags = EcosystemFlags(dropship: true, stores: true, cargo: true, settlement: true);
      final titles = commerceHubModules(flags, includeQrCollection: true).map((m) => m.title).toList();
      expect(titles, [
        'QR Collection',
        'Dropshipping',
        'Supplier Management',
        'Store Integrations',
        'Logistics',
        'Financial Operations',
      ]);
      expect(commerceHubModules(EcosystemFlags.hidden), isEmpty);
      expect(commerceHubModules(EcosystemFlags.hidden, includeQrCollection: true).single.title, 'QR Collection');
      expect(commerceHubModules(flags).map((m) => m.title), isNot(contains('QR Collection')));
    });

    testWidgets('Merchant Portal: no Tools group, QR collection sits in Commerce and Cargo', (tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const MaterialApp(home: MerchantPortalPage(previewFlags: EcosystemFlags.hidden)));
      await tester.pump();
      expect(find.text('Tools'), findsNothing);
      expect(find.text('New tools'), findsNothing);
      expect(find.text('Commerce and Cargo'), findsOneWidget);
      expect(find.text('QR Collection'), findsOneWidget);
      expect(find.text('Business Intelligence'), findsOneWidget);
    });
  });

  group('Business Intelligence', () {
    test('paths for both account types', () {
      expect(biPath(BiScope.merchant, '30d'), '/business-intelligence/merchant?range=30d');
      expect(biPath(BiScope.business, '1y'), '/business-intelligence/business?range=1y');
    });
    testWidgets('renders server figures and an honest empty state', (tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const MaterialApp(
        home: BusinessIntelligencePage(scope: BiScope.merchant, preview: {
          'income': {'by_channel': [], 'gross': 0, 'fees': 0, 'net': 0, 'count': 0},
          'pending': {'count': 0, 'gross': 0},
          'basis': 'Completed FARM sales only.',
        }),
      ));
      await tester.pumpAndSettle();
      expect(find.text('No sales in this period'), findsOneWidget);
      await tester.pumpWidget(const MaterialApp(
        home: BusinessIntelligencePage(scope: BiScope.business, preview: {
          'income': {
            'by_channel': [
              {'key': 'qr', 'label': 'QR collections', 'gross': 100, 'fees': 1, 'net': 99, 'count': 1},
            ],
            'gross': 100,
            'fees': 1,
            'net': 99,
            'count': 1,
          },
          'pending': {'count': 1, 'gross': 50},
          'refunds': {'count': 0, 'amount': 0},
        }),
      ));
      await tester.pumpAndSettle();
      expect(find.text('QR collections'), findsOneWidget);
      expect(find.textContaining('Not counted above'), findsOneWidget);
    });
  });

  group('Lipa na FARM recipient name', () {
    test('never invents a name and marks saved names', () {
      expect(lipaRecipientLine({'recipient_name': 'MAMA MBOGA', 'name_verified': true}), 'MAMA MBOGA');
      expect(lipaRecipientLine({'recipient_name': 'Mama', 'name_verified': false}), 'Mama (saved name, not verified)');
      expect(lipaRecipientLine({'recipient_name': null}), 'Name not verified');
      final r = {'kind': 'till', 'destination': '247247', 'recipient_name': 'MAMA MBOGA'};
      expect(lipaHistoryTitle(r, 'KES 100'), 'KES 100 · MAMA MBOGA');
      expect(lipaHistoryTitle({'kind': 'till', 'destination': '247247'}, 'KES 100'), contains('247247'));
      expect(lipaDateTime('not a date'), '—');
      expect(lipaDateTime('2026-12-11T10:05:00'), '2026-12-11 10:05');
    });
  });

  group('Admin Commerce and Cargo', () {
    test('only suppliers and partners in review get decision buttons', () {
      expect(commerceAdminCanDecide('suppliers', {'status': 'submitted'}), isTrue);
      expect(commerceAdminCanDecide('partners', {'status': 'approved'}), isFalse);
      expect(commerceAdminCanDecide('settlements', {'status': 'recorded'}), isFalse);
      expect(commerceAdminPath('stores', 2), '/admin/commerce/overview?section=stores&page=2&limit=25');
      expect(commerceAdminSections.keys, containsAll(['suppliers', 'partners', 'vehicles', 'shipments', 'orders', 'settlements', 'stores']));
    });
    test('store rows never show tokens, only status and errors', () {
      final row = commerceAdminRow('stores', {'platform': 'shopify', 'shop_domain': 'x.myshopify.com', 'last_error': null});
      expect(row.$1, 'shopify · x.myshopify.com');
    });
  });
}
