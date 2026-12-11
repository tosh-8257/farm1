import '/services/offline_cache.dart';
import '/services/payment_confirm.dart';

export '/services/payment_confirm.dart';
import '/utils/user_error_message.dart';
import 'package:flutter/material.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/core/glass.dart';
import '../business_ui.dart';

export '../business_ui.dart';

String money(dynamic v, [String currency = 'FARM']) {
  final n = v is num ? v : num.tryParse('${v ?? ''}') ?? 0;
  final s = n.toStringAsFixed(2).replaceAllMapped(
        RegExp(r'(\d)(?=(\d{3})+\.)'),
        (m) => '${m[1]},',
      );
  return '$s $currency';
}

String shortDate(dynamic v) {
  final d = DateTime.tryParse('${v ?? ''}');
  if (d == null) return '—';
  final l = d.toLocal();
  return '${l.year}-${l.month.toString().padLeft(2, '0')}-${l.day.toString().padLeft(2, '0')}';
}

/// Standard page frame for business screens (black/white/grey only).
class BizScaffold extends StatelessWidget {
  const BizScaffold({
    super.key,
    required this.title,
    required this.body,
    this.fab,
    this.actions,
  });
  final String title;
  final Widget body;
  final Widget? fab;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    final bg = FlutterFlowTheme.of(context).primaryBackground;
    final dark = FarmGlass.isDark(context);
    return DecoratedBox(
      decoration: FarmGlass.background(context, bg),
      child: Scaffold(
        backgroundColor: dark ? Colors.transparent : bg,
        appBar: AppBar(
          backgroundColor: dark ? Colors.transparent : bg,
          foregroundColor: fgColor(context),
          elevation: 0,
          title: Text(title,
              style: TextStyle(
                  color: fgColor(context), fontWeight: FontWeight.w700)),
          actions: actions,
        ),
        floatingActionButton: fab,
        body: SafeArea(child: body),
      ),
    );
  }
}

class BizFab extends StatelessWidget {
  const BizFab({super.key, required this.label, required this.onPressed});
  final String label;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return FloatingActionButton.extended(
      backgroundColor: dark ? Colors.white : Colors.black,
      foregroundColor: dark ? Colors.black : Colors.white,
      onPressed: onPressed,
      icon: const Icon(Icons.add),
      label: Text(label),
    );
  }
}

/// Loads [load] and renders loading / error+retry / empty / content states.
class BizAsync<T> extends StatefulWidget {
  const BizAsync({
    super.key,
    required this.load,
    required this.builder,
    this.isEmpty,
    this.emptyTitle = 'Nothing here yet',
    this.emptyMessage = '',
    this.emptyIcon = Icons.inbox_outlined,
    this.cacheKey,
  });
  final Future<T> Function() load;

  /// When set, the last result is kept offline and shown instantly next time
  /// (stale-while-revalidate) while [load] refreshes it in the background.
  /// Display only: money actions must fetch fresh data themselves.
  final String? cacheKey;
  final Widget Function(BuildContext, T, Future<void> Function() reload) builder;
  final bool Function(T)? isEmpty;
  final String emptyTitle;
  final String emptyMessage;
  final IconData emptyIcon;

  @override
  State<BizAsync<T>> createState() => BizAsyncState<T>();
}

class BizAsyncState<T> extends State<BizAsync<T>> {
  bool _loading = true;
  bool _refreshing = false;
  String? _error;
  T? _data;

  @override
  void initState() {
    super.initState();
    _data = _fromCache();
    _loading = _data == null;
    reload();
  }

  T? _fromCache() {
    final k = widget.cacheKey;
    if (k == null) return null;
    final v = OfflineCache.read('biz:$k');
    if (v == null) return null;
    try {
      if (v is T) return v as T;
      if (v is Map && <String, dynamic>{} is T) {
        return Map<String, dynamic>.from(v) as T;
      }
      if (v is List && <Map<String, dynamic>>[] is T) {
        return v
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList() as T;
      }
    } catch (_) {}
    return null;
  }

  Future<void> reload() async {
    setState(() {
      _loading = _data == null;
      _refreshing = _data != null;
      _error = null;
    });
    try {
      final d = await widget.load();
      if (!mounted) return;
      if (widget.cacheKey != null) OfflineCache.write('biz:${widget.cacheKey}', d);
      setState(() {
        _data = d;
        _loading = false;
        _refreshing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = friendlyError(e);
        _loading = false;
        _refreshing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final body = _build(context);
    if (!_refreshing) return body;
    // Cached content stays usable; a hairline shows it is being refreshed.
    return Stack(children: [
      body,
      const Positioned(
        top: 0,
        left: 0,
        right: 0,
        child: LinearProgressIndicator(minHeight: 2),
      ),
    ]);
  }

  Widget _build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null && _data == null) {
      return Center(
        child: SingleChildScrollView(
          child: BizMessage(
            icon: Icons.cloud_off_rounded,
            title: _error == kGenericErrorMessage || _error == kServerErrorMessage
                ? 'Something went wrong'
                : _error!,
            message: _error == kGenericErrorMessage || _error == kServerErrorMessage
                ? _error!
                : 'Tap Retry to load this again.',
            action: reload,
            actionLabel: 'Retry',
          ),
        ),
      );
    }
    final d = _data as T;
    if (widget.isEmpty?.call(d) ?? false) {
      return RefreshIndicator(
        onRefresh: reload,
        child: ListView(children: [
          const SizedBox(height: 60),
          BizMessage(
            icon: widget.emptyIcon,
            title: widget.emptyTitle,
            message: widget.emptyMessage,
          ),
        ]),
      );
    }
    return RefreshIndicator(
        onRefresh: reload, child: widget.builder(context, d, reload));
  }
}

/// Outlined/filled monochrome chip for any status.
class StatusChip extends StatelessWidget {
  const StatusChip(this.label, {super.key, this.filled = false});
  final String label;
  final bool filled;
  @override
  Widget build(BuildContext context) {
    final fg = fgColor(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: glassify(context, BoxDecoration(
        color: filled ? fg : Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: filled ? fg : mutedColor(context)),
      )),
      child: Text(label,
          style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: filled
                  ? FlutterFlowTheme.of(context).primaryBackground
                  : fg)),
    );
  }
}

