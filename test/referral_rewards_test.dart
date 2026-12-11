import 'package:flutter_test/flutter_test.dart';
import 'package:farm/pages/referrals/referral_rewards_page.dart';

void main() {
  test('totals split earned and paid', () {
    final (pending, paid) = referralTotals([
      {'amount': 20, 'status': 'paid'},
      {'amount': 50, 'status': 'accrued'},
      {'amount': 130, 'status': 'paying'},
    ]);
    expect(pending, 180);
    expect(paid, 20);
  });
  test('labels', () {
    expect(referralMilestoneLabel('business'), contains('business'));
    expect(referralStatusLabel('accrued'), 'Earned');
    expect(referralStatusLabel('paid'), 'Paid');
  });
}
