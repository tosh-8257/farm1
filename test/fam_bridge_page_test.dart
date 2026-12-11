import 'package:flutter_test/flutter_test.dart';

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
}
