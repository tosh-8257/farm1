import 'package:flutter/material.dart';

import '/core/app_theme.dart';
import '/core/glass.dart';
import '/pages/business/ops/ops_ui.dart';
import 'ecosystem_logic.dart';

/// Shared building blocks for the Commerce and Cargo modules: summary stats,
/// coloured status pills, filter chips, record cards, detail sheets, and a
/// paged list with loading, empty, and error (Retry) states. Everything sits
/// on the curved glass [BizCard].

/// One summary number. [value] is shown as sent; '—' when unknown.
class CommerceStat {
  const CommerceStat(this.label, this.value, {this.icon});
  final String label;
  final String value;
  final IconData? icon;
}

String statValue(num? v, {bool money = false}) {
  if (v == null) return '—';
  if (money) return '${v.toStringAsFixed(2)} FARM';
  return v % 1 == 0 ? '${v.toInt()}' : v.toStringAsFixed(2);
}

class CommerceStatGrid extends StatelessWidget {
  const CommerceStatGrid(this.stats, {super.key});
  final List<CommerceStat> stats;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final perRow = c.maxWidth > 560 ? 4 : 2;
      final w = (c.maxWidth - (perRow - 1) * 10) / perRow;
      return Wrap(spacing: 10, runSpacing: 10, children: [
        for (final s in stats)
          SizedBox(
            width: w.isFinite && w > 0 ? w : 150,
            child: BizCard(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  if (s.icon != null) ...[
                    Icon(s.icon, size: 16, color: FarmGlass.isDark(context) ? FarmGlass.champagne : fgColor(context)),
                    const SizedBox(width: 6),
                  ],
                  Expanded(
                    child: Text(s.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: mutedColor(context))),
                  ),
                ]),
                const SizedBox(height: 6),
                Text(s.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: fgColor(context))),
              ]),
            ),
          ),
      ]);
    });
  }
}

/// Coloured pill for any server status.
class StatusPill extends StatelessWidget {
  const StatusPill(this.status, {super.key, this.label});
  final Object? status;
  final String? label;

  static Color colorFor(Object? status) {
    switch (statusTone(status)) {
      case StatusTone.good:
        return AppTheme.success;
      case StatusTone.warn:
        return AppTheme.warning;
      case StatusTone.bad:
        return AppTheme.error;
      case StatusTone.neutral:
        return FarmGlass.champagne;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = colorFor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c.withValues(alpha: 0.7)),
      ),
      child: Text(label ?? statusLabel(status),
          style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: FarmGlass.isDark(context) ? Colors.white : fgColor(context))),
    );
  }
}

/// Module header: icon, title, and one plain sentence.
class ModuleHeader extends StatelessWidget {
  const ModuleHeader({super.key, required this.icon, required this.title, required this.subtitle});
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return BizCard(
      padding: const EdgeInsets.all(16),
      child: Row(children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: FarmGlass.outline(context)),
          ),
          child: Icon(icon, color: FarmGlass.isDark(context) ? FarmGlass.champagne : fgColor(context)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fgColor(context))),
            const SizedBox(height: 4),
            Text(subtitle, style: TextStyle(fontSize: 13, color: mutedColor(context))),
          ]),
        ),
      ]),
    );
  }
}

