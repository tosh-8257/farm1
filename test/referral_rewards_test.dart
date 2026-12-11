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
  test('tier-2 totals and labels', () {
    final rows = [
      {'amount': 20, 'status': 'paid', 'tier': 1, 'milestone': 'personal'},
      {'amount': 5, 'status': 'accrued', 'tier': 2, 'milestone': 't2_merchant'},
    ];
    final (d, s) = referralTierTotals(rows);
    expect(d, 20);
    expect(s, 5);
    expect(referralMilestoneLabel('t2_merchant'), startsWith('Your network'));
  });
}
