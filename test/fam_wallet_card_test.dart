import 'package:flutter_test/flutter_test.dart';
import 'package:farm/pages/chain_wallet/fam_wallet_card.dart';

void main() {
  test('fam card state', () {
    expect(famCardState(null), FamCardState.hidden);
    expect(famCardState({'enabled': false}), FamCardState.hidden);
    expect(famCardState({'enabled': true, 'wallet': null}), FamCardState.noWallet);
    expect(
        famCardState({
          'enabled': true,
          'wallet': {'opted_in': false}
        }),
        FamCardState.needsOptIn);
    expect(
        famCardState({
          'enabled': true,
          'wallet': {'opted_in': true, 'balance': '20'}
        }),
        FamCardState.ready);
  });
}
