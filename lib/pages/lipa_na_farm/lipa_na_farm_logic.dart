import 'dart:math';

/// Lipa na FARM: pay M-Pesa tills, paybills and mobile numbers from the
/// FARM balance (1 FARM = 1 KES). Pure helpers so they can be unit tested.

enum LipaKind { till, paybill, mobile }

extension LipaKindApi on LipaKind {
  String get api => switch (this) {
    LipaKind.till => 'till',
    LipaKind.paybill => 'paybill',
    LipaKind.mobile => 'mobile',
  };
  String get label => switch (this) {
    LipaKind.till => 'Till',
    LipaKind.paybill => 'Paybill',
    LipaKind.mobile => 'Mobile',
  };
  String get numberLabel => switch (this) {
    LipaKind.till => 'Till number',
    LipaKind.paybill => 'Paybill (business) number',
    LipaKind.mobile => 'M-Pesa phone number',
  };
}

LipaKind? lipaKindFrom(Object? v) {
  for (final k in LipaKind.values) {
    if (k.api == '$v') return k;
  }
  return null;
}

/// Module id the backend publishes in GET /platform/status.
const lipaModuleId = 'lipa_na_farm';

/// True only when platform status lists `lipa_na_farm` as enabled.
bool lipaEnabledFromStatus(Object? status) {
  if (status is! Map) return false;
  final data = status['data'] is Map ? status['data'] as Map : status;
  final modules = data['modules'];
  if (modules is! List) return false;
  for (final row in modules) {
    if (row is Map &&
        '${row['id']}' == lipaModuleId &&
        row['enabled'] == true) {
      return true;
    }
  }
  return false;
}

/// 07XXXXXXXX / 01XXXXXXXX, or null when it is not a Kenyan mobile number.
String? normalizeKenyanMobile(String raw) {
  final digits = raw.replaceAll(RegExp(r'[\s-]'), '');
  final m = RegExp(r'^(?:\+?254|0)?([17]\d{8})$').firstMatch(digits);
  return m == null ? null : '0${m.group(1)}';
}

/// Returns an error message, or null when the fields are valid.
String? validateLipa({
  required LipaKind kind,
  required String number,
  String account = '',
  required String amount,
  int minAmount = 10,
  int maxAmount = 250000,
}) {
  final n = number.trim();
  if (kind == LipaKind.mobile) {
    if (normalizeKenyanMobile(n) == null)
      return 'Enter a valid Kenyan mobile number';
  } else if (!RegExp(r'^\d{5,8}$').hasMatch(n)) {
    return kind == LipaKind.till
        ? 'Enter a valid till number'
        : 'Enter a valid paybill number';
  }
  if (kind == LipaKind.paybill &&
      !RegExp(r'^[A-Za-z0-9 ._\-/#]{1,50}$').hasMatch(account.trim())) {
    return 'Enter the paybill account number';
  }
  final a = int.tryParse(amount.trim().replaceAll(',', ''));
  if (a == null || a <= 0) return 'Enter a whole amount in KES';
  if (a < minAmount) return 'Minimum payment is KES $minAmount';
  if (maxAmount > 0 && a > maxAmount)
    return 'Maximum payment is KES ${kes(maxAmount)}';
  return null;
}

/// Local preview only. The server quote is what the user confirms.
({double fee, double total}) previewFee(num amount, int feeBps) {
  final fee = (amount * feeBps / 10000 * 100).roundToDouble() / 100;
  return (fee: fee, total: ((amount + fee) * 100).roundToDouble() / 100);
}

String kes(num v) {
  final fixed = v == v.roundToDouble()
      ? v.toStringAsFixed(0)
      : v.toStringAsFixed(2);
  final parts = fixed.split('.');
  final whole = parts[0].replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (m) => '${m[1]},',
  );
  return parts.length > 1 ? '$whole.${parts[1]}' : whole;
}

num asNum(Object? v) => v is num ? v : num.tryParse('${v ?? ''}') ?? 0;

/// Unwraps `{data: {...}}` when the server wraps a body.
Map<String, dynamic> lipaBody(Map<String, dynamic> raw, String key) {
  if (raw.containsKey(key)) return raw;
  final d = raw['data'];
  if (d is Map && d.containsKey(key)) return Map<String, dynamic>.from(d);
  return raw;
}

String lipaTarget(Map<String, dynamic> r) {
  final kind = lipaKindFrom(r['kind']);
  final dest = '${r['destination'] ?? ''}';
  return switch (kind) {
    LipaKind.till => 'Till $dest',
    LipaKind.paybill => 'Paybill $dest · Acc ${r['account_reference'] ?? ''}',
    LipaKind.mobile => 'M-Pesa $dest',
    null => dest,
  };
}

String lipaStatusLabel(Object? status) => switch ('$status') {
  'completed' => 'Paid',
  'processing' || 'held' => 'Sending',
  'unknown' => 'Checking with M-Pesa',
  'refunded' => 'Not sent, refunded',
  'reversed' => 'Reversed, refunded',
  _ => '$status',
};

/// Idempotency key for one confirm. Retrying the same confirm reuses it.
String lipaIdempotencyKey() {
  final r = Random.secure();
  return 'lnf-${List.generate(24, (_) => r.nextInt(36).toRadixString(36)).join()}';
}

/// Recipient line for receipts and history. Never invents a name:
/// verified provider name as is, a saved name marked as not verified, or a
/// clear note when no name is available.
String lipaRecipientLine(Map<String, dynamic> r) {
  final raw = r['recipient_name'];
  final name = raw == null ? '' : '$raw'.trim();
  if (name.isEmpty) return 'Name not verified';
  return r['name_verified'] == true ? name : '$name (saved name, not verified)';
}

/// History row title: the verified or saved name when there is one,
/// otherwise the till, paybill or phone number.
String lipaHistoryTitle(Map<String, dynamic> r, String amountText) {
  final raw = r['recipient_name'];
  final name = raw == null ? '' : '$raw'.trim();
  return name.isEmpty ? '$amountText · ${lipaTarget(r)}' : '$amountText · $name';
}

/// Local date and time, for example 2026-12-11 14:05.
String lipaDateTime(dynamic v) {
  final d = DateTime.tryParse('${v ?? ''}');
  if (d == null) return '—';
  final l = d.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${l.year}-${two(l.month)}-${two(l.day)} ${two(l.hour)}:${two(l.minute)}';
}
