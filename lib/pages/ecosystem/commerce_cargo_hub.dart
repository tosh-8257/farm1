import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '/app_state.dart';
import '/backend/services/api_service.dart';
import '/core/glass.dart';
import '/pages/business/ops/ops_ui.dart';
import '/pages/merchant_dashboard/merchant_dashboard_widget.dart';
import '/pages/merchant_sales/merchant_sales_widget.dart';
import 'ecosystem_api.dart';
import 'ecosystem_flows.dart';
import 'ecosystem_logic.dart';
import 'ecosystem_pages.dart';
import 'maps/farm_maps.dart';

String _idemKey() {
  final r = Random.secure();
  return List.generate(24, (_) => r.nextInt(36).toRadixString(36)).join();
}

Map<String, dynamic> _dataMap(Object? body) {
  if (body is! Map) return const {};
  final d = body['data'];
  if (d is Map) return Map<String, dynamic>.from(d);
  return Map<String, dynamic>.from(body);
}

bool _isAdmin() {
  try {
    return FFAppState().isAdmin;
  } catch (_) {
    return false;
  }
}

/// The six Commerce and Cargo modules. QR Collection only appears when the
/// hub is opened from the Merchant Portal.
enum CommerceModuleId { qrCollection, dropshipping, suppliers, stores, logistics, finance }

class CommerceModuleInfo {
  const CommerceModuleInfo(this.id, this.title, this.subtitle, this.icon);
  final CommerceModuleId id;
  final String title;
  final String subtitle;
  final IconData icon;
}

/// Which modules show for these server flags. Pure, so tests can check it.
List<CommerceModuleInfo> commerceHubModules(EcosystemFlags flags, {bool includeQrCollection = false}) => [
      if (includeQrCollection)
        const CommerceModuleInfo(CommerceModuleId.qrCollection, 'QR Collection',
            'Your collection QR, QR sales, and personal-wallet settlement.', Icons.qr_code_2_rounded),
      if (flags.dropship || flags.catalogue || flags.orders)
        const CommerceModuleInfo(CommerceModuleId.dropshipping, 'Dropshipping',
            'Catalogue, imports and listings, orders and earnings.', Icons.storefront_outlined),
      if (flags.dropship)
        const CommerceModuleInfo(CommerceModuleId.suppliers, 'Supplier Management',
            'Directory, applications, documents, and order assignments.', Icons.inventory_2_outlined),
      if (flags.stores)
        const CommerceModuleInfo(CommerceModuleId.stores, 'Store Integrations',
            'Shopify and WooCommerce connections, sync, and logs.', Icons.shopping_bag_outlined),
      if (flags.cargo || flags.cargoList || flags.partnerApply || flags.partnerPortal || flags.dispatch)
        const CommerceModuleInfo(CommerceModuleId.logistics, 'Logistics',
            'FARM Cargo shipments, delivery jobs, partners, and fleet.', Icons.local_shipping_outlined),
      if (flags.settlement || flags.orders || flags.dropship)
        const CommerceModuleInfo(CommerceModuleId.finance, 'Financial Operations',
            'Settlements, supplier payables, seller earnings, commissions.', Icons.account_balance_outlined),
    ];

Widget commerceModulePage(CommerceModuleId id, EcosystemFlags flags) {
  switch (id) {
    case CommerceModuleId.qrCollection:
      return const QrCollectionModulePage();
    case CommerceModuleId.dropshipping:
      return const DropshippingModulePage();
    case CommerceModuleId.suppliers:
      return const SupplierModulePage();
    case CommerceModuleId.stores:
      return StoreConnectionsPage(flags: flags);
    case CommerceModuleId.logistics:
      return LogisticsModulePage(flags: flags);
    case CommerceModuleId.finance:
      return const FinancialOpsModulePage();
  }
}

/// Commerce and Cargo overview: summary numbers from the server and one
/// card per module.
class CommerceCargoHubPage extends StatefulWidget {
  const CommerceCargoHubPage({super.key, this.includeQrCollection = false, this.preview});
  final bool includeQrCollection;

  /// Fixed flags for previews and tests: no network calls.
  final EcosystemFlags? preview;

  @override
  State<CommerceCargoHubPage> createState() => _CommerceCargoHubPageState();
}

class _CommerceCargoHubPageState extends State<CommerceCargoHubPage> {
  EcosystemFlags? _flags;
  num? _orders;
  num? _shipments;
  num? _stores;
  num? _earnings;

  @override
  void initState() {
    super.initState();
    if (widget.preview != null) {
      _flags = widget.preview;
      return;
    }
    _load();
  }

  Future<num?> _safe(Future<num?> Function() f) async {
    try {
      return await f();
    } catch (_) {
      return null;
    }
  }

  Future<void> _load() async {
    EcosystemFlags flags;
    try {
      flags = await EcosystemApi.flags();
    } catch (_) {
      flags = EcosystemFlags.hidden;
    }
    if (!mounted) return;
    setState(() => _flags = flags);
    final results = await Future.wait([
      _safe(() async => flags.orders ? recordList(await EcosystemApi.orders(limit: 50)).length : null),
      _safe(() async => flags.cargoList ? recordList(await EcosystemApi.shipments(limit: 50)).length : null),
      _safe(() async => flags.stores
          ? recordList(await EcosystemApi.stores()).where((r) => r['status'] == 'connected').length
          : null),
      _safe(() async => flags.orders || flags.dropship
          ? salesTotals(recordList(await EcosystemApi.sellerEarnings())).net
          : null),
    ]);
    if (!mounted) return;
    setState(() {
      _orders = results[0];
      _shipments = results[1];
      _stores = results[2];
      _earnings = results[3];
    });
  }

  @override
  Widget build(BuildContext context) {
    final flags = _flags;
    return BizScaffold(
      title: 'Commerce and Cargo',
      body: flags == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: widget.preview == null ? _load : () async {},
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
                Text(
                  'Sell, source, ship, and settle in one place. Numbers come from the server; a dash means none yet.',
                  style: TextStyle(color: mutedColor(context)),
                ),
                const SizedBox(height: 12),
                CommerceStatGrid([
                  CommerceStat('Dropship orders', statValue(_orders), icon: Icons.receipt_long_outlined),
                  CommerceStat('Shipments', statValue(_shipments), icon: Icons.local_shipping_outlined),
                  CommerceStat('Stores connected', statValue(_stores), icon: Icons.link_rounded),
                  CommerceStat('Seller earnings', statValue(_earnings, money: true), icon: Icons.savings_outlined),
                ]),
                const SizedBox(height: 16),
                Text('Modules', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fgColor(context))),
                const SizedBox(height: 10),
                ...() {
                  final modules = commerceHubModules(flags, includeQrCollection: widget.includeQrCollection);
                  if (modules.isEmpty) {
                    return [
                      const BizMessage(
                        icon: Icons.cloud_off_rounded,
                        title: 'Not on this server yet',
                        message: 'Commerce and Cargo modules appear here once the server has them switched on.',
                      ),
                    ];
                  }
                  return [
                    for (final m in modules)
                      CommerceRecordCard(
                        key: ValueKey('module-${m.id.name}'),
                        icon: m.icon,
                        title: m.title,
                        subtitle: m.subtitle,
                        onTap: () => pushPage(context, commerceModulePage(m.id, flags)),
                      ),
                  ];
                }(),
              ]),
            ),
    );
  }
}

/// Tabbed module frame.
class _ModuleTabs extends StatelessWidget {
  const _ModuleTabs({required this.title, required this.tabs, required this.views});
  final String title;
  final List<String> tabs;
  final List<Widget> views;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: tabs.length,
      child: BizScaffold(
        title: title,
        body: Column(children: [
          TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            indicatorColor: FarmGlass.isDark(context) ? FarmGlass.champagne : fgColor(context),
            labelColor: fgColor(context),
            unselectedLabelColor: mutedColor(context),
            tabs: [for (final t in tabs) Tab(text: t)],
          ),
          Expanded(child: TabBarView(children: views)),
        ]),
      ),
    );
  }
}

// ───────────────────────────── QR Collection ─────────────────────────────

/// Merchant Portal QR collection. The same QR and backend as before;
/// payments still credit the owner's personal FΛЯM balance.
class QrCollectionModulePage extends StatefulWidget {
  const QrCollectionModulePage({super.key, this.preview});
  final Map<String, dynamic>? preview;
  @override
  State<QrCollectionModulePage> createState() => _QrCollectionModulePageState();
}

