import 'package:flutter_test/flutter_test.dart';
import 'package:farm/pages/business_intelligence/business_intelligence_page.dart';

void main() {
  test('reads pnl block', () {
    final s = BiSummary({
      'pnl': {
        'revenue': 90,
        'netProfit': 88.5,
        'tax': {'amount': 0, 'note': 'Tax not applied'}
      }
    });
    expect(s.pnl!['revenue'], 90);
    expect(s.pnlTax['note'], 'Tax not applied');
    expect(BiSummary({}).pnl, isNull);
  });
}
