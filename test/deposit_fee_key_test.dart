import 'package:flutter_test/flutter_test.dart';
import 'package:farm/pages/depositpage/depositpage_widget.dart';

void main() {
  test('deposit fee method keys', () {
    expect(depositFeeMethodKey('CARD'), 'card');
    expect(depositFeeMethodKey('MOBILE_MONEY'), 'mobile_money');
    expect(depositFeeMethodKey('CRYPTO'), 'crypto');
    expect(depositFeeMethodKey('BANK_TRANSFER'), isNull);
  });
}
