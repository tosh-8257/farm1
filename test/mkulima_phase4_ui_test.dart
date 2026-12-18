import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:farm/pages/mkulima/mkulima_app_builder_page.dart';
import 'package:farm/pages/mkulima/mkulima_connect_apps_page.dart';

void main() {
  testWidgets(
      'MkulimaConnectAppsPage lists integrations, connects service, toggles permissions & confirms disconnect',
      (tester) async {
    String? connectedSlug;
    bool? updatedAllowed;
    String? disconnectedId;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: MkulimaConnectAppsPage(
          loadIntegrationsFn: () async => [
            {
              'slug': 'github',
              'name': 'GitHub',
              'category': 'developer',
              'auth_type': 'oauth2',
              'description': 'Browse repos and pull requests.',
              'icon': 'code',
              'oauth_configured': false,
            },
            {
              'slug': 'custom-api',
              'name': 'Custom REST API',
              'category': 'developer',
              'auth_type': 'custom_api',
              'description': 'Connect any HTTPS REST API.',
              'icon': 'api',
              'oauth_configured': false,
            },
          ],
          loadConnectionsFn: () async => [
            {
              'id': 'conn-1',
              'display_name': 'My Store API',
              'integration_name': 'Custom REST API',
              'status': 'connected',
              'base_url': 'https://api.mystore.example/v1',
              'icon': 'api',
              'permissions': [
                {
                  'action_key': 'delete_data',
                  'allowed': true,
                  'requires_confirmation': true,
                },
              ],
            },
          ],
          connectFn: (
            String slug, {
            String? displayName,
            String? baseUrl,
            String? apiKey,
            String? accessToken,
          }) async {
            connectedSlug = slug;
            return {'connection': {'id': 'conn-new'}};
          },
          updatePermissionsFn: (
            String connectionId,
            List<Map<String, dynamic>> permissions,
          ) async {
            updatedAllowed = permissions.first['allowed'] as bool?;
            return {'permissions': permissions};
          },
          disconnectFn: (String connectionId) async {
            disconnectedId = connectionId;
            return {'status': 'revoked'};
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Catalog & connected card rendered with sensitive action badge
    expect(find.text('Connect Apps'), findsOneWidget);
    expect(find.text('My Store API'), findsOneWidget);
    expect(find.text('Requires Confirmation'), findsOneWidget);
    expect(find.text('GitHub'), findsOneWidget);
    expect(find.text('Custom REST API'), findsOneWidget);

    // Toggle permission switch
    await tester.tap(find.byKey(const Key('perm_switch_conn-1_delete_data')));
    await tester.pumpAndSettle();
    expect(updatedAllowed, isFalse);

    // Connect dialog opens and submits
    await tester.tap(find.byKey(const Key('connect_btn_github')));
    await tester.pumpAndSettle();
    expect(find.text('Connect GitHub'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('connect_secret_field')),
      'ghp_test_token',
    );
    await tester.tap(find.byKey(const Key('connect_submit_button')));
    await tester.pumpAndSettle();
    expect(connectedSlug, 'github');

    // Disconnect opens confirmation dialog and revokes
    await tester.tap(find.byKey(const Key('disconnect_btn_conn-1')));
    await tester.pumpAndSettle();
    expect(find.text('Disconnect & Revoke Access'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm_disconnect_button')));
    await tester.pumpAndSettle();
    expect(disconnectedId, 'conn-1');
  });

  testWidgets(
      'MkulimaAppBuilderPage creates project, displays file editor, web-preview notice & deploy confirmation dialog',
      (tester) async {
    String? createdName;
    bool? deployConfirmed;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: MkulimaAppBuilderPage(
          loadProjectsFn: () async => [],
          createProjectFn: ({
            required String name,
            required String projectType,
            String? description,
            String? prompt,
          }) async {
            createdName = name;
            return {
              'project': {
                'id': 'proj-1',
                'name': name,
                'project_type': projectType,
                'status': 'preview_ready',
                'current_version': 1,
              },
              'files': [
                {
                  'file_path': 'index.html',
                  'language': 'html',
                  'content': '<!DOCTYPE html><html><body><h1>Farm Shop</h1></body></html>',
                },
              ],
              'is_native_mobile_app': false,
              'platform_notice':
                  'Web preview only — not a published native mobile app.',
            };
          },
          deployProjectFn: (String projectId, {required bool confirmed}) async {
            deployConfirmed = confirmed;
            return {
              'deployed': false,
              'configured': false,
              'message': 'External deploy target not configured yet.',
            };
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Empty state -> Create project dialog
    await tester.tap(find.text('Create First Project'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('create_project_name_field')),
      'Farm Shop',
    );
    await tester.tap(find.byKey(const Key('create_project_submit_button')));
    await tester.pumpAndSettle();

    expect(createdName, 'Farm Shop');
    expect(find.byKey(const Key('app_builder_code_editor')), findsOneWidget);
    expect(find.text('index.html'), findsOneWidget);

    // Preview tab explicitly displays web-preview notice (not a native app)
    await tester.tap(find.text('Preview'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('web_preview_notice_banner')), findsOneWidget);
    expect(
      find.textContaining('not a published native mobile app'),
      findsOneWidget,
    );

    // Deploy button requires explicit confirmation dialog
    await tester.tap(find.byKey(const Key('app_builder_deploy_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('deploy_confirm_dialog')), findsOneWidget);
    await tester.tap(find.byKey(const Key('deploy_confirm_submit_button')));
    await tester.pumpAndSettle();
    expect(deployConfirmed, isTrue);
  });
}
