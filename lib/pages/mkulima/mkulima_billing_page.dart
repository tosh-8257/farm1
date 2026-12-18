import 'package:flutter/material.dart';
import '/backend/api_requests/mkulima_api.dart';
import '/backend/services/api_service.dart';
import '/core/glass.dart';
import '/pages/business/ops/ops_ui.dart';
import '/pages/depositpage/depositpage_widget.dart';
import 'mkulima_widgets.dart';

/// Phase 1 Mkulima Billing & Spending Controls Page.
/// Displays ONLY customer-facing "Mkulima Usage Fees" records and receipts.
class MkulimaBillingPage extends StatefulWidget {
  const MkulimaBillingPage({
    super.key,
    this.loadUsage,
    this.loadHistory,
    this.loadReceipt,
    this.saveLimits,
  });

  final Future<Map<String, dynamic>> Function()? loadUsage;
  final Future<List<Map<String, dynamic>>> Function()? loadHistory;
  final Future<Map<String, dynamic>> Function(String id)? loadReceipt;
  final Future<Map<String, dynamic>> Function({
    double? perOperationLimitFarm,
    double? dailyLimitFarm,
    double? monthlyLimitFarm,
    bool clearPerOperation,
    bool clearDaily,
    bool clearMonthly,
  })? saveLimits;

  @override
  State<MkulimaBillingPage> createState() => _MkulimaBillingPageState();
}

class _MkulimaBillingPageState extends State<MkulimaBillingPage> {
  Map<String, dynamic>? _usage;
  List<Map<String, dynamic>> _history = const [];
  bool _loading = true;
  bool _savingLimits = false;
  String? _error;

