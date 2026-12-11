import 'package:flutter/material.dart';

import '/pages/business/ops/ops_ui.dart';
import 'ecosystem_api.dart';
import 'ecosystem_logic.dart';
import 'commerce_cargo_hub.dart';
import 'commerce_cargo_ui.dart';
import '/core/glass.dart';

export 'store_connections_page.dart';
export 'commerce_cargo_hub.dart';
export 'commerce_cargo_ui.dart';


/// Commerce and Cargo entry card for the Merchant Portal and the Business
/// hub. It opens one organised hub ([CommerceCargoHubPage]) instead of a
/// flat list of tools. [includeQrCollection] adds the Merchant Portal's QR
/// Collection module; the Business hub leaves it out.
class EcosystemTools extends StatefulWidget {
  const EcosystemTools({super.key, this.preview, this.includeQrCollection = false});
  final EcosystemFlags? preview;
  final bool includeQrCollection;

  @override
  State<EcosystemTools> createState() => _EcosystemToolsState();
}

class _EcosystemToolsState extends State<EcosystemTools> {
  EcosystemFlags? _flags;

  @override
  void initState() {
    super.initState();
    if (widget.preview != null) {
      _flags = widget.preview;
      return;
    }
    EcosystemApi.flags().then((flags) {
      if (mounted) setState(() => _flags = flags);
    }).catchError((_) {
      if (mounted) setState(() => _flags = EcosystemFlags.hidden);
    });
  }

  @override
  Widget build(BuildContext context) {
    final flags = _flags ?? EcosystemFlags.hidden;
    final modules = commerceHubModules(flags, includeQrCollection: widget.includeQrCollection);
    if (modules.isEmpty) return const SizedBox.shrink();
    void open([CommerceModuleId? id]) => pushPage(
          context,
          id == null
              ? CommerceCargoHubPage(includeQrCollection: widget.includeQrCollection, preview: widget.preview)
              : commerceModulePage(id, flags),
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Commerce and Cargo',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fgColor(context))),
        const SizedBox(height: 10),
        Semantics(
          button: true,
          label: 'Open Commerce and Cargo',
          child: InkWell(
            key: const ValueKey('commerce-cargo-entry'),
            borderRadius: BorderRadius.circular(FarmGlass.radius),
            onTap: open,
            child: BizCard(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(Icons.hub_outlined, color: FarmGlass.isDark(context) ? FarmGlass.champagne : fgColor(context)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('Open the Commerce and Cargo hub',
                        style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(context))),
                  ),
                  Icon(Icons.chevron_right_rounded, color: mutedColor(context)),
                ]),
                const SizedBox(height: 4),
                Text('${modules.length} module${modules.length == 1 ? '' : 's'}: dashboards, records, and guided steps.',
                    style: TextStyle(fontSize: 12, color: mutedColor(context))),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 10),
        BizToolGrid(tiles: [
          for (final m in modules)
            BizToolTile(icon: m.icon, label: m.title, semanticHint: m.subtitle, onTap: () => open(m.id)),
        ]),
      ]),
    );
  }
}

class CargoAdminPage extends StatefulWidget {
  const CargoAdminPage({super.key});
  @override
  State<CargoAdminPage> createState() => _CargoAdminPageState();
}

