import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '/pages/business/ops/ops_ui.dart';
import 'ecosystem_api.dart';
import 'commerce_cargo_ui.dart';
import 'ecosystem_logic.dart';

/// Connect Shopify (OAuth) or WooCommerce (REST keys), then sync products
/// and stock, and send tracking back for store orders. Orders were paid on
/// the store, so nothing here moves FARM money.
class StoreConnectionsPage extends StatefulWidget {
  const StoreConnectionsPage({super.key, required this.flags, this.preview});
  final EcosystemFlags flags;
  final Map<String, dynamic>? preview;

  @override
  State<StoreConnectionsPage> createState() => _StoreConnectionsPageState();
}

class _StoreConnectionsPageState extends State<StoreConnectionsPage> {
  List<Map<String, dynamic>> _rows = const [];
  Map<String, dynamic> _flags = const {};
  bool _loading = true;
  String? _error;
  String? _status;

  @override
  void initState() {
    super.initState();
    if (widget.preview != null) {
      _apply(widget.preview!);
      _loading = false;
      return;
    }
    _load();
  }

  void _apply(Map<String, dynamic> body) {
    _rows = recordList(body);
    _flags = storeFlags(body);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final body = await EcosystemApi.stores();
      if (mounted) setState(() => _apply(body));
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool get _shopifyOn => _flags['shopify'] == true || widget.flags.shopifyEnabled;
  bool get _wooOn => _flags['woocommerce'] == true || widget.flags.wooEnabled;

  Future<void> _connectShopify() async {
    if (!_shopifyOn) {
      bizSnack(context, 'Shopify is switched off on the server');
      return;
    }
    final shop = await _ask(
      title: 'Connect Shopify',
      fields: const [('Store address', 'mystore.myshopify.com', false)],
    );
    if (shop == null || !mounted) return;
    final domain = normalizeShopifyDomain(shop[0]);
    if (domain == null) {
      bizSnack(context, 'Use your myshopify.com address, like mystore.myshopify.com');
      return;
    }
    final result = await runBusy(context, () => EcosystemApi.connectStore(platform: 'shopify', shopDomain: domain));
    final url = Uri.tryParse(storeInstallUrl(result) ?? '');
    if (url == null || url.scheme != 'https' || !url.host.endsWith('.myshopify.com')) {
      if (result != null && mounted) bizSnack(context, 'Shopify did not return an install link');
      return;
    }
    final opened = await launchUrl(url, mode: LaunchMode.externalApplication);
    if (!mounted) return;
    bizSnack(context, opened ? 'Approve FARM in Shopify, then come back and tap Refresh' : 'Could not open Shopify');
    _load();
  }

  Future<void> _connectWoo() async {
    if (!_wooOn) {
      bizSnack(context, 'WooCommerce is switched off on the server');
      return;
    }
    final values = await _ask(
      title: 'Connect WooCommerce',
      note: 'In WordPress go to WooCommerce > Settings > Advanced > REST API, add a key with Read/Write permission, and paste it here.',
      fields: const [
        ('Store address', 'https://shop.example.com', false),
        ('Consumer key', 'ck_...', true),
        ('Consumer secret', 'cs_...', true),
      ],
    );
    if (values == null || !mounted) return;
    if (!wooStoreUrlLooksValid(values[0])) {
      bizSnack(context, 'The store address must start with https://');
      return;
    }
    if (!wooKeysLookValid(values[1], values[2])) {
      bizSnack(context, 'Paste the full consumer key (ck_...) and secret (cs_...)');
      return;
    }
    final result = await runBusy(
      context,
      () => EcosystemApi.connectStore(
        platform: 'woocommerce',
        shopDomain: values[0],
        consumerKey: values[1],
        consumerSecret: values[2],
      ),
      success: 'WooCommerce connected',
    );
    if (result != null) _load();
  }

  Future<void> _sync(Map<String, dynamic> row) async {
    final result = await runBusy(context, () => EcosystemApi.syncStore('${row['id']}'));
    if (result != null && mounted) {
      bizSnack(context, storeSyncSummary(result));
      _load();
    }
  }

  Future<void> _disconnect(Map<String, dynamic> row) async {
    final ok = await confirmAction(
      context,
      title: 'Disconnect this store?',
      message: 'FARM stops syncing and forgets the store keys. Imported products stay in your catalogue.',
      confirm: 'Disconnect',
    );
    if (!ok || !mounted) return;
    final result = await runBusy(context, () => EcosystemApi.disconnectStore('${row['id']}'));
    if (result != null && mounted) {
      bizSnack(context, storeDisconnectNote(result));
      _load();
    }
  }

  Future<List<String>?> _ask({
    required String title,
    String? note,
    required List<(String, String, bool)> fields,
  }) async {
    final controllers = [for (final _ in fields) TextEditingController()];
    try {
      return await showDialog<List<String>>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (note != null) ...[
                Text(note, style: TextStyle(color: mutedColor(ctx), fontSize: 13)),
                const SizedBox(height: 12),
              ],
              for (var i = 0; i < fields.length; i++) ...[
                TextField(
                  controller: controllers[i],
                  obscureText: fields[i].$3,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: bizInput(ctx, fields[i].$1, hint: fields[i].$2),
                ),
                const SizedBox(height: 8),
              ],
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Cancel', style: TextStyle(color: mutedColor(ctx)))),
            TextButton(
              onPressed: () => Navigator.pop(ctx, [for (final c in controllers) c.text.trim()]),
              child: Text('Continue', style: TextStyle(color: fgColor(ctx), fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      );
    } finally {
      for (final c in controllers) {
        c.dispose();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return BizScaffold(
      title: 'Store Integrations',
      actions: [IconButton(onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh), tooltip: 'Refresh')],
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          BizToolGrid(tiles: [
            BizToolTile(
              icon: Icons.shopping_bag_outlined,
              label: 'Connect Shopify',
              semanticHint: _shopifyOn ? 'Opens Shopify to approve the FARM app' : 'Shopify is switched off',
              onTap: _connectShopify,
            ),
            BizToolTile(
              icon: Icons.storefront_outlined,
              label: 'Connect WooCommerce',
              semanticHint: _wooOn ? 'Connect with a WooCommerce REST key' : 'WooCommerce is switched off',
              onTap: _connectWoo,
            ),
            BizToolTile(
              icon: Icons.sync,
              label: 'Sync all',
              semanticHint: 'Import products and update stock for every connected store',
              onTap: () async {
                for (final row in _rows.where((r) => r['status'] == 'connected')) {
                  await _sync(row);
                  if (!mounted) return;
                }
              },
            ),
          ]),
          const SizedBox(height: 12),
          Text(
            'Products come in as drafts in your supplier catalogue. Stock stays in step both ways. '
            'Store orders were paid on your store, so FARM does not charge or pay anything for them.',
            style: TextStyle(color: mutedColor(context), fontSize: 13),
          ),
          const SizedBox(height: 12),
          CommerceStatGrid([
            CommerceStat('Connected', statValue(_rows.where((r) => r['status'] == 'connected').length), icon: Icons.link_rounded),
            CommerceStat('Products synced', statValue(sumField(_rows, const ['products']) ?? 0), icon: Icons.inventory_2_outlined),
            CommerceStat('Store orders', statValue(sumField(_rows, const ['orders']) ?? 0), icon: Icons.receipt_long_outlined),
            CommerceStat('Need attention', statValue(_rows.where((r) => '${r['last_error'] ?? ''}'.isNotEmpty || r['status'] == 'error').length), icon: Icons.error_outline),
          ]),
          const SizedBox(height: 12),
          StatusFilterChips(
            options: const ['connected', 'pending', 'error', 'disconnected'],
            selected: _status,
            onSelected: (s) => setState(() => _status = s),
          ),
          const SizedBox(height: 12),
          if (_loading && _rows.isEmpty)
            const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
          else if (_error != null && _rows.isEmpty)
            BizMessage(icon: Icons.cloud_off_rounded, title: 'Could not load stores', message: _error!, action: _load, actionLabel: 'Retry')
          else if (_rows.isEmpty)
            const BizMessage(icon: Icons.storefront_outlined, title: 'No stores connected yet', message: 'Connect Shopify or WooCommerce above.')
          else
            for (final row in _rows.where((r) => _status == null || r['status'] == _status)) _StoreCard(
              onLog: () => showRecordSheet(context, title: 'Sync log', status: row['status'], rows: [
                ('Store', '${row['shop_domain'] ?? '—'}'),
                ('Platform', row['platform'] == 'shopify' ? 'Shopify' : 'WooCommerce'),
                ('Connected on', shortDate(row['created_at'])),
                ('Last sync', row['last_synced_at'] == null ? 'Never' : shortDate(row['last_synced_at'])),
                ('Last problem', '${row['last_error'] ?? ''}'.isEmpty ? 'None' : '${row['last_error']}'),
                ('Products', '${row['products'] ?? 0}'),
                ('Orders', '${row['orders'] ?? 0}'),
              ]),
              row: row,
              onSync: () => _sync(row),
              onOrders: () => pushPage(context, StoreOrdersPage(connection: row)),
              onDisconnect: () => _disconnect(row),
            ),
        ]),
      ),
    );
  }
}

class _StoreCard extends StatelessWidget {
  const _StoreCard({required this.row, required this.onSync, required this.onOrders, required this.onDisconnect, required this.onLog});
  final Map<String, dynamic> row;
  final VoidCallback onLog;
  final VoidCallback onSync;
  final VoidCallback onOrders;
  final VoidCallback onDisconnect;

