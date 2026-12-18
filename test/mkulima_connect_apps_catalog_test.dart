import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:farm/pages/mkulima/mkulima_connect_apps_page.dart';

Map<String, dynamic> _app(
  String slug,
  String name,
  String category,
  String authType,
  String icon, {
  bool oauthConfigured = false,
  String? defaultBase,
  bool requiresBaseUrl = false,
  String description = '',
}) => {
  'slug': slug,
  'name': name,
  'category': category,
  'auth_type': authType,
  'description': description.isEmpty ? '$name integration' : description,
  'icon': icon,
  'oauth_configured': oauthConfigured,
  'default_api_base_url': defaultBase,
  'requires_base_url': requiresBaseUrl,
};

final List<Map<String, dynamic>> _catalog = [
  _app('gmail', 'Gmail', 'communication', 'oauth2', 'mail_outline'),
  _app(
    'telegram',
    'Telegram Bot',
    'communication',
    'api_key',
    'send',
    defaultBase: 'https://api.telegram.org',
  ),
  _app(
    'outlook',
    'Microsoft Outlook',
    'communication',
    'oauth2',
    'alternate_email',
    oauthConfigured: true,
  ),
  _app(
    'x-twitter',
    'X / Twitter',
    'social',
    'oauth2',
    'tag',
    description: 'Read posts and publish to X.',
  ),
  _app('tiktok', 'TikTok', 'social', 'oauth2', 'music_note'),
  _app(
    'google-sheets',
    'Google Sheets',
    'productivity',
    'oauth2',
    'table_chart',
  ),
  _app('dropbox', 'Dropbox', 'storage', 'oauth2', 'cloud_download'),
  _app(
    'stripe',
    'Stripe',
    'commerce',
    'oauth2',
    'payment',
    defaultBase: 'https://api.stripe.com/v1',
    description: 'View payments and customers.',
  ),
  _app(
    'woocommerce',
    'WooCommerce',
    'commerce',
    'api_key',
    'shopping_cart',
    requiresBaseUrl: true,
  ),
  _app('hubspot', 'HubSpot', 'crm', 'oauth2', 'contacts'),
  _app('figma', 'Figma', 'design', 'oauth2', 'design_services'),
  _app(
    'render',
    'Render',
    'developer',
    'api_key',
    'dns',
    defaultBase: 'https://api.render.com/v1',
  ),
  _app(
    'custom-api',
    'Custom REST API',
    'developer',
    'custom_api',
    'api',
    requiresBaseUrl: true,
  ),
];

