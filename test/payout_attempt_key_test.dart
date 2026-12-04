import 'dart:io';

import 'package:farm/pages/business/ops/payout_attempt_key.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  PayoutAttemptKey fresh() => PayoutAttemptKey();
  String key(PayoutAttemptKey k, {num amount = 100, String number = '0712 345 678'}) => k.keyFor(
        amount: amount,
        method: 'mobile_money',
        accountName: 'Amina',
        accountNumber: number,
      );

  test('a retry of the same payout reuses the same key', () {
    final k = fresh();
    final first = key(k);
    expect(key(k), first);
    expect(key(k, number: '0712345678'), first, reason: 'spaces in the number are not a new payout');
  });

  test('changing a detail is a new payout with a new key', () {
    final k = fresh();
    final first = key(k);
    expect(key(k, amount: 101), isNot(first));
  });

  test('after a confirmed payout the next one starts fresh', () {
    final k = fresh();
    final first = key(k);
    k.clear();
    expect(key(k), isNot(first));
  });

  test('key fits the server rule (8-255 of letters, digits, - _ : .)', () {
    final re = RegExp(r'^[A-Za-z0-9_\-:.]{8,255}$');
    for (var i = 0; i < 20; i++) {
      expect(re.hasMatch(key(fresh())), isTrue);
    }
  });

  test('payout body carries the key and the right number field', () {
    final mobile = businessPayoutBody(
      amount: 100,
      mobileMoney: true,
      accountName: ' Amina ',
      number: '0712 345 678',
      idempotencyKey: 'pay-abc12345',
    );
    expect(mobile['idempotency_key'], 'pay-abc12345');
    expect(mobile['method'], 'MOBILE_MONEY');
    expect(mobile['phone_number'], '0712345678');
    expect(mobile.containsKey('account_number'), isFalse);
    expect(mobile['account_name'], 'Amina');
    final bank = businessPayoutBody(
      amount: 50,
      mobileMoney: false,
      accountName: 'Acme',
      number: '12345678',
      idempotencyKey: 'pay-abc12345',
    );
    expect(bank['method'], 'BANK_TRANSFER');
    expect(bank['account_number'], '12345678');
    expect(bank.containsKey('phone_number'), isFalse);
  });

  test('the payout screen builds its body with the attempt key', () {
    final src = File('lib/pages/business/ops/money_pages.dart').readAsStringSync();
    expect(src.contains('PayoutAttemptKey()'), isTrue);
    expect(src.contains('idempotencyKey: key'), isTrue);
    expect(src.contains('_attempt.clear()'), isTrue);
  });

  test('the retired legacy merchant payout is no longer called', () {
    final src = File('lib/pages/merchant_dashboard/merchant_dashboard_widget.dart').readAsStringSync();
    expect(src.contains('/merchant/payout'), isFalse);
  });
}
