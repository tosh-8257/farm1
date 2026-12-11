import 'package:flutter_test/flutter_test.dart';
import 'package:farm/admin/pages/admin_data_tabs.dart';
import 'package:farm/pages/business_intelligence/bi_books_page.dart';
import 'package:farm/pages/community/community_page.dart';
import 'package:farm/services/auth/biometric_timing.dart';

void main() {
  test('biometric phase timings', () async {
    final t = BiometricTimings();
    await t.measure('init', () async => true);
    await t.measure('backend', () async => 1);
    expect(t.phases.keys, containsAll(['init', 'backend']));
    expect(t.summary(), startsWith('[BiometricTiming] ok init='));
    t.finish();
    expect(BiometricTimings.last, same(t));
  });

  test('admin form body', () {
    final body = adminFormBody(
      const [
        AdminField('title', 'Title'),
        AdminField('reward_pool_fam', 'Pool', kind: 'number'),
        AdminField('starts_at', 'Starts', kind: 'date'),
        AdminField('activity_codes', 'Codes', kind: 'list'),
        AdminField('active', 'Active', kind: 'bool'),
      ],
      {'title': ' Harvest ', 'reward_pool_fam': '1000', 'starts_at': '2026-12-12', 'activity_codes': 'a, b,'},
      {'active': true},
    );
    expect(body, {
      'title': 'Harvest',
      'reward_pool_fam': 1000,
      'starts_at': '2026-12-12T00:00:00Z',
      'activity_codes': ['a', 'b'],
      'active': true,
    });
  });

  test('community and books labels', () {
    expect(communityRewardStatus('approved'), contains('not yet sent'));
    expect(biManualKinds.any((e) => e.key == 'farm_income'), isFalse);
    expect(biEntryKinds['transfer'], isNotNull);
  });
}