class _QrCollectionModulePageState extends State<QrCollectionModulePage> {
  Map<String, dynamic>? _stats;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.preview != null) {
      _stats = widget.preview;
      return;
    }
    _load();
  }

  Future<void> _load() async {
    try {
      final body = await ApiService.request(method: 'GET', path: '/merchant/dashboard');
      final data = _dataMap(body);
      if (!mounted) return;
      setState(() {
        _stats = data['stats'] is Map ? Map<String, dynamic>.from(data['stats'] as Map) : const {};
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _stats;
    return BizScaffold(
      title: 'QR Collection',
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
        const ModuleHeader(
          icon: Icons.qr_code_2_rounded,
          title: 'QR Collection',
          subtitle: 'Customers scan your QR to pay. Payments settle to your personal FΛЯM wallet. Fees are unchanged.',
        ),
        const SizedBox(height: 12),
        if (_error != null)
          BizMessage(icon: Icons.cloud_off_rounded, title: 'Could not load QR sales', message: _error!, action: _load, actionLabel: 'Retry')
        else
          CommerceStatGrid([
            CommerceStat('QR sales today', s == null ? '…' : statValue(commerceNum(s['sales_today_count']) ?? 0), icon: Icons.point_of_sale),
            CommerceStat('Collected today', s == null ? '…' : statValue(commerceNum(s['sales_today']) ?? 0, money: true), icon: Icons.payments_outlined),
          ]),
        const SizedBox(height: 16),
        CommerceRecordCard(
          icon: Icons.qr_code_2_rounded,
          title: 'Show my collection QR',
          subtitle: 'Display, download, share, or regenerate your merchant QR.',
          onTap: () => pushPage(context, const MerchantDashboardWidget(view: MerchantDashboardView.qrCollection)),
        ),
        CommerceRecordCard(
          icon: Icons.receipt_long_outlined,
          title: 'QR sales history',
          subtitle: 'Every collected payment, with receipts.',
          onTap: () => pushPage(context, const MerchantSalesWidget()),
        ),
        const SizedBox(height: 8),
        BizCard(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Icon(Icons.account_balance_wallet_outlined, color: FarmGlass.isDark(context) ? FarmGlass.champagne : fgColor(context)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Settlement: QR payments credit your personal FΛЯM balance straight away. No business registration is needed.',
                style: TextStyle(fontSize: 13, color: mutedColor(context)),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

// ───────────────────────────── Dropshipping ─────────────────────────────

List<Map<String, dynamic>> _variants(Map<String, dynamic> product) => [
      for (final v in (product['variants'] is List ? product['variants'] as List : const []))
        if (v is Map) Map<String, dynamic>.from(v),
    ];

String _priceRange(List<Map<String, dynamic>> variants) {
  final prices = [for (final v in variants) commerceNum(v['wholesale_price'])].whereType<num>().toList();
  if (prices.isEmpty) return '—';
  prices.sort();
  return prices.first == prices.last ? '${prices.first} FARM' : '${prices.first}–${prices.last} FARM';
}

num _available(Map<String, dynamic> v) => (commerceNum(v['stock']) ?? 0) - (commerceNum(v['reserved']) ?? 0);

class DropshippingModulePage extends StatefulWidget {
  const DropshippingModulePage({super.key, this.previewCatalogue, this.previewOrders, this.previewEarnings});
  final List<Map<String, dynamic>>? previewCatalogue;
  final List<Map<String, dynamic>>? previewOrders;
  final List<Map<String, dynamic>>? previewEarnings;
  @override
  State<DropshippingModulePage> createState() => _DropshippingModulePageState();
}

class _DropshippingModulePageState extends State<DropshippingModulePage> {
  final List<Map<String, dynamic>> _imported = [];

  Future<void> _import(Map<String, dynamic> product, Map<String, dynamic> variant) async {
    final values = await askFields(
      context,
      title: 'Import ${product['name'] ?? 'product'}',
      note: 'Step 1 of 3: set your retail price. Supplier price: ${variant['wholesale_price'] ?? '—'} FARM. Next you will see your margin before anything is saved.',
      fields: const [('Your retail price (FARM)', 'e.g. 1200')],
    );
    if (values == null || !mounted) return;
    final price = num.tryParse(values[0]);
    if (price == null || price <= 0) {
      bizSnack(context, 'Enter a retail price above 0');
      return;
    }
    final preview = await runBusy(context, () => EcosystemApi.listingPreview(variantId: '${variant['id']}', retailPrice: price));
    if (preview == null || !mounted) return;
    final go = await showDialog<bool>(
      context: context,
      builder: (dc) => AlertDialog(
        title: const Text('Check your margin'),
        content: Text('Step 2 of 3\n\n${marginPreviewText(_dataMap(preview))}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dc, false), child: const Text('Change price')),
          FilledButton(onPressed: () => Navigator.pop(dc, true), child: const Text('Import')),
        ],
      ),
    );
    if (go != true || !mounted) return;
    final result = await runBusy(
      context,
      () => EcosystemApi.importListing(variantId: '${variant['id']}', retailPrice: price),
    );
    if (result == null || !mounted) return;
    final data = _dataMap(result);
    final listing = data['listing'] is Map ? Map<String, dynamic>.from(data['listing'] as Map) : data;
    setState(() => _imported.insert(0, {
          ...listing,
          'name': product['name'],
          'sku': variant['sku'],
          'wholesale_price': variant['wholesale_price'],
        }));
    bizSnack(
      context,
      '${listing['status']}' == 'active' ? 'Step 3 of 3: listing imported and live' : 'Step 3 of 3: imported. An admin approves it before it can sell.',
    );
  }

  Future<void> _order(Map<String, dynamic> product, Map<String, dynamic> variant) async {
    final values = await askFields(
      context,
      title: 'New order',
      note: 'Order ${product['name'] ?? ''} (${variant['sku'] ?? ''}). The order is unpaid until you pay it into escrow.',
      fields: const [('Quantity', '1'), ('Retail price each (FARM)', null)],
      confirm: 'Place order',
    );
    if (values == null || !mounted) return;
    final qty = int.tryParse(values[0]);
    final price = num.tryParse(values[1]);
    if (qty == null || qty < 1 || price == null || price <= 0) {
      bizSnack(context, 'Enter a quantity and a retail price');
      return;
    }
    final key = _idemKey();
    final result = await runBusy(
      context,
      () => EcosystemApi.placeOrder(idempotencyKey: key, variantId: '${variant['id']}', qty: qty, retail: price),
      success: 'Order placed',
    );
    if (result == null || !mounted) return;
    final data = _dataMap(result);
    final order = data['order'] is Map ? Map<String, dynamic>.from(data['order'] as Map) : data;
    pushPage(context, OrderStatusPage(order: order));
  }

  void _openProduct(Map<String, dynamic> product) {
    final variants = _variants(product);
    final supplier = product['supplier'] is Map ? product['supplier'] as Map : const {};
    showRecordSheet(
      context,
      title: '${product['name'] ?? 'Product'}',
      status: product['status'],
      rows: [
        ('Supplier', '${supplier['legal_name'] ?? '—'}'),
        ('Region', '${supplier['region'] ?? '—'}'),
        ('Category', '${product['category'] ?? '—'}'),
        if ('${product['description'] ?? ''}'.isNotEmpty) ('Description', '${product['description']}'),
      ],
      extra: [
        const SizedBox(height: 8),
        Text('Variants', style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(context))),
        const SizedBox(height: 8),
        if (variants.isEmpty) Text('No variants yet.', style: TextStyle(color: mutedColor(context))),
        for (final v in variants)
          Builder(builder: (ctx) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: BizCard(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text('${v['sku'] ?? 'Variant'}', style: TextStyle(fontWeight: FontWeight.w600, color: fgColor(ctx)))),
                    StatusPill(_available(v) > 0 ? 'active' : 'failed', label: _available(v) > 0 ? '${_available(v)} in stock' : 'Out of stock'),
                  ]),
                  KeyValue('Supplier price', '${v['wholesale_price'] ?? '—'} FARM'),
                  Wrap(spacing: 8, children: [
                    ElevatedButton(
                      style: primaryButtonStyle(ctx),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _import(product, v);
                      },
                      child: const Text('Import'),
                    ),
                    OutlinedButton(
                      style: secondaryButtonStyle(ctx),
                      onPressed: _available(v) > 0
                          ? () {
                              Navigator.pop(ctx);
                              _order(product, v);
                            }
                          : null,
                      child: const Text('Order'),
                    ),
                  ]),
                ]),
              ),
            );
          }),
      ],
    );
  }

  void _openOrder(Map<String, dynamic> order, Future<void> Function() reload) {
    final status = '${order['status'] ?? ''}';
    final items = order['items'] is List ? (order['items'] as List).length : 0;
    showRecordSheet(
      context,
      title: 'Order ${shortId(order['id'])}',
      status: status,
      rows: [
        ('Placed', shortDate(order['created_at'])),
        ('Items', '$items'),
        for (final l in orderFeeLines(order)) (l.label, l.value),
        ('Payment', '${order['payment_transaction_id'] ?? ''}'.isEmpty ? 'Not linked yet' : 'Linked'),
      ],
      actions: (ctx) => [
        if (status == 'placed' || status == 'created')
          ElevatedButton(
            style: primaryButtonStyle(ctx),
            onPressed: () async {
              Navigator.pop(ctx);
              final auth = await confirmWithPin(
                context,
                title: 'Pay for this order',
                message: '${feeSummary(orderFeeLines(order))}\n\nThe server charges your wallet into escrow. Confirm with your PIN or biometrics.',
              );
              if (auth == null || !mounted) return;
              final r = await runBusy(context, () => EcosystemApi.payOrder(orderId: '${order['id']}', auth: auth.authFields()), success: 'Payment sent to escrow');
              if (r != null) reload();
            },
            child: const Text('Pay into escrow'),
          ),
        if (status == 'paid')
          OutlinedButton(
            style: secondaryButtonStyle(ctx),
            onPressed: () async {
              Navigator.pop(ctx);
              final r = await runBusy(context, () => EcosystemApi.forwardOrder('${order['id']}'), success: 'Forwarded to the supplier');
              if (r != null) reload();
            },
            child: const Text('Forward to supplier'),
          ),
        OutlinedButton(
          style: secondaryButtonStyle(ctx),
          onPressed: () {
            Navigator.pop(ctx);
            pushPage(context, OrderStatusPage(order: order));
          },
          child: const Text('Cancel, return or dispute'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return _ModuleTabs(
      title: 'Dropshipping',
      tabs: const ['Catalogue', 'Imported listings', 'Orders', 'Earnings'],
      views: [
        PagedRecords(
          key: const ValueKey('catalogue'),
          preview: widget.previewCatalogue,
          load: (page, _) => EcosystemApi.catalogue(page: page),
          searchHint: 'Search products, categories, SKUs',
          searchKeys: const ['name', 'category', 'description'],
          header: const [
            ModuleHeader(
              icon: Icons.storefront_outlined,
              title: 'Product catalogue',
              subtitle: 'Active products from approved suppliers. Tap a product to see variants, stock, and import it.',
            ),
            SizedBox(height: 12),
          ],
          statsBuilder: (rows) {
            final variants = rows.expand(_variants).toList();
            return [
              CommerceStat('Products', statValue(rows.length), icon: Icons.category_outlined),
              CommerceStat('Variants', statValue(variants.length), icon: Icons.style_outlined),
              CommerceStat('In stock', statValue(variants.where((v) => _available(v) > 0).length), icon: Icons.inventory_outlined),
              CommerceStat('Imported now', statValue(_imported.length), icon: Icons.download_done_rounded),
            ];
          },
          emptyTitle: 'No products yet',
          emptyMessage: 'Approved suppliers have not published products yet.',
          itemBuilder: (ctx, row, _) {
            final variants = _variants(row);
            final supplier = row['supplier'] is Map ? row['supplier'] as Map : const {};
            return CommerceRecordCard(
              icon: Icons.inventory_2_outlined,
              title: '${row['name'] ?? 'Product'}',
              subtitle: [supplier['legal_name'], row['category'], '${variants.length} variant${variants.length == 1 ? '' : 's'}']
                  .where((e) => e != null && '$e'.isNotEmpty)
                  .join(' · '),
              value: _priceRange(variants),
              onTap: () => _openProduct(row),
            );
          },
        ),
        PagedRecords(
          key: const ValueKey('imported-listings'),
          preview: widget.previewCatalogue == null ? null : _imported,
          load: (page, status) => EcosystemApi.merchantListings(page: page, status: status),
          statuses: const ['active', 'pending_approval', 'draft', 'rejected'],
          searchHint: 'Search product or SKU',
          searchKeys: const ['product_name', 'name', 'sku', 'category'],
          header: const [
            ModuleHeader(
              icon: Icons.download_done_rounded,
              title: 'Imported listings',
              subtitle: 'Import from the Catalogue tab. Each import checks your margin first. New listings wait for admin approval before they sell.',
            ),
            SizedBox(height: 12),
          ],
          statsBuilder: (rows) => [
            CommerceStat('Imported', statValue(rows.length)),
            CommerceStat('Live', statValue(rows.where((l) => '${l['status']}' == 'active').length)),
            CommerceStat('Waiting approval', statValue(rows.where((l) => '${l['status']}' != 'active').length)),
          ],
          emptyTitle: 'No imported listings yet',
          emptyMessage: 'Open a product in the Catalogue tab and tap Import.',
          itemBuilder: (ctx, l, _) => CommerceRecordCard(
            icon: Icons.sell_outlined,
            title: '${l['product_name'] ?? l['name'] ?? 'Listing'}',
            subtitle: 'SKU ${l['sku'] ?? '—'} · supplier ${l['wholesale_price'] ?? '—'} FARM',
            status: l['status'],
            value: '${l['retail_price'] ?? '—'} FARM',
            onTap: () => showRecordSheet(ctx, title: '${l['product_name'] ?? l['name'] ?? 'Listing'}', status: l['status'], rows: recordRows(l)),
          ),
        ),
        PagedRecords(
          key: const ValueKey('orders'),
          preview: widget.previewOrders,
          load: (page, status) => EcosystemApi.orders(page: page, status: status),
          statuses: const ['placed', 'paid', 'forwarded', 'fulfilled', 'cancelled'],
          searchHint: 'Search order ID',
          searchKeys: const ['id', 'status'],
          statsBuilder: (rows) {
            final t = salesTotals(rows);
            return [
              CommerceStat('Orders', statValue(rows.length), icon: Icons.receipt_long_outlined),
              CommerceStat('Sales', statValue(t.retail, money: true), icon: Icons.trending_up_rounded),
              CommerceStat('Paid', statValue(rows.where((r) => statusTone(r['status']) == StatusTone.good).length)),
              CommerceStat('Awaiting', statValue(rows.where((r) => statusTone(r['status']) == StatusTone.warn).length)),
            ];
          },
          emptyTitle: 'No orders yet',
          emptyMessage: 'Order from a product in the Catalogue tab.',
          itemBuilder: (ctx, row, reload) => CommerceRecordCard(
            icon: Icons.receipt_long_outlined,
            title: 'Order ${shortId(row['id'])}',
            subtitle: '${shortDate(row['created_at'])} · ${row['items'] is List ? (row['items'] as List).length : 0} item(s)',
            status: row['status'],
            value: '${row['retail_total'] ?? '—'} FARM',
            onTap: () => _openOrder(row, reload),
          ),
        ),
        PagedRecords(
          key: const ValueKey('earnings'),
          preview: widget.previewEarnings,
          pageSize: 1000,
          load: (page, _) => EcosystemApi.sellerEarnings(),
          statsBuilder: (rows) {
            final t = salesTotals(rows);
            return [
              CommerceStat('Sales', statValue(t.retail, money: true)),
              CommerceStat('Supplier cost', statValue(t.supplier, money: true)),
              CommerceStat('FΛЯM commission', statValue(t.commission, money: true)),
              CommerceStat('Your net', statValue(t.net, money: true)),
            ];
          },
          emptyTitle: 'No earnings yet',
          emptyMessage: 'Paid, forwarded, and fulfilled orders show here.',
          itemBuilder: (ctx, row, _) => CommerceRecordCard(
            icon: Icons.savings_outlined,
            title: 'Order ${shortId(row['order_id'])}',
            subtitle: 'Sale ${row['retail'] ?? '—'} · supplier ${row['supplier'] ?? '—'} · commission ${row['commission'] ?? '—'}',
            value: '${row['net'] ?? '—'} FARM',
            onTap: () => showRecordSheet(ctx, title: 'Earning', rows: recordRows(row)),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────── Supplier Management ───────────────────────────

/// Guided supplier application: type, details, review.
class SupplierApplyFlow extends StatefulWidget {
  const SupplierApplyFlow({super.key});
  @override
  State<SupplierApplyFlow> createState() => _SupplierApplyFlowState();
}

class _SupplierApplyFlowState extends State<SupplierApplyFlow> {
  int _step = 0;
  String _kind = 'individual';
  final _name = TextEditingController();
  final _region = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _region.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final r = await runBusy(
      context,
      () => EcosystemApi.applySupplier(kind: _kind, legalName: _name.text.trim(), region: _region.text.trim()),
      success: 'Application sent. An admin reviews it.',
    );
    if (r != null && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return BizScaffold(
      title: 'Become a supplier',
      body: Stepper(
        currentStep: _step,
        onStepTapped: (i) => setState(() => _step = i),
        onStepCancel: _step == 0 ? null : () => setState(() => _step--),
        onStepContinue: () {
          if (_step == 1 && _name.text.trim().length < 2) {
            bizSnack(context, 'Enter the legal name');
            return;
          }
          if (_step < 2) {
            setState(() => _step++);
          } else {
            _submit();
          }
        },
        steps: [
          Step(
            title: const Text('Supplier type'),
            isActive: _step >= 0,
            content: Column(children: [
              RadioGroup<String>(
                groupValue: _kind,
                onChanged: (v) => setState(() => _kind = v ?? 'individual'),
                child: const Column(children: [
                  RadioListTile<String>(value: 'individual', title: Text('Individual'), subtitle: Text('You sell under your own name.')),
                  RadioListTile<String>(value: 'business', title: Text('Business'), subtitle: Text('A registered company supplies the goods.')),
                ]),
              ),
            ]),
          ),
          Step(
            title: const Text('Details'),
            isActive: _step >= 1,
            content: Column(children: [
              TextField(controller: _name, decoration: bizInput(context, 'Legal name')),
              const SizedBox(height: 8),
              TextField(controller: _region, decoration: bizInput(context, 'Region (optional)')),
            ]),
          ),
          Step(
            title: const Text('Review and submit'),
            isActive: _step >= 2,
            content: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              KeyValue('Type', statusLabel(_kind)),
              KeyValue('Legal name', _name.text.trim().isEmpty ? '—' : _name.text.trim()),
              KeyValue('Region', _region.text.trim().isEmpty ? '—' : _region.text.trim()),
              Text('Uses your existing account. After approval, add verification documents from your profile.',
                  style: TextStyle(fontSize: 12, color: mutedColor(context))),
            ]),
          ),
        ],
      ),
    );
  }
}

class SupplierModulePage extends StatefulWidget {
  const SupplierModulePage({super.key, this.previewProfile, this.previewAssignments});
  final Map<String, dynamic>? previewProfile;
  final List<Map<String, dynamic>>? previewAssignments;
  @override
  State<SupplierModulePage> createState() => _SupplierModulePageState();
}

class _SupplierModulePageState extends State<SupplierModulePage> {
  Map<String, dynamic>? _profile;
  bool _loading = true;
  bool _missing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.previewProfile != null) {
      _profile = widget.previewProfile;
      _loading = false;
      return;
    }
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final p = _dataMap(await EcosystemApi.mySupplier());
      if (!mounted) return;
      setState(() {
        _profile = p;
        _missing = false;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      final notFound = '$e'.toLowerCase().contains('not found');
      setState(() {
        _missing = notFound;
        _error = notFound ? null : friendlyError(e);
        _loading = false;
      });
    }
  }

  Widget _profileTab() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
        const ModuleHeader(
          icon: Icons.inventory_2_outlined,
          title: 'Supplier profile',
          subtitle: 'Apply with your existing account. Admins approve, reject, or suspend suppliers.',
        ),
        const SizedBox(height: 12),
        if (_error != null)
          BizMessage(icon: Icons.cloud_off_rounded, title: 'Could not load', message: _error!, action: _load, actionLabel: 'Retry')
        else if (_missing || _profile == null)
          BizMessage(
            icon: Icons.storefront_outlined,
            title: 'You are not a supplier yet',
            message: 'A short guided application: type, details, review.',
            actionLabel: 'Apply as a supplier',
            action: () async {
              final done = await pushPage<bool>(context, const SupplierApplyFlow());
              if (done == true) _load();
            },
          )
        else ...[
          BizCard(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text('${_profile!['legal_name'] ?? 'Supplier'}',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fgColor(context))),
                ),
                StatusPill(_profile!['status']),
              ]),
              const SizedBox(height: 8),
              KeyValue('Type', statusLabel(_profile!['kind'])),
              KeyValue('Region', '${_profile!['region'] ?? '—'}'),
              KeyValue('Delivery regions', '${_profile!['regions'] ?? '—'}'),
              KeyValue('Since', shortDate(_profile!['created_at'])),
              if ('${_profile!['review_notes'] ?? ''}'.isNotEmpty) KeyValue('Review note', '${_profile!['review_notes']}'),
            ]),
          ),
          const SizedBox(height: 12),
          Text('Document verification', style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(context))),
          const SizedBox(height: 8),
          CommerceRecordCard(
            icon: Icons.upload_file_outlined,
            title: 'Add a verification document',
            subtitle: 'Business permit, tax PIN, licence. Admins verify each one.',
            onTap: () async {
              final v = await askFields(
                context,
                title: 'Add document',
                fields: const [('Document type', 'e.g. business_permit'), ('Expires on (optional)', 'YYYY-MM-DD')],
                confirm: 'Save',
              );
              if (v == null || !mounted) return;
              if (v[0].length < 2) {
                bizSnack(context, 'Enter the document type');
                return;
              }
              await runBusy(context, () => EcosystemApi.supplierDocument(kind: v[0], expiresAt: v[1]), success: 'Document saved for review');
            },
          ),
        ],
      ]),
    );
  }

  void _openAssignment(Map<String, dynamic> row, Future<void> Function() reload) {
    final status = '${row['status'] ?? ''}';
    showRecordSheet(
      context,
      title: 'Assignment ${shortId(row['id'])}',
      status: status,
      rows: [
        ('Order', shortId(row['order_id'])),
        ('Received', shortDate(row['created_at'])),
        ('Tracking', '${row['tracking'] ?? '—'}'),
      ],
      actions: (ctx) => [
        if (status == 'pending' || status == 'forwarded' || status == 'open')
          ElevatedButton(
            style: primaryButtonStyle(ctx),
            onPressed: () async {
              Navigator.pop(ctx);
              final r = await runBusy(context, () => EcosystemApi.supplierDecision('${row['id']}', 'accepted'), success: 'Accepted');
              if (r != null) reload();
            },
            child: const Text('Accept'),
          ),
        if (status == 'pending' || status == 'forwarded' || status == 'open')
          OutlinedButton(
            style: secondaryButtonStyle(ctx),
            onPressed: () async {
              Navigator.pop(ctx);
              final r = await runBusy(context, () => EcosystemApi.supplierDecision('${row['id']}', 'rejected'), success: 'Rejected');
              if (r != null) reload();
            },
            child: const Text('Reject'),
          ),
        OutlinedButton(
          style: secondaryButtonStyle(ctx),
          onPressed: () async {
            Navigator.pop(ctx);
            final v = await askFields(context, title: 'Add tracking', fields: const [('Tracking number', null)], confirm: 'Save');
            if (v == null || v[0].length < 2 || !mounted) return;
            final r = await runBusy(context, () => EcosystemApi.supplierTracking(fulfilmentId: '${row['id']}', tracking: v[0]), success: 'Tracking saved');
            if (r != null) reload();
          },
          child: const Text('Add tracking'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return _ModuleTabs(
      title: 'Supplier Management',
      tabs: const ['Profile', 'Products', 'Assignments', 'Directory'],
      views: [
        _profileTab(),
        PagedRecords(
          key: const ValueKey('supplier-products'),
          preview: widget.previewProfile == null ? null : const [],
          load: (page, status) => EcosystemApi.supplierProducts(page: page, status: status),
          statuses: const ['draft', 'active', 'suspended'],
          searchHint: 'Search my products',
          searchKeys: const ['name', 'category'],
          header: [
            ElevatedButton.icon(
              style: primaryButtonStyle(context),
              icon: const Icon(Icons.add_box_outlined),
              label: const Text('Add product'),
              onPressed: () async {
                final v = await askFields(
                  context,
                  title: 'New supplier product',
                  note: 'Create a product, then tap it to add variants, set stock, and publish it to the catalogue.',
                  fields: const [
                    ('Product name', 'e.g. Drip Irrigation Kit'),
                    ('Category (optional)', 'e.g. Irrigation'),
                    ('Description (optional)', null),
                  ],
                  confirm: 'Create',
                );
                if (v == null || v[0].trim().length < 2 || !mounted) return;
                await runBusy(
                  context,
                  () => EcosystemApi.createSupplierProduct(
                    name: v[0].trim(),
                    category: v[1],
                    description: v[2],
                  ),
                  success: 'Product created. Pull down to refresh.',
                );
              },
            ),
            const SizedBox(height: 12),
          ],
          statsBuilder: (rows) => [
            CommerceStat('Products', statValue(rows.length)),
            CommerceStat('Live', statValue(rows.where((r) => r['status'] == 'active').length)),
          ],
          emptyTitle: 'No products',
          emptyMessage: 'Tap Add product to list wholesale items for merchants.',
          itemBuilder: (ctx, row, reload) {
            final productId = '${row['id'] ?? ''}';
            final variants = row['variants'] is List ? row['variants'] as List : const [];
            return CommerceRecordCard(
              icon: Icons.inventory_2_outlined,
              title: '${row['name'] ?? 'Product'}',
              subtitle: '${row['category'] ?? '—'} · ${variants.length} variant${variants.length == 1 ? '' : 's'}',
              status: row['status'],
              onTap: () => showRecordSheet(
                ctx,
                title: '${row['name'] ?? 'Product'}',
                status: row['status'],
                rows: recordRows(row, skip: {'status', 'supplier_id'}),
                actions: (sheetCtx) => [
                  OutlinedButton(
                    style: secondaryButtonStyle(sheetCtx),
                    onPressed: productId.isEmpty
                        ? null
                        : () async {
                            Navigator.pop(sheetCtx);
                            final v = await askFields(
                              context,
                              title: 'Add variant',
                              fields: const [
                                ('SKU', 'e.g. DRIP-100M'),
                                ('Wholesale price (FARM)', 'e.g. 850'),
                                ('Initial stock', 'e.g. 25'),
                              ],
                              confirm: 'Save variant',
                            );
                            if (v == null || !mounted) return;
                            final price = num.tryParse(v[1]);
                            final stock = int.tryParse(v[2]);
                            if (v[0].trim().isEmpty || price == null || price <= 0 || stock == null || stock < 0) {
                              bizSnack(context, 'Enter SKU, wholesale price above 0, and stock');
                              return;
                            }
                            final r = await runBusy(
                              context,
                              () => EcosystemApi.addSupplierVariant(
                                productId: productId,
                                sku: v[0].trim(),
                                wholesalePrice: price,
                                stock: stock,
                              ),
                              success: 'Variant added',
                            );
                            if (r != null) reload();
                          },
                    child: const Text('Add variant'),
                  ),
                  if (variants.isNotEmpty)
                    OutlinedButton(
                      style: secondaryButtonStyle(sheetCtx),
                      onPressed: () async {
                        final firstVar = variants.first is Map ? variants.first as Map : const {};
                        final variantId = '${firstVar['id'] ?? ''}';
                        if (variantId.isEmpty) return;
                        Navigator.pop(sheetCtx);
                        final v = await askFields(
                          context,
                          title: 'Update stock (${firstVar['sku'] ?? 'variant'})',
                          fields: const [('New stock quantity', 'e.g. 50')],
                          confirm: 'Update',
                        );
                        if (v == null || !mounted) return;
                        final stock = int.tryParse(v[0]);
                        if (stock == null || stock < 0) {
                          bizSnack(context, 'Enter a valid stock count');
                          return;
                        }
                        final r = await runBusy(
                          context,
                          () => EcosystemApi.setVariantStock(
                            variantId: variantId,
                            idempotencyKey: _idemKey(),
                            stock: stock,
                          ),
                          success: 'Stock updated',
                        );
                        if (r != null) reload();
                      },
                      child: const Text('Update stock'),
                    ),
                  if ('${row['status']}' != 'active')
                    ElevatedButton(
                      style: primaryButtonStyle(sheetCtx),
                      onPressed: productId.isEmpty
                          ? null
                          : () async {
                              Navigator.pop(sheetCtx);
                              final r = await runBusy(
                                context,
                                () => EcosystemApi.publishSupplierProduct(productId),
                                success: 'Product published to catalogue',
                              );
                              if (r != null) reload();
                            },
                      child: const Text('Publish'),
                    ),
                ],
              ),
            );
          },
        ),
        PagedRecords(
          key: const ValueKey('supplier-assignments'),
          preview: widget.previewAssignments,
          load: (page, status) => EcosystemApi.supplierOrders(page: page, status: status),
          statuses: const ['pending', 'accepted', 'rejected', 'fulfilled'],
          searchHint: 'Search order or tracking',
          searchKeys: const ['id', 'order_id', 'tracking'],
          statsBuilder: (rows) => [
            CommerceStat('Assignments', statValue(rows.length)),
            CommerceStat('To review', statValue(rows.where((r) => statusTone(r['status']) == StatusTone.warn).length)),
            CommerceStat('Accepted', statValue(rows.where((r) => r['status'] == 'accepted').length)),
            CommerceStat('With tracking', statValue(rows.where((r) => '${r['tracking'] ?? ''}'.isNotEmpty).length)),
          ],
          emptyTitle: 'No assignments',
          emptyMessage: 'Orders forwarded to you by sellers appear here.',
          itemBuilder: (ctx, row, reload) => CommerceRecordCard(
            icon: Icons.assignment_outlined,
            title: 'Order ${shortId(row['order_id'])}',
            subtitle: '${shortDate(row['created_at'])}${'${row['tracking'] ?? ''}'.isEmpty ? '' : ' · tracking ${row['tracking']}'}',
            status: row['status'],
            onTap: () => _openAssignment(row, reload),
          ),
        ),
        PagedRecords(
          key: const ValueKey('supplier-directory'),
          preview: widget.previewProfile == null ? null : const [],
          load: (page, _) async {
            final products = recordList(await EcosystemApi.catalogue(page: page, limit: 50));
            final seen = <String, Map<String, dynamic>>{};
            for (final p in products) {
              final s = p['supplier'];
              if (s is! Map) continue;
              final id = '${s['id']}';
              final entry = seen.putIfAbsent(id, () => {...Map<String, dynamic>.from(s), 'status': 'approved', 'products': 0});
              entry['products'] = (entry['products'] as int) + 1;
            }
            return {'data': seen.values.toList()};
          },
          pageSize: 50,
          searchHint: 'Search suppliers or regions',
          searchKeys: const ['legal_name', 'region'],
          statsBuilder: (rows) => [CommerceStat('Approved suppliers', statValue(rows.length))],
          emptyTitle: 'No approved suppliers yet',
          emptyMessage: 'Suppliers appear once an admin approves them and they publish products.',
          itemBuilder: (ctx, row, _) => CommerceRecordCard(
            icon: Icons.business_outlined,
            title: '${row['legal_name'] ?? 'Supplier'}',
            subtitle: '${row['region'] ?? 'No region'} · ${row['products']} product(s) in the catalogue',
            status: row['status'],
            onTap: () => showRecordSheet(ctx, title: '${row['legal_name'] ?? 'Supplier'}', status: row['status'], rows: [
              ('Region', '${row['region'] ?? '—'}'),
              ('Catalogue products', '${row['products']}'),
            ]),
          ),
        ),
      ],
    );
  }
}

// ───────────────────────────── Logistics ─────────────────────────────

/// Guided FARM Cargo booking: route, parcel, review fees, pay and book.
class CargoBookingFlow extends StatefulWidget {
  const CargoBookingFlow({super.key, this.mapsConfig});
  final FarmMapsConfig? mapsConfig;
  @override
  State<CargoBookingFlow> createState() => _CargoBookingFlowState();
}

class _CargoBookingFlowState extends State<CargoBookingFlow> {
  int _step = 0;
  final _from = TextEditingController();
  final _to = TextEditingController();
  final _pickup = TextEditingController();
  final _dropoff = TextEditingController();
  final _weight = TextEditingController();
  Map<String, dynamic>? _quote;
  String? _key;
  FarmMapsConfig _maps = FarmMapsConfig.off;
  FarmPlace? _pickupPlace;
  FarmPlace? _dropPlace;
  List<String> _zones = const [];

  @override
  void initState() {
    super.initState();
    final fixed = widget.mapsConfig;
    if (fixed != null) {
      _maps = fixed;
      return;
    }
    MapsApi.config().then((c) {
      if (mounted) setState(() => _maps = c);
    });
    EcosystemApi.publicCargoZones().then((res) {
      final data = _dataMap(res);
      final raw = data['zones'] is List ? data['zones'] as List : const [];
      final parsed = raw.map((e) => '$e').where((e) => e.trim().isNotEmpty).toList();
      if (mounted && parsed.isNotEmpty) setState(() => _zones = parsed);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    for (final c in [_from, _to, _pickup, _dropoff, _weight]) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> get _points => cargoPointsBody(
        pickupLat: _pickupPlace?.lat,
        pickupLng: _pickupPlace?.lng,
        deliveryLat: _dropPlace?.lat,
        deliveryLng: _dropPlace?.lng,
      );

  Future<void> _pick(bool pickup) async {
    final place = await pushPage<FarmPlace>(
      context,
      AddressPickerPage(title: pickup ? 'Pickup point' : 'Delivery point', initial: pickup ? _pickupPlace : _dropPlace),
    );
    if (place == null || !mounted) return;
    setState(() {
      if (pickup) {
        _pickupPlace = place;
        _pickup.text = place.address;
      } else {
        _dropPlace = place;
        _dropoff.text = place.address;
      }
      _quote = null;
      _key = null;
    });
  }

  Widget _address(TextEditingController c, String label, bool pickup) {
    final field = TextField(controller: c, decoration: bizInput(context, label));
    if (!_maps.enabled) return field;
    return Row(children: [
      Expanded(child: field),
      const SizedBox(width: 8),
      IconButton.outlined(tooltip: 'Pick on the map', onPressed: () => _pick(pickup), icon: const Icon(Icons.map_outlined)),
    ]);
  }

  Future<void> _getQuote() async {
    final weight = num.tryParse(_weight.text);
    if (weight == null || weight <= 0) {
      bizSnack(context, 'Enter the weight');
      return;
    }
    final q = await runBusy(
      context,
      () => EcosystemApi.cargoQuote(fromZone: _from.text.trim(), toZone: _to.text.trim(), weightKg: weight, points: _points),
    );
    if (q == null || !mounted) return;
    setState(() {
      _quote = q;
      _step = 2;
    });
  }

  Future<void> _book() async {
    final weight = num.tryParse(_weight.text);
    final quote = _quote;
    if (weight == null || quote == null) return;
    final auth = await confirmWithPin(
      context,
      title: 'Pay for this shipment',
      message: '${feeSummary(cargoFeeLines(quote))}\n\nThe server charges your wallet into escrow. Confirm with your PIN or biometrics.',
    );
    if (auth == null || !mounted) return;
    _key ??= _idemKey();
    final r = await runBusy(
      context,
      () => EcosystemApi.cargoBook(
        fromZone: _from.text.trim(),
        toZone: _to.text.trim(),
        weightKg: weight,
        idempotencyKey: _key!,
        auth: auth.authFields(),
        pickupAddress: _pickup.text.trim(),
        deliveryAddress: _dropoff.text.trim(),
        points: _points,
      ),
      success: 'Shipment booked',
    );
    if (r != null && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return BizScaffold(
      title: 'Book a shipment',
      body: Stepper(
        currentStep: _step,
        onStepCancel: _step == 0 ? null : () => setState(() => _step--),
        onStepContinue: () {
          if (_step == 0) {
            if (_from.text.trim().isEmpty || _to.text.trim().isEmpty) {
              bizSnack(context, 'Enter both zones');
              return;
            }
            setState(() => _step = 1);
          } else if (_step == 1) {
            _getQuote();
          } else {
            _book();
          }
        },
        controlsBuilder: (ctx, d) => Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Wrap(spacing: 8, children: [
            ElevatedButton(
              style: primaryButtonStyle(ctx),
              onPressed: d.onStepContinue,
              child: Text(_step == 0 ? 'Next' : _step == 1 ? 'Get quote' : 'Pay and book'),
            ),
            if (_step > 0) OutlinedButton(style: secondaryButtonStyle(ctx), onPressed: d.onStepCancel, child: const Text('Back')),
          ]),
        ),
        steps: [
          Step(
            title: const Text('Route'),
            isActive: _step >= 0,
            content: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              TextField(controller: _from, decoration: bizInput(context, 'From zone', hint: 'e.g. Nairobi')),
              if (_zones.isNotEmpty) ...[
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  for (final z in _zones.take(8))
                    ActionChip(label: Text(z), onPressed: () => setState(() => _from.text = z)),
                ]),
              ],
              const SizedBox(height: 8),
              TextField(controller: _to, decoration: bizInput(context, 'To zone', hint: 'e.g. Mombasa')),
              if (_zones.isNotEmpty) ...[
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  for (final z in _zones.take(8))
                    ActionChip(label: Text(z), onPressed: () => setState(() => _to.text = z)),
                ]),
              ],
              const SizedBox(height: 8),
              _address(_pickup, 'Pickup address (optional)', true),
              const SizedBox(height: 8),
              _address(_dropoff, 'Delivery address (optional)', false),
            ]),
          ),
          Step(
            title: const Text('Parcel'),
            isActive: _step >= 1,
            content: TextField(
              controller: _weight,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
              decoration: bizInput(context, 'Weight (kg)'),
            ),
          ),
          Step(
            title: const Text('Review fees'),
            isActive: _step >= 2,
            content: _quote == null
                ? Text('Get a quote first.', style: TextStyle(color: mutedColor(context)))
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(cargoQuoteSummary(_quote!), style: TextStyle(color: fgColor(context))),
                    const SizedBox(height: 8),
                    FeeBreakdown(cargoFeeLines(_quote!)),
                  ]),
          ),
        ],
      ),
    );
  }
}

