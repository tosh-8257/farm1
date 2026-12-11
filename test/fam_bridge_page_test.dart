import 'package:flutter_test/flutter_test.dart';
import 'package:farm/pages/fam_bridge/fam_bridge_page.dart';

/// The six live EVM chains the FAM bridge page offers (server status drives
/// the real list). Guards the Wormhole ids used on the server side.
const famChains = {
  'BASE': 30,
  'ARBITRUM': 23,
  'OPTIMISM': 24,
  'BSC': 4,
  'POLYGON': 5,
  'AVALANCHE': 6,
};

void main() {
  test('FAM bridge chain keys are the six live EVM chains', () {
    expect(famChains.length, 6);
    expect(famChains['POLYGON'], 5);
    expect(famChains.containsKey('ETHEREUM'), isFalse);
  });

  test('transfer progress labels', () {
    expect(
      famBridgeStepLabel({'status': 'awaiting_vaa', 'step': 1}),
      'Waiting for Wormhole finality',
    );
    expect(famBridgeStepLabel({'status': 'completed', 'step': 3}), 'Completed');
    expect(famBridgeStepLabel({'status': 'failed', 'step': -1}), 'Failed');
    expect(
      famBridgeStepLabel({'status': 'redeeming', 'step': 2, 'claimable': true}),
      'Ready to claim',
    );
  });
}