  @override
  Widget build(BuildContext context) {
    final connected = row['status'] == 'connected';
    final platform = row['platform'] == 'shopify' ? 'Shopify' : 'WooCommerce';
    final error = '${row['last_error'] ?? ''}'.trim();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: BizCard(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(row['platform'] == 'shopify' ? Icons.shopping_bag_outlined : Icons.storefront_outlined, color: fgColor(context)),
            const SizedBox(width: 10),
            Expanded(
              child: Text('${row['shop_domain'] ?? platform}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(context))),
            ),
            StatusPill(row['status'], label: storeStatusLabel(row['status'])),
          ]),
          const SizedBox(height: 8),
          KeyValue('Platform', platform),
          KeyValue('Products', '${row['products'] ?? 0}'),
          KeyValue('Orders', '${row['orders'] ?? 0}'),
          KeyValue('Last sync', row['last_synced_at'] == null ? 'Never' : shortDate(row['last_synced_at'])),
          if (error.isNotEmpty) KeyValue('Problem', error),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (connected)
              ElevatedButton(style: primaryButtonStyle(context), onPressed: onSync, child: const Text('Sync now')),
            OutlinedButton(style: secondaryButtonStyle(context), onPressed: onOrders, child: const Text('Orders')),
            OutlinedButton(style: secondaryButtonStyle(context), onPressed: onLog, child: const Text('Sync log')),
            if (row['status'] != 'disconnected')
              OutlinedButton(style: secondaryButtonStyle(context), onPressed: onDisconnect, child: const Text('Disconnect')),
          ]),
        ]),
      ),
    );
  }
}