/// Guided delivery partner application.
class PartnerApplyFlow extends StatefulWidget {
  const PartnerApplyFlow({super.key});
  @override
  State<PartnerApplyFlow> createState() => _PartnerApplyFlowState();
}

class _PartnerApplyFlowState extends State<PartnerApplyFlow> {
  int _step = 0;
  String _kind = 'individual_rider';
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _area = TextEditingController();
  final _reg = TextEditingController();

  @override
  void dispose() {
    for (final c in [_name, _phone, _area, _reg]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BizScaffold(
      title: 'Become a delivery partner',
      body: Stepper(
        currentStep: _step,
        onStepCancel: _step == 0 ? null : () => setState(() => _step--),
        onStepContinue: () async {
          if (_step == 1) {
            if (_name.text.trim().length < 2) {
              bizSnack(context, 'Enter the legal name');
              return;
            }
            if (_kind == 'logistics_company' && _reg.text.trim().isEmpty) {
              bizSnack(context, 'A company needs its registration');
              return;
            }
          }
          if (_step < 2) {
            setState(() => _step++);
            return;
          }
          final r = await runBusy(
            context,
            () => EcosystemApi.applyPartner(
              kind: _kind,
              legalName: _name.text.trim(),
              phone: _phone.text.trim(),
              serviceArea: _area.text.trim(),
              companyRegistration: _reg.text.trim(),
            ),
            success: 'Application sent',
          );
          if (r != null && context.mounted) Navigator.pop(context, true);
        },
        steps: [
          Step(
            title: const Text('Partner type'),
            isActive: _step >= 0,
            content: RadioGroup<String>(
              groupValue: _kind,
              onChanged: (v) => setState(() => _kind = v ?? 'individual_rider'),
              child: const Column(children: [
                RadioListTile<String>(value: 'individual_rider', title: Text('Rider')),
                RadioListTile<String>(value: 'individual_vehicle', title: Text('Vehicle owner')),
                RadioListTile<String>(value: 'logistics_company', title: Text('Logistics company')),
              ]),
            ),
          ),
          Step(
            title: const Text('Details'),
            isActive: _step >= 1,
            content: Column(children: [
              TextField(controller: _name, decoration: bizInput(context, 'Legal name')),
              const SizedBox(height: 8),
              TextField(controller: _phone, decoration: bizInput(context, 'Phone (optional)')),
              const SizedBox(height: 8),
              TextField(controller: _area, decoration: bizInput(context, 'Service area (optional)')),
              if (_kind == 'logistics_company') ...[
                const SizedBox(height: 8),
                TextField(controller: _reg, decoration: bizInput(context, 'Company registration')),
              ],
            ]),
          ),
          Step(
            title: const Text('Review and submit'),
            isActive: _step >= 2,
            content: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              KeyValue('Type', statusLabel(_kind)),
              KeyValue('Legal name', _name.text.trim().isEmpty ? '—' : _name.text.trim()),
              KeyValue('Service area', _area.text.trim().isEmpty ? '—' : _area.text.trim()),
              Text(partnerRegistrationNote, style: TextStyle(fontSize: 12, color: mutedColor(context))),
            ]),
          ),
        ],
      ),
    );
  }
}

