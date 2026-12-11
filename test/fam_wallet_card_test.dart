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
  test('recipient parsing and messages', () {
    const addr = 'A4P7SNWVO47VRYUVOHCWZ5OIF6A2XTPSGHMXGWBXN5XCDHJ4E4N5TXDTCI';
    expect(parseFamRecipient(addr).address, addr);
    expect(parseFamRecipient('@jane').username, 'jane');
    expect(parseFamRecipient('  ').username, isNull);
    expect(famResultMessage('buy', 1, 'completed'), 'Bought 1 FAM for 1 FARM.');
    expect(famResultMessage('send', 1, 'sending'), startsWith('Processing'));
  });
}
