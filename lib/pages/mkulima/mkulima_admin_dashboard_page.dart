import 'package:flutter/material.dart';
import '/app_state.dart';
import '/backend/api_requests/mkulima_api.dart';
import '/core/glass.dart';

/// Phase 6: Strictly Admin-Only Mkulima AI Dashboard (Overview, Internal Finance
/// & Margins, Provider Pricing, Monitoring & System Alerts).
class MkulimaAdminDashboardPage extends StatefulWidget {
  const MkulimaAdminDashboardPage({
    super.key,
    this.isAdminOverride,
    this.overviewFn,
    this.financeFn,
    this.pricingFn,
    this.updatePricingFn,
    this.monitoringFn,
    this.alertsFn,
    this.acknowledgeAlertFn,
    this.resolveAlertFn,
  });

  final bool? isAdminOverride;
  final Future<Map<String, dynamic>> Function()? overviewFn;
  final Future<Map<String, dynamic>> Function()? financeFn;
  final Future<Map<String, dynamic>> Function()? pricingFn;
  final Future<Map<String, dynamic>> Function(String modelKey, Map<String, dynamic> body)? updatePricingFn;
  final Future<Map<String, dynamic>> Function()? monitoringFn;
  final Future<Map<String, dynamic>> Function()? alertsFn;
  final Future<Map<String, dynamic>> Function(String id)? acknowledgeAlertFn;
  final Future<Map<String, dynamic>> Function(String id)? resolveAlertFn;

  @override
  State<MkulimaAdminDashboardPage> createState() => _MkulimaAdminDashboardPageState();
}

class _MkulimaAdminDashboardPageState extends State<MkulimaAdminDashboardPage> {
  static const _gold = Color(0xFFD4AF37);
  static const _obsidian = Color(0xFF0E1015);

  bool _loading = true;
  bool _accessDenied = false;
  String? _error;

  Map<String, dynamic> _overview = {};
  Map<String, dynamic> _finance = {};
  List<Map<String, dynamic>> _pricing = [];
  Map<String, dynamic> _monitoring = {};
  List<Map<String, dynamic>> _alerts = [];

  bool _isAdmin() {
    if (widget.isAdminOverride != null) return widget.isAdminOverride!;
    try {
      return FFAppState().isAdmin;
    } catch (_) {
      return false;
    }
  }

