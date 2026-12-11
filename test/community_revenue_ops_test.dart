import 'package:flutter_test/flutter_test.dart';
import 'package:farm/admin/pages/admin_data_tabs.dart';
import 'package:farm/pages/community/community_page.dart';
import 'package:farm/pages/ecosystem/ecosystem_pages.dart';

void main() {
  test('community helpers', () {
    expect(famText(20), '20 FAM');
    expect(famText(2.5), '2.50 FAM');
    expect(communityTabs, contains('Leaderboard'));
  });

  test('admin extract rows', () {
    expect(adminExtract({'data': [{'id': 'a'}]}, null).single['id'], 'a');
    expect(adminExtract({'data': {'rows': [{'id': 'b'}]}}, 'rows').single['id'], 'b');
    expect(adminExtract({'data': {'total': 1}}, 'none'), isEmpty);
  });

  test('margin preview text', () {
    final t = marginPreviewText({
      'product': 'Maize', 'retail': 100, 'wholesale': 80, 'commission_farm': 8, 'estimated_net': 12,
      'warnings': ['Your margin is under 5%.'], 'needs_approval': true,
    });
    expect(t, contains('You keep about: 12.00 FARM'));
    expect(t, contains('admin will approve'));
    expect(t, contains('• Your margin is under 5%.'));
  });
}