class LogisticsModulePage extends StatefulWidget {
  const LogisticsModulePage({super.key, required this.flags, this.previewShipments, this.previewPartner, this.admin});
  final EcosystemFlags flags;
  final List<Map<String, dynamic>>? previewShipments;
  final Map<String, dynamic>? previewPartner;

  /// Overrides the signed-in role check (tests).
  final bool? admin;
  @override
  State<LogisticsModulePage> createState() => _LogisticsModulePageState();
}

class _LogisticsModulePageState extends State<LogisticsModulePage> {
  Map<String, dynamic>? _partner;
  bool _loading = true;
  bool _missing = false;
  String? _error;

  bool get _preview => widget.previewShipments != null || widget.previewPartner != null;

  @override
  void initState() {
    super.initState();
    if (_preview) {
      _partner = widget.previewPartner;
      _missing = _partner == null;
      _loading = false;
      return;
    }
    _loadPartner();
  }

  Future<void> _loadPartner() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final p = _dataMap(await EcosystemApi.myPartner());
      if (!mounted) return;
      setState(() {
        _partner = p;
        _missing = false;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      final nf = '$e'.toLowerCase().contains('not found');
      setState(() {
        _missing = nf;
        _error = nf ? null : friendlyError(e);
        _loading = false;
      });
    }
  }