/// Tappable record card with a status pill.
class CommerceRecordCard extends StatelessWidget {
  const CommerceRecordCard({
    super.key,
    required this.title,
    this.subtitle,
    this.status,
    this.value,
    this.icon,
    this.onTap,
  });
  final String title;
  final String? subtitle;
  final Object? status;
  final String? value;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        button: onTap != null,
        label: [title, subtitle, if (status != null) statusLabel(status), value].whereType<String>().join('. '),
        child: InkWell(
          borderRadius: BorderRadius.circular(FarmGlass.radius),
          onTap: onTap,
          child: BizCard(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              if (icon != null) ...[
                Icon(icon, color: FarmGlass.isDark(context) ? FarmGlass.champagne : fgColor(context)),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: FontWeight.w600, color: fgColor(context))),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: mutedColor(context))),
                  ],
                ]),
              ),
              if (status != null || value != null) ...[
                const SizedBox(width: 8),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  if (status != null) StatusPill(status),
                  if (value != null) ...[
                    const SizedBox(height: 6),
                    Text(value!, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: fgColor(context))),
                  ],
                ]),
              ],
              if (onTap != null) Icon(Icons.chevron_right_rounded, color: mutedColor(context)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Horizontal filter chips. A null selection means All.
class StatusFilterChips extends StatelessWidget {
  const StatusFilterChips({super.key, required this.options, required this.selected, required this.onSelected});
  final List<String> options;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final all = <String?>[null, ...options];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final o in all)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(o == null ? 'All' : statusLabel(o)),
              selected: selected == o,
              onSelected: (_) => onSelected(o),
              shape: StadiumBorder(side: BorderSide(color: FarmGlass.outline(context))),
            ),
          ),
      ]),
    );
  }
}

/// Short id for display: first 8 characters.
String shortId(Object? id) {
  final s = '${id ?? ''}';
  if (s.isEmpty) return '—';
  return s.length > 8 ? s.substring(0, 8) : s;
}

/// Detail sheet: key/value rows from a record plus optional actions.
Future<void> showRecordSheet(
  BuildContext context, {
  required String title,
  Object? status,
  required List<(String, String)> rows,
  List<Widget> Function(BuildContext sheetContext)? actions,
  List<Widget> extra = const [],
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      builder: (ctx, scroll) => Container(
        decoration: BoxDecoration(
          color: FarmGlass.isDark(ctx) ? FarmGlass.obsidianRaised : Theme.of(ctx).colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(FarmGlass.radius)),
          border: Border.all(color: FarmGlass.outline(ctx)),
        ),
        child: ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(20, 12, 20, 24), children: [
          Center(
            child: Container(
                width: 40, height: 4, decoration: BoxDecoration(color: mutedColor(ctx), borderRadius: BorderRadius.circular(2))),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: Text(title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: fgColor(ctx)))),
            if (status != null) StatusPill(status),
          ]),
          const SizedBox(height: 12),
          for (final r in rows) KeyValue(r.$1, r.$2),
          ...extra,
          if (actions != null) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: actions(ctx)),
          ],
        ]),
      ),
    ),
  );
}

/// Plain rows from a server record (no nested maps or lists, no secrets).
List<(String, String)> recordRows(Map<String, dynamic> row, {Set<String> skip = const {}}) {
  final safe = withoutDeliverySecret(row);
  return [
    for (final e in safe.entries)
      if (e.value != null && e.value is! Map && e.value is! List && !skip.contains(e.key))
        (statusLabel(e.key), e.key.endsWith('_at') ? shortDate(e.value) : '${e.value}'),
  ];
}

typedef PageLoader = Future<Map<String, dynamic>> Function(int page, String? status);

/// Paged server list with status chips, optional search, stats from the
/// loaded rows, and loading / empty / error states.
class PagedRecords extends StatefulWidget {
  const PagedRecords({
    super.key,
    required this.load,
    required this.itemBuilder,
    this.statuses = const [],
    this.statsBuilder,
    this.searchHint,
    this.searchKeys = const ['name', 'id'],
    this.emptyTitle = 'Nothing here yet',
    this.emptyMessage = '',
    this.header = const [],
    this.pageSize = 20,
    this.preview,
  });
  final PageLoader load;
  final Widget Function(BuildContext context, Map<String, dynamic> row, Future<void> Function() reload) itemBuilder;
  final List<String> statuses;
  final List<CommerceStat> Function(List<Map<String, dynamic>> rows)? statsBuilder;
  final String? searchHint;
  final List<String> searchKeys;
  final String emptyTitle;
  final String emptyMessage;
  final List<Widget> header;
  final int pageSize;

