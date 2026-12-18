import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '/backend/api_requests/mkulima_api.dart';

const _obsidianBg = Color(0xFF0C0D10);
const _glassCard = Color(0xFF15171E);
const _goldAccent = Color(0xFFD4AF37);
const _goldSoft = Color(0xFFE8D5A6);

/// Preferred display order for known catalog categories. Unknown categories
/// returned by the backend are appended alphabetically.
const List<String> _categoryOrder = <String>[
  'communication',
  'social',
  'productivity',
  'storage',
  'commerce',
  'crm',
  'design',
  'developer',
];

/// Human-friendly label for a backend category key.
String mkulimaCategoryLabel(String category) {
  switch (category) {
    case 'communication':
      return 'Communication';
    case 'social':
      return 'Social';
    case 'productivity':
      return 'Productivity';
    case 'storage':
      return 'Storage';
    case 'commerce':
      return 'Commerce';
    case 'crm':
      return 'CRM';
    case 'design':
      return 'Design';
    case 'developer':
      return 'Developer';
    case '':
      return 'Other';
    default:
      return category
          .split(RegExp(r'[_\-\s]+'))
          .where((part) => part.isNotEmpty)
          .map((part) => part[0].toUpperCase() + part.substring(1))
          .join(' ');
  }
}

/// Categories present in [integrations], in [_categoryOrder] first, then any
/// other categories alphabetically.
List<String> mkulimaCatalogCategories(List<Map<String, dynamic>> integrations) {
  final present = <String>{
    for (final integ in integrations)
      (integ['category'] ?? '').toString().trim().toLowerCase(),
  }..remove('');
  final ordered = <String>[
    for (final c in _categoryOrder)
      if (present.remove(c)) c,
  ];
  final rest = present.toList()..sort();
  return <String>[...ordered, ...rest];
}

