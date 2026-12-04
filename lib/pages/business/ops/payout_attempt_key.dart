import 'dart:math';

/// One idempotency key per payout attempt.
///
/// The key stays the same while the payout details stay the same, so a retry
/// after a timeout, a lost response or a second tap goes to the server with
/// the same key and the server returns the first payout instead of paying
/// again. If the person changes any detail, that is a different payout and
/// gets a new key. After a payout is confirmed, call [clear] so the next
/// payout starts fresh.
class PayoutAttemptKey {
  PayoutAttemptKey({Random? random}) : _random = random ?? Random.secure();

  final Random _random;
  String? _key;
  String? _fingerprint;

  /// Key for these exact payout details. Reused until [clear] or a change.
  String keyFor({
    required num amount,
    required String method,
    required String accountName,
    required String accountNumber,
  }) {
    final fingerprint = [
      amount.toStringAsFixed(2),
      method,
      accountName.trim(),
      accountNumber.replaceAll(' ', ''),
    ].join('|');
    if (_key == null || _fingerprint != fingerprint) {
      _key = 'pay-${List.generate(24, (_) => _random.nextInt(36).toRadixString(36)).join()}';
      _fingerprint = fingerprint;
    }
    return _key!;
  }

  void clear() {
    _key = null;
    _fingerprint = null;
  }
}

/// Body for `POST /business/payouts`, including the attempt key.
Map<String, dynamic> businessPayoutBody({
  required double amount,
  required bool mobileMoney,
  required String accountName,
  required String number,
  required String idempotencyKey,
}) =>
    {
      'amount': amount,
      'method': mobileMoney ? 'MOBILE_MONEY' : 'BANK_TRANSFER',
      'account_name': accountName.trim(),
      if (mobileMoney) 'phone_number': number.trim().replaceAll(' ', ''),
      if (!mobileMoney) 'account_number': number.trim(),
      'idempotency_key': idempotencyKey,
    };
