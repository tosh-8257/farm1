import 'package:farm/pages/business/ops/ops_ui.dart';
import 'package:farm/pages/ecosystem/ecosystem_logic.dart';
import 'package:farm/pages/ecosystem/ecosystem_pages.dart';
import 'package:farm/pages/ecosystem/maps/farm_maps.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('store connection rules', () {
    test('Shopify addresses match the server check', () {
      expect(normalizeShopifyDomain('Demo'), 'demo.myshopify.com');
      expect(normalizeShopifyDomain('https://demo.myshopify.com/admin'), 'demo.myshopify.com');
      expect(normalizeShopifyDomain('demo.myshopify.com.evil.com'), isNull);
      expect(normalizeShopifyDomain('shop.example.com'), isNull);
      expect(normalizeShopifyDomain('  '), isNull);
    });

    test('WooCommerce needs https and real-looking keys', () {
      expect(wooStoreUrlLooksValid('https://shop.example.com'), isTrue);
      expect(wooStoreUrlLooksValid('shop.example.com'), isTrue);
      expect(wooStoreUrlLooksValid('http://shop.example.com'), isFalse);
      expect(wooStoreUrlLooksValid('https://u:p@shop.example.com'), isFalse);
      expect(wooKeysLookValid('ck_${'a' * 40}', 'cs_${'b' * 40}'), isTrue);
      expect(wooKeysLookValid('ck_short', 'cs_${'b' * 40}'), isFalse);
      expect(wooKeysLookValid('cs_${'a' * 40}', 'ck_${'b' * 40}'), isFalse);
    });

    test('connect body only carries keys for WooCommerce', () {
      expect(connectStoreBody(platform: 'shopify', shopDomain: ' demo.myshopify.com '), {
        'platform': 'shopify',
        'shopDomain': 'demo.myshopify.com',
      });
      final woo = connectStoreBody(
        platform: 'woocommerce',
        shopDomain: 'https://shop.example.com',
        consumerKey: 'ck_x',
        consumerSecret: 'cs_y',
      );
      expect(woo['consumerKey'], 'ck_x');
      expect(woo['consumerSecret'], 'cs_y');
    });

    test('status and sync lines are plain', () {
      expect(storeStatusLabel('connected'), 'Connected');
      expect(storeStatusLabel('pending'), contains('Shopify'));
      expect(storeStatusLabel(null), 'Not connected');
      expect(
        storeSyncSummary({
          'data': {'imported': 3, 'updated': 2, 'skipped': 1, 'stock_pushed': 4, 'truncated': true},
        }),
        'Synced: 3 new, 2 updated, 1 skipped, 4 stock updates sent back. Tap Sync now again for the rest.',
      );
      expect(storeSyncSummary(null), 'Synced: 0 new, 0 updated.');
    });

    test('store tile follows the shopify and woocommerce modules', () {
      final on = flagsFromModules({
        'data': {
          'modules': [
            {'id': 'woocommerce', 'enabled': true},
            {'id': 'maps', 'enabled': true},
          ],
          'integrations': [
            {'provider': 'woocommerce', 'enabled': true, 'verified': false},
            {'provider': 'maps', 'enabled': true, 'verified': false},
          ],
        },
      });
      expect(on.stores, isTrue);
      expect(on.wooEnabled, isTrue);
      expect(on.mapsEnabled, isTrue);
      final off = flagsFromModules({
        'data': {
          'modules': [
            {'id': 'shopify', 'enabled': false},
          ],
        },
      });
      expect(off.stores, isFalse);
    });
  });

  group('maps', () {
    test('config needs a public pk token and https tiles', () {
      expect(FarmMapsConfig.fromBody(null).enabled, isFalse);
      expect(
        FarmMapsConfig.fromBody({
          'data': {'enabled': true, 'public_token': 'sk.secret', 'tile_url': 'https://api.mapbox.com/x'},
        }).enabled,
        isFalse,
      );
      final on = FarmMapsConfig.fromBody({
        'data': {
          'enabled': true,
          'public_token': 'pk.public',
          'tile_url': 'https://api.mapbox.com/styles/v1/mapbox/streets-v12/tiles/256/{z}/{x}/{y}@2x?access_token={accessToken}',
        },
      });
      expect(on.enabled, isTrue);
      expect(on.publicToken, 'pk.public');
    });

    test('route geometry is GeoJSON lng,lat', () {
      final line = routeLine([
        [36.8172, -1.2864],
        [36.9278, -1.3192],
        [999, 999],
        'bad',
      ]);
      expect(line, hasLength(2));
      expect(line.first.latitude, -1.2864);
      expect(line.first.longitude, 36.8172);
      expect(routeLine(null), isEmpty);
    });

    test('cargo bodies carry both points only when complete', () {
      expect(cargoPointsBody(pickupLat: -1.2, pickupLng: 36.8), {'pickupLat': -1.2, 'pickupLng': 36.8});
      expect(cargoPointsBody(pickupLat: -1.2), isEmpty);
      final book = cargoBookBody(
        fromZone: 'A',
        toZone: 'B',
        weightKg: 1,
        idempotencyKey: 'k-123456',
        auth: {'pin': '1234'},
        points: cargoPointsBody(deliveryLat: -1.3, deliveryLng: 36.9),
      );
      expect(book['deliveryLat'], -1.3);
      expect(book['pin'], '1234');
    });

    test('quote copy shows a real route only when the server sends one', () {
      expect(
        cargoQuoteSummary({'data': {'price_farm': 428, 'eta': 25, 'distance_km': 15.4, 'maps_verified': true}}),
        '428 FARM. About 25 min by road. Verified route, 15.4 km.',
      );
      final lines = feeSummary(cargoFeeLines({'price_farm': 428, 'eta': 25, 'distance_km': 15.4, 'maps_verified': true}));
      expect(lines, contains('Road distance: 15.4 km'));
      expect(lines, contains('About 25 min'));
    });

    test('server points are validated', () {
      expect(pointFrom({'lat': -1.2, 'lng': 36.8}), (lat: -1.2, lng: 36.8));
      expect(pointFrom({'lat': 100, 'lng': 36.8}), isNull);
      expect(pointFrom(null), isNull);
      final place = FarmPlace.fromMap({'lat': -1.2, 'lng': 36.8, 'address': 'Kenyatta Ave'});
      expect(place?.address, 'Kenyatta Ave');
    });
  });

  testWidgets('store connections page uses Business tool boxes', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: StoreConnectionsPage(
        flags: const EcosystemFlags(stores: true, shopifyEnabled: true),
        preview: const {
          'data': [
            {
              'id': 'c1',
              'platform': 'shopify',
              'shop_domain': 'demo.myshopify.com',
              'status': 'connected',
              'products': 12,
              'orders': 3,
              'last_synced_at': null,
            },
          ],
          'flags': {'shopify': true, 'woocommerce': false},
        },
      ),
    ));
    await tester.pump();
    expect(find.byType(BizToolGrid), findsOneWidget);
    for (final label in ['Connect Shopify', 'Connect WooCommerce', 'Sync all']) {
      expect(find.descendant(of: find.byType(BizToolTile), matching: find.text(label)), findsOneWidget, reason: label);
    }
    expect(find.text('demo.myshopify.com'), findsOneWidget);
    expect(find.widgetWithText(StatusPill, 'Connected'), findsOneWidget);
    expect(find.text('Sync now'), findsOneWidget);
    expect(find.textContaining('does not charge'), findsOneWidget);
  });

  testWidgets('store connections tile shows in the tools grid', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: EcosystemTools(preview: EcosystemFlags(stores: true, cargo: true)),
        ),
      ),
    ));
    await tester.pump();
    expect(find.descendant(of: find.byType(BizToolTile), matching: find.text('Store Integrations')), findsOneWidget);
  });

  testWidgets('address picker without maps explains and does not crash', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: AddressPickerPage(title: 'Pickup point', previewConfig: FarmMapsConfig.off),
    ));
    await tester.pump();
    expect(find.textContaining('Map preview is unavailable'), findsOneWidget);
    final useMyLocation = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Use my location'),
    );
    expect(useMyLocation.onPressed, isNotNull, reason: 'Use my location must work without map tiles');
    expect(find.text('Use this address'), findsOneWidget);
  });
}