  @override
  void initState() {
    super.initState();
    if (!_isAdmin()) {
      _accessDenied = true;
      _loading = false;
    } else {
      _loadAll();
    }
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait<Map<String, dynamic>>([
        widget.overviewFn != null ? widget.overviewFn!() : MkulimaApi.adminOverview(),
        widget.financeFn != null ? widget.financeFn!() : MkulimaApi.adminFinance(),
        widget.pricingFn != null ? widget.pricingFn!() : MkulimaApi.adminListPricing(),
        widget.monitoringFn != null ? widget.monitoringFn!() : MkulimaApi.adminMonitoring(),
        widget.alertsFn != null ? widget.alertsFn!() : MkulimaApi.adminListAlerts(),
      ]);
      if (!mounted) return;
      setState(() {
        _overview = results[0];
        _finance = results[1];
        _pricing = ((results[2]['pricing'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _monitoring = results[3];
        _alerts = ((results[4]['alerts'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _loading = false;
      });
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      if (!mounted) return;
      if (msg.contains('403') || msg.toLowerCase().contains('forbidden')) {
        setState(() {
          _accessDenied = true;
          _loading = false;
        });
        return;
      }
      setState(() {
        _error = msg;
        _loading = false;
      });
    }
  }

  Future<void> _ackAlert(String id) async {
    try {
      if (widget.acknowledgeAlertFn != null) {
        await widget.acknowledgeAlertFn!(id);
      } else {
        await MkulimaApi.adminAcknowledgeAlert(id);
      }
      if (!mounted) return;
      setState(() {
        final idx = _alerts.indexWhere((a) => '${a['id']}' == id);
        if (idx >= 0) {
          _alerts[idx]['acknowledged_at'] = DateTime.now().toIso8601String();
        }
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  Future<void> _resolveAlert(String id) async {
    try {
      if (widget.resolveAlertFn != null) {
        await widget.resolveAlertFn!(id);
      } else {
        await MkulimaApi.adminResolveAlert(id);
      }
      if (!mounted) return;
      setState(() {
        _alerts.removeWhere((a) => '${a['id']}' == id);
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  Future<void> _editPricing(Map<String, dynamic> rule) async {
    final modelKey = '${rule['model_key'] ?? '${rule['provider']}:${rule['model']}'}';
    final inCtrl = TextEditingController(text: '${rule['input_per_million_usd'] ?? 0}');
    final outCtrl = TextEditingController(text: '${rule['output_per_million_usd'] ?? 0}');
    final feeCtrl = TextEditingController(text: '${rule['service_fee_rate'] ?? 0.2}');

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF171A22),
        title: Text('Edit Pricing · $modelKey', style: const TextStyle(color: Colors.white, fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: inCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(labelText: 'Input USD / 1M tokens'),
            ),
            TextField(
              controller: outCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(labelText: 'Output USD / 1M tokens'),
            ),
            TextField(
              controller: feeCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(labelText: 'Service fee rate (e.g. 0.20)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _gold, foregroundColor: _obsidian),
            onPressed: () async {
              final body = <String, dynamic>{
                'input_per_million_usd': double.tryParse(inCtrl.text) ?? 0,
                'output_per_million_usd': double.tryParse(outCtrl.text) ?? 0,
                'service_fee_rate': double.tryParse(feeCtrl.text) ?? 0.2,
              };
              Navigator.of(ctx).pop();
              try {
                final saved = widget.updatePricingFn != null
                    ? await widget.updatePricingFn!(modelKey, body)
                    : await MkulimaApi.adminUpdatePricing(modelKey, body);
                if (!mounted) return;
                final p = saved['pricing'];
                if (p is Map) {
                  final map = Map<String, dynamic>.from(p);
                  setState(() {
                    final idx = _pricing.indexWhere((x) => '${x['model_key']}' == modelKey);
                    if (idx >= 0) {
                      _pricing[idx] = map;
                    } else {
                      _pricing.add(map);
                    }
                  });
                }
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Widget _kpiCard(String label, String value, {String? sub}) => Container(
        padding: const EdgeInsets.all(14),
        decoration: FarmGlass.panel(context, fallback: const Color(0xFF171A22), r: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: Colors.white60, fontSize: 11)),
            const SizedBox(height: 6),
            Text(value, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
            if (sub != null) ...[
              const SizedBox(height: 4),
              Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _gold, fontSize: 11)),
            ],
          ],
        ),
      );

  Widget _buildOverviewTab() {
    final users = (_overview['users'] as Map?) ?? const {};
    final agents = (_overview['agents'] as Map?) ?? const {};
    final autos = (_overview['automations'] as Map?) ?? const {};
    final comps = (_overview['computers'] as Map?) ?? const {};
    final fin = (_overview['finance_internal'] as Map?) ?? const {};
    final alerts = (_overview['alerts'] as Map?) ?? const {};

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.35,
          children: [
            _kpiCard('Total Users', '${users['total_users'] ?? 0}'),
            _kpiCard('Active Agents', '${agents['active_agents'] ?? 0}'),
            _kpiCard('Active Automations', '${autos['active_automations'] ?? 0}', sub: 'Failure rate: ${autos['failure_rate_pct'] ?? 0}%'),
            _kpiCard('Cloud Computers', '${comps['active_computers'] ?? 0} running', sub: '${comps['total_computers'] ?? 0} total'),
            _kpiCard('Customer Usage', 'KSh ${fin['total_customer_usage_farm'] ?? 0}', sub: 'Internal cost: KSh ${fin['internal_provider_cost_farm'] ?? 0}'),
            _kpiCard('Gross Margin', 'KSh ${fin['gross_margin_farm'] ?? 0}', sub: '${fin['gross_margin_pct'] ?? 0}% · 20% fee: KSh ${fin['internal_service_fee_farm'] ?? 0}'),
            _kpiCard('Open Alerts', '${alerts['open_alerts'] ?? 0}', sub: '${alerts['critical_alerts'] ?? 0} critical'),
          ],
        ),
      ],
    );
  }

  Widget _buildFinanceTab() {
    final summary = (_finance['summary'] as Map?) ?? const {};
    final byProvider = ((_finance['by_provider'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _kpiCard(
          'Internal Provider Cost (USD / FARM)',
          '\$${summary['total_provider_cost_usd'] ?? 0} · KSh ${summary['total_provider_cost_farm'] ?? 0}',
          sub: '20% Service Fee: KSh ${summary['total_service_fee_farm'] ?? 0} · Net Margin: ${summary['gross_margin_pct'] ?? 0}%',
        ),
        const SizedBox(height: 12),
        const Text('By Provider (Admin Only)', style: TextStyle(color: _gold, fontWeight: FontWeight.w700, fontSize: 13)),
        const SizedBox(height: 8),
        if (byProvider.isEmpty)
          const Text('No billing records in this window.', style: TextStyle(color: Colors.white70)),
        for (final p in byProvider)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: FarmGlass.panel(context, fallback: const Color(0xFF171A22), r: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${p['provider'] ?? 'unknown'} (${p['count'] ?? 0} ops)', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                  'Provider Cost: KSh ${p['provider_cost_farm'] ?? 0} · Service Fee: KSh ${p['service_fee_farm'] ?? 0} · Customer Charge: KSh ${p['customer_charge_farm'] ?? 0}',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildPricingTab() => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_pricing.isEmpty)
            const Text('No provider pricing rules configured yet.', style: TextStyle(color: Colors.white70)),
          for (final rule in _pricing)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: FarmGlass.panel(context, fallback: const Color(0xFF171A22), r: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${rule['model_key'] ?? '${rule['provider']}:${rule['model']}'}',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'In: \$${rule['input_per_million_usd'] ?? 0}/1M · Out: \$${rule['output_per_million_usd'] ?? 0}/1M · Fee: ${((num.tryParse('${rule['service_fee_rate'] ?? 0.2}') ?? 0.2) * 100).toStringAsFixed(0)}%',
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  TextButton(onPressed: () => _editPricing(rule), child: const Text('Edit', style: TextStyle(color: _gold))),
                ],
              ),
            ),
        ],
      );

  Widget _buildMonitoringTab() {
    final services = (_monitoring['services'] as Map?) ?? const {};
    final pg = (services['postgresql'] as Map?) ?? const {};
    final grok = (services['grok_ai'] as Map?) ?? const {};
    final vultr = (services['vultr_computers'] as Map?) ?? const {};

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _kpiCard(
          'System Health',
          '${_monitoring['status'] ?? 'unknown'}'.toUpperCase(),
          sub: 'Database: ${pg['status'] ?? '-'} (${pg['latency_ms'] ?? 0}ms) · AI Engine: ${grok['status'] ?? '-'} · Cloud Desktop: ${vultr['status'] ?? '-'}',
        ),
        const SizedBox(height: 16),
        const Text('Open System Alerts', style: TextStyle(color: _gold, fontWeight: FontWeight.w700, fontSize: 13)),
        const SizedBox(height: 8),
        if (_alerts.isEmpty)
          const Text('No open system alerts.', style: TextStyle(color: Colors.white70)),
        for (final a in _alerts)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: FarmGlass.panel(context, fallback: const Color(0xFF171A22), r: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text('${a['title'] ?? 'Alert'}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
                    Text(
                      '${a['severity'] ?? 'warning'}'.toUpperCase(),
                      style: TextStyle(
                        color: '${a['severity']}' == 'critical' ? Colors.redAccent : _gold,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text('${a['message'] ?? ''}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (a['acknowledged_at'] == null)
                      OutlinedButton(onPressed: () => _ackAlert('${a['id']}'), child: const Text('Acknowledge')),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: _gold, foregroundColor: _obsidian),
                      onPressed: () => _resolveAlert('${a['id']}'),
                      child: const Text('Resolve'),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_accessDenied) {
      return Scaffold(
        backgroundColor: _obsidian,
        appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, title: const Text('Mkulima Admin')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline_rounded, size: 44, color: _gold),
                SizedBox(height: 12),
                Text('Admin access required', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                SizedBox(height: 6),
                Text(
                  'Only authorized FARM administrators can view Mkulima internal finance, pricing, and monitoring.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: _obsidian,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: const Text('Mkulima Admin Dashboard'),
          actions: [
            IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh_rounded), onPressed: _loadAll),
          ],
          bottom: const TabBar(
            isScrollable: true,
            indicatorColor: _gold,
            labelColor: _gold,
            unselectedLabelColor: Colors.white70,
            tabs: [
              Tab(text: 'Overview'),
              Tab(text: 'Finance & Margins'),
              Tab(text: 'Pricing'),
              Tab(text: 'Monitoring & Alerts'),
            ],
          ),
        ),
        body: Container(
          decoration: FarmGlass.background(context, _obsidian),
          child: _loading
              ? const Center(child: CircularProgressIndicator(color: _gold))
              : _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_error!, style: const TextStyle(color: Colors.redAccent)),
                            const SizedBox(height: 12),
                            ElevatedButton(onPressed: _loadAll, child: const Text('Retry')),
                          ],
                        ),
                      ),
                    )
                  : TabBarView(
                      children: [
                        _buildOverviewTab(),
                        _buildFinanceTab(),
                        _buildPricingTab(),
                        _buildMonitoringTab(),
                      ],
                    ),
        ),
      ),
    );
  }
}
