import 'dart:io';

import 'package:farm/pages/ecosystem/ecosystem_logic.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('store connect response', () {
    test('reads the Shopify install link inside the server wrapper', () {
      final wrapped = {
        'success': true,
        'data': {'install_url': 'https://demo.myshopify.com/admin/oauth/authorize?x=1', 'enabled': true},
        'message': 'Success',
      };
      expect(storeInstallUrl(wrapped), 'https://demo.myshopify.com/admin/oauth/authorize?x=1');
    });

    test('still reads a top-level install link', () {
      expect(storeInstallUrl({'install_url': 'https://a.myshopify.com/x'}), 'https://a.myshopify.com/x');
    });

    test('no link gives null', () {
      expect(storeInstallUrl({'success': true, 'data': {'connection': {}}}), isNull);
      expect(storeInstallUrl(null), isNull);
      expect(storeInstallUrl({'data': {'install_url': '  '}}), isNull);
    });
  });

  group('store list flags', () {
    test('reads flags from meta, where the server wrapper keeps them', () {
      final body = {
        'success': true,
        'data': <Object>[],
        'meta': {
          'flags': {'shopify': true, 'woocommerce': false},
        },
      };
      expect(storeFlags(body)['shopify'], isTrue);
      expect(storeFlags(body)['woocommerce'], isFalse);
    });

    test('accepts top-level flags and handles none', () {
      expect(storeFlags({'flags': {'woocommerce': true}})['woocommerce'], isTrue);
      expect(storeFlags({'data': <Object>[]}), isEmpty);
    });
  });

  test('disconnect note comes from meta, with a plain fallback', () {
    expect(storeDisconnectNote({'success': true, 'data': {}, 'meta': {'note': 'Remove the app in Shopify.'}}),
        'Remove the app in Shopify.');
    expect(storeDisconnectNote({'note': 'Top level'}), 'Top level');
    expect(storeDisconnectNote({'success': true, 'data': {}}), 'Disconnected');
  });

  test('admin business page has no manual decision buttons (Didit decides)', () {
    final src = File('lib/admin/pages/business_review_page.dart').readAsStringSync();
    expect(src.contains('/review'), isFalse);
    expect(src.contains("_decide('approve')"), isFalse);
    expect(src.contains('read-only'), isTrue);
  });
}