  List<Map<String, dynamic>> _list(String key) => [
        for (final v in (_partner?[key] is List ? _partner![key] as List : const []))
          if (v is Map) Map<String, dynamic>.from(v),
      ];

  Widget _partnerTab() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final vehicles = _list('vehicles');
    final drivers = _list('drivers');
    return RefreshIndicator(
      onRefresh: _preview ? () async {} : _loadPartner,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
        const ModuleHeader(
          icon: Icons.badge_outlined,
          title: 'Partner and fleet',
          subtitle: 'Your delivery partner profile, vehicles, drivers, and documents.',
        ),
        const SizedBox(height: 12),
        if (_error != null)
          BizMessage(icon: Icons.cloud_off_rounded, title: 'Could not load', message: _error!, action: _loadPartner, actionLabel: 'Retry')
        else if (_missing || _partner == null)
          BizMessage(
            icon: Icons.delivery_dining_outlined,
            title: 'Not a delivery partner yet',
            message: 'Apply in three short steps. An admin approves partners before jobs are assigned.',
            actionLabel: 'Apply as a partner',
            action: () async {
              final done = await pushPage<bool>(context, const PartnerApplyFlow());
              if (done == true) _loadPartner();
            },
          )
        else ...[
          BizCard(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('${_partner!['legal_name'] ?? 'Partner'}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fgColor(context)))),
                StatusPill(_partner!['status']),
              ]),
              const SizedBox(height: 8),
              KeyValue('Type', statusLabel(_partner!['kind'])),
              KeyValue('Service area', '${_partner!['service_area'] ?? '—'}'),
              KeyValue('Available', _partner!['online'] == true ? 'Yes' : 'No'),
              KeyValue('Documents expire', shortDate(_partner!['document_expires_at'])),
            ]),
          ),
          const SizedBox(height: 12),
          CommerceStatGrid([
            CommerceStat('Vehicles', statValue(vehicles.length), icon: Icons.local_shipping_outlined),
            CommerceStat('Drivers', statValue(drivers.length), icon: Icons.person_outline),
          ]),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton.icon(
              style: secondaryButtonStyle(context),
              icon: const Icon(Icons.add),
              label: const Text('Vehicle'),
              onPressed: () async {
                final v = await askFields(context, title: 'Add vehicle', fields: const [
                  ('Category', 'motorbike, van, truck'),
                  ('Make and model', null),
                  ('Registration', 'e.g. KDA 123A'),
                  ('Capacity (kg)', null),
                ], confirm: 'Save');
                if (v == null || !mounted) return;
                final cap = num.tryParse(v[3]);
                if (v[0].isEmpty || v[1].isEmpty || v[2].isEmpty || cap == null) {
                  bizSnack(context, 'Fill in every vehicle field');
                  return;
                }
                final r = await runBusy(context, () => EcosystemApi.addVehicle(category: v[0], makeModel: v[1], registration: v[2], capacityKg: cap), success: 'Vehicle added');
                if (r != null) _loadPartner();
              },
            ),
            OutlinedButton.icon(
              style: secondaryButtonStyle(context),
              icon: const Icon(Icons.add),
              label: const Text('Driver'),
              onPressed: () async {
                final v = await askFields(context, title: 'Add driver', fields: const [('Driver legal name', null), ('Licence reference', null)], confirm: 'Save');
                if (v == null || v[0].isEmpty || v[1].isEmpty || !mounted) return;
                final r = await runBusy(context, () => EcosystemApi.addDriver(legalName: v[0], licenceRef: v[1]), success: 'Driver added');
                if (r != null) _loadPartner();
              },
            ),
            OutlinedButton.icon(
              style: secondaryButtonStyle(context),
              icon: const Icon(Icons.upload_file_outlined),
              label: const Text('Document'),
              onPressed: () async {
                final v = await askFields(context, title: 'Add delivery document', fields: const [
                  ('Document type', 'driving_licence, insurance, logbook'),
                  ('Expires on (optional)', 'YYYY-MM-DD'),
                ], confirm: 'Save');
                if (v == null || v[0].length < 2 || !mounted) return;
                await runBusy(context, () => EcosystemApi.addPartnerDocument(kind: v[0], expiresAt: v[1]), success: 'Document saved for review');
              },
            ),
            OutlinedButton.icon(
              style: secondaryButtonStyle(context),
              icon: const Icon(Icons.toggle_on_outlined),
              label: const Text('Availability and earnings'),
              onPressed: () => pushPage(context, const PartnerPortalPage()),
            ),
          ]),
          const SizedBox(height: 12),
          Text('Fleet', style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(context))),
          const SizedBox(height: 8),
          if (vehicles.isEmpty) Text('No vehicles yet.', style: TextStyle(color: mutedColor(context))),
          for (final v in vehicles)
            CommerceRecordCard(
              icon: Icons.local_shipping_outlined,
              title: '${v['make_model'] ?? 'Vehicle'}',
              subtitle: '${v['registration'] ?? '—'} · ${statusLabel(v['category'])}',
              value: '${v['capacity_kg'] ?? '—'} kg',
            ),
          const SizedBox(height: 8),
          Text('Drivers', style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(context))),
          const SizedBox(height: 8),
          if (drivers.isEmpty) Text('No drivers yet.', style: TextStyle(color: mutedColor(context))),
          for (final d in drivers)
            CommerceRecordCard(icon: Icons.person_outline, title: '${d['legal_name'] ?? 'Driver'}', subtitle: 'Licence ${d['licence_ref'] ?? '—'}', status: d['status']),
        ],
      ]),
    );
  }

  void _openJob(Map<String, dynamic> row, Future<void> Function() reload) {
    final jobId = assignmentJobId(row);
    showRecordSheet(
      context,
      title: 'Job ${shortId(jobId)}',
      status: row['status'] ?? 'assigned',
      rows: [('Assigned', shortDate(row['created_at'])), ('Job', jobId.isEmpty ? '—' : jobId)],
      actions: (ctx) => [
        ElevatedButton(
          style: primaryButtonStyle(ctx),
          onPressed: jobId.isEmpty
              ? null
              : () async {
                  Navigator.pop(ctx);
                  final r = await runBusy(context, () => EcosystemApi.decideJob(jobId: jobId, decision: 'accepted'), success: 'Accepted');
                  if (r != null) reload();
                },
          child: const Text('Accept'),
        ),
        OutlinedButton(
          style: secondaryButtonStyle(ctx),
          onPressed: jobId.isEmpty
              ? null
              : () async {
                  Navigator.pop(ctx);
                  final r = await runBusy(context, () => EcosystemApi.decideJob(jobId: jobId, decision: 'rejected'), success: 'Rejected');
                  if (r != null) reload();
                },
          child: const Text('Reject'),
        ),
        OutlinedButton(
          style: secondaryButtonStyle(ctx),
          onPressed: jobId.isEmpty
              ? null
              : () async {
                  Navigator.pop(ctx);
                  final v = await askFields(context,
                      title: 'Record proof of delivery',
                      note: 'Method: otp, signature, or photo. A photo reference must be an https link. The recipient code is never shown here.',
                      fields: const [('Method', 'otp'), ('Reference (optional)', null)],
                      confirm: 'Save');
                  if (v == null || !mounted) return;
                  final method = v[0].isEmpty ? 'otp' : v[0];
                  if (!{'otp', 'signature', 'photo'}.contains(method)) {
                    bizSnack(context, 'Use otp, signature, or photo');
                    return;
                  }
                  if (method == 'photo' && !httpsReference(v[1])) {
                    bizSnack(context, 'A photo reference must be an https link');
                    return;
                  }
                  await runBusy(context, () => EcosystemApi.jobProof(jobId: jobId, method: method, reference: v[1]), success: 'Proof recorded');
                },
          child: const Text('Record proof'),
        ),
        OutlinedButton(
          style: secondaryButtonStyle(ctx),
          onPressed: jobId.isEmpty
              ? null
              : () async {
                  Navigator.pop(ctx);
                  final auth = await confirmWithPin(
                    context,
                    title: 'Confirm delivery',
                    message: 'This schedules the cargo payout. It does not send a new payment. Confirm with your PIN or biometrics.',
                  );
                  if (auth == null || !mounted) return;
                  final r = await runBusy(context, () => EcosystemApi.deliverJob(jobId), success: 'Delivery confirmed');
                  if (r != null) reload();
                },
          child: const Text('Confirm delivery'),
        ),
      ],
    );
  }

  Widget _adminTab() {
    return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
      const ModuleHeader(icon: Icons.admin_panel_settings_outlined, title: 'Dispatch (admin)', subtitle: 'Delivery jobs, fleet documents, dispatch, and cargo rates.'),
      const SizedBox(height: 12),
      CommerceRecordCard(
        icon: Icons.work_outline,
        title: 'Delivery jobs',
        subtitle: 'All jobs and their status',
        onTap: () => pushPage(
          context,
          BizScaffold(
            title: 'Delivery jobs',
            body: PagedRecords(
              load: (page, status) => EcosystemApi.adminDeliveryJobs(page: page, status: status),
              statuses: const ['open', 'assigned', 'delivered', 'failed'],
              statsBuilder: (rows) => [CommerceStat('Jobs', statValue(rows.length))],
              itemBuilder: (ctx, row, _) => CommerceRecordCard(
                title: 'Job ${shortId(row['id'])}',
                subtitle: 'Shipment ${shortId(row['shipment_id'])} · ${shortDate(row['created_at'])}',
                status: row['status'],
                onTap: () => showRecordSheet(ctx, title: 'Job ${shortId(row['id'])}', status: row['status'], rows: recordRows(row)),
              ),
            ),
          ),
        ),
      ),
      CommerceRecordCard(
        icon: Icons.description_outlined,
        title: 'Fleet documents',
        subtitle: 'Partner documents and expiry',
        onTap: () => pushPage(
          context,
          BizScaffold(
            title: 'Fleet documents',
            body: PagedRecords(
              load: (page, state) => EcosystemApi.adminFleetDocuments(page: page, state: state),
              statuses: const ['expired', 'expiring', 'valid'],
              itemBuilder: (ctx, row, _) => CommerceRecordCard(
                title: statusLabel(row['kind']),
                subtitle: 'Expires ${shortDate(row['expires_at'])}',
                status: row['state'] ?? row['status'],
                onTap: () => showRecordSheet(ctx, title: statusLabel(row['kind']), rows: recordRows(row)),
              ),
            ),
          ),
        ),
      ),
      CommerceRecordCard(
        icon: Icons.assignment_ind_outlined,
        title: 'Open and assign a job',
        subtitle: 'Open a job for a shipment, then assign an approved partner.',
        onTap: () async {
          final v = await askFields(context, title: 'Dispatch', fields: const [('Shipment ID', null), ('Approved partner ID (optional)', null)], confirm: 'Open job');
          if (v == null || v[0].isEmpty || !mounted) return;
          final r = await runBusy(context, () => EcosystemApi.openJob(v[0]), success: 'Job opened');
          if (r == null || v[1].isEmpty || !mounted) return;
          final job = _dataMap(r);
          final jobId = '${job['id'] ?? job['job_id'] ?? ''}';
          if (jobId.isEmpty) return;
          await runBusy(context, () => EcosystemApi.assignJob(jobId: jobId, partnerId: v[1]), success: 'Assigned');
        },
      ),
      if (widget.flags.cargoAdmin)
        CommerceRecordCard(icon: Icons.tune, title: 'Cargo rates', subtitle: 'Zone rates and the FARM/partner split', onTap: () => pushPage(context, const CargoAdminPage())),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final admin = widget.admin ?? _isAdmin();
    return _ModuleTabs(
      title: 'Logistics',
      tabs: ['Shipments', 'Delivery jobs', 'Partner and fleet', if (admin) 'Dispatch'],
      views: [
        PagedRecords(
          key: const ValueKey('shipments'),
          preview: widget.previewShipments,
          load: (page, status) => EcosystemApi.shipments(page: page, status: status),
          statuses: const ['booked', 'picked_up', 'in_transit', 'delivered', 'cancelled'],
          searchHint: 'Search zone or shipment ID',
          searchKeys: const ['id', 'from_zone', 'to_zone', 'delivery_address'],
          header: [
            const ModuleHeader(
              icon: Icons.local_shipping_outlined,
              title: 'FARM Cargo',
              subtitle: 'Quote, review the fees, then pay into escrow and book. Tap a shipment for its timeline, receipt, or a dispute.',
            ),
            const SizedBox(height: 12),
            if (widget.flags.cargo || _preview)
              ElevatedButton.icon(
                style: primaryButtonStyle(context),
                icon: const Icon(Icons.add_road_rounded),
                label: const Text('Book a shipment'),
                onPressed: () => pushPage(context, const CargoBookingFlow()),
              ),
            const SizedBox(height: 12),
          ],
          statsBuilder: (rows) => [
            CommerceStat('Shipments', statValue(rows.length), icon: Icons.inventory_outlined),
            CommerceStat('On the way', statValue(rows.where((r) => {'booked', 'picked_up', 'in_transit'}.contains(r['status'])).length)),
            CommerceStat('Delivered', statValue(rows.where((r) => r['status'] == 'delivered').length)),
            CommerceStat('Spent', statValue(sumField(rows, const ['price_farm']), money: true)),
          ],
          emptyTitle: 'No shipments yet',
          emptyMessage: 'Tap Book a shipment to get a quote.',
          itemBuilder: (ctx, row, _) => CommerceRecordCard(
            icon: Icons.route_outlined,
            title: '${row['from_zone'] ?? '—'} → ${row['to_zone'] ?? '—'}',
            subtitle: '${shortDate(row['created_at'])} · ${row['weight_kg'] ?? '—'} kg',
            status: row['status'],
            value: '${row['price_farm'] ?? '—'} FARM',
            onTap: () => pushPage(ctx, ShipmentStatusPage(shipment: row)),
          ),
        ),
        PagedRecords(
          key: const ValueKey('jobs'),
          preview: _preview ? const [] : null,
          load: (page, _) => EcosystemApi.partnerJobs(page: page),
          searchHint: 'Search job ID',
          searchKeys: const ['job_id', 'id'],
          statsBuilder: (rows) => [CommerceStat('Assigned jobs', statValue(rows.length), icon: Icons.work_outline)],
          emptyTitle: 'No delivery jobs',
          emptyMessage: 'Approved delivery partners see their assigned jobs here.',
          itemBuilder: (ctx, row, reload) => CommerceRecordCard(
            icon: Icons.delivery_dining_outlined,
            title: 'Job ${shortId(assignmentJobId(row))}',
            subtitle: 'Assigned ${shortDate(row['created_at'])}',
            status: row['status'] ?? 'assigned',
            onTap: () => _openJob(row, reload),
          ),
        ),
        _partnerTab(),
        if (admin) _adminTab(),
      ],
    );
  }
}