class StoreOrdersPage extends StatefulWidget {
  const StoreOrdersPage({super.key, required this.connection});
  final Map<String, dynamic> connection;

  @override
  State<StoreOrdersPage> createState() => _StoreOrdersPageState();
}

class _StoreOrdersPageState extends State<StoreOrdersPage> {
  List<Map<String, dynamic>> _orders = const [];
  bool _loading = true;

  String get _id => '${widget.connection['id']}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final body = await EcosystemApi.storeOrders(_id);
      if (mounted) setState(() => _orders = recordList(body));
    } catch (e) {
      if (mounted) bizSnack(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _fulfil(Map<String, dynamic> order) async {
    final tracking = TextEditingController();
    final carrier = TextEditingController();
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Ship order ${order['order_number'] ?? ''}'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: tracking, decoration: bizInput(ctx, 'Tracking number')),
            const SizedBox(height: 8),
            TextField(controller: carrier, decoration: bizInput(ctx, 'Carrier (optional)')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Cancel', style: TextStyle(color: mutedColor(ctx)))),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('Mark shipped', style: TextStyle(color: fgColor(ctx), fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      if (tracking.text.trim().length < 2) {
        bizSnack(context, 'Enter the tracking number');
        return;
      }
      final result = await runBusy(
        context,
        () => EcosystemApi.fulfilStoreOrder(
          connectionId: _id,
          orderId: '${order['id']}',
          tracking: tracking.text.trim(),
          company: carrier.text.trim(),
        ),
        success: 'Tracking sent to the store',
      );
      if (result != null) _load();
    } finally {
      tracking.dispose();
      carrier.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return BizScaffold(
      title: 'Store orders',
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          if (_loading && _orders.isEmpty)
            const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
          else if (_orders.isEmpty)
            Text('No orders from this store yet.', style: TextStyle(color: mutedColor(context)))
          else
            for (final order in _orders)
              BizTile(
                title: 'Order ${order['order_number'] ?? order['external_order_id'] ?? ''}',
                subtitle: [
                  order['status'] == 'fulfilled' ? 'Shipped' : 'Waiting to ship',
                  if (order['total'] != null) '${order['total']} ${order['currency'] ?? ''}'.trim(),
                  shortDate(order['created_at']),
                ].join(' · '),
                leading: Icons.receipt_long_outlined,
                trailing: order['status'] == 'received' ? const Icon(Icons.chevron_right) : null,
                onTap: order['status'] == 'received' ? () => _fulfil(order) : null,
              ),
        ]),
      ),
    );
  }
}