  final _perOpCtrl = TextEditingController();
  final _dailyCtrl = TextEditingController();
  final _monthlyCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _perOpCtrl.dispose();
    _dailyCtrl.dispose();
    _monthlyCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait<dynamic>([
        (widget.loadUsage ?? MkulimaApi.billingUsage)(),
        (widget.loadHistory ?? MkulimaApi.billingHistory)(),
      ]);
      if (!mounted) return;
      final usage = results[0] as Map<String, dynamic>;
      final history = results[1] as List<Map<String, dynamic>>;
      final limits = usage['limits'] is Map
          ? Map<String, dynamic>.from(usage['limits'] as Map)
          : const <String, dynamic>{};
      _perOpCtrl.text = limits['per_operation_limit_farm']?.toString() ?? '';
      _dailyCtrl.text = limits['daily_limit_farm']?.toString() ?? '';
      _monthlyCtrl.text = limits['monthly_limit_farm']?.toString() ?? '';
      setState(() {
        _usage = usage;
        _history = history;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiServiceException ? e.message : e.toString();
        _loading = false;
      });
    }
  }

  double? _parseOptional(String raw) {
    final t = raw.trim();
    if (t.isEmpty) return null;
    return double.tryParse(t);
  }

  Future<void> _saveLimits() async {
    final perOp = _parseOptional(_perOpCtrl.text);
    final daily = _parseOptional(_dailyCtrl.text);
    final monthly = _parseOptional(_monthlyCtrl.text);
    if ((_perOpCtrl.text.trim().isNotEmpty && (perOp == null || perOp < 0)) ||
        (_dailyCtrl.text.trim().isNotEmpty && (daily == null || daily < 0)) ||
        (_monthlyCtrl.text.trim().isNotEmpty &&
            (monthly == null || monthly < 0))) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Enter valid non-negative numbers for spending limits.')));
      return;
    }

    setState(() => _savingLimits = true);
    try {
      final updater = widget.saveLimits ?? MkulimaApi.updateBillingLimits;
      await updater(
        perOperationLimitFarm: perOp,
        dailyLimitFarm: daily,
        monthlyLimitFarm: monthly,
        clearPerOperation: _perOpCtrl.text.trim().isEmpty,
        clearDaily: _dailyCtrl.text.trim().isEmpty,
        clearMonthly: _monthlyCtrl.text.trim().isEmpty,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Spending limits updated.')));
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e is ApiServiceException ? e.message : 'Could not save limits.')));
    } finally {
      if (mounted) setState(() => _savingLimits = false);
    }
  }

  Future<void> _openReceipt(Map<String, dynamic> item) async {
    final id = item['id']?.toString();
    if (id == null || id.isEmpty) {
      MkulimaUsageReceipt.showSheet(context, item);
      return;
    }
    try {
      final full = await (widget.loadReceipt ?? MkulimaApi.billingReceipt)(id);
      if (!mounted) return;
      MkulimaUsageReceipt.showSheet(context, full);
    } catch (_) {
      if (!mounted) return;
      MkulimaUsageReceipt.showSheet(context, item);
    }
  }

  @override
  Widget build(BuildContext context) {
    final available =
        (_usage?['available_balance_farm'] as num?)?.toDouble() ?? 0.0;
    final reserved =
        (_usage?['reserved_balance_farm'] as num?)?.toDouble() ?? 0.0;
    final todayFees =
        (_usage?['today_usage_fees_farm'] as num?)?.toDouble() ?? 0.0;
    final monthFees =
        (_usage?['month_usage_fees_farm'] as num?)?.toDouble() ?? 0.0;

    return BizScaffold(
      title: 'Mkulima Usage Fees',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? BizMessage(
                  icon: Icons.error_outline_rounded,
                  title: 'Could not load billing',
                  message: _error!,
                  actionLabel: 'Retry',
                  action: _load,
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      // Wallet & Usage Summary Card
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: FarmGlass.panel(
                          context,
                          fallback: Colors.white,
                          r: FarmGlass.radius,
                          emphasis: true,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const MkulimaLogo(size: 32),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'FARM Wallet (Prepaid)',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: mutedColor(context),
                                        ),
                                      ),
                                      Text(
                                        'KSh ${available.toStringAsFixed(2)}',
                                        style: TextStyle(
                                          fontSize: 24,
                                          fontWeight: FontWeight.w800,
                                          color: fgColor(context),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFD4AF37),
                                    foregroundColor: FarmGlass.obsidian,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  onPressed: () => pushPage(
                                    context,
                                    const DepositpageWidget(),
                                  ),
                                  child: const Text('Top up'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            const Divider(height: 1),
                            const SizedBox(height: 12),
                            KeyValue(
                              'Mkulima Usage Fees (Today)',
                              'KSh ${todayFees.toStringAsFixed(2)}',
                            ),
                            KeyValue(
                              'Mkulima Usage Fees (This Month)',
                              'KSh ${monthFees.toStringAsFixed(2)}',
                            ),
                            if (reserved > 0)
                              KeyValue(
                                'Active reservations',
                                'KSh ${reserved.toStringAsFixed(2)}',
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Spending Controls Card
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: FarmGlass.panel(
                          context,
                          fallback: Colors.white,
                          r: FarmGlass.radius,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Spending Limits',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: fgColor(context),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Leave a field blank for no custom cap. Spending can never exceed your available FARM Wallet balance.',
                              style: TextStyle(
                                fontSize: 12,
                                color: mutedColor(context),
                              ),
                            ),
                            const SizedBox(height: 14),
                            _limitField(
                              context,
                              controller: _perOpCtrl,
                              label: 'Per-operation limit (KSh)',
                            ),
                            const SizedBox(height: 10),
                            _limitField(
                              context,
                              controller: _dailyCtrl,
                              label: 'Daily limit (KSh)',
                            ),
                            const SizedBox(height: 10),
                            _limitField(
                              context,
                              controller: _monthlyCtrl,
                              label: 'Monthly limit (KSh)',
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFD4AF37),
                                  foregroundColor: FarmGlass.obsidian,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 13,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                onPressed: _savingLimits ? null : _saveLimits,
                                child: Text(
                                  _savingLimits
                                      ? 'Saving...'
                                      : 'Save Spending Limits',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Billing History
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 6,
                        ),
                        child: Text(
                          'Billing History',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: fgColor(context),
                          ),
                        ),
                      ),
                      if (_history.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: FarmGlass.panel(
                            context,
                            fallback: Colors.white,
                            r: FarmGlass.radius,
                          ),
                          child: Text(
                            'No Mkulima Usage Fees recorded yet.',
                            style: TextStyle(color: mutedColor(context)),
                          ),
                        )
                      else
                        for (final item in _history)
                          BizTile(
                            leading: Icons.receipt_long_outlined,
                            title: item['display_label']?.toString() ??
                                'Mkulima Usage Fees — KSh ${((item['amount_farm'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)}',
                            subtitle:
                                '${item['receipt_number'] ?? ''} · ${shortDate(item['created_at'])}',
                            trailing: StatusChip(
                              item['status'] == 'refunded'
                                  ? 'Refunded'
                                  : 'Paid',
                              filled: item['status'] != 'refunded',
                            ),
                            onTap: () => _openReceipt(item),
                          ),
                    ],
                  ),
                ),
    );
  }

  Widget _limitField(
    BuildContext context, {
    required TextEditingController controller,
    required String label,
  }) =>
      TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        style: TextStyle(color: fgColor(context)),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(color: mutedColor(context)),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          isDense: true,
        ),
      );
}