class BizTile extends StatelessWidget {
  const BizTile({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.leading,
    this.leadingWidget,
  });
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final IconData? leading;
  /// Custom leading (e.g. the FARM coin logo); takes precedence over [leading].
  final Widget? leadingWidget;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Semantics(
          button: onTap != null,
          label: subtitle == null || subtitle!.isEmpty ? title : '$title. $subtitle',
          child: InkWell(
          borderRadius: BorderRadius.circular(FarmGlass.radius),
          onTap: onTap,
          child: BizCard(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              if (leadingWidget != null || leading != null) ...[
                leadingWidget ?? Icon(leading, color: fgColor(context)),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: fgColor(context))),
                    if (subtitle != null) ...[
                      const SizedBox(height: 4),
                      Text(subtitle!,
                          style: TextStyle(
                              fontSize: 13, color: mutedColor(context))),
                    ],
                  ],
                ),
              ),
              if (trailing != null) trailing!,
            ]),
          ),
        ),
        ),
      );
}

/// The square Business tool box: icon over a short label. Every tool in the
/// Business hub and the Merchant Portal uses this, in a [BizToolGrid].
class BizToolTile extends StatelessWidget {
  const BizToolTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.semanticHint,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// Longer description read by screen readers only.
  final String? semanticHint;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        hint: semanticHint,
        excludeSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(FarmGlass.radius),
          onTap: onTap,
          child: BizCard(
            padding: const EdgeInsets.all(10),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, color: FarmGlass.isDark(context) ? FarmGlass.champagne : fgColor(context)),
              const SizedBox(height: 8),
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: fgColor(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ]),
          ),
        ),
      );
}

/// Three-column grid of [BizToolTile]s, the Business tools layout.
class BizToolGrid extends StatelessWidget {
  const BizToolGrid({super.key, required this.tiles});
  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) => GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        children: tiles,
      );
}

class KeyValue extends StatelessWidget {
  const KeyValue(this.k, this.v, {super.key});
  final String k;
  final String v;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
              width: 130,
              child: Text(k, style: TextStyle(color: mutedColor(context)))),
          Expanded(
              child: SelectableText(v,
                  style: TextStyle(
                      color: fgColor(context), fontWeight: FontWeight.w500))),
        ]),
      );
}

InputDecoration bizInput(BuildContext c, String label, {String? hint}) =>
    InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: TextStyle(color: mutedColor(c)),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: borderColor(c))),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: fgColor(c))),
    );

void bizSnack(BuildContext c, String msg) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(msg)));

/// Plain confirmation for sensitive actions.
Future<bool> confirmAction(BuildContext c,
    {required String title, required String message, String confirm = 'Confirm'}) async {
  final r = await showDialog<bool>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: TextStyle(color: mutedColor(ctx)))),
        TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirm,
                style: TextStyle(
                    color: fgColor(ctx), fontWeight: FontWeight.w700))),
      ],
    ),
  );
  return r ?? false;
}

/// Shared confirm. Biometrics first when [biometricSupported] is true.
/// API keys and webhook secrets pass false and still require the PIN.
Future<PaymentConfirmation?> confirmWithPin(
  BuildContext c, {
  required String title,
  required String message,
  bool biometricSupported = true,
}) {
  return confirmPayment(
    c,
    title: title,
    message: message,
    biometricSupported: biometricSupported,
    localizedReason: title,
  );
}

/// Runs [action] with a blocking spinner and reports errors.
Future<T?> runBusy<T>(BuildContext c, Future<T> Function() action,
    {String? success}) async {
  showDialog(
      context: c,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()));
  try {
    final r = await action();
    if (c.mounted) {
      Navigator.of(c, rootNavigator: true).pop();
      if (success != null) bizSnack(c, success);
    }
    return r;
  } catch (e) {
    if (c.mounted) {
      Navigator.of(c, rootNavigator: true).pop();
      bizSnack(c, friendlyError(e));
    }
    return null;
  }
}

Future<T?> pushPage<T>(BuildContext c, Widget page) =>
    Navigator.of(c).push<T>(MaterialPageRoute(builder: (_) => page));
