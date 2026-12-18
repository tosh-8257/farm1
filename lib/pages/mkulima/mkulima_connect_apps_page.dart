import 'package:flutter/material.dart';
import '/backend/api_requests/mkulima_api.dart';

const _obsidianBg = Color(0xFF0C0D10);
const _glassCard = Color(0xFF15171E);
const _goldAccent = Color(0xFFD4AF37);
const _goldSoft = Color(0xFFE8D5A6);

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
  });

  final Future<List<Map<String, dynamic>>> Function()? loadIntegrationsFn;
  final Future<List<Map<String, dynamic>>> Function()? loadConnectionsFn;
  final Future<Map<String, dynamic>> Function(
    String integrationSlug, {
    String? displayName,
    String? baseUrl,
    String? apiKey,
    String? accessToken,
  })? connectFn;
  final Future<Map<String, dynamic>> Function(
    String connectionId,
    List<Map<String, dynamic>> permissions,
  )? updatePermissionsFn;
  final Future<Map<String, dynamic>> Function(String connectionId)?
      disconnectFn;

  @override
  State<MkulimaConnectAppsPage> createState() => _MkulimaConnectAppsPageState();
}

class _MkulimaConnectAppsPageState extends State<MkulimaConnectAppsPage> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _integrations = const [];
  List<Map<String, dynamic>> _connections = const [];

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

  IconData _iconFor(String? iconName) {
    switch (iconName) {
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
      default:
        return Icons.extension_outlined;
    }
  }

  Future<void> _openConnectDialog(Map<String, dynamic> integration) async {
    final slug = (integration['slug'] ?? '').toString();
    final name = (integration['name'] ?? slug).toString();
    final authType = (integration['auth_type'] ?? 'api_key').toString();
    final oauthConfigured = integration['oauth_configured'] == true;
    final needsUrl = authType == 'custom_api' || authType == 'mcp';

    final displayCtrl = TextEditingController(text: name);
    final urlCtrl = TextEditingController();
    final secretCtrl = TextEditingController();

    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _glassCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: _goldAccent.withValues(alpha: 0.3)),
        ),
        title: Text(
          'Connect $name',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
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
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'HTTPS Base URL',
                    hintText: 'https://api.example.com',
                    labelStyle: TextStyle(color: _goldSoft),
                  ),
                ),
              ],
              if (!oauthConfigured || needsUrl) ...[
                const SizedBox(height: 10),
                TextField(
                  key: const Key('connect_secret_field'),
                  controller: secretCtrl,
                  obscureText: true,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: authType == 'oauth2'
                        ? 'Access Token or API Key'
                        : 'API Key / Bearer Token',
                    labelStyle: const TextStyle(color: _goldSoft),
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
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(oauthConfigured && !needsUrl ? 'Start OAuth' : 'Connect'),
          ),
        ],
      ),
    );

    if (submitted != true || !mounted) return;
    try {
      final connectCall = widget.connectFn ??
          (
            String s, {
            String? displayName,
            String? baseUrl,
            String? apiKey,
            String? accessToken,
          }) =>
              MkulimaApi.connectIntegration(
                s,
                displayName: displayName,
                baseUrl: baseUrl,
                apiKey: apiKey,
                accessToken: accessToken,
              );

      final secret = secretCtrl.text.trim();
      await connectCall(
        slug,
        displayName: displayCtrl.text.trim(),
        baseUrl: needsUrl ? urlCtrl.text.trim() : null,
        apiKey: secret.isNotEmpty ? secret : null,
        accessToken: authType == 'oauth2' && secret.isNotEmpty ? secret : null,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Connected $name securely.')),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Connect failed: $e')),
      );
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
      final updateCall = widget.updatePermissionsFn ??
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Permission update failed: $e')),
      );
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Disconnect failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeConnections = _connections
        .where((c) => (c['status'] ?? '') != 'revoked')
        .toList();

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
              : ListView(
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
                    _buildSectionHeader('Available Integrations'),
                    const SizedBox(height: 8),
                    for (final integ in _integrations)
                      _buildIntegrationCard(integ),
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
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
    final authType = (integ['auth_type'] ?? '').toString();
    final oauthConfigured = integ['oauth_configured'] == true;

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
            child: Icon(_iconFor(integ['icon']?.toString()), color: _goldAccent),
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
                Text(
                  authType == 'oauth2'
                      ? (oauthConfigured
                          ? 'OAuth 2.0 ready'
                          : 'API key / token (OAuth env optional)')
                      : authType.toUpperCase(),
                  style: const TextStyle(
                    color: _goldSoft,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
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
}