/// Filters [integrations] by free-text [query] (name, slug, category label,
/// description) and optional [category] key (null or empty = all).
List<Map<String, dynamic>> filterMkulimaIntegrations(
  List<Map<String, dynamic>> integrations, {
  String query = '',
  String? category,
}) {
  final q = query.trim().toLowerCase();
  final cat = (category ?? '').trim().toLowerCase();
  return integrations.where((integ) {
    final integCategory = (integ['category'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    if (cat.isNotEmpty && integCategory != cat) return false;
    if (q.isEmpty) return true;
    final haystack = <String>[
      (integ['name'] ?? '').toString(),
      (integ['slug'] ?? '').toString().replaceAll('-', ' '),
      integCategory,
      mkulimaCategoryLabel(integCategory),
      (integ['description'] ?? '').toString(),
    ].join(' ').toLowerCase();
    return haystack.contains(q);
  }).toList();
}

/// Maps a backend icon name to a Material icon. Unknown names fall back to a
/// neutral extension icon so no app ever shows a broken icon.
IconData mkulimaIntegrationIcon(String? iconName) {
  switch (iconName) {
    // Original catalog
    case 'cloud_queue':
      return Icons.cloud_queue_rounded;
    case 'mail_outline':
      return Icons.mail_outline_rounded;
    case 'calendar_today':
      return Icons.calendar_today_rounded;
    case 'code':
      return Icons.code_rounded;
    case 'storefront':
      return Icons.storefront_rounded;
    case 'description':
      return Icons.description_outlined;
    case 'forum':
      return Icons.forum_outlined;
    case 'api':
      return Icons.api_rounded;
    case 'hub':
      return Icons.hub_outlined;
    // Communication
    case 'alternate_email':
      return Icons.alternate_email_rounded;
    case 'groups':
      return Icons.groups_rounded;
    case 'chat':
      return Icons.chat_rounded;
    case 'send':
      return Icons.send_rounded;
    case 'headset_mic':
      return Icons.headset_mic_rounded;
    case 'videocam':
      return Icons.videocam_rounded;
    case 'sms':
      return Icons.sms_rounded;
    case 'forward_to_inbox':
      return Icons.forward_to_inbox_rounded;
    case 'campaign':
      return Icons.campaign_rounded;
    // Social & marketing
    case 'tag':
      return Icons.tag_rounded;
    case 'work':
      return Icons.work_rounded;
    case 'photo_camera':
      return Icons.photo_camera_rounded;
    case 'facebook':
      return Icons.facebook_rounded;
    case 'music_note':
      return Icons.music_note_rounded;
    case 'smart_display':
      return Icons.smart_display_rounded;
    // Productivity & collaboration
    case 'table_chart':
      return Icons.table_chart_rounded;
    case 'article':
      return Icons.article_rounded;
    case 'grid_view':
      return Icons.grid_view_rounded;
    case 'view_kanban':
      return Icons.view_kanban_rounded;
    case 'task_alt':
      return Icons.task_alt_rounded;
    case 'dashboard':
      return Icons.dashboard_rounded;
    case 'linear_scale':
      return Icons.linear_scale_rounded;
    case 'bug_report':
      return Icons.bug_report_rounded;
    case 'menu_book':
      return Icons.menu_book_rounded;
    case 'event_available':
      return Icons.event_available_rounded;
    // Storage & files
    case 'cloud':
      return Icons.cloud_rounded;
    case 'cloud_download':
      return Icons.cloud_download_rounded;
    case 'inventory_2':
      return Icons.inventory_2_rounded;
    // Commerce & payments
    case 'shopping_cart':
      return Icons.shopping_cart_rounded;
    case 'payment':
      return Icons.payment_rounded;
    case 'payments':
      return Icons.payments_rounded;
    case 'receipt_long':
      return Icons.receipt_long_rounded;
    case 'account_balance':
      return Icons.account_balance_rounded;
    // CRM & sales
    case 'contacts':
      return Icons.contacts_rounded;
    case 'business_center':
      return Icons.business_center_rounded;
    // Design & creative
    case 'design_services':
      return Icons.design_services_rounded;
    case 'palette':
      return Icons.palette_rounded;
    // Developer & cloud
    case 'terminal':
      return Icons.terminal_rounded;
    case 'dns':
      return Icons.dns_rounded;
    case 'security':
      return Icons.security_rounded;
    case 'local_fire_department':
      return Icons.local_fire_department_rounded;
    case 'change_history':
      return Icons.change_history_rounded;
    case 'storage':
      return Icons.storage_rounded;
    case 'webhook':
      return Icons.webhook_rounded;
    default:
      return Icons.extension_outlined;
  }
}

/// Short badge describing how an integration can be connected.
String mkulimaAuthBadge(Map<String, dynamic> integ) {
  final authType = (integ['auth_type'] ?? 'api_key').toString();
  switch (authType) {
    case 'oauth2':
      return integ['oauth_configured'] == true
          ? 'OAuth 2.0 ready · or API key'
          : 'OAuth 2.0 · or API key / token';
    case 'api_key':
      return 'API key / token';
    case 'custom_api':
      return 'Custom REST API · API key';
    case 'mcp':
      return 'MCP Server · API key';
    default:
      return authType.toUpperCase();
  }
}

/// Mkulima Phase 4 — Connect Apps screen.
/// Lets users connect OAuth 2.0, API-key, Custom REST API, and MCP server
/// integrations, toggle granular permissions, view confirmation guards for
/// sensitive actions, and disconnect/revoke credentials.
class MkulimaConnectAppsPage extends StatefulWidget {
  const MkulimaConnectAppsPage({
    super.key,
    this.loadIntegrationsFn,
    this.loadConnectionsFn,
    this.connectFn,
    this.updatePermissionsFn,
    this.disconnectFn,
    this.openUrlFn,
  });

  final Future<List<Map<String, dynamic>>> Function()? loadIntegrationsFn;
  final Future<List<Map<String, dynamic>>> Function()? loadConnectionsFn;
  final Future<Map<String, dynamic>> Function(
    String integrationSlug, {
    String? displayName,
    String? baseUrl,
    String? apiKey,
    String? accessToken,
  })?
  connectFn;
  final Future<Map<String, dynamic>> Function(
    String connectionId,
    List<Map<String, dynamic>> permissions,
  )?
  updatePermissionsFn;
  final Future<Map<String, dynamic>> Function(String connectionId)?
  disconnectFn;

  /// Opens the provider's OAuth consent page. Defaults to the system browser.
  final Future<bool> Function(Uri url)? openUrlFn;

  @override
  State<MkulimaConnectAppsPage> createState() => _MkulimaConnectAppsPageState();
}

class _MkulimaConnectAppsPageState extends State<MkulimaConnectAppsPage> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _integrations = const [];
  List<Map<String, dynamic>> _connections = const [];
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String? _selectedCategory;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.loadIntegrationsFn != null
            ? widget.loadIntegrationsFn!()
            : MkulimaApi.listIntegrations().then(
                (r) => ((r['integrations'] as List?) ?? const [])
                    .whereType<Map<String, dynamic>>()
                    .toList(),
              ),
        widget.loadConnectionsFn != null
            ? widget.loadConnectionsFn!()
            : MkulimaApi.listConnections().then(
                (r) => ((r['connections'] as List?) ?? const [])
                    .whereType<Map<String, dynamic>>()
                    .toList(),
              ),
      ]);
      if (!mounted) return;
      setState(() {
        _integrations = results[0];
        _connections = results[1];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  IconData _iconFor(String? iconName) => mkulimaIntegrationIcon(iconName);

  bool _requiresBaseUrl(Map<String, dynamic> integration) {
    final authType = (integration['auth_type'] ?? 'api_key').toString();
    return authType == 'custom_api' ||
        authType == 'mcp' ||
        integration['requires_base_url'] == true;
  }

  Future<bool> _openExternalUrl(Uri url) {
    final opener = widget.openUrlFn;
    if (opener != null) return opener(url);
    return launchUrl(url, mode: LaunchMode.externalApplication);
  }

  Future<void> _openConnectDialog(Map<String, dynamic> integration) async {
    final slug = (integration['slug'] ?? '').toString();
    final name = (integration['name'] ?? slug).toString();
    final authType = (integration['auth_type'] ?? 'api_key').toString();
    final oauthConfigured =
        authType == 'oauth2' && integration['oauth_configured'] == true;
    final needsUrl = _requiresBaseUrl(integration);
    final defaultBase = (integration['default_api_base_url'] ?? '').toString();
    final hint = (integration['base_url_hint'] ?? '').toString();
    final isCustom = authType == 'custom_api' || authType == 'mcp';

    final displayCtrl = TextEditingController(text: name);
    final urlCtrl = TextEditingController();
    final secretCtrl = TextEditingController();
    String? dialogError;

    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: _glassCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: _goldAccent.withValues(alpha: 0.3)),
          ),
          title: Text(
            'Connect $name',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Credentials are encrypted at rest with AES-256-GCM and never shared with the client or AI prompts.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontSize: 12,
                  ),
                ),
                if (oauthConfigured) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Sign in with $name (OAuth 2.0), or paste an API key / access token below instead.',
                    key: const Key('connect_oauth_hint'),
                    style: const TextStyle(color: _goldSoft, fontSize: 12),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  key: const Key('connect_display_name_field'),
                  controller: displayCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Connection Label',
                    labelStyle: TextStyle(color: _goldSoft),
                  ),
                ),
                if (needsUrl) ...[
                  const SizedBox(height: 10),
                  TextField(
                    key: const Key('connect_base_url_field'),
                    controller: urlCtrl,
                    keyboardType: TextInputType.url,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'HTTPS Base URL',
                      hintText: hint.isNotEmpty
                          ? hint
                          : 'https://api.example.com',
                      labelStyle: const TextStyle(color: _goldSoft),
                    ),
                  ),
                ] else if (!isCustom) ...[
                  const SizedBox(height: 10),
                  Theme(
                    data: Theme.of(
                      ctx,
                    ).copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      key: const Key('connect_advanced_tile'),
                      tilePadding: EdgeInsets.zero,
                      childrenPadding: EdgeInsets.zero,
                      iconColor: _goldSoft,
                      collapsedIconColor: _goldSoft,
                      title: const Text(
                        'Advanced: custom API base URL',
                        style: TextStyle(color: _goldSoft, fontSize: 12),
                      ),
                      subtitle: defaultBase.isNotEmpty
                          ? Text(
                              'Default: $defaultBase',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.6),
                                fontSize: 11,
                              ),
                            )
                          : null,
                      children: [
                        TextField(
                          key: const Key('connect_base_url_field'),
                          controller: urlCtrl,
                          keyboardType: TextInputType.url,
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            labelText: 'Custom HTTPS Base URL (optional)',
                            hintText: defaultBase.isNotEmpty
                                ? defaultBase
                                : 'https://api.example.com',
                            labelStyle: const TextStyle(color: _goldSoft),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  key: const Key('connect_secret_field'),
                  controller: secretCtrl,
                  obscureText: true,
                  onChanged: (_) => setDialogState(() {}),
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: oauthConfigured
                        ? 'API Key / Access Token (optional)'
                        : authType == 'oauth2'
                        ? 'Access Token or API Key'
                        : 'API Key / Bearer Token',
                    labelStyle: const TextStyle(color: _goldSoft),
                  ),
                ),
                if (dialogError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    dialogError!,
                    key: const Key('connect_dialog_error'),
                    style: const TextStyle(
                      color: Colors.redAccent,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const Key('connect_submit_button'),
              style: FilledButton.styleFrom(
                backgroundColor: _goldAccent,
                foregroundColor: _obsidianBg,
              ),
              onPressed: () {
                final secret = secretCtrl.text.trim();
                final url = urlCtrl.text.trim();
                if (needsUrl && url.isEmpty) {
                  setDialogState(
                    () => dialogError = 'Enter the HTTPS base URL for $name.',
                  );
                  return;
                }
                if (url.isNotEmpty &&
                    !url.toLowerCase().startsWith('https://')) {
                  setDialogState(
                    () => dialogError = 'The base URL must start with https://',
                  );
                  return;
                }
                if (secret.isEmpty && !oauthConfigured) {
                  setDialogState(
                    () => dialogError = 'Enter an API key or access token.',
                  );
                  return;
                }
                Navigator.of(ctx).pop(true);
              },
              child: Text(
                oauthConfigured && secretCtrl.text.trim().isEmpty
                    ? 'Start OAuth'
                    : 'Connect',
              ),
            ),
          ],
        ),
      ),
    );

    final secret = secretCtrl.text.trim();
    final suppliedUrl = urlCtrl.text.trim();
    final displayName = displayCtrl.text.trim();

    if (submitted != true || !mounted) return;
    try {
      final connectCall =
          widget.connectFn ??
          (
            String s, {
            String? displayName,
            String? baseUrl,
            String? apiKey,
            String? accessToken,
          }) => MkulimaApi.connectIntegration(
            s,
            displayName: displayName,
            baseUrl: baseUrl,
            apiKey: apiKey,
            accessToken: accessToken,
          );

      final useAccessToken = authType == 'oauth2' && secret.isNotEmpty;
      final result = await connectCall(
        slug,
        displayName: displayName,
        baseUrl: suppliedUrl.isNotEmpty ? suppliedUrl : null,
        apiKey: secret.isNotEmpty && !useAccessToken ? secret : null,
        accessToken: useAccessToken ? secret : null,
      );
      if (!mounted) return;

      final oauthUrl = (result['oauth_url'] ?? '').toString();
      if (oauthUrl.isNotEmpty) {
        final uri = Uri.tryParse(oauthUrl);
        var opened = false;
        if (uri != null && uri.scheme == 'https') {
          try {
            opened = await _openExternalUrl(uri);
          } catch (_) {
            opened = false;
          }
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              opened
                  ? 'Finish signing in to $name in your browser, then refresh.'
                  : 'Could not open the $name sign-in page. Try again or connect with an API key.',
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Connected $name securely.')));
      }
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Connect failed: $e')));
    }
  }

  Future<void> _togglePermission(
    Map<String, dynamic> connection,
    Map<String, dynamic> perm,
    bool allowed,
  ) async {
    final connId = (connection['id'] ?? '').toString();
    final actionKey = (perm['action_key'] ?? '').toString();
    final requiresConfirmation = perm['requires_confirmation'] == true;

    try {
      final updateCall =
          widget.updatePermissionsFn ??
          (String id, List<Map<String, dynamic>> perms) =>
              MkulimaApi.updateConnectionPermissions(id, perms);

      await updateCall(connId, [
        {
          'action_key': actionKey,
          'allowed': allowed,
          'requires_confirmation': requiresConfirmation,
        },
      ]);
      if (!mounted) return;
      setState(() {
        perm['allowed'] = allowed;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Permission update failed: $e')));
    }
  }

  Future<void> _confirmDisconnect(Map<String, dynamic> connection) async {
    final connId = (connection['id'] ?? '').toString();
    final label = (connection['display_name'] ?? 'this service').toString();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _glassCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: Colors.redAccent.withValues(alpha: 0.4)),
        ),
        title: const Text(
          'Disconnect & Revoke Access',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
        content: Text(
          'Disconnecting "$label" will immediately wipe its encrypted tokens and revoke Mkulima access.',
          style: TextStyle(color: Colors.white.withValues(alpha: 0.8)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('confirm_disconnect_button'),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Disconnect'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    try {
      final disconnectCall =
          widget.disconnectFn ?? MkulimaApi.disconnectConnection;
      await disconnectCall(connId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Disconnected $label and wiped credentials.')),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Disconnect failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeConnections = _connections
        .where((c) => (c['status'] ?? '') != 'revoked')
        .toList();
    final categories = mkulimaCatalogCategories(_integrations);
    final visible = filterMkulimaIntegrations(
      _integrations,
      query: _searchQuery,
      category: _selectedCategory,
    );
    final filtering =
        _searchQuery.trim().isNotEmpty || (_selectedCategory ?? '').isNotEmpty;

    return Scaffold(
      backgroundColor: _obsidianBg,
      appBar: AppBar(
        backgroundColor: _obsidianBg,
        foregroundColor: Colors.white,
        title: const Text('Connect Apps'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded, color: _goldAccent),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _goldAccent))
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _error!,
                  style: const TextStyle(color: Colors.redAccent),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _buildSectionHeader('Connected Services'),
                    const SizedBox(height: 8),
                    if (activeConnections.isEmpty)
                      _glassContainer(
                        child: Text(
                          'No external services connected yet. Connect an app below to grant controlled access.',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.7),
                          ),
                        ),
                      )
                    else
                      for (final conn in activeConnections)
                        _buildConnectionCard(conn),
                    const SizedBox(height: 20),
                    _buildSectionHeader(
                      filtering
                          ? 'Available Integrations (${visible.length} of ${_integrations.length})'
                          : 'Available Integrations (${_integrations.length})',
                    ),
                    const SizedBox(height: 8),
                    _buildSearchField(),
                    const SizedBox(height: 10),
                    _buildCategoryChips(categories),
                    const SizedBox(height: 12),
                    if (visible.isEmpty)
                      _glassContainer(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'No apps match your search.',
                              key: const Key('catalog_empty_message'),
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.7),
                              ),
                            ),
                            TextButton(
                              key: const Key('catalog_clear_filters'),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() {
                                  _searchQuery = '';
                                  _selectedCategory = null;
                                });
                              },
                              child: const Text(
                                'Clear filters',
                                style: TextStyle(color: _goldAccent),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      for (final integ in visible) _buildIntegrationCard(integ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildSearchField() => TextField(
    key: const Key('catalog_search_field'),
    controller: _searchCtrl,
    style: const TextStyle(color: Colors.white),
    textInputAction: TextInputAction.search,
    onChanged: (value) => setState(() => _searchQuery = value),
    decoration: InputDecoration(
      hintText: 'Search apps by name, category, or description',
      hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
      prefixIcon: const Icon(Icons.search_rounded, color: _goldSoft),
      suffixIcon: _searchQuery.isEmpty
          ? null
          : IconButton(
              key: const Key('catalog_search_clear'),
              tooltip: 'Clear search',
              icon: const Icon(Icons.close_rounded, color: _goldSoft),
              onPressed: () {
                _searchCtrl.clear();
                setState(() => _searchQuery = '');
              },
            ),
      filled: true,
      fillColor: _glassCard,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: _goldAccent),
      ),
    ),
  );

  Widget _buildCategoryChips(List<String> categories) {
    Widget chip(String label, String? value, int count) {
      final selected = (_selectedCategory ?? '') == (value ?? '');
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          key: Key('catalog_category_chip_${value ?? 'all'}'),
          label: Text('$label ($count)'),
          selected: selected,
          showCheckmark: false,
          onSelected: (_) => setState(() => _selectedCategory = value),
          selectedColor: _goldAccent,
          backgroundColor: _glassCard,
          side: BorderSide(
            color: selected
                ? _goldAccent
                : Colors.white.withValues(alpha: 0.12),
          ),
          labelStyle: TextStyle(
            color: selected ? _obsidianBg : _goldSoft,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }

    int countFor(String category) => _integrations
        .where(
          (i) =>
              (i['category'] ?? '').toString().trim().toLowerCase() == category,
        )
        .length;

    return SingleChildScrollView(
      key: const Key('catalog_category_chips'),
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          chip('All', null, _integrations.length),
          for (final c in categories)
            chip(mkulimaCategoryLabel(c), c, countFor(c)),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) => Text(
    title.toUpperCase(),
    style: const TextStyle(
      color: _goldSoft,
      fontSize: 12,
      letterSpacing: 1.2,
      fontWeight: FontWeight.w700,
    ),
  );

  Widget _glassContainer({required Widget child}) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: _glassCard,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
    ),
    child: child,
  );

  Widget _buildConnectionCard(Map<String, dynamic> conn) {
    final connId = (conn['id'] ?? '').toString();
    final name = (conn['display_name'] ?? conn['integration_name'] ?? 'App')
        .toString();
    final status = (conn['status'] ?? 'connected').toString();
    final baseUrl = (conn['base_url'] ?? '').toString();
    final perms = ((conn['permissions'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();

    return _glassContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(_iconFor(conn['icon']?.toString()), color: _goldAccent),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    if (baseUrl.isNotEmpty)
                      Text(
                        baseUrl,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.6),
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _goldAccent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: _goldAccent.withValues(alpha: 0.4)),
                ),
                child: Text(
                  status,
                  style: const TextStyle(
                    color: _goldSoft,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (perms.isNotEmpty) ...[
            const SizedBox(height: 12),
            Divider(color: Colors.white.withValues(alpha: 0.08)),
            for (final perm in perms)
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          (perm['action_key'] ?? '').toString(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                          ),
                        ),
                        if (perm['requires_confirmation'] == true)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.amber.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              'Requires Confirmation',
                              style: TextStyle(
                                color: _goldSoft,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Switch(
                    key: Key('perm_switch_${connId}_${perm['action_key']}'),
                    activeThumbColor: _goldAccent,
                    value: perm['allowed'] == true,
                    onChanged: (v) => _togglePermission(conn, perm, v),
                  ),
                ],
              ),
          ],
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              key: Key('disconnect_btn_$connId'),
              onPressed: () => _confirmDisconnect(conn),
              icon: const Icon(Icons.link_off_rounded, color: Colors.redAccent),
              label: const Text(
                'Disconnect & Revoke',
                style: TextStyle(color: Colors.redAccent),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIntegrationCard(Map<String, dynamic> integ) {
    final slug = (integ['slug'] ?? '').toString();
    final name = (integ['name'] ?? slug).toString();
    final desc = (integ['description'] ?? '').toString();
    final category = (integ['category'] ?? '').toString();

    return _glassContainer(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: _goldAccent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              _iconFor(integ['icon']?.toString()),
              color: _goldAccent,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  desc,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    if (category.isNotEmpty)
                      _badge(
                        mkulimaCategoryLabel(category.toLowerCase()),
                        muted: true,
                      ),
                    _badge(mkulimaAuthBadge(integ)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            key: Key('connect_btn_$slug'),
            style: FilledButton.styleFrom(
              backgroundColor: _goldAccent,
              foregroundColor: _obsidianBg,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
            onPressed: () => _openConnectDialog(integ),
            child: const Text('Connect'),
          ),
        ],
      ),
    );
  }

  Widget _badge(String text, {bool muted = false}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: muted
          ? Colors.white.withValues(alpha: 0.06)
          : _goldAccent.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: muted ? Colors.white.withValues(alpha: 0.75) : _goldSoft,
        fontSize: 11,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}