  /// Fixed rows for previews and tests; no network call.
  final List<Map<String, dynamic>>? preview;

  @override
  State<PagedRecords> createState() => _PagedRecordsState();
}

class _PagedRecordsState extends State<PagedRecords> {
  final _search = TextEditingController();
  List<Map<String, dynamic>> _rows = const [];
  String? _status;
  int _page = 1;
  bool _loading = true;
  bool _more = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final p = widget.preview;
    if (p != null) {
      _rows = p;
      _loading = false;
      return;
    }
    _reload();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    if (widget.preview != null) return;
    setState(() {
      _loading = true;
      _error = null;
      _page = 1;
    });
    try {
      final rows = recordList(await widget.load(1, _status));
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _more = rows.length >= widget.pageSize;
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

  Future<void> _loadMore() async {
    final next = _page + 1;
    try {
      final rows = recordList(await widget.load(next, _status));
      if (!mounted) return;
      setState(() {
        _rows = [..._rows, ...rows];
        _page = next;
        _more = rows.length >= widget.pageSize;
      });
    } catch (e) {
      if (mounted) bizSnack(context, friendlyError(e));
    }
  }

  List<Map<String, dynamic>> get _visible {
    final q = _search.text.trim().toLowerCase();
    final byStatus = widget.preview != null && _status != null
        ? _rows.where((r) => '${r['status']}' == _status).toList()
        : _rows;
    if (q.isEmpty) return byStatus;
    return byStatus.where((r) => widget.searchKeys.any((k) => '${r[k] ?? ''}'.toLowerCase().contains(q))).toList();
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visible;
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
        ...widget.header,
        if (widget.statsBuilder != null && _error == null && !_loading) ...[
          CommerceStatGrid(widget.statsBuilder!(_rows)),
          const SizedBox(height: 12),
        ],
        if (widget.searchHint != null) ...[
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: bizInput(context, widget.searchHint!).copyWith(prefixIcon: const Icon(Icons.search)),
          ),
          const SizedBox(height: 10),
        ],
        if (widget.statuses.isNotEmpty) ...[
          StatusFilterChips(
            options: widget.statuses,
            selected: _status,
            onSelected: (s) {
              setState(() => _status = s);
              _reload();
            },
          ),
          const SizedBox(height: 12),
        ],
        if (_loading)
          const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
        else if (_error != null)
          BizMessage(icon: Icons.cloud_off_rounded, title: 'Could not load', message: _error!, action: _reload, actionLabel: 'Retry')
        else if (visible.isEmpty)
          BizMessage(icon: Icons.inbox_outlined, title: widget.emptyTitle, message: widget.emptyMessage)
        else ...[
          for (final row in visible) widget.itemBuilder(context, row, _reload),
          if (_more)
            Center(
              child: OutlinedButton(
                style: secondaryButtonStyle(context),
                onPressed: _loadMore,
                child: Text('Load more (page ${_page + 1})'),
              ),
            ),
        ],
      ]),
    );
  }
}

/// Ask for a few text values in a dialog. Returns null on cancel.
Future<List<String>?> askFields(
  BuildContext context, {
  required String title,
  String? note,
  required List<(String, String?)> fields,
  String confirm = 'Continue',
}) async {
  final controllers = [for (final _ in fields) TextEditingController()];
  try {
    return await showDialog<List<String>>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(FarmGlass.radius)),
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (note != null) ...[
              Text(note, style: TextStyle(color: mutedColor(ctx), fontSize: 13)),
              const SizedBox(height: 12),
            ],
            for (var i = 0; i < fields.length; i++) ...[
              TextField(controller: controllers[i], decoration: bizInput(ctx, fields[i].$1, hint: fields[i].$2)),
              const SizedBox(height: 8),
            ],
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Cancel', style: TextStyle(color: mutedColor(ctx)))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, [for (final c in controllers) c.text.trim()]),
            child: Text(confirm, style: TextStyle(color: fgColor(ctx), fontWeight: FontWeight.w700)),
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