void main() {
  group('Catalog helpers', () {
    test('categories are derived in a stable, friendly order', () {
      expect(mkulimaCatalogCategories(_catalog), [
        'communication',
        'social',
        'productivity',
        'storage',
        'commerce',
        'crm',
        'design',
        'developer',
      ]);
      expect(mkulimaCategoryLabel('crm'), 'CRM');
      expect(mkulimaCategoryLabel('social'), 'Social');
      expect(mkulimaCategoryLabel('new_tools'), 'New Tools');
    });

    test('search matches name, slug, category, and description', () {
      expect(
        filterMkulimaIntegrations(
          _catalog,
          query: 'sheet',
        ).map((e) => e['slug']),
        ['google-sheets'],
      );
      expect(
        filterMkulimaIntegrations(
          _catalog,
          query: 'x twitter',
        ).map((e) => e['slug']),
        ['x-twitter'],
      );
      expect(
        filterMkulimaIntegrations(
          _catalog,
          query: 'payments',
        ).map((e) => e['slug']),
        ['stripe'],
      );
      expect(
        filterMkulimaIntegrations(
          _catalog,
          query: 'design',
        ).map((e) => e['slug']),
        ['figma'],
      );
      expect(
        filterMkulimaIntegrations(
          _catalog,
          category: 'commerce',
        ).map((e) => e['slug']),
        ['stripe', 'woocommerce'],
      );
      expect(
        filterMkulimaIntegrations(
          _catalog,
          query: 'store',
          category: 'commerce',
        ),
        isEmpty,
      );
    });

    test('every catalog icon maps to a non-fallback Material icon', () {
      const icons = [
        'cloud_queue',
        'mail_outline',
        'calendar_today',
        'code',
        'storefront',
        'description',
        'forum',
        'api',
        'hub',
        'alternate_email',
        'groups',
        'chat',
        'send',
        'headset_mic',
        'videocam',
        'sms',
        'forward_to_inbox',
        'campaign',
        'tag',
        'work',
        'photo_camera',
        'facebook',
        'music_note',
        'smart_display',
        'table_chart',
        'article',
        'grid_view',
        'view_kanban',
        'task_alt',
        'dashboard',
        'linear_scale',
        'bug_report',
        'menu_book',
        'event_available',
        'cloud',
        'cloud_download',
        'inventory_2',
        'shopping_cart',
        'payment',
        'payments',
        'receipt_long',
        'account_balance',
        'contacts',
        'business_center',
        'design_services',
        'palette',
        'terminal',
        'dns',
        'security',
        'local_fire_department',
        'change_history',
        'storage',
        'webhook',
      ];
      for (final icon in icons) {
        expect(
          mkulimaIntegrationIcon(icon),
          isNot(Icons.extension_outlined),
          reason: '$icon should have a dedicated icon',
        );
      }
      expect(mkulimaIntegrationIcon('unknown_icon'), Icons.extension_outlined);
      expect(mkulimaIntegrationIcon(null), Icons.extension_outlined);
    });

    test('auth badges describe OAuth and API key modes', () {
      expect(
        mkulimaAuthBadge({'auth_type': 'oauth2', 'oauth_configured': true}),
        contains('OAuth 2.0 ready'),
      );
      expect(
        mkulimaAuthBadge({'auth_type': 'oauth2', 'oauth_configured': false}),
        contains('API key'),
      );
      expect(mkulimaAuthBadge({'auth_type': 'api_key'}), 'API key / token');
      expect(mkulimaAuthBadge({'auth_type': 'mcp'}), contains('MCP'));
    });
  });

  group('MkulimaConnectAppsPage catalog UI', () {
    Future<void> pumpPage(
      WidgetTester tester, {
      Future<Map<String, dynamic>> Function(
        String slug, {
        String? displayName,
        String? baseUrl,
        String? apiKey,
        String? accessToken,
      })?
      connectFn,
      Future<bool> Function(Uri url)? openUrlFn,
    }) async {
      tester.view.physicalSize = const Size(420, 6000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: MkulimaConnectAppsPage(
            loadIntegrationsFn: () async => _catalog,
            loadConnectionsFn: () async => const [],
            connectFn: connectFn,
            openUrlFn: openUrlFn,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('search bar and category chips filter the catalog', (
      tester,
    ) async {
      await pumpPage(tester);
      expect(find.byKey(const Key('catalog_search_field')), findsOneWidget);
      expect(
        find.byKey(const Key('catalog_category_chip_all')),
        findsOneWidget,
      );
      for (final c in [
        'communication',
        'social',
        'productivity',
        'storage',
        'commerce',
        'crm',
        'design',
        'developer',
      ]) {
        expect(find.byKey(Key('catalog_category_chip_$c')), findsOneWidget);
      }
      expect(find.text('AVAILABLE INTEGRATIONS (13)'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const Key('catalog_category_chip_commerce')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('catalog_category_chip_commerce')));
      await tester.pumpAndSettle();
      expect(find.text('Stripe'), findsOneWidget);
      expect(find.text('WooCommerce'), findsOneWidget);
      expect(find.text('Gmail'), findsNothing);
      expect(find.text('AVAILABLE INTEGRATIONS (2 OF 13)'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('catalog_search_field')),
        'woo',
      );
      await tester.pumpAndSettle();
      expect(find.text('WooCommerce'), findsOneWidget);
      expect(find.text('Stripe'), findsNothing);

      await tester.enterText(
        find.byKey(const Key('catalog_search_field')),
        'nothing-matches',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('catalog_empty_message')), findsOneWidget);
      await tester.tap(find.byKey(const Key('catalog_clear_filters')));
      await tester.pumpAndSettle();
      expect(find.text('AVAILABLE INTEGRATIONS (13)'), findsOneWidget);
      expect(find.text('Gmail'), findsOneWidget);
    });

    testWidgets('shows category and auth-mode badges', (tester) async {
      await pumpPage(tester);
      expect(find.text('OAuth 2.0 ready · or API key'), findsOneWidget);
      expect(find.text('API key / token'), findsNWidgets(3));
      expect(find.text('Commerce'), findsWidgets);
    });

    testWidgets('API-key provider connects without typing a base URL', (
      tester,
    ) async {
      String? sentSlug;
      String? sentBase = 'unset';
      String? sentKey;
      await pumpPage(
        tester,
        connectFn:
            (
              String slug, {
              String? displayName,
              String? baseUrl,
              String? apiKey,
              String? accessToken,
            }) async {
              sentSlug = slug;
              sentBase = baseUrl;
              sentKey = apiKey;
              return {
                'connection': {'id': 'c1'},
              };
            },
      );
      await tester.tap(find.byKey(const Key('connect_btn_render')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('connect_base_url_field')), findsNothing);
      await tester.enterText(
        find.byKey(const Key('connect_secret_field')),
        'rnd_test_key',
      );
      await tester.tap(find.byKey(const Key('connect_submit_button')));
      await tester.pumpAndSettle();
      expect(sentSlug, 'render');
      expect(sentBase, isNull);
      expect(sentKey, 'rnd_test_key');
    });

    testWidgets('store-specific provider asks for its HTTPS base URL', (
      tester,
    ) async {
      String? sentBase;
      var calls = 0;
      await pumpPage(
        tester,
        connectFn:
            (
              String slug, {
              String? displayName,
              String? baseUrl,
              String? apiKey,
              String? accessToken,
            }) async {
              calls++;
              sentBase = baseUrl;
              return {
                'connection': {'id': 'c2'},
              };
            },
      );
      await tester.tap(find.byKey(const Key('connect_btn_woocommerce')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('connect_secret_field')),
        'ck_123:cs_456',
      );
      await tester.tap(find.byKey(const Key('connect_submit_button')));
      await tester.pumpAndSettle();
      expect(calls, 0);
      expect(find.byKey(const Key('connect_dialog_error')), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('connect_base_url_field')),
        'https://shop.example.co.ke/wp-json/wc/v3',
      );
      await tester.tap(find.byKey(const Key('connect_submit_button')));
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(sentBase, 'https://shop.example.co.ke/wp-json/wc/v3');
    });

    testWidgets('OAuth-ready provider starts OAuth and opens the consent page', (
      tester,
    ) async {
      String? sentKey = 'unset';
      String? sentToken = 'unset';
      Uri? opened;
      await pumpPage(
        tester,
        connectFn:
            (
              String slug, {
              String? displayName,
              String? baseUrl,
              String? apiKey,
              String? accessToken,
            }) async {
              sentKey = apiKey;
              sentToken = accessToken;
              return {
                'connection': {'id': 'c3', 'status': 'pending_oauth'},
                'oauth_url':
                    'https://login.microsoftonline.com/common/oauth2/v2.0/authorize?client_id=x',
              };
            },
        openUrlFn: (uri) async {
          opened = uri;
          return true;
        },
      );
      await tester.tap(find.byKey(const Key('connect_btn_outlook')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('connect_oauth_hint')), findsOneWidget);
      expect(find.text('Start OAuth'), findsOneWidget);
      await tester.tap(find.byKey(const Key('connect_submit_button')));
      await tester.pumpAndSettle();
      expect(sentKey, isNull);
      expect(sentToken, isNull);
      expect(opened?.host, 'login.microsoftonline.com');
    });

    testWidgets('OAuth-ready provider can still connect with a pasted token', (
      tester,
    ) async {
      String? sentToken;
      var opened = false;
      await pumpPage(
        tester,
        connectFn:
            (
              String slug, {
              String? displayName,
              String? baseUrl,
              String? apiKey,
              String? accessToken,
            }) async {
              sentToken = accessToken;
              return {
                'connection': {'id': 'c4'},
              };
            },
        openUrlFn: (uri) async {
          opened = true;
          return true;
        },
      );
      await tester.tap(find.byKey(const Key('connect_btn_outlook')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('connect_secret_field')),
        'eyJ_outlook_token',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('connect_submit_button')));
      await tester.pumpAndSettle();
      expect(sentToken, 'eyJ_outlook_token');
      expect(opened, isFalse);
    });
  });
}