class _CargoAdminPageState extends State<CargoAdminPage> {
  final _from = TextEditingController();
  final _to = TextEditingController();
  final _base = TextEditingController();
  final _perKg = TextEditingController();
  final _rateId = TextEditingController();
  final _farmShare = TextEditingController(text: '2000');
  final _partnerShare = TextEditingController(text: '8000');
  List<Map<String, dynamic>> _rates = const [];
  List<String> _zones = const [];

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    _base.dispose();
    _perKg.dispose();
    _rateId.dispose();
    _farmShare.dispose();
    _partnerShare.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BizScaffold(
      title: 'Cargo rates',
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Admin only. A rate is a base fee plus a per-kilogram fee. There is no map and no arrival time.'),
        const SizedBox(height: 12),
        OutlinedButton(
          style: secondaryButtonStyle(context),
          onPressed: () async {
            final rates = await runBusy(context, EcosystemApi.cargoRates);
            if (!context.mounted) return;
            final zones = await runBusy(context, EcosystemApi.cargoZones);
            if (mounted) {
              setState(() {
                _rates = recordList(rates);
                _zones = zoneNames(zones);
              });
            }
          },
          child: const Text('Load rates and zones'),
        ),
        const SizedBox(height: 8),
        if (_zones.isNotEmpty)
          Text('Zones: ${_zones.join(', ')}', style: TextStyle(color: mutedColor(context))),
        for (final row in _rates)
          CommerceRecordCard(
            title: '${row['from_zone'] ?? '—'} → ${row['to_zone'] ?? '—'}',
            subtitle: 'Base ${row['base_fee_farm'] ?? '—'} · per kg ${row['per_kg_farm'] ?? '—'}',
            status: row['active'] == false ? 'suspended' : 'active',
            onTap: () => _rateId.text = '${row['id'] ?? ''}',
          ),
        const SizedBox(height: 8),
        TextField(controller: _from, decoration: bizInput(context, 'From zone')),
        const SizedBox(height: 8),
        TextField(controller: _to, decoration: bizInput(context, 'To zone')),
        const SizedBox(height: 8),
        TextField(controller: _base, keyboardType: TextInputType.number, decoration: bizInput(context, 'Base fee (FARM)')),
        const SizedBox(height: 8),
        TextField(controller: _perKg, keyboardType: TextInputType.number, decoration: bizInput(context, 'Per kg (FARM)')),
        const SizedBox(height: 8),
        ElevatedButton(
          style: primaryButtonStyle(context),
          onPressed: () async {
            final base = num.tryParse(_base.text);
            final perKg = num.tryParse(_perKg.text);
            if (_from.text.trim().isEmpty || _to.text.trim().isEmpty || base == null || perKg == null || (base == 0 && perKg == 0)) {
              bizSnack(context, 'Enter both zones and a fee');
              return;
            }
            await runBusy(
              context,
              () => EcosystemApi.createCargoRate(
                fromZone: _from.text.trim(),
                toZone: _to.text.trim(),
                baseFeeFarm: base,
                perKgFarm: perKg,
              ),
              success: 'Rate saved',
            );
          },
          child: const Text('Save rate'),
        ),
        const SizedBox(height: 8),
        TextField(controller: _rateId, decoration: bizInput(context, 'Rate ID')),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          OutlinedButton(
            style: secondaryButtonStyle(context),
            onPressed: () => _active(false),
            child: const Text('Deactivate'),
          ),
          OutlinedButton(
            style: secondaryButtonStyle(context),
            onPressed: () => _active(true),
            child: const Text('Activate'),
          ),
        ]),
        const SizedBox(height: 16),
        TextField(controller: _farmShare, keyboardType: TextInputType.number, decoration: bizInput(context, 'FARM share (bps)')),
        const SizedBox(height: 8),
        TextField(controller: _partnerShare, keyboardType: TextInputType.number, decoration: bizInput(context, 'Partner share (bps)')),
        const SizedBox(height: 8),
        ElevatedButton(
          style: primaryButtonStyle(context),
          onPressed: () async {
            final farm = int.tryParse(_farmShare.text);
            final partner = int.tryParse(_partnerShare.text);
            if (farm == null || partner == null || !cargoSplitValid(farm, partner)) {
              bizSnack(context, 'The two shares must add up to 10000');
              return;
            }
            await runBusy(
              context,
              () => EcosystemApi.setCargoSplit(farmShareBps: farm, partnerShareBps: partner),
              success: 'Split saved',
            );
          },
          child: const Text('Save split'),
        ),
      ]),
    );
  }

  Future<void> _active(bool active) async {
    if (_rateId.text.trim().isEmpty) return;
    await runBusy(context, () => EcosystemApi.setCargoRateActive(id: _rateId.text.trim(), active: active));
  }
}

/// Cargo for a personal account. Hidden until the platform module list includes cargo.
class PersonalCargoButton extends StatefulWidget {
  const PersonalCargoButton({super.key});
  @override
  State<PersonalCargoButton> createState() => _PersonalCargoButtonState();
}

class _PersonalCargoButtonState extends State<PersonalCargoButton> {
  EcosystemFlags _flags = EcosystemFlags.hidden;

  @override
  void initState() {
    super.initState();
    EcosystemApi.flags().then((flags) {
      if (mounted) setState(() => _flags = flags);
    }).catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    if (!_flags.cargo && !_flags.cargoList) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: FloatingActionButton.extended(
        heroTag: 'personal-cargo',
        tooltip: 'FARM Cargo',
        onPressed: () => pushPage(
          context,
          LogisticsModulePage(flags: _flags),
        ),
        icon: const Icon(Icons.local_shipping_outlined),
        label: const Text('Cargo'),
      ),
    );
  }
}


/// Plain-language margin preview shown before a dropship import.
String marginPreviewText(Map<String, dynamic> p) {
  String m(dynamic v) => v == null ? '—' : (v is num ? v.toStringAsFixed(2) : '$v');
  final warnings = ((p['warnings'] as List?) ?? const []).map((e) => '• $e').join('\n');
  return [
    if (p['product'] != null) '${p['product']}${p['sku'] != null ? ' (${p['sku']})' : ''}',
    'You sell at: ${m(p['retail'])} FARM',
    'Supplier price: ${m(p['wholesale'])} FARM',
    'FΛЯM commission: ${m(p['commission_farm'])} FARM',
    'You keep about: ${m(p['estimated_net'])} FARM',
    if (p['available'] != null) 'In stock: ${p['available']}',
    if (p['needs_approval'] == true) 'An admin will approve the listing before it can sell.',
    if (warnings.isNotEmpty) '\n$warnings',
  ].join('\n');
}
