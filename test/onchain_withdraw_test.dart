import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:farm/pages/onchain_withdraw/onchain_withdraw_form.dart';

void main() {
  const addr = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAY5HFKQ';

  group('algorandAddressFromScan', () {
    test('accepts a bare address', () {
      expect(algorandAddressFromScan(addr), addr);
      expect(algorandAddressFromScan('  $addr\n'), addr);
    });

    test('accepts an algorand:// payment URI', () {
      expect(algorandAddressFromScan('algorand://$addr?amount=1000&asset=31566704'), addr);
      expect(algorandAddressFromScan('ALGORAND://$addr'), addr);
    });

    test('upper-cases lower-case input', () {
      expect(algorandAddressFromScan(addr.toLowerCase()), addr);
    });

    test('rejects other QR payloads', () {
      expect(algorandAddressFromScan('https://example.com'), isNull);
      expect(algorandAddressFromScan('0x52908400098527886E0F7030069857D2E4169EE7'), isNull);
      expect(algorandAddressFromScan(addr.substring(1)), isNull);
      expect(algorandAddressFromScan('${addr.substring(1)}1'), isNull);
    });
  });

  test('asset labels', () {
    expect(assetLabel('USDC'), 'USDC (Algorand)');
    expect(assetLabel('ALGO'), 'ALGO');
    expect(kOnchainAssets, ['ALGO', 'FARM', 'USDC']);
  });

  testWidgets('status page shows txid and explorer link', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: OnchainWithdrawStatusPage(
        poll: false,
        initial: {
          'reference': 'OCW_TEST',
          'status': 'confirmed',
          'asset': 'USDC',
          'asset_amount': '7.59767',
          'tx_id': 'TXID123',
          'explorer_url': 'https://explorer.perawallet.app/tx/TXID123',
        },
      ),
    ));
    expect(find.text('Sent'), findsOneWidget);
    expect(find.text('TXID123'), findsOneWidget);
    expect(find.byKey(const Key('onchain-explorer')), findsOneWidget);
  });

  testWidgets('status page says refunded on failure', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: OnchainWithdrawStatusPage(
        poll: false,
        initial: {'reference': 'OCW_X', 'status': 'failed', 'error': 'Receiver not opted in'},
      ),
    ));
    expect(find.text('Not sent. Your FARM was returned.'), findsOneWidget);
    expect(find.byKey(const Key('onchain-explorer')), findsNothing);
  });
}