// ─────────────────────────── Financial Operations ───────────────────────────

class FinancialOpsModulePage extends StatefulWidget {
  const FinancialOpsModulePage({super.key, this.previewEarnings, this.previewOrders, this.admin});
  final List<Map<String, dynamic>>? previewEarnings;
  final List<Map<String, dynamic>>? previewOrders;
  final bool? admin;
  @override
  State<FinancialOpsModulePage> createState() => _FinancialOpsModulePageState();
}

class _FinancialOpsModulePageState extends State<FinancialOpsModulePage> {
  List<Map<String, dynamic>> _earnings = const [];
  List<Map<String, dynamic>> _orders = const [];
  Map<String, dynamic>? _authority;
  bool _loading = true;
  String? _error;
  String? _filter;

  @override
  void initState() {
    super.initState();
    if (widget.previewEarnings != null || widget.previewOrders != null) {
      _earnings = widget.previewEarnings ?? const [];
      _orders = widget.previewOrders ?? const [];
      _loading = false;
      return;
    }
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        EcosystemApi.sellerEarnings().then(recordList).catchError((Object _) => <Map<String, dynamic>>[]),
        EcosystemApi.orders(limit: 50).then(recordList),
      ]);
      Map<String, dynamic>? authority;
      try {
        authority = _dataMap(await EcosystemApi.aiAuthority());
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _earnings = results[0];
        _orders = results[1];
        _authority = authority;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = friendlyError(e);
        _loading = false;
      });
    }
  }

  String _orderStatus(Object? orderId) {
    for (final o in _orders) {
      if ('${o['id']}' == '$orderId') return '${o['status'] ?? 'paid'}';
    }
    return 'paid';
  }

  @override
  Widget build(BuildContext context) {
    final admin = widget.admin ?? _isAdmin();
    final t = salesTotals(_earnings);
    final rec = reconcileOrders(_orders);
    final rows = _filter == null ? _earnings : _earnings.where((e) => _orderStatus(e['order_id']) == _filter).toList();
    return BizScaffold(
      title: 'Financial Operations',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
                const ModuleHeader(
                  icon: Icons.account_balance_outlined,
                  title: 'Settlements',
                  subtitle: 'What each paid order owes the supplier, what FΛЯM keeps, and what you earn.',
                ),
                const SizedBox(height: 12),
                if (_error != null)
                  BizMessage(icon: Icons.cloud_off_rounded, title: 'Could not load', message: _error!, action: _load, actionLabel: 'Retry')
                else ...[
                  CommerceStatGrid([
                    CommerceStat('Supplier payables', statValue(t.supplier, money: true), icon: Icons.outbox_outlined),
                    CommerceStat('Seller earnings', statValue(t.net, money: true), icon: Icons.savings_outlined),
                    CommerceStat('FΛЯM commissions', statValue(t.commission, money: true), icon: Icons.percent_rounded),
                    CommerceStat('Gross sales', statValue(t.retail, money: true), icon: Icons.trending_up_rounded),
                  ]),
                  const SizedBox(height: 16),
                  Text('Order payment reconciliation', style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(context))),
                  const SizedBox(height: 8),
                  BizCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(children: [
                      Row(children: [
                        const Expanded(child: Text('Paid with a linked payment')),
                        StatusPill('paid', label: '${rec.linked}'),
                      ]),
                      const SizedBox(height: 8),
                      Row(children: [
                        const Expanded(child: Text('Paid but no payment linked')),
                        StatusPill(rec.missing == 0 ? 'paid' : 'failed', label: '${rec.missing}'),
                      ]),
                      const SizedBox(height: 8),
                      Row(children: [
                        const Expanded(child: Text('Not paid yet')),
                        StatusPill('pending', label: '${rec.unpaid}'),
                      ]),
                    ]),
                  ),
                  const SizedBox(height: 16),
                  Text('Settlement records', style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(context))),
                  const SizedBox(height: 8),
                  StatusFilterChips(
                    options: const ['paid', 'forwarded', 'accepted', 'fulfilled'],
                    selected: _filter,
                    onSelected: (s) => setState(() => _filter = s),
                  ),
                  const SizedBox(height: 10),
                  if (rows.isEmpty)
                    const BizMessage(icon: Icons.inbox_outlined, title: 'No settlement records', message: 'Paid dropship orders show here with their split.')
                  else
                    for (final e in rows)
                      CommerceRecordCard(
                        icon: Icons.receipt_outlined,
                        title: 'Order ${shortId(e['order_id'])}',
                        subtitle: 'Supplier ${e['supplier'] ?? '—'} · commission ${e['commission'] ?? '—'}',
                        status: _orderStatus(e['order_id']),
                        value: '${e['net'] ?? '—'} FARM',
                        onTap: () => showRecordSheet(context, title: 'Settlement ${shortId(e['order_id'])}', status: _orderStatus(e['order_id']), rows: [
                          ('Sale', '${e['retail'] ?? '—'} FARM'),
                          ('Supplier payable', '${e['supplier'] ?? '—'} FARM'),
                          ('FΛЯM commission', e['commission'] == null ? 'Not configured' : '${e['commission']} FARM'),
                          ('Seller earning', '${e['net'] ?? '—'} FARM'),
                          ('Order', '${e['order_id'] ?? '—'}'),
                        ]),
                      ),
                ],
                const SizedBox(height: 12),
                BizCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(settlementRecordNote, style: TextStyle(fontSize: 13, color: mutedColor(context))),
                    const SizedBox(height: 6),
                    Text(autonomousPayNote, style: TextStyle(fontSize: 13, color: mutedColor(context))),
                    if (_authority != null) ...[
                      const SizedBox(height: 6),
                      KeyValue('Autonomous payments', '${_authority!['autonomous_payments'] ?? '—'}'),
                      KeyValue('PIN or biometrics', '${_authority!['pin_or_biometric_required'] ?? '—'}'),
                    ],
                  ]),
                ),
                if (admin) ...[
                  const SizedBox(height: 16),
                  Text('Admin', style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(context))),
                  const SizedBox(height: 8),
                  CommerceRecordCard(
                    icon: Icons.fact_check_outlined,
                    title: 'Settlement reconciliation',
                    subtitle: 'Server-wide totals for the period',
                    onTap: () async {
                      final r = await runBusy(context, EcosystemApi.adminReconciliation);
                      if (r == null || !mounted) return;
                      showRecordSheet(context, title: 'Reconciliation', rows: recordRows(_dataMap(r)));
                    },
                  ),
                  CommerceRecordCard(
                    icon: Icons.post_add_outlined,
                    title: 'Record a settlement',
                    subtitle: 'Record the split for a paid order. This does not pay anyone.',
                    onTap: () async {
                      final v = await askFields(context, title: 'Record settlement', fields: const [('Paid order ID', null)]);
                      if (v == null || v[0].isEmpty || !mounted) return;
                      final auth = await confirmWithPin(context, title: 'Record settlement', message: '$settlementRecordNote\n\nThis does not pay anyone. Confirm with your PIN or biometrics.');
                      if (auth == null || !mounted) return;
                      await runBusy(context, () => EcosystemApi.recordSettlement(v[0]), success: 'Recorded');
                    },
                  ),
                ],
              ]),
            ),
    );
  }
}
